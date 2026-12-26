import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'words_data.dart';
import 'quiz_stats.dart';
import 'resume.dart';
class QuizPage extends StatefulWidget {
  const QuizPage({super.key});
  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _Q {
  final String question;
  final String answer;
  final List<String> options;
  _Q(this.question, this.answer, this.options);
}

class _QuizPageState extends State<QuizPage> {
  final Random _rnd = Random();
  List<_Q> _qs = [];
  int _i = 0;
  int _score = 0;
  String? _picked;
  bool? _mode; // true = কোরিয়ান থেকে বাংলা, false = বাংলা থেকে কোরিয়ান
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  // কুইজ ছেড়ে গেলে আবার সেখান থেকেই চালু হয়
  void _save() {
    if (_mode == null) {
      Resume.setStr('quiz', '');
      return;
    }
    Resume.setStr(
        'quiz',
        jsonEncode({
          'qs': [
            for (final x in _qs) [x.question, x.answer, x.options]
          ],
          'i': _i,
          'score': _score,
          'picked': _picked,
          'mode': _mode,
          'done': _done,
        }));
  }

  Future<void> _restore() async {
    final s = await Resume.getStr('quiz');
    if (s == null || s.isEmpty) return;
    try {
      final m = jsonDecode(s) as Map;
      final qs = <_Q>[
        for (final e in (m['qs'] as List))
          _Q('${e[0]}', '${e[1]}', List<String>.from(e[2] as List))
      ];
      if (qs.isEmpty || !mounted) return;
      setState(() {
        _qs = qs;
        _i = (m['i'] as int).clamp(0, qs.length - 1).toInt();
        _score = m['score'] as int;
        _picked = m['picked'] as String?;
        _mode = m['mode'] as bool?;
        _done = m['done'] == true;
      });
    } catch (_) {}
  }

  List<List<String>> _words() {
    return (allWords as List)
        .map((e) => List<String>.from(e as List))
        .where((w) => w.length >= 3 && w[0].isNotEmpty && w[2].isNotEmpty)
        .toList();
  }

  void _start(bool kor) {
    final ws = _words();
    ws.shuffle(_rnd);
    final take = ws.take(min(10, ws.length)).toList();
    final qs = <_Q>[];
    for (final w in take) {
      final q = kor ? w[0] : w[2];
      final a = kor ? w[2] : w[0];
      final opts = <String>{a};
      var guard = 0;
      while (opts.length < 4 && guard < 200) {
        guard++;
        final o = ws[_rnd.nextInt(ws.length)];
        opts.add(kor ? o[2] : o[0]);
      }
      final list = opts.toList()..shuffle(_rnd);
      qs.add(_Q(q, a, list));
    }
    setState(() {
      _qs = qs;
      _i = 0;
      _score = 0;
      _picked = null;
      _mode = kor;
      _done = false;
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
        QuizStats.save(_score, _qs.length, _mode == true);
      } else {
        _i++;
        _picked = null;
      }
    });
    _save();
  }

