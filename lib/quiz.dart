import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'exam_data.dart';
import 'numbers.dart';
import 'quiz_stats.dart';
import 'resume.dart';
import 'stories.dart';
import 'ui.dart';
import 'vocab.dart';
import 'words_data.dart';

// কুইজ ও টেস্ট — EPS-TOPIK ধাঁচের ক্যাটাগরি:
// শব্দার্থ (কোরিয়ান/বাংলা/ইংরেজি), ছবি, ফ্ল্যাশকার্ড, গল্পের শূন্যস্থান,
// সময়-ঘড়ি-তারিখ, EPS বইয়ের প্রশ্ন (examBank: শব্দ/কারক/ব্যাকরণ),
// লিসেনিং (কোরিয়ান শুনে অর্থ), সেট অনুযায়ী (১–১০০, ১০১–২০০, …)।
// প্রতিটা ক্যাটাগরিতে ১০ বা ২০ প্রশ্নের মোড। প্রশ্নের পর্দা এক স্ক্রিনেই
// ধরে — স্ক্রল লাগে না; হেডিং গাঢ় রঙে স্পষ্ট দেখা যায়।
class QuizPage extends StatefulWidget {
  const QuizPage({super.key});
  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _Q {
  final String question;
  final String prompt;
  final String answer;
  final List<String> options;
  final String explain;
  final String speak; // লিসেনিং: এই কোরিয়ান লেখাটা শোনানো হবে
  final int? wordId; // ছবি/ফ্ল্যাশকার্ড: শব্দের ছবি দেখাতে
  final String imgKo;
  final String imgBn;
  _Q(this.question, this.prompt, this.answer, this.options,
      {this.explain = '',
      this.speak = '',
      this.wordId,
      this.imgKo = '',
      this.imgBn = ''});

  Map<String, dynamic> toJson() => {
        'q': question,
        'p': prompt,
        'a': answer,
        'o': options,
        'e': explain,
        's': speak,
        'w': wordId,
        'ik': imgKo,
        'ib': imgBn,
      };

  factory _Q.fromJson(Map m) => _Q(
        '${m['q'] ?? ''}',
        '${m['p'] ?? ''}',
        '${m['a'] ?? ''}',
        List<String>.from((m['o'] as List?) ?? const []),
        explain: '${m['e'] ?? ''}',
        speak: '${m['s'] ?? ''}',
        wordId: m['w'] as int?,
        imgKo: '${m['ik'] ?? ''}',
        imgBn: '${m['ib'] ?? ''}',
      );
}

class _Cat {
  final String id, title, sub;
  final IconData icon;
  const _Cat(this.id, this.title, this.sub, this.icon);
}

const _cats = <_Cat>[
  _Cat('ko2bn', 'কোরিয়ান → বাংলা', 'শব্দ দেখে বাংলা অর্থ', Icons.translate_rounded),
  _Cat('bn2ko', 'বাংলা → কোরিয়ান', 'অর্থ দেখে কোরিয়ান শব্দ', Icons.menu_book_rounded),
  _Cat('en', 'ইংরেজি অর্থ', 'কোরিয়ান শব্দের English', Icons.abc_rounded),
  _Cat('image', 'ছবি কুইজ', 'ছবি দেখে কোরিয়ান শব্দ', Icons.image_rounded),
  _Cat('flash', 'ফ্ল্যাশকার্ড কুইজ', 'কার্ডের ছবি ও শব্দ, অর্থ বাছুন', Icons.style_rounded),
  _Cat('story', 'গল্পের শূন্যস্থান', 'গল্পের লাইনে বাদ পড়া শব্দ', Icons.auto_stories_rounded),
  _Cat('time', 'সময়, ঘড়ি ও তারিখ', 'ঘড়ি, দিন, মাস, তারিখ, সংখ্যা', Icons.schedule_rounded),
  _Cat('eps', 'EPS বইয়ের প্রশ্ন', 'EPS-TOPIK ধাঁচ: শব্দ, কারক, ব্যাকরণ', Icons.assignment_rounded),
  _Cat('listen', 'লিসেনিং কুইজ', 'কোরিয়ান শুনে বাংলা অর্থ', Icons.headphones_rounded),
  _Cat('set', 'সেট অনুযায়ী শব্দ', 'সেট ১: ১–১০০, সেট ২: ১০১–২০০…', Icons.layers_rounded),
];

class _QuizPageState extends State<QuizPage> {
  final Random _rnd = Random();
  List<_Q> _qs = [];
  int _i = 0;
  int _score = 0;
  String? _picked;
  String? _cat;
  String _catTitle = '';
  int _count = 10; // ১০ বা ২০ প্রশ্নের মোড
  bool _done = false;
  bool _loading = false;
  bool _pickSet = false;
  List<Word>? _dbWords;
  int _spokenFor = -1;

