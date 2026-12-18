import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'vocab.dart';
import 'settings.dart';
import 'wordimg.dart';
import 'resume.dart';

// প্রতিটি নতুন APK রিলিজে এই সংখ্যা ১ বাড়াবেন
const int kAppVersion = 1;
const String _base =
    'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/';

class SyncService {
  static bool _ran = false;

  static Future<String?> _get(String name) async {
    final c = HttpClient();
    c.connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await c.getUrl(Uri.parse('$_base$name'));
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        await res.drain<void>();
        return null;
      }
      return await res.transform(utf8.decoder).join();
    } catch (_) {
      return null;
    } finally {
      c.close(force: true);
    }
  }

  static Future<void> autoOnce() async {
    if (_ran) return;
    _ran = true;
    try {
      await syncWords();
      await syncOverrides();
    } catch (_) {}
  }

  // ডেভেলপারের সার্ভার-সংশোধন (data/overrides.json) প্রয়োগ করে
  static Future<int> syncOverrides() async {
    final txt = await _get('overrides.json');
    if (txt == null) return -1;
    final data = jsonDecode(txt);
    if (data is! Map) return -1;
    final rev = int.tryParse('${data['rev']}') ?? 0;
    final db = await Db.get();
    await db.execute(
        'CREATE TABLE IF NOT EXISTS settings(k TEXT PRIMARY KEY, v TEXT NOT NULL)');
    final rows = await db.query('settings',
        where: 'k = ?', whereArgs: ['ovrev']);
    final cur = rows.isEmpty
        ? 0
        : int.tryParse('${rows.first['v']}') ?? 0;
    if (rev <= cur) return 0;
    var n = 0;
    final words = data['words'];
    if (words is List) {
      for (final e in words) {
        if (e is! Map) continue;
        final ko = '${e['ko'] ?? ''}'.trim();
        if (ko.isEmpty) continue;
        final bnOld = '${e['bnOld'] ?? ''}';
        final vals = <String, Object?>{};
        if (e['bn'] != null) vals['bn'] = '${e['bn']}';
        if (e['pron'] != null) vals['pron'] = '${e['pron']}';
        if (e['en'] != null) vals['en'] = '${e['en']}';
        if (vals.isNotEmpty) {
          var done = 0;
          if (bnOld.isNotEmpty) {
            done = await db.update('words', vals,
                where: 'ko = ? AND bn = ?', whereArgs: [ko, bnOld]);
          }
          if (done == 0) {
            done = await db.update('words', vals,
                where: 'ko = ?', whereArgs: [ko]);
          }
          if (done == 0 && e['add'] == true) {
            await db.insert('words', {
              'ko': ko,
              'pron': '${e['pron'] ?? ''}',
              'bn': '${e['bn'] ?? ''}',
              'en': '${e['en'] ?? ''}',
              'ex': '',
              'saved': 0,
            });
            done = 1;
          }
          n += done;
        }
        final img = '${e['img'] ?? ''}';
        if (img.startsWith('http')) {
          final r = await db.query('words',
              columns: ['id'], where: 'ko = ?', whereArgs: [ko]);
          if (r.isNotEmpty) {
            await WordImg.setFromUrl(r.first['id'] as int, img);
          }
        }
      }
    }
    final order = data['booksOrder'];
    if (order is List) {
      try {
        for (var i = 0; i < order.length; i++) {
          await db.update('pdf_books', {'ord': i + 1},
              where: 'title = ?', whereArgs: ['${order[i]}']);
        }
      } catch (_) {}
    }
    await db.rawInsert(
        'INSERT OR REPLACE INTO settings(k, v) VALUES(?,?)',
        ['ovrev', '$rev']);
    return n;
  }

  // নতুন শব্দের সংখ্যা; ব্যর্থ হলে -1। আপনার নিজের যোগ করা শব্দ মোছে না।
  static Future<int> syncWords() async {
    final txt = await _get('words.json');
    if (txt == null) return -1;
    final data = jsonDecode(txt);
    if (data is! List) return -1;
    final db = await Db.get();
    final have = await db.query('words', columns: ['ko']);
    final set = <String>{for (final m in have) (m['ko'] ?? '') as String};
    final batch = db.batch();
    var n = 0;
    for (final r in data) {
      if (r is! List || r.length < 3) continue;
      final ko = '${r[0]}'.trim();
      if (ko.isEmpty || set.contains(ko)) continue;
      set.add(ko);
      n++;
      batch.insert('words', {
        'ko': ko,
        'pron': '${r[1]}',
        'bn': '${r[2]}',
        'en': r.length > 3 ? '${r[3]}' : '',
        'ex': r.length > 4 ? '${r[4]}' : '',
        'saved': 0,
      });
    }
    if (n > 0) await batch.commit(noResult: true);
    return n;
  }

  // নতুন সংস্করণ থাকলে সংখ্যা, নইলে 0; ব্যর্থ হলে -1
  static Future<int> checkUpdate() async {
    final txt = await _get('version.json');
    if (txt == null) return -1;
    final m = jsonDecode(txt);
    if (m is! Map) return -1;
    final v = int.tryParse('${m['version']}') ?? 0;
    return v > kAppVersion ? v : 0;
  }
}


