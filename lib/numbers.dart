import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

// সংখ্যা, ঘড়ি ও তারিখ — Premium Blue & White ডিজাইন (ব্যবহারকারীর
// দেওয়া Dart ফাইল ও রেফারেন্স ছবি অনুযায়ী), ভিতরে Sino/Pure সংখ্যা,
// একক (counter), জীবন্ত ঘড়ি, দিন/মাস/তারিখ — প্রতিটায় কোরিয়ান
// ভয়েস (অফলাইন TTS, শুধু কোরিয়ান)।
// বাংলা উচ্চারণ তাঁর বইয়ের ব্যাচিম নিয়মে: 삼=ছাম, 사=ছা, 구=খু,
// 백=ফেক, 둘=থুল, 셋=ছেত, 다섯=থাছত, 분=ফুন, 십만=সিম্মান,
// 백만=ফেংমান, 저는=জনুন, 가요=খায়ো ধাঁচে।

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

String _sinoUnder10000(int n, List<String> d, List<String> unit) {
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
  return b.toString();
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
      var s = _sinoUnder10000(chunk, _sinoPron, ['', 'শিপ', 'ফেক', 'ছন']);
      if (u > 0 && chunk == 1 && s == 'ইল') s = '';
      // ব্যাচিম নিয়ম: 십+만=সিম্মান, 백+만=ফেংমান, 육+만=ইউংমান
      if (units[u] == 'মান') {
        if (s.endsWith('শিপ')) s = '${s.substring(0, s.length - 3)}সিম্';
        if (s.endsWith('ফেক')) s = '${s.substring(0, s.length - 3)}ফেং';
        if (s.endsWith('ইউক')) s = '${s.substring(0, s.length - 3)}ইউং';
      }
      parts.insert(0, '$s${units[u]}');
    }
    x ~/= 10000;
    u++;
  }
  var out = parts.join(' ');
  // ব্যাচিম উপরে উঠে যাওয়া (십일=শিবিল, 십이=শিবি, 십오=শিবো,
  // 십육=শিমনিয়ুক, 백일=ফেগিল, 육일=ইউগিল, 칠일=ছিরিল, 팔일=ফারিল)
  out = out
      .replaceAll('শিপইউক', 'শিমনিয়ুক')
      .replaceAll('শিপইল', 'শিবিল')
      .replaceAll('শিপই', 'শিবি')
      .replaceAll('শিপও', 'শিবো')
      .replaceAll('ফেকইল', 'ফেগিল')
      .replaceAll('ইউকইল', 'ইউগিল')
      .replaceAll('ছিলইল', 'ছিরিল')
      .replaceAll('ফালইল', 'ফারিল')
      .replaceAll('ছামইল', 'ছামিল')
      .replaceAll('ইলইল', 'ইরিল');
  return out;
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
    final mp = sinoPron(m);
    // 분-এর উচ্চারণ আগের ব্যাচিম অনুযায়ী: 십분=শিপ্পুন, 일분=ইলবুন,
    // 삼분=ছামবুন, 오분=ওফুন
    if (mp.endsWith('প') || mp.endsWith('ক')) {
      pron = '$pron $mpপুন';
    } else if (mp.endsWith('ল') || mp.endsWith('ম') || mp.endsWith('ং')) {
      pron = '$pron $mpবুন';
    } else {
      pron = '$pron $mp ফুন';
    }
  }
  return (ko: ko, pron: pron);
}

// সোমবার থেকে রবিবার (রেফারেন্স ছবির ক্রম)
const _weekKo = ['월요일', '화요일', '수요일', '목요일', '금요일', '토요일', '일요일'];
const _weekPron = [
  'ওরিয়োইল', 'হোয়ায়োইল', 'সুয়োইল', 'মগিয়োইল', 'খুমিয়োইল', 'থোয়োইল', 'ইরিয়োইল'
];
const _weekBn = ['সোমবার', 'মঙ্গলবার', 'বুধবার', 'বৃহস্পতিবার', 'শুক্রবার', 'শনিবার', 'রবিবার'];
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