  @override
  void initState() {
    super.initState();
    _restore();
    _loadDb();
  }

  Future<void> _loadDb() async {
    try {
      final r = await Db.search('');
      if (mounted) setState(() => _dbWords = r);
    } catch (_) {}
  }

  // কুইজ ছেড়ে গেলে আবার সেখান থেকেই চালু হয়
  void _save() {
    if (_cat == null) {
      Resume.setStr('quiz', '');
      return;
    }
    Resume.setStr(
        'quiz',
        jsonEncode({
          'qs': [for (final x in _qs) x.toJson()],
          'i': _i,
          'score': _score,
          'picked': _picked,
          'cat': _cat,
          'title': _catTitle,
          'count': _count,
          'done': _done,
        }));
  }

  Future<void> _restore() async {
    final s = await Resume.getStr('quiz');
    if (s == null || s.isEmpty) return;
    try {
      final m = jsonDecode(s) as Map;
      final raw = (m['qs'] as List?) ?? const [];
      // পুরনো ফরম্যাট (list) হলে নতুন করে শুরু
      if (raw.isEmpty || raw.first is! Map) return;
      final qs = <_Q>[for (final e in raw) _Q.fromJson(e as Map)];
      if (qs.isEmpty || !mounted) return;
      setState(() {
        _qs = qs;
        _i = (m['i'] as int).clamp(0, qs.length - 1).toInt();
        _score = m['score'] as int;
        _picked = m['picked'] as String?;
        _cat = m['cat'] as String?;
        _catTitle = '${m['title'] ?? ''}';
        _count = (m['count'] as int?) ?? 10;
        _done = m['done'] == true;
      });
    } catch (_) {}
  }

  // [ko, pron, bn, en, ex]
  List<List<String>> _words() {
    return (allWords as List)
        .map((e) => List<String>.from(e as List))
        .where((w) => w.length >= 3 && w[0].isNotEmpty && w[2].isNotEmpty)
        .toList();
  }

  List<String> _opts(String answer, Iterable<String> pool) {
    final opts = <String>{answer};
    final list = pool.where((e) => e.isNotEmpty && e != answer).toList()
      ..shuffle(_rnd);
    for (final e in list) {
      if (opts.length >= 4) break;
      opts.add(e);
    }
    return opts.toList()..shuffle(_rnd);
  }

  List<_Q> _wordQs(List<List<String>> src, int qIdx, int aIdx, String prompt,
      {List<List<String>>? pool}) {
    final all = pool ?? _words();
    final take = List<List<String>>.from(src)..shuffle(_rnd);
    return [
      for (final w in take.take(min(_count, take.length)))
        _Q(w[qIdx], prompt, w[aIdx],
            _opts(w[aIdx], all.map((e) => e.length > aIdx ? e[aIdx] : '')),
            explain: '${w[0]} = ${w[2]}')
    ];
  }

