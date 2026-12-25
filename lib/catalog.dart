import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'vocab.dart';
import 'pdfvault.dart';

// Google Drive লিংক বা আইডি থেকে ফাইল আইডি
String? driveId(String s) {
  final t = s.trim();
  if (t.isEmpty) return null;
  final a = RegExp(r'/d/([A-Za-z0-9_-]{10,})').firstMatch(t);
  if (a != null) return a.group(1);
  final b = RegExp(r'[?&]id=([A-Za-z0-9_-]{10,})').firstMatch(t);
  if (b != null) return b.group(1);
  if (RegExp(r'^[A-Za-z0-9_-]{20,}$').hasMatch(t)) return t;
  return null;
}

String driveThumb(String id) =>
    'https://drive.google.com/thumbnail?id=$id&sz=w600';

bool _tablesOk = false;

// বই, অ্যাপ ও লিংকের টেবিল তৈরি
Future<Database> openBookDb() async {
  final db = await Db.get();
  if (!_tablesOk) {
    await db.execute(
        'CREATE TABLE IF NOT EXISTS pdf_books(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, path TEXT, url TEXT, chapters INTEGER NOT NULL DEFAULT 60, ts INTEGER NOT NULL, cid TEXT, thumb TEXT)');
    for (final col in ['cid TEXT', 'thumb TEXT', 'ord INTEGER', 'cat TEXT', 'size INTEGER', 'modified TEXT', 'avail INTEGER', 'avail_ts INTEGER']) {
      try {
        await db.execute('ALTER TABLE pdf_books ADD COLUMN $col');
      } catch (_) {}
    }
    await db.execute(
        'CREATE TABLE IF NOT EXISTS book_chapters(book_id INTEGER NOT NULL, no INTEGER NOT NULL, title TEXT NOT NULL, page INTEGER NOT NULL DEFAULT 0, done INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(book_id, no))');
    await db.execute(
        'CREATE TABLE IF NOT EXISTS cat_apps(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, sub TEXT, pkg TEXT, url TEXT, icon TEXT)');
    await db.execute(
        'CREATE TABLE IF NOT EXISTS cat_links(id INTEGER PRIMARY KEY AUTOINCREMENT, cat TEXT, title TEXT, sub TEXT, url TEXT)');
    await db.execute(
        'CREATE TABLE IF NOT EXISTS hub_meta(k TEXT PRIMARY KEY, v TEXT)');
    _tablesOk = true;
  }
  return db;
}

class Catalog {
  static const String url =
      'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/catalog.json';
  static final ValueNotifier<int> changed = ValueNotifier(0);
  static bool _ran = false;