// একক (counter) — বইয়ের ছবি থেকে, বাংলা অর্থসহ
// (কোরিয়ান, বাংলা উচ্চারণ, বাংলা অর্থ)
const _sinoCounters = <(String, String, String)>[
  ('층', 'ছুং', 'তলা (১তলা, ২তলা)'),
  ('개월', 'খেওল', 'মাস — সময়কাল (১মাস, ২মাস)'),
  ('번', 'ফন', 'নম্বর (১নম্বর, ২নম্বর)'),
  ('년', 'নিয়ন', 'বছর (১বছর, ২বছর)'),
  ('월', 'ওল', 'মাসের নাম (জানুয়ারি, ফেব্রুয়ারি…)'),
  ('인분', 'ইনবুন', 'জনের খাবার পরিমাণ'),
  ('호', 'হো', 'রুম নং'),
  ('분', 'ফুন', 'মিনিট'),
  ('초', 'ছো', 'সেকেন্ড'),
  ('일', 'ইল', 'দিন / তারিখ (১দিন, ২দিন)'),
  ('주', 'জু', 'সপ্তাহ'),
  ('원', 'ওন', 'কোরিয়ান মুদ্রা (ওন)'),
];
const _pureCounters = <(String, String, String)>[
  ('개', 'খে', 'টি — বস্তুর বেলায়'),
  ('병', 'ফিয়ং', 'বোতল'),
  ('대', 'থে', 'মেশিনারিজ / গাড়ি'),
  ('분', 'ফুন', 'মানুষ — সম্মানসূচক'),
  ('명', 'মিয়ং', 'মানুষ — সাধারণ'),
  ('마리', 'মারি', 'প্রাণী'),
  ('잔', 'জান', 'গ্লাস / কাপ — তরল পদার্থ'),
  ('장', 'জাং', 'কাগজ / কার্ড'),
  ('살', 'ছাল', 'বয়স — বছর'),
  ('벌', 'ফল', 'পোশাক'),
  ('송이', 'ছোংই', 'ফুল / আঙুরের গুচ্ছ'),
  ('채', 'ছে', 'বাড়ি / বিল্ডিং'),
  ('켤레', 'খিয়ল্লে', 'জোড়া — জুতা / মোজা'),
  ('갑', 'খাপ', 'প্যাকেট'),
  ('권', 'খওন', 'বই'),
  ('그릇', 'খুরুত', 'বাটি'),
  ('자루', 'জারু', 'গৃহস্থালি সামগ্রী (কলম, চাল…)'),
  ('포대', 'ফোদে', 'বস্তা'),
  ('동', 'থোং', 'ভবন / অ্যাপার্টমেন্ট ব্লক'),
  ('척', 'ছক', 'নৌযান / জাহাজ'),
  ('통', 'থোং', 'পট / কৌটা, তরমুজ, বাঁধাকপি'),
  ('시', 'শি', 'সময় (টা)'),
  ('시간', 'শিগান', 'ঘণ্টা — সময়কাল'),
  ('공기', 'খোংগি', 'ভাতের প্লেট'),
  ('조각', 'জোগাক', 'টুকরা'),
  ('다발', 'থাবাল', 'ফুলের তোড়া'),
  ('그루', 'খুরু', 'গাছ'),
  ('포기', 'ফোগি', 'আটি — শাকসবজি'),
  ('판', 'ফান', 'ডিমের ট্রে'),
];

class NumbersPage extends StatefulWidget {
  const NumbersPage({super.key});
  @override
  State<NumbersPage> createState() => _NumbersPageState();
}

class _NumbersPageState extends State<NumbersPage> {
  static const _navy = Color(0xFF092D70);
  static const _deepNavy = Color(0xFF061D4D);
  static const _blue = Color(0xFF1675D1);
  static const _purple = Color(0xFF8B45A8);
  static const _ink = Color(0xFF17294A);

  final _tts = FlutterTts();
  final _numCtl = TextEditingController(text: '10587');
  final _timeCtl = TextEditingController();
  Timer? _timer;
  DateTime _now = DateTime.now();
  DateTime? _customDate;
  TimeOfDay? _customTime;
  bool _speaking = false;
  String? _ttsMessage;

