import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

// কোরিয়ান সংখ্যা (Sino + Pure), ঘড়ি, সপ্তাহ/মাস/তারিখ
// বাংলা উচ্চারণ ব্যবহারকারীর বইয়ের ব্যাচিম নিয়ম অনুযায়ী
// (십만=সিম্মান, 백만=ফেংমান, 시계=শিগে, 앞에=আফে ধাঁচে)।

const _sino = ['영', '일', '이', '삼', '사', '오', '육', '칠', '팔', '구'];
const _sinoPron = ['ইয়ং', 'ইল', 'ই', 'ছাম', 'ছা', 'ও', 'ইউক', 'ছিল', 'ফাল', 'খু'];
const _pure = [
  '', '하나', '둘', '셋', '넷', '다섯', '여섯', '일곱', '여덟', '아홉'
];
const _purePron = [
  '', 'হানা', 'থুল', 'ছেত', 'নেত', 'থাছত', 'ইয়ছত', 'ইলগপ', 'ইয়দল', 'আহপ'
];
const _pureTen = ['', '열', '스물', '서른', '마흔', '쉰', '예순', '일흔', '여든', '아흔'];
const _pureTenPron = [
  '', 'ইয়ল', 'ছুমুল', 'ছরুন', 'মাহুন', 'শুইন', 'ইয়ছুন', 'ইরুন', 'ইয়দুন', 'আহুন'
];

String _sinoUnder10000(int n, List<String> d, List<String> unit,
    {bool pron = false}) {
  if (n == 0) return '';
  final b = StringBuffer();
  final th = n ~/ 1000, hu = (n % 1000) ~/ 100, te = (n % 100) ~/ 10, on = n % 10;
  if (th > 0) {
    if (th > 1) b.write(d[th]);
    b.write(unit[3]);
  }
  if (hu > 0) {
    if (hu > 1) b.write(d[hu]);
    b.write(unit[2]);
  }
  if (te > 0) {
    if (te > 1) b.write(d[te]);
    b.write(unit[1]);
  }
  if (on > 0) b.write(d[on]);
  var s = b.toString();
  if (pron) {
    s = s
        .replaceAll('십만', 'সিম্মান')
        .replaceAll('백만', 'ফেংমান')
        .replaceAll('천천', 'ছনছন');
  }
  return s;
}

/// Sino-Korean সংখ্যা (0 ~ 999,999,999,999,999)
String sinoKo(int n) {
  if (n == 0) return '영';
  final units = ['', '만', '억', '조'];
  final parts = <String>[];
  var u = 0;
  var x = n;
  while (x > 0) {
    final chunk = x % 10000;
    if (chunk > 0) {
      var s = _sinoUnder10000(chunk, _sino, ['', '십', '백', '천']);
      if (u > 0 && chunk == 1 && s == '일') s = '';
      parts.insert(0, '$s${units[u]}');
    }
    x ~/= 10000;
    u++;
  }
  return parts.join(' ');
}

String sinoPron(int n) {
  if (n == 0) return 'ইয়ং';
  final units = ['', 'মান', 'অক', 'জো'];
  final parts = <String>[];
  var u = 0;
  var x = n;
  while (x > 0) {
    final chunk = x % 10000;
    if (chunk > 0) {
      var s = _sinoUnder10000(chunk, _sinoPron, ['', 'শিপ', 'ফেক', 'ছন'],
          pron: true);
      if (u > 0 && chunk == 1 && s == 'ইল') s = '';
      // ব্যাচিম নিয়ম: 십+만=সিম্মান, 백+만=ফেংমান
      if (units[u] == 'মান') {
        if (s.endsWith('শিপ')) s = '${s.substring(0, s.length - 3)}সিম';
        if (s.endsWith('ফেক')) s = '${s.substring(0, s.length - 3)}ফেং';
      }
      parts.insert(0, '$s${units[u]}');
    }
    x ~/= 10000;
    u++;
  }
  return parts.join(' ');
}

/// Pure-Korean সংখ্যা (1~99; এর বেশি সাধারণত Sino ব্যবহার হয়)
String pureKo(int n) {
  if (n < 1 || n > 99) return '';
  return '${_pureTen[n ~/ 10]}${_pure[n % 10]}';
}

String purePron(int n) {
  if (n < 1 || n > 99) return '';
  final t = _pureTenPron[n ~/ 10];
  final o = _purePron[n % 10];
  return t.isEmpty ? o : (o.isEmpty ? t : '$t$o');
}

const _hourKo = [
  '열두', '한', '두', '세', '네', '다섯', '여섯', '일곱', '여덟', '아홉', '열', '열한'
];
const _hourPron = [
  'ইয়লদু', 'হান', 'থু', 'ছে', 'নে', 'থাছত', 'ইয়ছত', 'ইলগপ', 'ইয়দল', 'আহপ', 'ইয়ল', 'ইয়রান'
];

