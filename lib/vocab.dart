import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'words_data.dart';
import 'settings.dart';

// ── বাংলা উচ্চারণ (বইয়ের নিয়ম অনুযায়ী) ─────────────────────────────
// ㄱ শব্দের শুরুতে খ, মাঝে গ, নিচে (বাচিম) ক — বাকি নিয়মও বই অনুযায়ী।
const _vowI = ['আ','অ্যা','ইয়া','ইয়্যা','অ','এ','ইয়','ইয়ে','ও','ওয়া','ওয়্যা','ওয়ে','ইয়ো','উ','উয়','উয়ে','উই','ইয়ু','উ','উই','ই'];
const _vowS = ['া','্যা','িয়া','িয়্যা','','ে','িয়','িয়ে','ো','োয়া','োয়্যা','োয়ে','িয়ো','ু','ুয়','ুয়ে','ুই','িয়ু','ু','ুই','ি'];
const _finSound = ['','ক','ক','ক','ন','ন','ন','ত','ল','ল','ল','ল','ল','ল','ল','ল','ম','প','প','ত','ত','ং','ত','ত','ক','ত','প','ত'];
const _finMove = [-1,0,1,0,2,2,2,3,5,5,6,5,5,5,5,5,6,7,7,9,10,-1,12,14,15,16,17,18];
const _finSecond = [-1,-1,-1,10,-1,12,18,-1,-1,0,-1,7,9,16,17,18,-1,-1,10,-1,-1,-1,-1,-1,-1,-1,-1,-1];
const _doubleFin = {3,5,6,9,10,11,12,13,14,15,18};
const _iSeries = {2,6,12,17,7,3};
const _tenseOf = {0:1,3:4,7:8,9:10,12:13};
const _aspirOf = {0:15,3:16,7:17,12:14};

String _consBn(int i, bool wordInitial, int v) {
  switch (i) {
    case 0: return wordInitial ? 'খ' : 'গ';
    case 1: return wordInitial ? 'ক' : 'ক্ক';
    case 2: return 'ন';
    case 3: return wordInitial ? 'থ' : 'দ';
    case 4: return wordInitial ? 'ত' : 'ত্ত';
    case 5: return 'র';
    case 6: return 'ম';
    case 7: return wordInitial ? 'ফ' : 'ব';
    case 8: return wordInitial ? 'প' : 'প্প';
    case 9: return _iSeries.contains(v) ? 'শ' : 'স';
    case 10: return wordInitial ? 'স' : 'স্স';
    case 11: return '';
    case 12: return 'জ';
    case 13: return wordInitial ? 'চ' : 'চ্চ';
    case 14: return 'ছ';
    case 15: return 'খ';
    case 16: return 'থ';
    case 17: return 'ফ';
    case 18: return 'হ';
    default: return '';
  }
}

bool _isHangulRune(int c) => c >= 0xAC00 && c <= 0xD7A3;