  Future<List<_Q>> _build(String cat, {int setNo = 0}) async {
    final ws = _words();
    switch (cat) {
      case 'ko2bn':
        return _wordQs(ws, 0, 2, 'এই কোরিয়ান শব্দের বাংলা অর্থ কোনটি?');
      case 'bn2ko':
        return _wordQs(ws, 2, 0, 'এই বাংলা অর্থের কোরিয়ান শব্দ কোনটি?');
      case 'en':
        final withEn = ws.where((w) => w.length > 3 && w[3].isNotEmpty).toList();
        return _wordQs(withEn, 0, 3, 'এই কোরিয়ান শব্দের ইংরেজি অর্থ কোনটি?',
            pool: withEn);
      case 'set':
        final db = _dbWords;
        final List<List<String>> slice;
        if (db != null && db.length > setNo * 100) {
          slice = [
            for (final w in db.skip(setNo * 100).take(100))
              [w.ko, w.pron, w.bn, w.en, w.ex]
          ];
        } else {
          slice = ws.skip(setNo * 100).take(100).toList();
        }
        // সেটের ভিতরেই কোরিয়ান→বাংলা আর বাংলা→কোরিয়ান মিশিয়ে
        final take = List<List<String>>.from(slice)..shuffle(_rnd);
        final qs = <_Q>[];
        for (var k = 0; k < min(_count, take.length); k++) {
          final w = take[k];
          final kor = k.isEven;
          qs.add(_Q(
              kor ? w[0] : w[2],
              kor
                  ? 'এই কোরিয়ান শব্দের বাংলা অর্থ কোনটি?'
                  : 'এই বাংলা অর্থের কোরিয়ান শব্দ কোনটি?',
              kor ? w[2] : w[0],
              _opts(kor ? w[2] : w[0],
                  slice.map((e) => kor ? e[2] : e[0])),
              explain: '${w[0]} = ${w[2]}'));
        }
        return qs;
      case 'image':
      case 'flash':
        if (_dbWords == null) await _loadDb();
        final db = (_dbWords ?? const <Word>[])
            .where((w) => w.id != null && w.ko.isNotEmpty && w.bn.isNotEmpty)
            .toList()
          ..shuffle(_rnd);
        if (db.isEmpty) return const [];
        final take = db.take(min(_count, db.length)).toList();
        if (cat == 'image') {
          return [
            for (final w in take)
              _Q('', 'ছবিটি কোন কোরিয়ান শব্দের?', w.ko,
                  _opts(w.ko, db.map((e) => e.ko)),
                  explain: '${w.ko} = ${w.bn}',
                  wordId: w.id,
                  imgKo: w.ko,
                  imgBn: w.bn)
          ];
        }
        // ফ্ল্যাশকার্ড: একটায় বাংলা অপশন, পরেরটায় কোরিয়ান অপশন
        return [
          for (var k = 0; k < take.length; k++)
            if (k.isEven)
              _Q(take[k].ko, 'ফ্ল্যাশকার্ডের এই শব্দের বাংলা অর্থ কোনটি?',
                  take[k].bn, _opts(take[k].bn, db.map((e) => e.bn)),
                  explain: '${take[k].ko} = ${take[k].bn}',
                  wordId: take[k].id,
                  imgKo: take[k].ko,
                  imgBn: take[k].bn)
            else
              _Q(take[k].bn, 'ছবি ও বাংলা অর্থ দেখে কোরিয়ান শব্দ কোনটি?',
                  take[k].ko, _opts(take[k].ko, db.map((e) => e.ko)),
                  explain: '${take[k].ko} = ${take[k].bn}',
                  wordId: take[k].id,
                  imgKo: take[k].ko,
                  imgBn: take[k].bn)
        ];
      case 'listen':
        final withEx =
            ws.where((w) => w.length > 4 && w[4].trim().isNotEmpty).toList()
              ..shuffle(_rnd);
        final plain = List<List<String>>.from(ws)..shuffle(_rnd);
        final qs = <_Q>[];
        for (var k = 0; k < _count; k++) {
          // অর্ধেক বাক্য শুনে, অর্ধেক শব্দ শুনে — EPS লিসেনিং ধাঁচে
          if (k.isEven && withEx.isNotEmpty) {
            final w = withEx[k ~/ 2 % withEx.length];
            qs.add(_Q('🔊', 'বাক্যটি শুনুন — কোন শব্দের বাক্য, বাংলা অর্থ বাছুন',
                w[2], _opts(w[2], ws.map((e) => e[2])),
                explain: '${w[4]}  (${w[0]} = ${w[2]})', speak: w[4]));
          } else {
            final w = plain[k % plain.length];
            qs.add(_Q('🔊', 'কোরিয়ান শব্দটি শুনুন — বাংলা অর্থ কোনটি?', w[2],
                _opts(w[2], ws.map((e) => e[2])),
                explain: '${w[0]} = ${w[2]}', speak: w[0]));
          }
        }
        return qs;
      case 'eps':
        final bank = List<List<String>>.from(examBank)..shuffle(_rnd);
        return [
          for (final e in bank.take(min(_count, bank.length)))
            _Q(e[0], 'EPS-TOPIK ধাঁচের প্রশ্ন — সঠিক উত্তর বাছুন', e[1],
                [e[1], e[2], e[3], e[4]]..shuffle(_rnd),
                explain: e.length > 5 ? e[5] : '')
        ];
      case 'time':
        return _timeQs();
      case 'story':
        return _storyQs();
    }
    return const [];
  }