({String ko, String pron}) clockKo(int h, int m) {
  final ampmKo = h < 12 ? '오전' : '오후';
  final ampmPron = h < 12 ? 'ওজন' : 'ওহু';
  final hh = h % 12;
  var ko = '$ampmKo ${_hourKo[hh]} 시';
  var pron = '$ampmPron ${_hourPron[hh]} শি';
  if (m > 0) {
    ko = '$ko ${sinoKo(m)} 분';
    pron = '$pron ${sinoPron(m)} ফুন';
  }
  return (ko: ko, pron: pron);
}

const _weekKo = ['일요일', '월요일', '화요일', '수요일', '목요일', '금요일', '토요일'];
const _weekPron = ['ইরিয়োইল', 'ওরিয়োইল', 'হোয়ায়োইল', 'সুয়োইল', 'মগিয়োইল', 'খুমিয়োইল', 'থোয়োইল'];
const _weekBn = ['রবিবার', 'সোমবার', 'মঙ্গলবার', 'বুধবার', 'বৃহস্পতিবার', 'শুক্রবার', 'শনিবার'];
const _monthKo = [
  '일월', '이월', '삼월', '사월', '오월', '유월',
  '칠월', '팔월', '구월', '시월', '십일월', '십이월'
];
const _monthPron = [
  'ইরওল', 'ইওল', 'ছামওল', 'ছাওল', 'ওওল', 'ইউওল',
  'ছিরওল', 'ফারওল', 'খুওল', 'শিওল', 'শিবিরওল', 'শিবিওল'
];
const _monthBn = [
  'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
  'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর'
];

class NumbersPage extends StatefulWidget {
  const NumbersPage({super.key});
  @override
  State<NumbersPage> createState() => _NumbersPageState();
}

class _NumbersPageState extends State<NumbersPage> {
  final _tts = FlutterTts();
  final _numCtl = TextEditingController(text: '10587');
  final _timeCtl = TextEditingController();
  final _dateCtl = TextEditingController();
  Timer? _timer;
  DateTime _now = DateTime.now();
  int? _customH;
  int? _customM;