  // রঙ: তাঁর দেওয়া QUIZ TIME ছবির উষ্ণ ক্রিম/বাদামি + প্রশ্ন-শব্দ
  // কার্ডের প্যাস্টেল (গোলাপি/নীল/সবুজ/বেগুনি)।
  static const _cream = Color(0xFFFFF6E9);
  static const _card = Color(0xFFFFFBF2);
  static const _brown = Color(0xFF7A4A21);
  static const _dark = Color(0xFF2B1D12);
  static const _pastels = [
    Color(0xFFFFE3EC),
    Color(0xFFDFF1FF),
    Color(0xFFDFF5E3),
    Color(0xFFE9E2FF),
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
        const SizedBox(height: 8),
        const Text('QUIZ TIME!',
            style: TextStyle(
                color: _dark,
                fontSize: 38,
                fontWeight: FontWeight.w900,
                letterSpacing: 1)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: _dark,
            borderRadius: BorderRadius.circular(99),
          ),
          child: const Text('১০টি প্রশ্ন · প্রতিটিতে ৪টি উত্তর',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }

  Widget _modeCard({
    required int colorIndex,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: _pastels[colorIndex % _pastels.length],
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _brown.withOpacity(.35), width: 1.4),
          ),
          child: Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: _brown, size: 30),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: _dark,
                            fontSize: 21,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 3),
                    Text(subtitle,
                        style: TextStyle(
                            color: _dark.withOpacity(.72),
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded,
                  color: _brown, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menu() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
      children: [
        _header(),
        const SizedBox(height: 28),
        _modeCard(
          colorIndex: 0,
          icon: Icons.translate_rounded,
          title: 'কোরিয়ান → বাংলা',
          subtitle: 'কোরিয়ান শব্দ দেখে বাংলা অর্থ বাছুন',
          onTap: () => _start(true),
        ),
        const SizedBox(height: 16),
        _modeCard(
          colorIndex: 1,
          icon: Icons.menu_book_rounded,
          title: 'বাংলা → কোরিয়ান',
          subtitle: 'বাংলা অর্থ দেখে কোরিয়ান শব্দ বাছুন',
          onTap: () => _start(false),
        ),
        const SizedBox(height: 22),
        const Center(
          child: Text('★ সঠিক উত্তর বাছুন, নিজেকে যাচাই করুন ★',
              style: TextStyle(
                  color: _brown, fontSize: 13, fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }

  Widget _result() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
      children: [
        _header(),
        const SizedBox(height: 28),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _brown.withOpacity(.45), width: 1.6),
            boxShadow: [
              BoxShadow(
                  color: _brown.withOpacity(.14),
                  blurRadius: 18,
                  offset: const Offset(0, 8)),
            ],
          ),
          child: Column(
            children: [
              const Icon(Icons.emoji_events_rounded,
                  color: _brown, size: 54),
              const SizedBox(height: 12),
              const Text('কুইজ শেষ!',
                  style: TextStyle(
                      color: _dark,
                      fontSize: 28,
                      fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              Text('আপনার স্কোর: $_score / ${_qs.length}',
                  style: const TextStyle(
                      color: _brown,
                      fontSize: 23,
                      fontWeight: FontWeight.w900)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 56,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _dark,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99)),
            ),
            onPressed: () => _start(_mode ?? true),
            child: const Text('আবার খেলুন',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 54,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: _brown,
              side: const BorderSide(color: _brown, width: 1.5),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99)),
            ),
            onPressed: () {
              setState(() {
                _mode = null;
                _done = false;
              });
              _save();
            },
            child: const Text('মোড বদলান',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: revealed ? null : () => _pick(o),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: revealed && (isAnswer || isPicked)
                      ? letterBg
                      : _brown.withOpacity(.35),
                  width: revealed && (isAnswer || isPicked) ? 2 : 1.3),
              boxShadow: [
                BoxShadow(
                    color: _brown.withOpacity(.10),
                    blurRadius: 10,
                    offset: const Offset(0, 4)),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration:
                      BoxDecoration(color: letterBg, shape: BoxShape.circle),
                  child: Text('${'ABCD'[index]}.',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(o,
                      style: const TextStyle(
                          color: _dark,
                          fontSize: 19,
                          fontWeight: FontWeight.w700)),
                ),
                if (revealed && isAnswer)
                  const Icon(Icons.check_circle_rounded,
                      color: Color(0xFF2E7D32), size: 26),
                if (revealed && isPicked && !isAnswer)
                  const Icon(Icons.cancel_rounded,
                      color: Color(0xFFC62828), size: 26),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _question() {
    final q = _qs[_i];
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
      children: [
        Row(
          children: [
            Text('প্রশ্ন ${_i + 1} / ${_qs.length}',
                style: const TextStyle(
                    color: _dark, fontSize: 15, fontWeight: FontWeight.w800)),
            const Spacer(),
            Text('স্কোর: $_score',
                style: const TextStyle(
                    color: _brown, fontSize: 15, fontWeight: FontWeight.w900)),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: (_i + 1) / _qs.length,
            minHeight: 9,
            backgroundColor: _brown.withOpacity(.18),
            valueColor: const AlwaysStoppedAnimation<Color>(_brown),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _brown.withOpacity(.5), width: 1.6),
            boxShadow: [
              BoxShadow(
                  color: _brown.withOpacity(.15),
                  blurRadius: 18,
                  offset: const Offset(0, 8)),
            ],
          ),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                      color: _brown, shape: BoxShape.circle),
                  child: Text('Q${_i + 1}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w900)),
                ),
              ),
              const SizedBox(height: 16),
              Text(q.question,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: _dark,
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      height: 1.25)),
              const SizedBox(height: 12),
              Text(
                  _mode == true
                      ? 'এই কোরিয়ান শব্দের বাংলা অর্থ কোনটি?'
                      : 'এই বাংলা অর্থের কোরিয়ান শব্দ কোনটি?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: _dark.withOpacity(.68),
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        for (var j = 0; j < q.options.length; j++) _option(q, j, q.options[j]),
        if (_picked != null) ...[
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: _picked == q.answer
                  ? const Color(0xFFDFF5E3)
                  : const Color(0xFFFFE0E0),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              _picked == q.answer
                  ? 'সঠিক! খুব ভালো হয়েছে'
                  : 'ভুল। সঠিক উত্তর: ${q.answer}',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: _picked == q.answer
                      ? const Color(0xFF1B5E20)
                      : const Color(0xFF7F1D1D),
                  fontSize: 17,
                  fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 56,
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
                      fontSize: 18, fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_mode == null) {
      body = _menu();
    } else if (_done) {
      body = _result();
    } else {
      body = _question();
    }
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        backgroundColor: _cream,
        foregroundColor: _dark,
        elevation: 0,
        centerTitle: true,
        title: const Text('কুইজ ও টেস্ট',
            style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: SafeArea(child: body),
    );
  }
}