// ডেভেলপার/অনুমোদিত সম্পাদকের সার্ভার সিঙ্ক (GitHub টোকেন দিয়ে)
class DevSync {
  static const _api =
      'https://api.github.com/repos/alamin589170/k-learn-studio';

  // একটাই টোকেন সব পথে: পুরনো ghtoken, না থাকলে সেটিংসের devtoken
  static Future<String> token() async {
    try {
      final db = await Db.get();
      final r = await db.query('settings',
          where: 'k = ?', whereArgs: ['ghtoken']);
      final t = r.isEmpty ? '' : '${r.first['v']}'.trim();
      if (t.isNotEmpty) return t;
    } catch (_) {}
    return ((await Resume.getStr('devtoken')) ?? '').trim();
  }

  static Future<bool> hasToken() async => (await token()).isNotEmpty;

  // দুই জায়গাতেই লেখা হয়, যাতে সব সংশোধন-পথ এক টোকেনেই চলে
  static Future<void> setToken(String t) async {
    await AppSettings.save('ghtoken', t.trim());
    await Resume.setStr('devtoken', t.trim());
  }

  static Future<(int, String)> _req(String method, String url,
      {Object? body, bool auth = true}) async {
    final c = HttpClient();
    c.connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await c.openUrl(method, Uri.parse(url));
      req.headers.set('Accept', 'application/vnd.github+json');
      req.headers.set('User-Agent', 'KLearnStudio');
      if (auth) {
        final t = await token();
        if (t.isNotEmpty) req.headers.set('Authorization', 'Bearer $t');
      }
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode(body));
      }
      final res = await req.close().timeout(const Duration(seconds: 20));
      final txt = await res.transform(utf8.decoder).join();
      return (res.statusCode, txt);
    } catch (_) {
      return (0, '');
    } finally {
      c.close(force: true);
    }
  }

  // শব্দের সংশোধন সার্ভারে পাঠায়; সফল হলে true
  static Future<bool> pushWordEdit(Word w, {String bnOld = ''}) async {
    if (!await hasToken()) return false;
    final (code, txt) = await _req('GET', '$_api/contents/data/overrides.json');
    if (code != 200) return false;
    final m = jsonDecode(txt) as Map<String, dynamic>;
    final sha = '${m['sha']}';
    final content =
        utf8.decode(base64Decode('${m['content']}'.replaceAll('\n', '')));
    final data = jsonDecode(content) as Map<String, dynamic>;
    final words = (data['words'] as List?) ?? [];
    words.removeWhere((e) => e is Map && e['ko'] == w.ko &&
        (bnOld.isEmpty || e['bnOld'] == bnOld || e['bn'] == bnOld));
    words.add({
      'ko': w.ko,
      'bnOld': bnOld,
      'bn': w.bn,
      'pron': w.pron,
      'en': w.en,
      'add': bnOld.isEmpty,
    });
    data['words'] = words;
    data['rev'] = (int.tryParse('${data['rev']}') ?? 0) + 1;
    final (c2, _) = await _req('PUT', '$_api/contents/data/overrides.json',
        body: {
          'message': 'Word correction: ${w.ko}',
          'content': base64Encode(utf8.encode(jsonEncode(data))),
          'sha': sha,
        });
    return c2 == 200 || c2 == 201;
  }

  static Future<bool> createReport(String title, String body) async {
    if (!await hasToken()) return false;
    final (code, _) = await _req('POST', '$_api/issues',
        body: {'title': title, 'body': body, 'labels': ['report']});
    return code == 201;
  }

  static Future<List<Map<String, dynamic>>> reports() async {
    final (code, txt) = await _req(
        'GET', '$_api/issues?labels=report&state=open&per_page=50',
        auth: false);
    if (code != 200) return [];
    final d = jsonDecode(txt);
    if (d is! List) return [];
    return [for (final e in d) Map<String, dynamic>.from(e as Map)];
  }

  static Future<bool> closeReport(int number) async {
    final (code, _) = await _req('PATCH', '$_api/issues/$number',
        body: {'state': 'closed'});
    return code == 200;
  }
}