  static Future<Map<String, dynamic>?> _fetch() async {
    try {
      final r = await http
          .get(Uri.parse('$url?t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return null;
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      return d is Map<String, dynamic> ? d : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> autoOnce() async {
    if (_ran) return;
    _ran = true;
    await sync();
  }

  // সফল হলে true
  static Future<bool> sync() async {
    final d = await _fetch();
    if (d == null) return false;
    try {
      await _apply(d);
    } catch (_) {
      return false;
    }
    changed.value++;
    // Drive থেকে মুছে যাওয়া বই যাচাই (পেছনে চলবে, অ্যাপ ধীর হবে না)
    checkAvailability();
    return true;
  }

  static bool _checking = false;

  // Drive ফাইল আছে কিনা যাচাই: ডাউনলোড এন্ডপয়েন্টে 404/410 হলেই বইটি
  // সরিয়ে দেওয়া হয়। থাম্বনেইল ব্যর্থ হলে বই লুকায় না (শুধু কভার প্লেসহোল্ডার)।
  // ফলাফল ৬ ঘণ্টা ক্যাশ থাকে; অফলাইনে আগের অবস্থাই থাকে।
  static Future<void> checkAvailability() async {
    if (_checking) return;
    _checking = true;
    try {
      final db = await openBookDb();
      // পুরনো (থাম্বনেইল-ভিত্তিক) ক্যাশ একবার রিসেট: ভুল করে লুকানো বই ফিরে আসবে
      final ver = await db.query('hub_meta',
          where: 'k = ?', whereArgs: ['availver']);
      if (ver.isEmpty || '${ver.first['v']}' != '2') {
        await db.update('pdf_books', {'avail': 1, 'avail_ts': 0},
            where: 'cid IS NOT NULL');
        await db.insert('hub_meta', {'k': 'availver', 'v': '2'},
            conflictAlgorithm: ConflictAlgorithm.replace);
        changed.value++;
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      const ttl = 6 * 60 * 60 * 1000;
      final rows = await db.query('pdf_books',
          columns: ['id', 'cid', 'avail', 'avail_ts'],
          where: 'cid IS NOT NULL');
      final stale = rows.where((r) {
        if ('${r['cid']}'.startsWith('ext:')) return false;
        final ts = (r['avail_ts'] as int?) ?? 0;
        return now - ts > ttl;
      }).toList();
      var changedAny = false;
      for (var i = 0; i < stale.length; i += 8) {
        final batch = stale.skip(i).take(8);
        await Future.wait(batch.map((r) async {
          final cid = '${r['cid']}';
          final client = http.Client();
          try {
            final req = http.Request(
                'GET',
                Uri.parse(
                    'https://drive.usercontent.google.com/download?id=$cid&export=download&confirm=t'))
              ..headers['Range'] = 'bytes=0-0';
            final res =
                await client.send(req).timeout(const Duration(seconds: 10));
            final code = res.statusCode;
            // বডি না নামিয়ে সংযোগ ছেড়ে দেওয়া হয়
            await res.stream.listen((_) {}).cancel();
            int? avail;
            if (code == 200 || code == 206) {
              avail = 1;
            } else if (code == 404 || code == 410) {
              avail = 0;
            }
            if (avail != null) {
              if (((r['avail'] as int?) ?? 1) != avail) changedAny = true;
              await db.update('pdf_books',
                  {'avail': avail, 'avail_ts': now},
                  where: 'id = ?', whereArgs: [r['id']]);
            }
          } catch (_) {
            // অফলাইন/ত্রুটি: আগের অবস্থা থাকবে
          } finally {
            client.close();
          }
        }));
      }
      if (changedAny) changed.value++;
    } catch (_) {
    } finally {
      _checking = false;
    }
  }

  static Future<void> markRemoved(String cid) async {
    try {
      final db = await openBookDb();
      await db.update('pdf_books',
          {'avail': 0, 'avail_ts': DateTime.now().millisecondsSinceEpoch},
          where: 'cid = ?', whereArgs: [cid]);
      changed.value++;
    } catch (_) {}
  }

  static Future<bool> wasRemoved(String cid) async {
    try {
      final db = await openBookDb();
      final r = await db.query('pdf_books',
          columns: ['avail'], where: 'cid = ?', whereArgs: [cid]);
      return r.isNotEmpty && ((r.first['avail'] as int?) ?? 1) == 0;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _apply(Map<String, dynamic> d) async {
    final db = await openBookDb();
    final now = DateTime.now().millisecondsSinceEpoch;

    final books = d['books'];
    if (books is List) {
      final keep = <String>{};
      var ordIdx = 0;
      for (final e in books) {
        ordIdx++;
        if (e is! Map) continue;
        final extUrl = '${e['url'] ?? ''}'.trim();
        final rawId = '${e['id'] ?? ''}'.trim();
        // বাইরের অফিসিয়াল ই-বুক (যেমন KIIP): Drive PDF নেই, লিংক খুলবে
        final id = driveId('${e['drive'] ?? e['id'] ?? ''}') ??
            (extUrl.startsWith('http') && rawId.isNotEmpty
                ? 'ext:$rawId'
                : null);
        final title = '${e['title'] ?? ''}'.trim();
        if (id == null || title.isEmpty) continue;
        keep.add(id);
        final cl = e['chapter_list'];
        var count = int.tryParse('${e['chapters']}') ?? 0;
        if (cl is List && cl.length > count) count = cl.length;
        // কভার: ডেভেলপার "cover" এ ছবির লিংক দেয়। "drive" লিখলে Drive-এর প্রথম পাতা
        var th = '${e['cover'] ?? e['thumb'] ?? ''}'.trim();
        if (th == 'drive') th = driveThumb(id);
        final thumb = th;
        final categ = '${e['category'] ?? ''}'.trim();
        final bsize = int.tryParse('${e['size']}') ?? 0;
        final bmod = '${e['modified'] ?? ''}'.trim();
        final ex = await db.query('pdf_books',
            columns: ['id'], where: 'cid = ?', whereArgs: [id]);
        int bid;
        if (ex.isEmpty) {
          bid = await db.insert('pdf_books', {
            'title': title,
            'chapters': count,
            'ts': now,
            'cid': id,
            'thumb': thumb,
            'ord': ordIdx,
            'cat': categ,
            'size': bsize,
            'modified': bmod,
            'url': extUrl.isEmpty ? null : extUrl,
          });
        } else {
          bid = ex.first['id'] as int;
          await db.update(
              'pdf_books', {'title': title, 'chapters': count, 'thumb': thumb, 'ord': ordIdx, 'cat': categ, 'size': bsize, 'modified': bmod, 'url': extUrl.isEmpty ? null : extUrl},
              where: 'id = ?', whereArgs: [bid]);
        }
        if (cl is List) {
          final batch = db.batch();
          for (var i = 0; i < cl.length; i++) {
            final row = cl[i];
            var t = '';
            var pg = 0;
            if (row is List && row.isNotEmpty) {
              t = '${row[0]}';
              pg = row.length > 1 ? (int.tryParse('${row[1]}') ?? 0) : 0;
            } else {
              t = '$row';
            }
            batch.insert(
                'book_chapters',
                {
                  'book_id': bid,
                  'no': i + 1,
                  'title': 'অধ্যায় ${i + 1}',
                  'page': 0,
                  'done': 0
                },
                conflictAlgorithm: ConflictAlgorithm.ignore);
            batch.update('book_chapters', {'title': t, 'page': pg},
                where: 'book_id = ? AND no = ?', whereArgs: [bid, i + 1]);
          }
          await batch.commit(noResult: true);
        }
      }
      final old = await db.query('pdf_books', where: 'cid IS NOT NULL');
      for (final r in old) {
        if (keep.contains(r['cid'])) continue;
        final path = r['path'] as String?;
        if (path != null && path.isNotEmpty) {
          try {
            final f = File(path);
            if (await f.exists()) await f.delete();
          } catch (_) {}
        }
        await db.delete('book_chapters',
            where: 'book_id = ?', whereArgs: [r['id']]);
        await db.delete('pdf_books', where: 'id = ?', whereArgs: [r['id']]);
      }
    }

    final apps = d['apps'];
    if (apps is List) {
      await db.delete('cat_apps');
      for (final e in apps) {
        if (e is! Map) continue;
        final name = '${e['name'] ?? ''}'.trim();
        if (name.isEmpty) continue;
        await db.insert('cat_apps', {
          'name': name,
          'sub': '${e['sub'] ?? ''}',
          'pkg': '${e['package'] ?? ''}',
          'url': '${e['url'] ?? ''}',
          'icon': '${e['icon'] ?? ''}',
        });
      }
    }

    final links = d['links'];
    if (links is List) {
      await db.delete('cat_links');
      for (final e in links) {
        if (e is! Map) continue;
        final title = '${e['title'] ?? ''}'.trim();
        final u = '${e['url'] ?? ''}'.trim();
        if (title.isEmpty || u.isEmpty) continue;
        await db.insert('cat_links', {
          'cat': '${e['cat'] ?? 'শেয়ার করা লিংক'}',
          'title': title,
          'sub': '${e['sub'] ?? ''}',
          'url': u,
        });
      }
    }

    // নতুন শব্দ ও সংশোধন (rev বাড়ালে একবার প্রয়োগ হয়)
    final rev = int.tryParse('${d['rev']}') ?? 0;
    final cur =
        await db.query('hub_meta', where: 'k = ?', whereArgs: ['catrev']);
    final have = cur.isEmpty ? 0 : (int.tryParse('${cur.first['v']}') ?? 0);
    if (rev > have) {
      // ডেভেলপারের মুছে ফেলা শব্দ (ko+bn মিললে তবেই মুছবে, যাতে
      // একই কোরিয়ান শব্দের অন্য অর্থের কার্ড না মোছে)
      final del = d['deleted'];
      if (del is List) {
        for (final r in del) {
          if (r is! List || r.isEmpty) continue;
          final ko = '${r[0]}'.trim();
          final bn = r.length > 1 ? '${r[1]}' : '';
          if (ko.isEmpty) continue;
          if (bn.isNotEmpty) {
            await db.delete('words',
                where: 'ko = ? AND bn = ?', whereArgs: [ko, bn]);
          } else {
            await db.delete('words', where: 'ko = ?', whereArgs: [ko]);
          }
        }
      }
      final nw = d['words'];
      if (nw is List) {
        final haveKo = <String>{
          for (final m in await db.query('words', columns: ['ko']))
            (m['ko'] ?? '') as String
        };
        for (final r in nw) {
          if (r is! List || r.length < 3) continue;
          final ko = '${r[0]}'.trim();
          if (ko.isEmpty || haveKo.contains(ko)) continue;
          haveKo.add(ko);
          await db.insert('words', {
            'ko': ko,
            'pron': '${r[1]}',
            'bn': '${r[2]}',
            'en': r.length > 3 ? '${r[3]}' : '',
            'ex': r.length > 4 ? '${r[4]}' : '',
            'saved': 0,
          });
        }
      }
      final fx = d['corrections'];
      if (fx is List) {
        for (final r in fx) {
          if (r is! List || r.length < 3) continue;
          final vals = <String, Object?>{'pron': '${r[1]}', 'bn': '${r[2]}'};
          // খালি করলেও সংশোধন পৌঁছাবে (আগে খালি মান বাদ যেত)
          if (r.length > 3) vals['en'] = '${r[3]}';
          if (r.length > 4) vals['ex'] = '${r[4]}';
          await db.update('words', vals,
              where: 'ko = ?', whereArgs: ['${r[0]}'.trim()]);
        }
      }
      await db.insert('hub_meta', {'k': 'catrev', 'v': '$rev'},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }
}

Future<bool> _isPdf(File f) async {
  try {
    final raf = await f.open();
    final b = await raf.read(5);
    await raf.close();
    return String.fromCharCodes(b) == '%PDF-';
  } catch (_) {
    return false;
  }
}

// Google Drive থেকে PDF নামিয়ে ফোনে রাখে; সফল হলে ফাইলের পথ
Future<String?> downloadDrivePdf(
    BuildContext context, String cid, String title) async {
  final dir = await getApplicationDocumentsDirectory();
  final folder = Directory(p.join(dir.path, 'pdfs'));
  await folder.create(recursive: true);
  final dest = p.join(folder.path, 'cloud_$cid.pdf');
  final progress = ValueNotifier<double?>(null);
  var cancelled = false;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AlertDialog(
      title: const Text('ডাউনলোড হচ্ছে...'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 14),
          ValueListenableBuilder<double?>(
            valueListenable: progress,
            builder: (c, v, _) => LinearProgressIndicator(value: v),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => cancelled = true, child: const Text('বাতিল')),
      ],
    ),
  );
  String? result;
  final client = http.Client();
  try {
    final req = http.Request(
        'GET',
        Uri.parse(
            'https://drive.usercontent.google.com/download?id=$cid&export=download&confirm=t'));
    final res = await client.send(req).timeout(const Duration(seconds: 30));
    if (res.statusCode == 404 || res.statusCode == 410) {
      await Catalog.markRemoved(cid);
    } else if (res.statusCode == 200) {
      final total = res.contentLength ?? 0;
      var got = 0;
      final tmp = File('$dest.part');
      final sink = tmp.openWrite();
      await for (final chunk in res.stream) {
        if (cancelled) break;
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) progress.value = got / total;
      }
      await sink.close();
      if (!cancelled && await _isPdf(tmp)) {
        await tmp.rename(dest);
        // বই সুরক্ষা: private vault-এ অস্পষ্ট নামে রাখা, সরাসরি PDF নয়
        result = await vaultStore(File(dest), cid);
      } else {
        try {
          await tmp.delete();
        } catch (_) {}
      }
    }
  } catch (_) {
  } finally {
    client.close();
  }
  if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  return result;
}