String _pronWordBn(String word) {
  final syl = <List<int>>[];
  for (final c in word.runes) {
    if (!_isHangulRune(c)) continue;
    final x = c - 0xAC00;
    syl.add([x ~/ 588, (x % 588) ~/ 28, x % 28]);
  }
  if (syl.isEmpty) return word;
  final n = syl.length;
  final ini = [for (final s in syl) s[0]];
  final origIni = List<int>.of(ini);
  final vow = [for (final s in syl) s[1]];
  final fin = [for (final s in syl) s[2]];
  final finSound = [for (final f in fin) _finSound[f]];
  final mergeNext = List<bool>.filled(n, false);

  for (var k = 0; k < n - 1; k++) {
    final f = fin[k];
    if (f == 0) continue;
    final ni = ini[k + 1];
    final nv = vow[k + 1];
    final grp = _finSound[f];
    if (ni == 11) {
      if (f == 21) {
        // ং stays
      } else if (f == 27) {
        finSound[k] = '';
      } else if (f == 6 || f == 15) {
        // 끊어요 = 끄너요, 싫어하다 = 시러하다: প্রথম বর্ণ উঠে যায়, ㅎ বাদ
        finSound[k] = '';
        ini[k + 1] = f == 6 ? 2 : 5;
      } else if (_doubleFin.contains(f)) {
        final second = _finSecond[f];
        if (second != 18 && second >= 0) {
          ini[k + 1] = second;
          if (second == 1 || second == 4 || second == 8 || second == 10 || second == 13) {
            mergeNext[k] = true;
          }
        }
      } else {
        finSound[k] = '';
        var mv = _finMove[f];
        if (mv == 3 && nv == 20) mv = 12;
        if (mv == 16 && nv == 20) mv = 14;
        ini[k + 1] = mv;
      }
      continue;
    }
    if (grp == 'ক' && (ni == 2 || ni == 6)) {
      finSound[k] = 'ং';
      continue;
    }
    if (grp == 'ত' && ni == 2) {
      finSound[k] = 'ন';
      continue;
    }
    if (grp == 'প' && (ni == 2 || ni == 6)) {
      finSound[k] = 'ম';
      continue;
    }
    if (f == 4 && ni == 0) {
      finSound[k] = 'ং';
      continue;
    }
    if ((f == 4 && ni == 5) || (f == 8 && ni == 2)) {
      finSound[k] = 'ল';
      ini[k + 1] = 5;
      continue;
    }
    if (ni == 18 && f == 8) {
      finSound[k] = '';
      ini[k + 1] = 5;
      continue;
    }
    if (ni == 18 && f == 4 && nv == 20) {
      finSound[k] = '';
      ini[k + 1] = 2;
      continue;
    }
    if (f == 27 && _aspirOf.containsKey(ni)) {
      finSound[k] = '';
      ini[k + 1] = _aspirOf[ni]!;
      continue;
    }
    if (ni == 18 && (grp == 'ক' || grp == 'ত' || grp == 'প')) {
      finSound[k] = '';
      ini[k + 1] = grp == 'ক' ? 15 : (grp == 'ত' ? 16 : 17);
      continue;
    }
    if (_doubleFin.contains(f)) {
      if (f == 9) finSound[k] = 'ক';
      if (f == 10) finSound[k] = 'ম';
      if (f == 14) finSound[k] = 'প';
      if (ni == 3 && (f == 5 || f == 6 || f == 9 || f == 11 || f == 13 || f == 14 || f == 15)) {
        ini[k + 1] = 4;
        mergeNext[k] = true;
        continue;
      }
      if (f == 9 && ni == 9) {
        ini[k + 1] = 10;
        mergeNext[k] = true;
        continue;
      }
    }
    if (grp == 'ক' && ni == 3) {
      // 먹다 = মগদা: ㄱ বাচিমের পর ㄷ থাকলে গ + দ (মত্তা নয়)
      finSound[k] = 'গ';
      continue;
    }
    if ((grp == 'ক' || grp == 'ত' || grp == 'প') && _tenseOf.containsKey(ni)) {
      if (grp == 'ক' && ni == 0) {
        // 학교 = হাক্কিও
        finSound[k] = '';
        ini[k + 1] = 1;
      } else if (grp == 'ত' && ni == 0) {
        // 못 가요 = মোঙ্কাইও
        finSound[k] = 'ঙ';
        ini[k + 1] = 1;
        mergeNext[k] = true;
      } else if (grp == 'ত' && ni == 3) {
        // 듣다 = থুতা
        finSound[k] = '';
        ini[k + 1] = 4;
        mergeNext[k] = true;
      } else if (grp == 'ত' && ni == 12) {
        // 맞지 = মাজ্জি
        finSound[k] = 'জ্';
      } else if (grp == 'ত' && ni == 9) {
        // 있습니다 = ইস্সুমনিদা
        finSound[k] = '';
        ini[k + 1] = 10;
      } else {
        // 국밥 = 국빱, 학생 = 학쌩, 없다 = 업따: বাচিম থাকে, পরের বর্ণ জোরালো হয়
        finSound[k] = grp;
        ini[k + 1] = _tenseOf[ni]!;
        mergeNext[k] = true;
      }
      continue;
    }
  }

  if (fin[n - 1] == 9) finSound[n - 1] = 'ক';
  if (fin[n - 1] == 10) finSound[n - 1] = 'ম';
  if (fin[n - 1] == 14) finSound[n - 1] = 'প';

  final out = StringBuffer();
  for (var k = 0; k < n; k++) {
    final i = ini[k];
    final v = vow[k];
    if (v == 19 && origIni[k] == 11) {
      final c0 = _consBn(i, k == 0, v);
      if (k == n - 1) {
        out.write(c0.isEmpty ? 'এ' : '$c0ে');
      } else if (k == 0) {
        out.write('উই');
      } else {
        out.write(c0.isEmpty ? 'ই' : '$c0ি');
      }
      out.write(finSound[k]);
      continue;
    }
    if (k == 0 && i == 18 && v == 17) {
      out.write('সু');
      out.write(finSound[k]);
      continue;
    }
    var c = _consBn(i, k == 0, v);
    if (k > 0 && mergeNext[k - 1]) {
      c = const {1: 'ক', 4: 'ত', 8: 'প', 10: 'স', 13: 'চ'}[i] ?? c;
    }
    if (i == 5 && k > 0 && finSound[k - 1] == 'ল') c = 'ল';
    if (c.isEmpty) {
      var vs = _vowI[v];
      if (v == 0 && k > 0 && finSound[k - 1].isEmpty && (vow[k - 1] == 8 || vow[k - 1] == 13)) {
        vs = 'য়া';
      }
      if (v == 12 && k > 0 && finSound[k - 1].isEmpty) {
        vs = 'য়ো';
      }
      out.write(vs);
    } else {
      if (v == 18 && fin[k] == 0 && k == n - 1) {
        out.write(c);
      } else if (v == 4) {
        out.write(c);
      } else if (v == 1 || v == 3 || v == 7) {
        out.write('$cে');
      } else {
        out.write('$c${_vowS[v]}');
      }
    }
    var fs = finSound[k];
    if (mergeNext[k] && fs.isNotEmpty) {
      fs = '$fs্';
    } else if ((fs == 'ন' || fs == 'ম' || fs == 'ল') && k < n - 1) {
      final nxt = (ini[k + 1] == 5 && fs == 'ল')
          ? 'ল'
          : _consBn(ini[k + 1], false, vow[k + 1]);
      if (nxt == fs) fs = '$fs্';
    }
    out.write(fs);
  }
  return out.toString();
}