  @override
  void initState() {
    super.initState();
    // জীবন্ত ঘড়ি: কাস্টম সময় দিলে টাইমার সেটা মুছবে না
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_customTime == null && mounted) {
        setState(() => _now = DateTime.now());
      }
    });
    _initTts();
  }

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('ko-KR');
      await _tts.setSpeechRate(0.45);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);
      _tts.setStartHandler(() {
        if (mounted) setState(() => _speaking = true);
      });
      _tts.setCompletionHandler(() {
        if (mounted) setState(() => _speaking = false);
      });
      _tts.setErrorHandler((_) {
        if (mounted) setState(() => _speaking = false);
      });
    } catch (_) {
      if (mounted) {
        setState(() => _ttsMessage =
            'এই ফোনে কোরিয়ান ভয়েস প্রস্তুত নেই। ফোনের Text-to-speech সেটিংস থেকে Korean voice ডাউনলোড করুন।');
      }
    }
  }

  // ভয়েস শুধু কোরিয়ান, অফলাইন (ফোনের কোরিয়ান TTS)
  Future<void> _speak(String ko) async {
    if (ko.trim().isEmpty) return;
    try {
      await _tts.stop();
      await _tts.setLanguage('ko-KR');
      await _tts.speak(ko);
    } catch (_) {
      if (mounted) {
        setState(() => _ttsMessage =
            'কোরিয়ান ভয়েস চালু করা যায়নি। ফোনে Korean offline voice আছে কি না দেখুন।');
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _tts.stop();
    _numCtl.dispose();
    _timeCtl.dispose();
    super.dispose();
  }

  void _applyTimeText(String v) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(v.trim());
    if (match == null) return;
    final h = int.tryParse(match.group(1)!);
    final m = int.tryParse(match.group(2)!);
    if (h == null || m == null || h > 23 || m > 59) return;
    setState(() => _customTime = TimeOfDay(hour: h, minute: m));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _customTime ?? TimeOfDay.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context)
            .copyWith(colorScheme: const ColorScheme.light(primary: _navy)),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _customTime = picked;
        _timeCtl.text =
            '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _customDate ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
              primary: _navy, onPrimary: Colors.white, surface: Colors.white),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) setState(() => _customDate = picked);
  }

  String _dateKo(DateTime d) =>
      '${sinoKo(d.year)}년 ${_monthKo[d.month - 1]} ${sinoKo(d.day)}일 ${_weekKo[d.weekday - 1]}';

  String _datePron(DateTime d) {
    var year = '${sinoPron(d.year)}নিয়ন'
        .replaceAll('ইউকনিয়ন', 'ইউংনিয়ন')
        .replaceAll('শিপনিয়ন', 'শিমনিয়ন')
        .replaceAll('ফেকনিয়ন', 'ফেংনিয়ন')
        .replaceAll('ইলনিয়ন', 'ইল্লিয়ন');
    var day = '${sinoPron(d.day)}ইল'
        .replaceAll('শিবিলইল', 'শিবিরিল')
        .replaceAll('শিপইল', 'শিবিল')
        .replaceAll('ইলইল', 'ইরিল')
        .replaceAll('ছিলইল', 'ছিরিল')
        .replaceAll('ফালইল', 'ফারিল')
        .replaceAll('ছামইল', 'ছামিল');
    return '$year ${_monthPron[d.month - 1]} $day ${_weekPron[d.weekday - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final shownTime = _customTime ?? TimeOfDay.fromDateTime(_now);
    final shownDate = _customDate ?? DateTime.now();
    return Scaffold(
      backgroundColor: const Color(0xFFEAF3FF),
      body: Stack(
        children: [
          const Positioned.fill(child: _ScenicBackground()),
          SafeArea(
            child: Column(
              children: [
                _topHeader(),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 22),
                    children: [
                      _numbersCard(),
                      const SizedBox(height: 16),
                      _clockCard(shownTime),
                      const SizedBox(height: 16),
                      _calendarCard(shownDate),
                      if (_ttsMessage != null) ...[
                        const SizedBox(height: 12),
                        _ttsNotice(_ttsMessage!),
                      ],
                      const SizedBox(height: 12),
                      Center(
                          child: Text(
                              'সহজে শিখুন, আত্মবিশ্বাসে বলুন — K-Learn Studio',
                              style: TextStyle(
                                  color: _navy.withOpacity(.78),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _topHeader() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
        child: Column(children: [
          Row(children: [
            Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(13),
                    boxShadow: const [
                      BoxShadow(
                          color: Color(0x33204D91),
                          blurRadius: 12,
                          offset: Offset(0, 4))
                    ]),
                child: IconButton(
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.arrow_back_rounded,
                      color: _navy, size: 26),
                  tooltip: 'পেছনে',
                  onPressed: () => Navigator.maybePop(context),
                )),
            const SizedBox(width: 10),
            const Expanded(
                child: Text('K-Learn Studio',
                    style: TextStyle(
                        color: _deepNavy,
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -.6))),
            const Text('🇰🇷  🇧🇩', style: TextStyle(fontSize: 21)),
          ]),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFF0B4A9D), Color(0xFF061F58)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Colors.white, width: 1.5),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x55336FC2),
                    blurRadius: 16,
                    offset: Offset(0, 7))
              ],
            ),
            child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.menu_book_rounded, color: Colors.white, size: 30),
                  SizedBox(width: 10),
                  Flexible(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('সংখ্যা, ঘড়ি ও তারিখ',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w900)),
                        Text('কোরিয়ান শিখুন আরও সহজে, আরও স্মার্টভাবে',
                            style: TextStyle(
                                color: Color(0xFFE4F1FF),
                                fontSize: 11,
                                fontWeight: FontWeight.w600)),
                      ])),
                ]),
          ),
        ]),
      );

  // ---------- ১. কোরিয়ান সংখ্যা ----------
  Widget _numbersCard() {
    final raw = _numCtl.text.trim().replaceAll(',', '');
    final n = int.tryParse(raw);
    final valid = n != null && n >= 0 && n <= 999999999999999;
    return _sectionCard(
      number: '১',
      title: 'কোরিয়ান সংখ্যা',
      icon: Icons.bar_chart_rounded,
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: _numberTable(
                  'Sino-Korean সংখ্যা',
                  [
                    for (var i = 0; i <= 9; i++)
                      ('$i', _sino[i], _sinoPron[i]),
                  ],
                  const Color(0xFFD8EEFF))),
          const SizedBox(width: 9),
          Expanded(
              child: _numberTable(
                  'Pure-Korean সংখ্যা',
                  [
                    for (var i = 1; i <= 10; i++)
                      ('$i', pureKo(i), purePron(i)),
                  ],
                  const Color(0xFFF0DFFF))),
        ]),
        const SizedBox(height: 12),
        _inputField(
            controller: _numCtl,
            hint: 'যেকোনো সংখ্যা লিখুন (উদাহরণ: 10587)',
            icon: Icons.dialpad_rounded,
            keyboard: TextInputType.number,
            onChanged: (_) => setState(() {})),
        if (raw.isNotEmpty) ...[
          const SizedBox(height: 9),
          if (!valid)
            _resultStrip('সঠিক সংখ্যা লিখুন',
                '০ থেকে 999999999999999 পর্যন্ত সংখ্যা লিখুন',
                const Color(0xFFFFE3E3))
          else ...[
            _resultStrip('$raw  =  ${sinoKo(n)}', sinoPron(n),
                const Color(0xFFDFF8D8),
                onSpeak: () => _speak(sinoKo(n))),
            if (n >= 1 && n <= 99) ...[
              const SizedBox(height: 8),
              _resultStrip('Pure: ${pureKo(n)}', purePron(n),
                  const Color(0xFFF0DFFF),
                  onSpeak: () => _speak(pureKo(n))),
            ],
          ],
        ],
        const SizedBox(height: 8),
        _infoStrip(
            'Pure-Korean সংখ্যা ১–৯৯ পর্যন্ত; এর বেশি সংখ্যায় Sino-Korean ব্যবহার হয়।'),
        const SizedBox(height: 4),
        _expandable(
          'সম্পূর্ণ সংখ্যা তালিকা দেখুন (১–৯৯)',
          [
            _referenceGrid('Pure-Korean: ১–৯৯', [
              for (var i = 1; i <= 99; i++) ('$i', pureKo(i), purePron(i)),
            ]),
            _referenceGrid('Sino-Korean: ১–১০০', [
              for (var i = 1; i <= 100; i++) ('$i', sinoKo(i), sinoPron(i)),
            ]),
            _referenceGrid('Sino বড় সংখ্যা', const [
              ('100', '백', 'ফেক'),
              ('1,000', '천', 'ছন'),
              ('10,000', '만', 'মান'),
              ('100,000', '십만', 'সিম্মান'),
              ('1,000,000', '백만', 'ফেংমান'),
              ('10,000,000', '천만', 'ছনমান'),
              ('100,000,000', '억', 'অক'),
            ]),
          ],
        ),
        _expandable(
          'Sino একক (counter) — কোন সংখ্যার সঙ্গে কোনটি',
          [_counterList(_sinoCounters)],
        ),
        _expandable(
          'Pure একক (counter) — কোন সংখ্যার সঙ্গে কোনটি',
          [
            _infoStrip(
                'এককের আগে Pure সংখ্যার রূপ বদলায়: 하나→한, 둘→두, 셋→세, 넷→네, 스물→스무 (যেমন 한 개, 두 병, 세 명, 스무 살)।'),
            const SizedBox(height: 6),
            _counterList(_pureCounters),
          ],
        ),
      ]),
    );
  }

  Widget _numberTable(
          String title, List<(String, String, String)> items, Color tint) =>
      Container(
        decoration: BoxDecoration(
            color: Colors.white.withOpacity(.92),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFD2E3FA)),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x14214E8A), blurRadius: 8, offset: Offset(0, 3))
            ]),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
              color: tint,
              child: Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: _deepNavy,
                      fontSize: 12,
                      fontWeight: FontWeight.w900))),
          ...items.map((item) => InkWell(
                onTap: () => _speak(item.$2),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                  child: Row(children: [
                    Container(
                        width: 25,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                            color: _navy, shape: BoxShape.circle),
                        child: Text(item.$1,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold))),
                    const SizedBox(width: 7),
                    Expanded(
                        child: Text(item.$2,
                            style: const TextStyle(
                                color: _ink,
                                fontSize: 16,
                                fontWeight: FontWeight.w800))),
                    Expanded(
                        child: Text(item.$3,
                            textAlign: TextAlign.end,
                            style: const TextStyle(
                                color: _purple,
                                fontSize: 11,
                                fontWeight: FontWeight.w700))),
                  ]),
                ),
              )),
        ]),
      );

  Widget _expandable(String title, List<Widget> children) => ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 4),
        childrenPadding: const EdgeInsets.only(bottom: 8),
        iconColor: _navy,
        collapsedIconColor: _navy,
        title: Text(title,
            style: const TextStyle(
                color: _navy, fontWeight: FontWeight.w800, fontSize: 13)),
        children: children,
      );

  Widget _referenceGrid(String title, List<(String, String, String)> items) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 5),
            child: Text(title,
                style: const TextStyle(
                    color: _navy, fontWeight: FontWeight.w900))),
        ...items.map((e) => InkWell(
              onTap: () => _speak(e.$2),
              child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: const BoxDecoration(
                      border: Border(
                          bottom: BorderSide(color: Color(0xFFE7EEF8)))),
                  child: Row(children: [
                    SizedBox(
                        width: 64,
                        child: Text(e.$1,
                            style: const TextStyle(
                                color: _navy, fontWeight: FontWeight.bold))),
                    Expanded(
                        child: Text(e.$2,
                            style: const TextStyle(
                                color: _ink,
                                fontSize: 15,
                                fontWeight: FontWeight.w700))),
                    Expanded(
                        child: Text(e.$3,
                            style: const TextStyle(
                                color: _purple, fontSize: 12))),
                    const Icon(Icons.volume_up_rounded,
                        size: 15, color: _blue),
                  ])),
            )),
      ]);

  Widget _counterList(List<(String, String, String)> items) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ...items.map((e) => InkWell(
              onTap: () => _speak(e.$1),
              child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: const BoxDecoration(
                      border: Border(
                          bottom: BorderSide(color: Color(0xFFE7EEF8)))),
                  child: Row(children: [
                    SizedBox(
                        width: 58,
                        child: Text(e.$1,
                            style: const TextStyle(
                                color: _ink,
                                fontSize: 16,
                                fontWeight: FontWeight.w800))),
                    SizedBox(
                        width: 62,
                        child: Text(e.$2,
                            style: const TextStyle(
                                color: _purple,
                                fontSize: 12,
                                fontWeight: FontWeight.w700))),
                    Expanded(
                        child: Text(e.$3,
                            style: const TextStyle(
                                color: _ink, fontSize: 12.5))),
                    const Icon(Icons.volume_up_rounded,
                        size: 15, color: _blue),
                  ])),
            )),
      ]);

  // ---------- ২. ঘড়ি ----------
  Widget _clockCard(TimeOfDay time) {
    final live = _customTime == null;
    final dateTime = DateTime(
        2020, 1, 1, time.hour, time.minute, live ? _now.second : 0);
    final digital =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:${live ? _now.second.toString().padLeft(2, '0') : '00'}';
    final clk = clockKo(time.hour, time.minute);
    return _sectionCard(
        number: '২',
        title: 'ঘড়ি',
        icon: Icons.access_time_rounded,
        child: Column(children: [
          Row(children: [
            Expanded(
                child: Container(
                    padding: const EdgeInsets.fromLTRB(10, 13, 10, 12),
                    decoration: BoxDecoration(
                        gradient: const LinearGradient(
                            colors: [Color(0xFF092B67), Color(0xFF03183F)]),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: const Color(0xFF48B8FF), width: 2),
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x553B9BEE),
                              blurRadius: 12,
                              offset: Offset(0, 5))
                        ]),
                    child: Column(children: [
                      const Text('ডিজিটাল ঘড়ি',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      FittedBox(
                          child: Text(digital,
                              style: const TextStyle(
                                  color: Color(0xFF31D8FF),
                                  fontSize: 34,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2,
                                  fontFamily: 'monospace'))),
                      Text(
                          live
                              ? '${_weekKo[_now.weekday - 1]} · ${_weekBn[_now.weekday - 1]}'
                              : 'আপনার দেওয়া সময়',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                    ]))),
            const SizedBox(width: 10),
            Expanded(
                child: Column(children: [
              const Text('অ্যানালগ ঘড়ি',
                  style: TextStyle(
                      color: _navy,
                      fontWeight: FontWeight.w900,
                      fontSize: 13)),
              const SizedBox(height: 4),
              SizedBox(
                  width: 145,
                  height: 145,
                  child: CustomPaint(
                      painter: _AnalogClockPainter(dateTime, live: live))),
            ])),
          ]),
          const SizedBox(height: 12),
          _inputField(
              controller: _timeCtl,
              hint: 'সময় লিখুন (উদাহরণ: 14:30)',
              icon: Icons.schedule_rounded,
              keyboard: TextInputType.datetime,
              onChanged: _applyTimeText,
              suffix: IconButton(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.access_time_filled_rounded,
                      color: _navy))),
          const SizedBox(height: 8),
          if (!live)
            Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                    onPressed: () => setState(() {
                          _customTime = null;
                          _timeCtl.clear();
                          _now = DateTime.now();
                        }),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('বর্তমান সময় দেখুন'))),
          _resultStrip(clk.ko, clk.pron, const Color(0xFFEDE4FF),
              onSpeak: () => _speak(clk.ko)),
          const SizedBox(height: 7),
          _infoStrip(
              'ঘণ্টার সঙ্গে Pure-Korean সংখ্যা এবং মিনিটের সঙ্গে Sino-Korean সংখ্যা ব্যবহৃত হয়। 오전 = সকাল (AM), 오후 = বিকাল/সন্ধ্যা (PM)।'),
        ]));
  }

  // ---------- ৩. দিন, মাস ও তারিখ ----------
  Widget _calendarCard(DateTime date) => _sectionCard(
      number: '৩',
      title: 'দিন, মাস ও তারিখ',
      icon: Icons.calendar_month_rounded,
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: _miniList(
                  'সপ্তাহের দিন',
                  [
                    for (var i = 0; i < 7; i++)
                      (_weekKo[i], _weekPron[i], _weekBn[i]),
                  ],
                  const Color(0xFFDDF2FF))),
          const SizedBox(width: 8),
          Expanded(
              child: _miniList(
                  'মাসের নাম',
                  [
                    for (var i = 0; i < 12; i++)
                      (_monthKo[i], _monthPron[i], _monthBn[i]),
                  ],
                  const Color(0xFFF0E3FF))),
        ]),
        const SizedBox(height: 12),
        Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: const Color(0xFFE1F8E5),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: const Color(0xFFB8E9C1))),
            child: Column(children: [
              const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.event_available_rounded,
                    color: Color(0xFF176A3A)),
                SizedBox(width: 7),
                Text('তারিখ নির্বাচন করুন',
                    style: TextStyle(
                        color: Color(0xFF145B35),
                        fontWeight: FontWeight.w900,
                        fontSize: 15)),
              ]),
              const SizedBox(height: 9),
              InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border:
                              Border.all(color: const Color(0xFFA9D9B2))),
                      child: Row(children: [
                        const Icon(Icons.calendar_month_rounded,
                            color: _navy),
                        const SizedBox(width: 9),
                        Expanded(
                            child: Text(
                                '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
                                style: const TextStyle(
                                    color: _ink,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16))),
                        const Icon(Icons.keyboard_arrow_down_rounded,
                            color: _navy),
                      ]))),
              const SizedBox(height: 10),
              Text(_dateKo(date),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: _ink, fontWeight: FontWeight.w900, fontSize: 18)),
              const SizedBox(height: 5),
              Text(_datePron(date),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: _purple,
                      fontWeight: FontWeight.w800,
                      fontSize: 13)),
              const SizedBox(height: 7),
              _voiceButton(() => _speak(_dateKo(date))),
              if (_customDate != null)
                TextButton.icon(
                    onPressed: () => setState(() => _customDate = null),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('আজকের তারিখ')),
            ])),
      ]));

  Widget _miniList(
          String title, List<(String, String, String)> items, Color tint) =>
      Container(
        decoration: BoxDecoration(
            color: Colors.white.withOpacity(.95),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: const Color(0xFFD4E5F8))),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
              color: tint,
              child: Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: _navy,
                      fontWeight: FontWeight.w900,
                      fontSize: 13))),
          ...items.map((e) => InkWell(
                onTap: () => _speak(e.$1),
                child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                    child: Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(e.$1,
                                style: const TextStyle(
                                    color: _ink,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13)),
                            Text(e.$3,
                                style: const TextStyle(
                                    color: Color(0xFF75849E), fontSize: 9.5)),
                          ])),
                      Expanded(
                          child: Text(e.$2,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                  color: _purple,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10))),
                      const SizedBox(width: 3),
                      const Icon(Icons.volume_up_rounded,
                          size: 14, color: _blue),
                    ])),
              )),
        ]),
      );

  // ---------- সাধারণ অংশ ----------
  Widget _sectionCard(
          {required String number,
          required String title,
          required IconData icon,
          required Widget child}) =>
      Container(
        decoration: BoxDecoration(
            color: Colors.white.withOpacity(.96),
            borderRadius: BorderRadius.circular(23),
            border: Border.all(color: const Color(0xFFB8D8FF), width: 1.3),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x333A78C8),
                  blurRadius: 17,
                  offset: Offset(0, 7))
            ]),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      colors: [Color(0xFF0D4C9D), Color(0xFF061D55)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight)),
              child: Row(children: [
                Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle),
                    child: Text(number,
                        style: const TextStyle(
                            color: _navy,
                            fontWeight: FontWeight.w900,
                            fontSize: 17))),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900))),
                Icon(icon, color: const Color(0xFFBDE4FF), size: 27),
              ])),
          Padding(padding: const EdgeInsets.all(11), child: child),
        ]),
      );

  Widget _inputField(
          {required TextEditingController controller,
          required String hint,
          required IconData icon,
          required TextInputType keyboard,
          required ValueChanged<String> onChanged,
          Widget? suffix}) =>
      TextField(
        controller: controller,
        keyboardType: keyboard,
        inputFormatters: keyboard == TextInputType.number
            ? [FilteringTextInputFormatter.digitsOnly]
            : null,
        onChanged: onChanged,
        style: const TextStyle(
            color: _ink, fontWeight: FontWeight.w700, fontSize: 15),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(
              color: Color(0xFF75849E),
              fontSize: 13,
              fontWeight: FontWeight.w600),
          prefixIcon: Icon(icon, color: _navy),
          suffixIcon: suffix,
          filled: true,
          fillColor: const Color(0xFFFAFCFF),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide:
                  const BorderSide(color: Color(0xFFB7CDEB), width: 1.2)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: _blue, width: 1.8)),
        ),
      );

  Widget _resultStrip(String korean, String bengali, Color tint,
          {VoidCallback? onSpeak}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white, width: 1.2)),
        child: Row(children: [
          Expanded(
              child: Column(children: [
            Text(korean,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: _deepNavy,
                    fontSize: 18,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 3),
            Text(bengali,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: _purple,
                    fontSize: 14,
                    fontWeight: FontWeight.w900)),
          ])),
          if (onSpeak != null) _voiceButton(onSpeak),
        ]),
      );

  Widget _voiceButton(VoidCallback onPressed) => Material(
      color: Colors.transparent,
      child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(30),
          child: Container(
              width: 47,
              height: 47,
              decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      colors: [Color(0xFF1686E8), Color(0xFF063D91)]),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                        color: Color(0x443B7FC7),
                        blurRadius: 9,
                        offset: Offset(0, 4))
                  ]),
              child: Icon(
                  _speaking
                      ? Icons.graphic_eq_rounded
                      : Icons.volume_up_rounded,
                  color: Colors.white,
                  size: 27))));

  Widget _infoStrip(String text) => Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
          color: const Color(0xFFDCEBFF),
          borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        const Icon(Icons.info_rounded, color: _navy, size: 18),
        const SizedBox(width: 7),
        Expanded(
            child: Text(text,
                style: const TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w700,
                    fontSize: 11))),
      ]));

  Widget _ttsNotice(String text) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: const Color(0xFFFFF3D8),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFFD98A))),
      child: Row(children: [
        const Icon(Icons.info_outline_rounded, color: Color(0xFF8A5A00)),
        const SizedBox(width: 8),
        Expanded(
            child: Text(text,
                style: const TextStyle(
                    color: Color(0xFF684600),
                    fontSize: 12,
                    fontWeight: FontWeight.w600))),
      ]));
}