  List<_Q> _timeQs() {
    const weekKo = ['월요일', '화요일', '수요일', '목요일', '금요일', '토요일', '일요일'];
    const weekBn = ['সোমবার', 'মঙ্গলবার', 'বুধবার', 'বৃহস্পতিবার', 'শুক্রবার', 'শনিবার', 'রবিবার'];
    const monthKo = [
      '일월', '이월', '삼월', '사월', '오월', '유월',
      '칠월', '팔월', '구월', '시월', '십일월', '십이월'
    ];
    const monthBn = [
      'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
      'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর'
    ];
    String bnNum(int n) => '$n'.replaceAllMapped(
        RegExp(r'[0-9]'), (m) => '০১২৩৪৫৬৭৮৯'[int.parse(m.group(0)!)]);
    final qs = <_Q>[];
    var guard = 0;
    while (qs.length < _count && guard < 200) {
      guard++;
      switch (_rnd.nextInt(6)) {
        case 0: // ঘড়ি: বাংলা সময় → কোরিয়ান
          final h = _rnd.nextInt(24);
          final m = [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55][_rnd.nextInt(12)];
          final ans = clockKo(h, m).ko;
          final h12 = h % 12 == 0 ? 12 : h % 12;
          final label =
              '${h < 12 ? 'সকাল' : 'বিকাল'} ${bnNum(h12)}টা${m == 0 ? '' : ' ${bnNum(m)} মিনিট'}';
          qs.add(_Q(label, 'কোরিয়ানে এই সময় কোনটি?', ans,
              _opts(ans, [
                for (var k = 0; k < 8; k++)
                  clockKo(_rnd.nextInt(24), [0, 15, 30, 45][_rnd.nextInt(4)]).ko
              ]),
              explain: '$label = $ans'));
          break;
        case 1: // দিন
          final d = _rnd.nextInt(7);
          qs.add(_Q(weekBn[d], 'কোরিয়ানে এই দিন কোনটি?', weekKo[d],
              _opts(weekKo[d], weekKo),
              explain: '${weekBn[d]} = ${weekKo[d]}'));
          break;
        case 2: // মাস
          final mo = _rnd.nextInt(12);
          qs.add(_Q(monthBn[mo], 'কোরিয়ানে এই মাস কোনটি?', monthKo[mo],
              _opts(monthKo[mo], monthKo),
              explain: '${monthBn[mo]} = ${monthKo[mo]}'));
          break;
        case 3: // তারিখ
          final mo = _rnd.nextInt(12);
          final day = 1 + _rnd.nextInt(28);
          final ans = '${monthKo[mo]} ${sinoKo(day)}일';
          qs.add(_Q('${bnNum(day)} ${monthBn[mo]}', 'কোরিয়ানে এই তারিখ কোনটি?',
              ans,
              _opts(ans, [
                for (var k = 0; k < 8; k++)
                  '${monthKo[_rnd.nextInt(12)]} ${sinoKo(1 + _rnd.nextInt(28))}일'
              ]),
              explain: '${bnNum(day)} ${monthBn[mo]} = $ans'));
          break;
        case 4: // Sino সংখ্যা
          final n = [3, 5, 7, 10, 12, 15, 20, 30, 45, 50, 60, 80, 100, 200, 500, 1000, 5000, 10000][_rnd.nextInt(18)];
          qs.add(_Q(bnNum(n), 'Sino-Korean সংখ্যায় কোনটি?', sinoKo(n),
              _opts(sinoKo(n), [
                for (var k = 0; k < 8; k++) sinoKo(1 + _rnd.nextInt(1000))
              ]),
              explain: '${bnNum(n)} = ${sinoKo(n)}'));
          break;
        default: // Pure-Korean সংখ্যা (বয়স/জিনিস গোনা)
          final n = 1 + _rnd.nextInt(20);
          qs.add(_Q(bnNum(n), 'Pure-Korean সংখ্যায় কোনটি? (জিনিস/বয়স গোনা)',
              pureKo(n),
              _opts(pureKo(n), [
                for (var k = 0; k < 8; k++) pureKo(1 + _rnd.nextInt(20))
              ]),
              explain: '${bnNum(n)} = ${pureKo(n)}'));
      }
    }
    return qs;
  }