class SyncCard extends StatefulWidget {
  const SyncCard({super.key});
  @override
  State<SyncCard> createState() => _SyncCardState();
}

class _SyncCardState extends State<SyncCard> {
  bool _busy = false;
  String _msg = 'শব্দ ও আপডেট দেখতে বোতাম চাপুন';

  Future<void> _run() async {
    setState(() => _busy = true);
    String m;
    try {
      final n = await SyncService.syncWords();
      await SyncService.syncOverrides();
      final u = await SyncService.checkUpdate();
      if (n < 0 && u < 0) {
        m = 'ইন্টারনেট বা ফাইল পাওয়া যায়নি';
      } else {
        m = n < 0 ? 'শব্দ ফাইল পাওয়া যায়নি' : 'নতুন শব্দ যোগ হয়েছে: $n';
        if (u > 0) m += '\nনতুন APK আছে (সংস্করণ $u)। GitHub → Actions থেকে নামান।';
      }
    } catch (_) {
      m = 'সিঙ্ক ব্যর্থ হয়েছে';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _msg = m;
    });
  }

  Future<void> _devDialog() async {
    final ctl = TextEditingController(text: await DevSync.token());
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('ডেভেলপার মোড'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text(
              'GitHub টোকেন বসালে আপনার সংশোধন সরাসরি সার্ভারে যাবে এবং সব ব্যবহারকারী আপডেট পাবেন। টোকেন শুধু এই ফোনে থাকবে।'),
          const SizedBox(height: 10),
          TextField(
            controller: ctl,
            obscureText: true,
            decoration: const InputDecoration(
                labelText: 'GitHub টোকেন', border: OutlineInputBorder()),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('বাতিল')),
          TextButton(
            onPressed: () async {
              await DevSync.setToken(ctl.text);
              if (c.mounted) Navigator.pop(c);
              if (mounted) {
                setState(() => _msg = ctl.text.trim().isEmpty
                    ? 'ডেভেলপার মোড বন্ধ'
                    : 'ডেভেলপার মোড চালু: সংশোধন সার্ভারে যাবে');
              }
            },
            child: const Text('সেভ'),
          ),
        ],
      ),
    );
  }

  Future<void> _inbox() async {
    final reps = await DevSync.reports();
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: reps.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Text('কোনো রিপোর্ট নেই'))
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final r in reps)
                    ListTile(
                      leading: const Icon(Icons.flag_outlined),
                      title: Text('${r['title']}'),
                      subtitle: Text('${r['body'] ?? ''}',
                          maxLines: 3, overflow: TextOverflow.ellipsis),
                      trailing: IconButton(
                        icon: const Icon(Icons.check_circle_outline),
                        onPressed: () async {
                          await DevSync.closeReport(
                              int.tryParse('${r['number']}') ?? 0);
                          if (c.mounted) Navigator.pop(c);
                        },
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: const Icon(Icons.sync, color: Colors.green, size: 32),
          title: const Text('শব্দ-সিঙ্ক ও আপডেট'),
          subtitle: Text(_msg),
          trailing: _busy
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : IconButton(icon: const Icon(Icons.download), onPressed: _run),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton.icon(
              icon: const Icon(Icons.admin_panel_settings_outlined),
              label: const Text('ডেভেলপার মোড'),
              onPressed: _devDialog),
          TextButton.icon(
              icon: const Icon(Icons.inbox_outlined),
              label: const Text('রিপোর্ট ইনবক্স'),
              onPressed: _inbox),
        ]),
      ]),
    );
  }
}