/// Korean লেখার বাংলা উচ্চারণ (বইয়ের নিয়ম অনুযায়ী)।
String pronBnKo(String text) {
  final out = StringBuffer();
  final cur = StringBuffer();
  void flush() {
    if (cur.isNotEmpty) {
      out.write(_pronWordBn(cur.toString()));
      cur.clear();
    }
  }
  for (final c in text.runes) {
    if (_isHangulRune(c)) {
      cur.writeCharCode(c);
    } else {
      flush();
      out.writeCharCode(c);
    }
  }
  flush();
  return out.toString();
}

class Word {
  int? id;
  String ko, pron, bn, en, ex;
  bool saved;
  Word(
      {this.id,
      required this.ko,
      this.pron = '',
      required this.bn,
      this.en = '',
      this.ex = '',
      this.saved = false});

  factory Word.fromMap(Map<String, Object?> m) => Word(
        id: m['id'] as int,
        ko: m['ko'] as String,
        pron: (m['pron'] ?? '') as String,
        bn: m['bn'] as String,
        en: (m['en'] ?? '') as String,
        ex: (m['ex'] ?? '') as String,
        saved: m['saved'] == 1,
      );

  Map<String, Object?> toMap() => {
        'ko': ko,
        'pron': pron,
        'bn': bn,
        'en': en,
        'ex': ex,
        'saved': saved ? 1 : 0,
      };
}

class Db {
  static Future<Database>? _opening;

  static Future<Database> get() {
    return _opening ??= _open();
  }