  Future<List<_Q>> _storyQs() async {
    final stories = await loadStoriesList();
    final lines = <Map<String, dynamic>>[];
    final vocab = <String>{};
    for (final s in stories) {
      for (final l in (s['lines'] as List? ?? const [])) {
        if (l is Map) lines.add(Map<String, dynamic>.from(l));
      }
      for (final w in (s['words'] as List? ?? const [])) {
        if (w is Map && '${w['ko'] ?? ''}'.trim().isNotEmpty) {
          vocab.add('${w['ko']}'.trim());
        }
      }
    }
    lines.shuffle(_rnd);
    final qs = <_Q>[];
    for (final l in lines) {
      if (qs.length >= _count) break;
      final ko = '${l['ko'] ?? ''}'.trim();
      final tokens = ko.split(RegExp(r'\s+'));
      if (tokens.length < 3) continue;
      // সবচেয়ে লম্বা শব্দটা বাদ দিয়ে শূন্যস্থান (কারক/ছোট শব্দ নয়)
      var best = -1, bestLen = 1;
      for (var k = 0; k < tokens.length; k++) {
        final t = tokens[k].replaceAll(RegExp(r'[.?!…,"“”]'), '');
        if (t.length > bestLen) {
          bestLen = t.length;
          best = k;
        }
      }
      if (best < 0) continue;
      final answer =
          tokens[best].replaceAll(RegExp(r'[.?!…,"“”]'), '');
      if (answer.length < 2) continue;
      final shown = List<String>.from(tokens);
      shown[best] = '＿＿＿＿';
      final bn = '${l['bn'] ?? ''}'.trim();
      qs.add(_Q(shown.join(' '),
          bn.isEmpty ? 'গল্পের লাইনে শূন্যস্থানে কোন শব্দ বসবে?' : 'অর্থ: $bn',
          answer, _opts(answer, vocab),
          explain: ko));
    }
    return qs;
  }