class _AnalogClockPainter extends CustomPainter {
  final DateTime time;
  final bool live;
  const _AnalogClockPainter(this.time, {required this.live});
  static const _deepNavy = Color(0xFF061D4D);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 5;
    canvas.drawCircle(
        center.translate(0, 3),
        radius,
        Paint()
          ..color = const Color(0x22304D7A)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = const LinearGradient(
                  colors: [Color(0xFF1476CE), Color(0xFF05285F)])
              .createShader(Rect.fromCircle(center: center, radius: radius)));
    canvas.drawCircle(center, radius - 5, Paint()..color = Colors.white);
    canvas.drawCircle(
        center,
        radius - 8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFFB8D0EC));
    for (int i = 0; i < 60; i++) {
      final angle = i * math.pi / 30 - math.pi / 2;
      final major = i % 5 == 0;
      final outer = radius - 11;
      final inner = outer - (major ? 10 : 4);
      final p1 = Offset(center.dx + math.cos(angle) * inner,
          center.dy + math.sin(angle) * inner);
      final p2 = Offset(center.dx + math.cos(angle) * outer,
          center.dy + math.sin(angle) * outer);
      canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = major ? _deepNavy : const Color(0xFF7C91AD)
            ..strokeWidth = major ? 2.2 : 1);
    }
    for (int i = 1; i <= 12; i++) {
      final angle = i * math.pi / 6 - math.pi / 2;
      final pos = Offset(center.dx + math.cos(angle) * (radius - 25),
          center.dy + math.sin(angle) * (radius - 25));
      final tp = TextPainter(
          text: TextSpan(
              text: '$i',
              style: const TextStyle(
                  color: _deepNavy,
                  fontSize: 11,
                  fontWeight: FontWeight.w900)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }
    final second = live ? time.second.toDouble() : 0.0;
    final minute = time.minute + second / 60;
    final hour = (time.hour % 12) + minute / 60;
    _hand(canvas, center, radius * .48, hour * math.pi / 6 - math.pi / 2, 5,
        _deepNavy);
    _hand(canvas, center, radius * .68, minute * math.pi / 30 - math.pi / 2,
        3.5, const Color(0xFF152E55));
    if (live) {
      _hand(canvas, center, radius * .76, second * math.pi / 30 - math.pi / 2,
          1.5, const Color(0xFFE34B4B));
    }
    canvas.drawCircle(center, 5, Paint()..color = const Color(0xFFB65BAE));
    canvas.drawCircle(center, 2, Paint()..color = Colors.white);
  }

  void _hand(Canvas canvas, Offset center, double length, double angle,
      double width, Color color) {
    final end = Offset(
        center.dx + math.cos(angle) * length,
        center.dy + math.sin(angle) * length);
    canvas.drawLine(
        center,
        end,
        Paint()
          ..color = color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _AnalogClockPainter oldDelegate) =>
      oldDelegate.time != time || oldDelegate.live != live;
}

class _ScenicBackground extends StatelessWidget {
  const _ScenicBackground();
  @override
  Widget build(BuildContext context) => CustomPaint(
      painter: _ScenicPainter(),
      child: Container(
          decoration: const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
            Color(0xFFB8DCFF),
            Color(0xFFEAF4FF),
            Color(0xFFF8FBFF)
          ]))));
}