  @override
  void initState() {
    super.initState();
    _tts.setLanguage('ko-KR');
    _tts.setSpeechRate(0.45);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _customH == null) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _tts.stop();
    _numCtl.dispose();
    _timeCtl.dispose();
    _dateCtl.dispose();
    super.dispose();
  }

  Future<void> _speak(String ko) async {
    try {
      await _tts.stop();
      await _tts.speak(ko);
    } catch (_) {}
  }

  Widget _koRow(String label, String ko, String pron) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 86,
              child: Text(label,
                  style: const TextStyle(fontWeight: FontWeight.bold))),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ko, style: const TextStyle(fontSize: 20)),
                Text(pron,
                    style: TextStyle(
                        fontSize: 15,
                        color: Theme.of(context).colorScheme.primary)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.volume_up),
            tooltip: 'ভয়েস শুনুন',
            onPressed: ko.isEmpty ? null : () => _speak(ko),
          ),
        ],
      ),
    );
  }

  Widget _card(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = int.tryParse(_numCtl.text.trim().replaceAll(',', ''));
    final h = _customH ?? _now.hour;
    final m = _customM ?? _now.minute;
    final sec = _customH == null ? _now.second : 0;
    final clk = clockKo(h, m);
    final today = DateTime.now();
    final date = DateTime.tryParse(_dateCtl.text.trim()) ?? today;
    final dateKo =
        '${sinoKo(date.year)}년 ${_monthKo[date.month - 1]} ${sinoKo(date.day)}일 ${_weekKo[date.weekday % 7]}';
    final datePron =
        '${sinoPron(date.year)}নিয়ন ${_monthPron[date.month - 1]} ${sinoPron(date.day)}ইল ${_weekPron[date.weekday % 7]}';

    return Scaffold(
      appBar: AppBar(title: const Text('সংখ্যা, ঘড়ি ও তারিখ')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          _card('🔢 কোরিয়ান সংখ্যা', [
            TextField(
              controller: _numCtl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'সংখ্যা লিখুন (যেমন 10587)',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            if (n == null)
              const Text('সঠিক সংখ্যা লিখুন')
            else ...[
              _koRow('Sino', sinoKo(n), sinoPron(n)),
              if (n >= 1 && n <= 99)
                _koRow('Pure', pureKo(n), purePron(n))
              else
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                      'Pure সংখ্যা ১–৯৯ পর্যন্ত হয়; এর বেশি সংখ্যায় Sino ব্যবহার হয়।'),
                ),
            ],
            const Divider(),
            const Text('Sino: 1 일 ইল · 2 이 ই · 3 삼 ছাম · 4 사 ছা · 5 오 ও · '
                '6 육 ইউক · 7 칠 ছিল · 8 팔 ফাল · 9 구 খু · 10 십 শিপ · '
                '100 백 ফেক · 1000 천 ছন · 10000 만 মান'),
            const SizedBox(height: 4),
            const Text('Pure: 1 하나 হানা · 2 둘 থুল · 3 셋 ছেত · 4 넷 নেত · '
                '5 다섯 থাছত · 6 여섯 ইয়ছত · 7 일곱 ইলগপ · 8 여덟 ইয়দল · '
                '9 아홉 আহপ · 10 열 ইয়ল · 20 스물 ছুমুল · 30 서른 ছরুন'),
          ]),
          _card('🕐 ঘড়ি', [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                SizedBox(
                  width: 150,
                  height: 150,
                  child: CustomPaint(
                      painter: _ClockPainter(h, m, sec,
                          Theme.of(context).colorScheme.primary)),
                ),
                Column(
                  children: [
                    Text(
                      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}'
                      '${_customH == null ? ':${sec.toString().padLeft(2, '0')}' : ''}',
                      style: const TextStyle(
                          fontSize: 34, fontWeight: FontWeight.bold),
                    ),
                    Text(_customH == null ? 'এখনকার সময় (জীবন্ত)' : 'আপনার দেওয়া সময়'),
                    if (_customH != null)
                      TextButton(
                        onPressed: () => setState(() {
                          _customH = null;
                          _customM = null;
                          _now = DateTime.now();
                        }),
                        child: const Text('এখনকার সময়ে ফিরুন'),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _timeCtl,
              keyboardType: TextInputType.datetime,
              decoration: const InputDecoration(
                labelText: 'সময় লিখুন (যেমন 14:30)',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) {
                final p = v.trim().split(':');
                if (p.length == 2) {
                  final hh = int.tryParse(p[0]);
                  final mm = int.tryParse(p[1]);
                  if (hh != null && mm != null && hh >= 0 && hh < 24 && mm >= 0 && mm < 60) {
                    setState(() {
                      _customH = hh;
                      _customM = mm;
                    });
                    return;
                  }
                }
                if (v.trim().isEmpty) {
                  setState(() {
                    _customH = null;
                    _customM = null;
                    _now = DateTime.now();
                  });
                }
              },
            ),
            const SizedBox(height: 8),
            _koRow('সময়', clk.ko, clk.pron),
          ]),
          _card('📅 সপ্তাহ, মাস ও তারিখ', [
            TextField(
              controller: _dateCtl,
              keyboardType: TextInputType.datetime,
              decoration: const InputDecoration(
                labelText: 'তারিখ লিখুন (যেমন 2026-12-23), খালি রাখলে আজ',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            _koRow('তারিখ', dateKo, datePron),
            const Divider(),
            const Text('সপ্তাহের দিন',
                style: TextStyle(fontWeight: FontWeight.bold)),
            for (var i = 0; i < 7; i++)
              _koRow(_weekBn[i], _weekKo[i], _weekPron[i]),
            const Divider(),
            const Text('মাসের নাম',
                style: TextStyle(fontWeight: FontWeight.bold)),
            for (var i = 0; i < 12; i++)
              _koRow(_monthBn[i], _monthKo[i], _monthPron[i]),
          ]),
        ],
      ),
    );
  }
}

class _ClockPainter extends CustomPainter {
  final int h, m, s;
  final Color accent;
  _ClockPainter(this.h, this.m, this.s, this.accent);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) / 2 - 4;
    final face = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    final rim = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas.drawCircle(c, r, face);
    canvas.drawCircle(c, r, rim);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final big = i % 3 == 0;
      final p1 = c + Offset(math.sin(a), -math.cos(a)) * (r - (big ? 14 : 9));
      final p2 = c + Offset(math.sin(a), -math.cos(a)) * (r - 4);
      canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = Colors.black87
            ..strokeWidth = big ? 3.5 : 1.8);
    }
    void hand(double angle, double len, double w, Color col) {
      canvas.drawLine(
          c,
          c + Offset(math.sin(angle), -math.cos(angle)) * len,
          Paint()
            ..color = col
            ..strokeWidth = w
            ..strokeCap = StrokeCap.round);
    }

    hand(((h % 12) + m / 60) * math.pi / 6, r * 0.52, 6, Colors.black87);
    hand((m + s / 60) * math.pi / 30, r * 0.76, 4, Colors.black87);
    hand(s * math.pi / 30, r * 0.84, 1.8, Colors.red);
    canvas.drawCircle(c, 5, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_ClockPainter old) =>
      old.h != h || old.m != m || old.s != s || old.accent != accent;
}