  Future<void> _start(_Cat cat, {int setNo = 0}) async {
    setState(() => _loading = true);
    List<_Q> qs = const [];
    try {
      qs = await _build(cat.id, setNo: setNo);
    } catch (_) {}
    if (!mounted) return;
    if (qs.isEmpty) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('এই ক্যাটাগরির প্রশ্ন এখন পাওয়া যাচ্ছে না। ইন্টারনেট চালু করে আবার চেষ্টা করুন।',
            style: TextStyle(
                color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
        backgroundColor: Color(0xFF7A2E1D),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    setState(() {
      _qs = qs;
      _i = 0;
      _score = 0;
      _picked = null;
      _cat = cat.id;
      _catTitle = cat.id == 'set'
          ? 'সেট ${setNo + 1} (${setNo * 100 + 1}–${setNo * 100 + 100})'
          : cat.title;
      _done = false;
      _loading = false;
      _pickSet = false;
      _spokenFor = -1;
    });
    _save();
  }

  void _pick(String o) {
    if (_picked != null) return;
    setState(() {
      _picked = o;
      if (o == _qs[_i].answer) _score++;
    });
    _save();
  }

  void _next() {
    setState(() {
      if (_i + 1 >= _qs.length) {
        _done = true;
        QuizStats.save(_score, _qs.length, _cat != 'bn2ko');
      } else {
        _i++;
        _picked = null;
      }
    });
    _save();
  }

  void _toMenu() {
    setState(() {
      _cat = null;
      _done = false;
      _pickSet = false;
    });
    _save();
  }

  static const _cream = Color(0xFFFFF6E9);
  static const _card = Color(0xFFFFFBF2);
  static const _brown = Color(0xFF7A4A21);
  static const _dark = Color(0xFF2B1D12);
  static const _pastels = [
    Color(0xFFFFE3EC),
    Color(0xFFDFF1FF),
    Color(0xFFDFF5E3),
    Color(0xFFE9E2FF),
    Color(0xFFFFF0D6),
  ];

  Widget _header() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFFE8C39A),
            borderRadius: BorderRadius.circular(6),
          ),
          child: const Text('EPS · TOPIK কুইজ',
              style: TextStyle(
                  color: _dark, fontSize: 12, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 6),
        const Text('QUIZ TIME!',
            style: TextStyle(
                color: _dark,
                fontSize: 27,
                fontWeight: FontWeight.w900,
                letterSpacing: 1)),
        const SizedBox(height: 8),
        // ১০ / ২০ প্রশ্নের মোড
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final n in const [10, 20])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: ChoiceChip(
                  label: Text('$nটি প্রশ্ন',
                      style: TextStyle(
                          color: _count == n ? Colors.white : _dark,
                          fontWeight: FontWeight.w800)),
                  selected: _count == n,
                  selectedColor: _dark,
                  backgroundColor: _card,
                  side: const BorderSide(color: _brown),
                  onSelected: (_) => setState(() => _count = n),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _catTile(int idx, _Cat cat) {
    return Material(
      color: _pastels[idx % _pastels.length],
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _loading
            ? null
            : () {
                if (cat.id == 'set') {
                  setState(() => _pickSet = true);
                } else {
                  _start(cat);
                }
              },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _brown.withOpacity(.35), width: 1.4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                    color: Colors.white, shape: BoxShape.circle),
                child: Icon(cat.icon, color: _brown, size: 19),
              ),
              const SizedBox(height: 5),
              Text(cat.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: _dark,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      height: 1.15)),
              const SizedBox(height: 2),
              Text(cat.sub,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: _dark.withOpacity(.72),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      height: 1.15)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menu() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        _header(),
        const SizedBox(height: 12),
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(bottom: 14),
            child: Center(child: CircularProgressIndicator(color: _brown)),
          ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _cats.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.02,
          ),
          itemBuilder: (_, idx) => _catTile(idx, _cats[idx]),
        ),
        const SizedBox(height: 18),
        const Center(
          child: Text('★ সঠিক উত্তর বাছুন, নিজেকে যাচাই করুন ★',
              style: TextStyle(
                  color: _brown, fontSize: 13, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }

  Widget _setPicker() {
    final total = _dbWords?.length ?? _words().length;
    final sets = (total / 100).ceil();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
          child: Row(
            children: [
              IconButton(
                onPressed: () => setState(() => _pickSet = false),
                icon: const Icon(Icons.arrow_back_rounded, color: _dark),
              ),
              const Expanded(
                child: Text('সেট বাছুন',
                    style: TextStyle(
                        color: _dark,
                        fontSize: 22,
                        fontWeight: FontWeight.w900)),
              ),
              Text('$_countটি প্রশ্ন',
                  style: const TextStyle(
                      color: _brown, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            itemCount: sets,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.25,
            ),
            itemBuilder: (_, idx) => Material(
              color: _pastels[idx % _pastels.length],
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _loading
                    ? null
                    : () => _start(
                        _cats.firstWhere((c) => c.id == 'set'),
                        setNo: idx),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border:
                        Border.all(color: _brown.withOpacity(.35), width: 1.3),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('সেট ${idx + 1}',
                          style: const TextStyle(
                              color: _dark,
                              fontSize: 17,
                              fontWeight: FontWeight.w900)),
                      Text('${idx * 100 + 1}–${idx * 100 + 100}',
                          style: TextStyle(
                              color: _dark.withOpacity(.7),
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _result() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        _header(),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _brown.withOpacity(.45), width: 1.6),
          ),
          child: Column(
            children: [
              const Icon(Icons.emoji_events_rounded, color: _brown, size: 52),
              const SizedBox(height: 10),
              Text(_catTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: _brown, fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('কুইজ শেষ!',
                  style: TextStyle(
                      color: _dark, fontSize: 27, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text('আপনার স্কোর: $_score / ${_qs.length}',
                  style: const TextStyle(
                      color: _brown, fontSize: 22, fontWeight: FontWeight.w900)),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 54,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _dark,
              foregroundColor: Colors.white,
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
            ),
            onPressed: () {
              final cat = _cats.where((c) => c.id == _cat);
              if (cat.isNotEmpty && _cat != 'set') {
                _start(cat.first);
              } else {
                _toMenu();
              }
            },
            child: const Text('আবার খেলুন',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 52,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: _brown,
              side: const BorderSide(color: _brown, width: 1.5),
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
            ),
            onPressed: _toMenu,
            child: const Text('ক্যাটাগরি বদলান',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
        ),
      ],
    );
  }

  Widget _option(_Q q, int index, String o) {
    final isAnswer = o == q.answer;
    final isPicked = o == _picked;
    final revealed = _picked != null;
    Color bg = _card;
    Color letterBg = _brown;
    if (revealed && isAnswer) {
      bg = const Color(0xFFDFF5E3);
      letterBg = const Color(0xFF2E7D32);
    } else if (revealed && isPicked) {
      bg = const Color(0xFFFFE0E0);
      letterBg = const Color(0xFFC62828);
    }
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: revealed ? null : () => _pick(o),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: revealed && (isAnswer || isPicked)
                    ? letterBg
                    : _brown.withOpacity(.35),
                width: revealed && (isAnswer || isPicked) ? 2 : 1.3),
          ),
          child: Row(
            children: [
              Container(
                width: 31,
                height: 31,
                alignment: Alignment.center,
                decoration:
                    BoxDecoration(color: letterBg, shape: BoxShape.circle),
                child: Text('${'ABCD'[index]}.',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w900)),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(o,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: _dark,
                        fontSize: o.length > 42
                            ? 13
                            : o.length > 26
                                ? 14.5
                                : 16.5,
                        fontWeight: FontWeight.w700,
                        height: 1.2)),
              ),
              if (revealed && isAnswer)
                const Icon(Icons.check_circle_rounded,
                    color: Color(0xFF2E7D32), size: 24),
              if (revealed && isPicked && !isAnswer)
                const Icon(Icons.cancel_rounded,
                    color: Color(0xFFC62828), size: 24),
            ],
          ),
        ),
      ),
    );
  }

  // প্রশ্নের পর্দা: স্ক্রল ছাড়া এক স্ক্রিনেই সব ধরে
  Widget _question() {
    final q = _qs[_i];
    if (q.speak.isNotEmpty && _spokenFor != _i && _picked == null) {
      _spokenFor = _i;
      WidgetsBinding.instance
          .addPostFrameCallback((_) => speakKorean(q.speak));
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text('$_catTitle · প্রশ্ন ${_i + 1} / ${_qs.length}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: _dark, fontSize: 14, fontWeight: FontWeight.w800)),
              ),
              Text('স্কোর: $_score',
                  style: const TextStyle(
                      color: _brown, fontSize: 14, fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (_i + 1) / _qs.length,
              minHeight: 8,
              backgroundColor: _brown.withOpacity(.18),
              valueColor: const AlwaysStoppedAnimation<Color>(_brown),
            ),
          ),
          const SizedBox(height: 9),
          Expanded(
            flex: 5,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(13, 9, 13, 10),
              decoration: BoxDecoration(
                color: _pastels[_i % _pastels.length],
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: _brown.withOpacity(.5), width: 1.6),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                            color: _brown, shape: BoxShape.circle),
                        child: Text('Q${_i + 1}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w900)),
                      ),
                      const Spacer(),
                      if (q.speak.isNotEmpty)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _dark,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(99)),
                          ),
                          onPressed: () => speakKorean(q.speak),
                          icon: const Icon(Icons.volume_up_rounded, size: 20),
                          label: const Text('আবার শুনুন',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                    ],
                  ),
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (q.wordId != null)
                            WordThumb(
                                word: Word(
                                    id: q.wordId, ko: q.imgKo, bn: q.imgBn),
                                size: q.question.isEmpty ? 132 : 86),
                          if (q.question.isNotEmpty) ...[
                            if (q.wordId != null) const SizedBox(height: 5),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: SizedBox(
                                  width: 300,
                                  child: Text(q.question,
                                      textAlign: TextAlign.center,
                                      softWrap: true,
                                      style: TextStyle(
                                          color: _dark,
                                          fontSize: q.question.length > 45
                                              ? 18
                                              : q.question.length > 22
                                                  ? 22
                                                  : 29,
                                          fontWeight: FontWeight.w900,
                                          height: 1.35)),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Text(q.prompt,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: _dark.withOpacity(.75),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          height: 1.2)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 9),
          Expanded(
            flex: 6,
            child: Column(
              children: [
                for (var j = 0; j < q.options.length; j++) ...[
                  Expanded(child: _option(q, j, q.options[j])),
                  if (j < q.options.length - 1) const SizedBox(height: 7),
                ],
              ],
            ),
          ),
          if (_picked != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: _picked == q.answer
                    ? const Color(0xFFDFF5E3)
                    : const Color(0xFFFFE0E0),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _picked == q.answer
                    ? 'সঠিক! খুব ভালো হয়েছে${q.explain.isEmpty ? '' : '  ·  ${q.explain}'}'
                    : 'ভুল। সঠিক উত্তর: ${q.answer}${q.explain.isEmpty ? '' : '  ·  ${q.explain}'}',
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: _picked == q.answer
                        ? const Color(0xFF1B5E20)
                        : const Color(0xFF7F1D1D),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    height: 1.2),
              ),
            ),
            const SizedBox(height: 9),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _dark,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(99)),
                ),
                onPressed: _next,
                child: Text(_i + 1 >= _qs.length ? 'ফলাফল দেখুন' : 'পরের প্রশ্ন',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ব্যাক: এক ধাপ করে পেছনে (প্রশ্ন/সেট/ফলাফল → ক্যাটাগরি → মূল পর্দা)
  void _back() {
    if (_pickSet || _cat != null) {
      _toMenu();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_pickSet) {
      body = _setPicker();
    } else if (_cat == null) {
      body = _menu();
    } else if (_done) {
      body = _result();
    } else {
      body = _question();
    }
    return PopScope(
      canPop: _cat == null && !_pickSet,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        leading: IconButton(
          onPressed: _back,
          icon: const Icon(Icons.arrow_back_rounded, color: _dark),
        ),
        backgroundColor: _cream,
        foregroundColor: _dark,
        iconTheme: const IconThemeData(color: _dark),
        elevation: 0,
        centerTitle: true,
        // থিমের সাদা হেডিং যেন ক্রিম পটভূমিতে হারিয়ে না যায়
        titleTextStyle: const TextStyle(
            color: _dark, fontSize: 20, fontWeight: FontWeight.w900),
        title: const Text('কুইজ ও টেস্ট'),
        actions: [
          if (_cat != null)
            IconButton(
              tooltip: 'ক্যাটাগরি',
              onPressed: _toMenu,
              icon: const Icon(Icons.grid_view_rounded, color: _dark),
            ),
        ],
      ),
      body: SafeArea(child: body),
      ),
    );
  }
}