  static Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), 'klearn.db');
    final db = await openDatabase(path, version: 1, onCreate: (db, v) async {
      await db.execute(
          'CREATE TABLE words(id INTEGER PRIMARY KEY AUTOINCREMENT, ko TEXT, pron TEXT, bn TEXT, en TEXT, ex TEXT, saved INTEGER DEFAULT 0)');
      final batch = db.batch();
      for (final r in allWords) {
        batch.insert('words', {
          'ko': r[0],
          'pron': pronBnKo(r[0]),
          'bn': r[2],
          'en': r[3],
          'ex': r[4],
          'saved': 0,
        });
      }
      await batch.commit(noResult: true);
    });
    try {
      await _syncSeed(db);
    } catch (_) {}
    return db;
  }

  static Future<void> _syncSeed(Database db) async {
    await db.execute(
        'CREATE TABLE IF NOT EXISTS seed_state_v2(k TEXT PRIMARY KEY)');
    String keyOf(String ko, String bn) => '$ko\u0000$bn';
    final done = await db.query('seed_state_v2', columns: ['k']);
    final doneSet = <String>{};
    for (final m in done) {
      doneSet.add((m['k'] ?? '') as String);
    }
    final have = await db.query('words', columns: ['ko', 'bn']);
    final haveSet = <String>{};
    for (final m in have) {
      haveSet.add(keyOf((m['ko'] ?? '') as String, (m['bn'] ?? '') as String));
    }
    final batch = db.batch();
    var any = false;
    for (final r in allWords) {
      final key = keyOf(r[0], r[2]);
      if (doneSet.contains(key)) continue;
      any = true;
      doneSet.add(key);
      if (!haveSet.contains(key)) {
        haveSet.add(key);
        batch.insert('words', {
          'ko': r[0],
          'pron': pronBnKo(r[0]),
          'bn': r[2],
          'en': r[3],
          'ex': r[4],
          'saved': 0,
        });
      }
      batch.insert('seed_state_v2', {'k': key},
          conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    if (any) await batch.commit(noResult: true);
    // পুরনো ইনস্টলে বইয়ের নিয়ম অনুযায়ী উচ্চারণ ঠিক করা (একবার)।
    if (!doneSet.contains('__pron_v6__')) {
      final seedKeys = <String>{};
      for (final r in allWords) {
        seedKeys.add(keyOf(r[0], r[2]));
      }
      final rows = await db.query('words', columns: ['id', 'ko', 'bn', 'pron']);
      final fix = db.batch();
      var fixAny = false;
      for (final m in rows) {
        final ko = (m['ko'] ?? '') as String;
        final bn = (m['bn'] ?? '') as String;
        if (!seedKeys.contains(keyOf(ko, bn))) continue;
        final want = pronBnKo(ko);
        if (((m['pron'] ?? '') as String) != want) {
          fixAny = true;
          fix.update('words', {'pron': want},
              where: 'id = ?', whereArgs: [m['id']]);
        }
      }
      fix.insert('seed_state_v2', {'k': '__pron_v6__'},
          conflictAlgorithm: ConflictAlgorithm.ignore);
      await fix.commit(noResult: true);
      if (fixAny) {}
    }
  }

  static Future<List<Word>> search(String q, {bool savedOnly = false}) async {
    final db = await get();
    final where = <String>[];
    final args = <Object?>[];
    final t = q.trim();
    if (t.isNotEmpty) {
      where.add('(ko LIKE ? OR bn LIKE ? OR en LIKE ? OR pron LIKE ?)');
      args.addAll(List.filled(4, '%$t%'));
    }
    if (savedOnly) where.add('saved = 1');
    final rows = await db.query(
      'words',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: savedOnly ? 'id DESC' : 'id ASC',
    );
    return rows.map((m) => Word.fromMap(m)).toList();
  }

  static Future<void> insert(Word w) async {
    final db = await get();
    await db.insert('words', w.toMap());
  }

  static Future<void> update(Word w) async {
    final db = await get();
    await db.update('words', w.toMap(), where: 'id = ?', whereArgs: [w.id]);
  }

  static Future<void> delete(int id) async {
    final db = await get();
    await db.delete('words', where: 'id = ?', whereArgs: [id]);
  }
}

final FlutterTts _tts = FlutterTts();

Future<void> speakKorean(String text) async {
  try {
    await _tts.setLanguage('ko-KR');
    await _tts.setSpeechRate(AppSettings.speech.value);
    await _tts.speak(text);
  } catch (_) {}
}

Widget? vocabPageFor(int i) {
  if (i == 5) return const WordListPage(savedOnly: false);
  if (i == 9) return const WordListPage(savedOnly: true);
  return null;
}

class WordListPage extends StatefulWidget {
  final bool savedOnly;
  const WordListPage({super.key, required this.savedOnly});
  @override
  State<WordListPage> createState() => _WordListPageState();
}

class _WordListPageState extends State<WordListPage> {
  List<Word> words = [];
  String q = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final r = await Db.search(q, savedOnly: widget.savedOnly);
    if (mounted) setState(() => words = r);
  }

  Future<void> toggleSave(Word w) async {
    w.saved = !w.saved;
    await Db.update(w);
    load();
  }

  Future<void> confirmDelete(Word w) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('শব্দটি মুছবেন?'),
        content: Text(w.ko),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('না')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('মুছুন')),
        ],
      ),
    );
    if (ok == true) {
      await Db.delete(w.id!);
      load();
    }
  }

  Widget field(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: TextField(
          controller: c,
          decoration: InputDecoration(
              labelText: label, border: const OutlineInputBorder()),
        ),
      );

  Future<void> edit([Word? w]) async {
    final ko = TextEditingController(text: w?.ko ?? '');
    final pron = TextEditingController(text: w?.pron ?? '');
    final bn = TextEditingController(text: w?.bn ?? '');
    final en = TextEditingController(text: w?.en ?? '');
    final ex = TextEditingController(text: w?.ex ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(w == null ? 'নতুন শব্দ' : 'শব্দ সম্পাদনা'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              field(ko, 'কোরিয়ান শব্দ *'),
              field(pron, 'বাংলা উচ্চারণ'),
              field(bn, 'বাংলা অর্থ *'),
              field(en, 'ইংরেজি অর্থ'),
              field(ex, 'উদাহরণ বাক্য'),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('সংরক্ষণ')),
        ],
      ),
    );
    if (ok != true) return;
    if (ko.text.trim().isEmpty || bn.text.trim().isEmpty) return;
    if (w == null) {
      await Db.insert(Word(
        ko: ko.text.trim(),
        pron: pron.text.trim(),
        bn: bn.text.trim(),
        en: en.text.trim(),
        ex: ex.text.trim(),
        saved: widget.savedOnly,
      ));
    } else {
      w.ko = ko.text.trim();
      w.pron = pron.text.trim();
      w.bn = bn.text.trim();
      w.en = en.text.trim();
      w.ex = ex.text.trim();
      await Db.update(w);
    }
    load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.savedOnly ? 'আমার শব্দ' : 'কোরিয়ান-বাংলা অভিধান')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => edit(),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'কোরিয়ান, বাংলা বা ইংরেজিতে খুঁজুন',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) {
                q = v;
                load();
              },
            ),
          ),
          Expanded(
            child: words.isEmpty
                ? Center(
                    child: Text(
                      widget.savedOnly
                          ? 'কোনো সংরক্ষিত শব্দ নেই।\nঅভিধান থেকে ⭐ দিন বা + চেপে নতুন শব্দ যোগ করুন।'
                          : 'কোনো শব্দ পাওয়া যায়নি।',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
                    itemCount: words.length,
                    itemBuilder: (context, i) {
                      final w = words[i];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(w.ko,
                                  style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold)),
                              if (w.pron.isNotEmpty)
                                Text(w.pron,
                                    style: const TextStyle(
                                        fontStyle: FontStyle.italic)),
                              const SizedBox(height: 4),
                              Text(w.bn, style: const TextStyle(fontSize: 18)),
                              if (w.en.isNotEmpty) Text(w.en),
                              if (w.ex.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(w.ex,
                                      style: const TextStyle(
                                          color: Colors.grey)),
                                ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.volume_up),
                                    onPressed: () => speakKorean(w.ko),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                        w.saved ? Icons.star : Icons.star_border,
                                        color: w.saved ? Colors.amber : null),
                                    onPressed: () => toggleSave(w),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.edit),
                                    onPressed: () => edit(w),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () => confirmDelete(w),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