class _ScenicPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sky = Paint()
      ..shader = const LinearGradient(
              colors: [Color(0xFF9CCBFA), Color(0xFFE7F4FF)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter)
          .createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sky);
    final mountain = Paint()..color = const Color(0xFF8AB9D8).withOpacity(.38);
    final path = Path()
      ..moveTo(0, size.height * .16)
      ..quadraticBezierTo(
          size.width * .2, size.height * .10, size.width * .38, size.height * .17)
      ..quadraticBezierTo(
          size.width * .65, size.height * .08, size.width, size.height * .16)
      ..lineTo(size.width, size.height * .25)
      ..lineTo(0, size.height * .25)
      ..close();
    canvas.drawPath(path, mountain);
    final hill = Paint()..color = const Color(0xFF74A9C9).withOpacity(.20);
    final p2 = Path()
      ..moveTo(0, size.height * .20)
      ..quadraticBezierTo(
          size.width * .5, size.height * .14, size.width, size.height * .21)
      ..lineTo(size.width, size.height * .30)
      ..lineTo(0, size.height * .30)
      ..close();
    canvas.drawPath(p2, hill);
    final blossom = Paint()..color = const Color(0xFFFFD7E8).withOpacity(.42);
    for (int i = 0; i < 22; i++) {
      final x = (i * 71.0) % size.width;
      final y = 30.0 + ((i * 43.0) % 210);
      canvas.drawCircle(Offset(x, y), 3.2 + (i % 3), blossom);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
