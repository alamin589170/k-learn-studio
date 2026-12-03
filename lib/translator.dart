
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'offline_voice.dart';
import 'ui.dart';
import 'vocab.dart';

// বাংলা <-> কোরিয়ান ভয়েস অনুবাদক (নতুন করে তৈরি)।
// কোনো ভাষা মডেল নামানো লাগে না: অফলাইনে অ্যাপের নিজের অভিধান,
// ব্যাকরণ নিয়ম ও যাচাই করা বাক্য দিয়ে অনুবাদ হয়। ইন্টারনেট থাকলে
// অনলাইন অনুবাদও ব্যবহার হয়।

const Map<String, String> _phrasesBnKo = {
  'আমি কাজ করতে পারি': '저는 일할 수 있어요',
  'আমি কোরিয়ান ভাষা শিখছি': '저는 한국어를 배우고 있어요',
  'আমাকে সাহায্য করুন': '도와주세요',
  'আমি বুঝতে পারিনি': '이해하지 못했어요',
  'আবার বলুন': '다시 말해 주세요',
  'ধীরে বলুন': '천천히 말해 주세요',
  'এটা কত দাম': '이거 얼마예요?',
  'আমি অসুস্থ': '몸이 아파요',
  'আমার ছুটি দরকার': '휴가가 필요해요',
  'কাজ শেষ হয়েছে': '일이 끝났어요',
  'আমি এখন যাচ্ছি': '지금 가고 있어요',
  'আমি খেয়েছি': '밥을 먹었어요',
  'আমি ক্ষুধার্ত': '배고파요',
  'পানি দিন': '물 주세요',
  'এটা কোথায়': '이거 어디예요?',
  'আমি বাংলাদেশ থেকে এসেছি': '방글라데시에서 왔어요',
  'ধন্যবাদ': '감사합니다',
  'দুঃখিত': '죄송합니다',
  'আমি চেষ্টা করব': '노력하겠습니다',
  'আগামীকাল দেখা হবে': '내일 봐요',
};

const Map<String, String> _pronBn = {
  'আমি': '저', 'আমরা': '우리', 'তুমি': '너', 'আপনি': '당신',
  'সে': '그', 'তারা': '그들', 'এটা': '이거', 'ওটা': '저거',
  'এখানে': '여기', 'ওখানে': '저기', 'আজ': '오늘', 'এখন': '지금',
  'গতকাল': '어제', 'আগামীকাল': '내일',
};

const Map<String, String> _pronKo = {
  '저는': 'আমি', '나는': 'আমি', '우리는': 'আমরা', '너는': 'তুমি',
  '그는': 'সে', '이거': 'এটা', '저거': 'ওটা', '여기': 'এখানে',
  '저기': 'ওখানে', '오늘': 'আজ', '내일': 'আগামীকাল', '어제': 'গতকাল',
  '지금': 'এখন', '얼마예요': 'কত দাম', '주세요': 'দিন',
  '감사합니다': 'ধন্যবাদ', '안녕하세요': 'হ্যালো',
};

// ── কোরিয়ান ধ্বনি সাহায্য ──────────────────────────────────────────
List<int> _parts(String syl) {
  final x = syl.runes.first - 0xAC00;
  return [x ~/ 588, (x % 588) ~/ 28, x % 28];
}

String _mk(int ini, int vow, int fin) =>
    String.fromCharCode(0xAC00 + ini * 588 + vow * 28 + fin);

int _batchim(String w) {
  if (w.isEmpty) return 0;
  final c = w.runes.last;
  if (c < 0xAC00 || c > 0xD7A3) return 0;
  return (c - 0xAC00) % 28;
}

String _stem(String dict) =>
    dict.endsWith('다') ? dict.substring(0, dict.length - 1) : dict;

// 아/어 মিলিয়ে stem (요 ছাড়া)
String _aeStem(String dict) {
  final st = _stem(dict);
  if (st.endsWith('하')) return '${st.substring(0, st.length - 1)}해';
  const irr = {
    '듣다': '들', '걷다': '걸', '묻다': '물', '돕다': '도와', '춥다': '추워',
    '덥다': '더워', '쉽다': '쉬워', '어렵다': '어려워', '낫다': '나아',
    '짓다': '지어', '모르다': '몰라', '부르다': '불러', '빠르다': '빨라',
    '다르다': '달라', '고르다': '골라', '마르다': '말라', '이르다': '일러',
  };
  final ir = irr[dict];
  if (ir != null) return ir;
  final last = st[st.length - 1];
  final p = _parts(last);
  final ini = p[0], vow = p[1], fin = p[2];
  final bright = vow == 0 || vow == 2 || vow == 8 || vow == 12;
  if (fin != 0) return st + (bright ? '아' : '어');
  const contract = {
    0: 0, 1: 1, 2: 2, 3: 3, 4: 4, 5: 5, 6: 6, 7: 7, 8: 9, 9: 9,
    10: 10, 11: 10, 12: 12, 13: 14, 14: 14, 15: 15, 16: 16, 17: 17,
    19: 19, 20: 6,
  };
  if (vow == 18) {
    // ㅡ বাদ: আগের ধ্বনি দেখে 아/어
    var b = false;
    if (st.length > 1) {
      final pv = _parts(st[st.length - 2])[1];
      b = pv == 0 || pv == 2 || pv == 8 || pv == 12;
    }
    return st.substring(0, st.length - 1) + _mk(ini, b ? 0 : 4, 0);
  }
  final nv = contract[vow] ?? vow;
  return st.substring(0, st.length - 1) + _mk(ini, nv, 0);
}

String _pastStem(String dict) {
  final ae = _aeStem(dict);
  final p = _parts(ae[ae.length - 1]);
  return ae.substring(0, ae.length - 1) + _mk(p[0], p[1], 19);
}

String _rieul(String dict) {
  final st = _stem(dict);
  final b = _batchim(st);
  if (b == 8) return st;
  if (b == 0) {
    final p = _parts(st[st.length - 1]);
    return st.substring(0, st.length - 1) + _mk(p[0], p[1], 8);
  }
  return '$st을';
}

String _formalPresent(String dict) {
  final st = _stem(dict);
  if (st.endsWith('하')) return '${st.substring(0, st.length - 1)}합니다';
  final b = _batchim(st);
  if (b == 8) {
    final p = _parts(st[st.length - 1]);
    return '${st.substring(0, st.length - 1)}${_mk(p[0], p[1], 17)}니다';
  }
  if (b == 0) {
    final p = _parts(st[st.length - 1]);
    return '${st.substring(0, st.length - 1)}${_mk(p[0], p[1], 17)}니다';
  }
  return '$st습니다';
}

// level: 0 সাধারণ(요), 1 সম্মানসূচক(습니다), 2 বন্ধুসুলভ(반말)
String _conjugate(String dict, int level,
    {String tense = 'present',
    bool neg = false,
    bool cant = false,
    bool desire = false,
    bool ability = false,
    bool obligation = false,
    bool question = false}) {
  String core;
  if (desire) {
    core = level == 1
        ? '${_stem(dict)}고 싶습니다'
        : level == 2
            ? '${_stem(dict)}고 싶어'
            : '${_stem(dict)}고 싶어요';
  } else if (ability || cant) {
    final can = cant ? '없' : '있';
    core = level == 1
        ? '${_rieul(dict)} 수 $can습니다'
        : level == 2
            ? '${_rieul(dict)} 수 $can어'
            : '${_rieul(dict)} 수 $can어요';
  } else if (obligation) {
    core = level == 1
        ? '${_aeStem(dict)}야 합니다'
        : level == 2
            ? '${_aeStem(dict)}야 해'
            : '${_aeStem(dict)}야 해요';
  } else if (tense == 'past') {
    core = level == 1
        ? '${_pastStem(dict)}습니다'
        : level == 2
            ? '${_pastStem(dict)}어'
            : '${_pastStem(dict)}어요';
  } else if (tense == 'future') {
    core = level == 1
        ? '${_stem(dict)}겠습니다'
        : level == 2
            ? '${_rieul(dict)} 거야'
            : '${_rieul(dict)} 거예요';
  } else if (tense == 'progressive') {
    core = level == 1
        ? '${_stem(dict)}고 있습니다'
        : level == 2
            ? '${_stem(dict)}고 있어'
            : '${_stem(dict)}고 있어요';
  } else {
    core = level == 1
        ? _formalPresent(dict)
        : level == 2
            ? _aeStem(dict)
            : '${_aeStem(dict)}요';
  }
  if (neg && !cant) core = '안 $core';
  if (question) core = '$core?';
  return core;
}

String _objParticle(String w) => _batchim(w) == 0 ? '를' : '을';
String _topicParticle(String w) => _batchim(w) == 0 ? '는' : '은';
String _withParticle(String w) => _batchim(w) == 0 ? '와' : '과';

// ── বাংলা বিশ্লেষণ ────────────────────────────────────────────────
const _bnEndings = [
  'ছিলাম', 'ছিলেন', 'ছিলে', 'ছিল', 'য়েছিলাম', 'য়েছি', 'য়েছেন',
  'য়েছে', 'েছি', 'েছেন', 'েছে', 'তেছি', 'তেছেন', 'তেছে', 'ছি',
  'ছেন', 'ছে', 'বো', 'বেন', 'বে', 'লাম', 'লেন', 'লে', 'লো',
  'তে', 'য়ে', 'য়', 'ি', 'ে', 'ো',
];

const _bnVerbSpecial = {
  'দি': 'দেওয়া', 'নি': 'নেওয়া', 'খে': 'খাওয়া', 'যা': 'যাওয়া',
  'শুন': 'শোনা', 'কিন': 'কেনা', 'হ': 'হওয়া', 'থাক': 'থাকা',
};

List<String> _bnVerbCandidates(String t) {
  final out = <String>{t};
  for (final e in _bnEndings) {
    if (t.endsWith(e) && t.length > e.length) {
      final s = t.substring(0, t.length - e.length);
      out.add(s);
      final sp = _bnVerbSpecial[s];
      if (sp != null) out.add(sp);
      out.add('$sা');
      out.add('$sাওয়া');
      out.add('$sওয়া');
      out.add('$sানো');
      if (s.endsWith('ে')) {
        final s2 = '${s.substring(0, s.length - 1)}া';
        out.add('$s2ওয়া');
        out.add('$s2া');
      }
    }
  }
  return out.toList();
}

Future<String?> _findVerbKo(String token) async {
  for (final c in _bnVerbCandidates(token)) {
    final rows = await Db.search(c);
    for (final w in rows) {
      if (w.bn == c && w.ko.endsWith('다')) return w.ko;
    }
  }
  return null;
}

Future<String?> _findNounKo(String token) async {
  final rows = await Db.search(token);
  for (final w in rows) {
    if (w.bn == token && !w.ko.endsWith('다')) return w.ko;
  }
  return null;
}

Future<String?> _findBn(String ko) async {
  final rows = await Db.search(ko);
  for (final w in rows) {
    if (w.ko == ko) return w.bn;
  }
  return null;
}

class _Result {
  String text = '';
  List<String> notes = [];
  bool weak = false;
}

Future<_Result> _bnToKo(String input, int level) async {
  final r = _Result();
  final clean = input.trim().replaceAll(RegExp(r'[।.!]+$'), '');
  const extra = {
    'আসসালামু আলাইকুম': '안녕하세요',
    'আজ কি বার': '오늘은 무슨 요일이에요?',
    'আজ কী বার': '오늘은 무슨 요일이에요?',
    'কেমন আছো': '잘 지내세요?',
    'কেমন আছেন': '잘 지내세요?',
    'আচ্ছা ঠিক আছে ধন্যবাদ': '네, 알겠습니다. 감사합니다.',
    'ঠিক আছে ধন্যবাদ': '네, 알겠습니다. 감사합니다.',
    'ধন্যবাদ': '감사합니다',
    'হ্যাঁ': '네',
    'আমি ভালো আছি': '저는 잘 지내요',
  };
  if (clean.startsWith('আসসালামু আলাইকুম') && clean.length > 18) {
    final rest = clean.substring(18).trim();
    final sub = await _bnToKo(rest, level);
    r.text = '안녕하세요, ${sub.text}';
    r.notes.add('শুভেচ্ছা: 안녕하세요');
    r.notes.addAll(sub.notes);
    r.weak = sub.weak;
    return r;
  }
  final phrase = extra[clean] ?? _phrasesBnKo[clean] ?? _phrasesBnKo[input.trim()];
  if (phrase != null) {
    r.text = phrase;
    r.notes.add('যাচাই করা বাক্য');
    return r;
  }
  final question = input.contains('?') ||
      RegExp(r'(কি|কী|কোথায়|কখন|কেন|কেমন|কত|কে|কোন)').hasMatch(clean);
  final neg = RegExp(r'(^|\s)(না|নয়|নেই|নি)(\s|$)').hasMatch(clean);
  final desire = clean.contains('চাই') || clean.contains('চায়') ||
      clean.contains('চান') || clean.contains('ইচ্ছা');
  final cant = clean.contains('পারি না') || clean.contains('পারবো না') ||
      clean.contains('পারে না') || clean.contains('পারেন না');
  final ability = !cant &&
      (clean.contains('পারি') || clean.contains('পারে') ||
          clean.contains('পারেন') || clean.contains('পারবো'));
  final obligation = clean.contains('করতে হবে') ||
      clean.contains('যেতে হবে') || clean.contains('দরকার') ||
      clean.contains('লাগবে') || clean.endsWith('হবে');
  var tense = 'present';
  if (RegExp(r'(ছিল|য়েছি|েছি|য়েছে|েছে|লাম|লেন|গেছি|এসেছি|হয়েছে)')
      .hasMatch(clean)) {
    tense = 'past';
  } else if (RegExp(r'(তেছি|তেছে|তেছেন|ছি|ছে|ছেন)(\s|$)').hasMatch(clean) &&
      !clean.contains('ছিল')) {
    tense = 'progressive';
  } else if (RegExp(r'(বো|বে|বেন|ব)(\s|$)').hasMatch(clean)) {
    tense = 'future';
  }

  final tokens = clean
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  String? verbKo;
  String? subject;
  final parts = <String>[];
  const skip = {
    'না', 'কি', 'কী', 'চাই', 'চায়', 'চান', 'পারি', 'পারে', 'পারেন',
    'পারবো', 'হবে', 'দরকার', 'লাগবে', 'ইচ্ছা', 'আছে', 'ছিল', 'করে',
  };
  for (final t in tokens) {
    final pron = _pronBn[t];
    if (pron != null) {
      if (t == 'আজ' || t == 'এখন' || t == 'গতকাল' || t == 'আগামীকাল') {
        parts.add(pron);
      } else if (t == 'এখানে' || t == 'ওখানে') {
        parts.add('$pron에');
      } else {
        subject = '$pron${_topicParticle(pron)}';
      }
      continue;
    }
    if (skip.contains(t)) continue;
    if (verbKo == null) {
      final v = await _findVerbKo(t);
      if (v != null) {
        verbKo = v;
        continue;
      }
    }
    var nounTok = t;
    var particle = '';
    if (t.endsWith('কে') && t.length > 2) {
      nounTok = t.substring(0, t.length - 2);
      particle = 'obj';
    } else if (t.endsWith('থেকে')) {
      nounTok = t.substring(0, t.length - 4);
      particle = 'from';
    } else if (t.endsWith('সাথে')) {
      nounTok = t.substring(0, t.length - 4);
      particle = 'with';
    } else if (t.endsWith('তে') && t.length > 2) {
      nounTok = t.substring(0, t.length - 2);
      particle = 'place';
    } else if (t.endsWith('ে') && t.length > 2) {
      nounTok = t.substring(0, t.length - 1);
      particle = 'place';
    }
    final n = await _findNounKo(nounTok);
    if (n != null) {
      switch (particle) {
        case 'obj':
          parts.add('$n${_objParticle(n)}');
          break;
        case 'from':
          parts.add('$n에서');
          break;
        case 'with':
          parts.add('$n${_withParticle(n)}');
          break;
        case 'place':
          parts.add('$n에');
          break;
        default:
          parts.add('$n${_objParticle(n)}');
      }
    } else {
      r.weak = true;
    }
  }
  if (verbKo == null) {
    // একক শব্দ হলে অভিধান থেকে সরাসরি
    if (tokens.length == 1) {
      final rows = await Db.search(tokens.first);
      for (final w in rows) {
        if (w.bn == tokens.first) {
          r.text = w.ko;
          return r;
        }
      }
    }
    // ক্রিয়া না পেলে শব্দে শব্দে অভিধান অনুবাদ (অফলাইনে চলবে)
    final gloss = <String>[...parts];
    for (final t in tokens) {
      if (skip.contains(t) || _pronBn.containsKey(t)) continue;
      final rows = await Db.search(t);
      for (final w in rows) {
        if (w.bn == t) {
          gloss.add(w.ko);
          break;
        }
      }
    }
    r.weak = true;
    r.text = gloss.join(' ');
    return r;
  }
  final verb = _conjugate(verbKo, level,
      tense: tense,
      neg: neg,
      cant: cant,
      desire: desire,
      ability: ability,
      obligation: obligation,
      question: question);
  final all = <String>[if (subject != null) subject, ...parts, verb];
  r.text = all.join(' ');
  r.notes.add('ক্রিয়া: $verbKo → $verb');
  r.notes.add(switch (tense) {
    'past' => 'কাল: অতীত (았/었)',
    'future' => 'কাল: ভবিষ্যৎ ((으)ㄹ 거예요)',
    'progressive' => 'কাল: চলমান (고 있어요)',
    _ => 'কাল: বর্তমান',
  });
  if (desire) r.notes.add('ইচ্ছা: 고 싶다');
  if (ability) r.notes.add('সামর্থ্য: (으)ㄹ 수 있다');
  if (cant) r.notes.add('অসামর্থ্য: (으)ㄹ 수 없다');
  if (obligation) r.notes.add('বাধ্যবাধকতা: 아/어야 하다');
  if (neg && !cant) r.notes.add('নেতিবাচক: 안');
  return r;
}

Future<_Result> _koToBn(String input) async {
  final r = _Result();
  final clean = input.trim().replaceAll(RegExp(r'[.!]+$'), '');
  for (final e in _phrasesBnKo.entries) {
    if (e.value.replaceAll('?', '') == clean.replaceAll('?', '')) {
      r.text = e.key;
      r.notes.add('যাচাই করা বাক্য');
      return r;
    }
  }
  const particles = [
    '에서', '으로', '에게', '한테', '부터', '까지', '처럼', '보다',
    '은', '는', '이', '가', '을', '를', '에', '로', '와', '과', '도',
    '만', '의',
  ];
  final tokens = clean.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
  final out = <String>[];
  for (var t in tokens) {
    t = t.replaceAll('?', '');
    final pron = _pronKo[t];
    if (pron != null) {
      out.add(pron);
      continue;
    }
    var bn = await _findBn(t);
    if (bn == null) {
      for (final p in particles) {
        if (t.endsWith(p) && t.length > p.length) {
          bn = await _findBn(t.substring(0, t.length - p.length));
          if (bn != null) break;
        }
      }
    }
    if (bn == null) {
      final cands = <String>{
        if (t.endsWith('요')) t.substring(0, t.length - 1),
        if (t.endsWith('습니다')) '${t.substring(0, t.length - 3)}다',
        if (t.endsWith('ㅂ니다')) t,
      };
      for (final c in cands) {
        bn = await _findBn(c) ?? await _findBn('${_stem(c)}다');
        if (bn != null) break;
      }
    }
    if (bn != null) {
      out.add(bn);
    } else {
      r.weak = true;
      out.add(t);
    }
  }
  r.text = out.join(' ') + (input.contains('?') ? '?' : '');
  return r;
}

Future<String?> _online(String text, bool bnToKo) async {
  try {
    final pair = bnToKo ? 'bn|ko' : 'ko|bn';
    final uri = Uri.parse(
        'https://api.mymemory.translated.net/get?q=${Uri.encodeComponent(text)}&langpair=$pair');
    final res = await http.get(uri).timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final t = (data['responseData']?['translatedText'] ?? '').toString().trim();
    if (t.isEmpty || t.toLowerCase().contains('invalid')) return null;
    return t;
  } catch (_) {
    return null;
  }
}

// ── পেজ ────────────────────────────────────────────────────────────
class TranslatorPage extends StatefulWidget {
  const TranslatorPage({super.key});

  @override
  State<TranslatorPage> createState() => _TranslatorPageState();
}

class _Turn {
  final bool fromBn;
  final String src;
  final String out;
  _Turn(this.fromBn, this.src, this.out);
}

class _TranslatorPageState extends State<TranslatorPage> {
  final _ctl = TextEditingController();
  final _stt = SpeechToText();
  final _tts = FlutterTts();
  bool bnToKo = true;
  bool listening = false;
  bool busy = false;
  bool liveOn = false;
  int level = 0;
  int mode = 1; // 0 Listening, 1 Conversation, 2 Text only
  String result = '';
  String pron = '';
  List<String> notes = [];
  final List<_Turn> history = [];
  bool modelReady = false;
  bool downloading = false;
  String modelStatus = 'ভাষার মডেল পরীক্ষা করা হচ্ছে…';
  int tab = 1; // 0 Text, 1 Live, 2 Camera, 3 Practice
  bool liveStarted = false;
  String voiceStatus = 'ভয়েস প্যাক পরীক্ষা করা হচ্ছে…';
  double packProgress = 0;
  bool packDownloading = false;
  String partialText = '';
  final _voice = OfflineVoice();
  VoiceSession? _session;

  @override
  void initState() {
    super.initState();
    _tts.awaitSpeakCompletion(true);
    _checkModels(auto: true);
    _ensurePacks();
  }

  @override
  void dispose() {
    liveOn = false;
    _session?.stop();
    _ctl.dispose();
    _stt.stop();
    _tts.stop();
    super.dispose();
  }

  Future<void> _checkModels({bool auto = false}) async {
    try {
      final m = OnDeviceTranslatorModelManager();
      final en = await m.isModelDownloaded(TranslateLanguage.english.bcpCode);
      final bn = await m.isModelDownloaded(TranslateLanguage.bengali.bcpCode);
      final ko = await m.isModelDownloaded(TranslateLanguage.korean.bcpCode);
      if (!mounted) return;
      setState(() {
        modelReady = en && bn && ko;
        modelStatus = modelReady
            ? 'ভাষার মডেল নামানো আছে। অফলাইন অনুবাদ চলবে।'
            : 'ভাষার মডেল নামানো নেই।';
      });
      if (auto && !modelReady) _downloadModels();
    } catch (_) {
      if (mounted) {
        setState(() => modelStatus =
            'অফলাইন অভিধান অনুবাদ চলছে।');
      }
    }
  }

  Future<bool> _downloadOne(
      OnDeviceTranslatorModelManager m, String code) async {
    for (var i = 0; i < 3; i++) {
      try {
        if (await m.downloadModel(code, isWifiRequired: false)) return true;
      } catch (_) {}
      try {
        await m.deleteModel(code);
      } catch (_) {}
      await Future.delayed(const Duration(seconds: 2));
    }
    return false;
  }

  Future<void> _downloadModels() async {
    if (downloading) return;
    setState(() {
      downloading = true;
      modelStatus = 'ভাষার মডেল নামানো হচ্ছে…';
    });
    try {
      // প্রথমে অনুবাদ চালিয়ে মডেল নামানোর চেষ্টা (Google-এর নিজস্ব পথ)
      for (final pair in [
        (TranslateLanguage.bengali, TranslateLanguage.korean),
        (TranslateLanguage.korean, TranslateLanguage.bengali),
      ]) {
        try {
          final tr = OnDeviceTranslator(
              sourceLanguage: pair.$1, targetLanguage: pair.$2);
          await tr.translateText('test');
          await tr.close();
        } catch (_) {}
      }
      final m = OnDeviceTranslatorModelManager();
      await _downloadOne(m, TranslateLanguage.english.bcpCode);
      await _downloadOne(m, TranslateLanguage.bengali.bcpCode);
      await _downloadOne(m, TranslateLanguage.korean.bcpCode);
      await _checkModels();
      if (mounted && !modelReady) {
        setState(() => modelStatus =
            'অফলাইন অভিধান অনুবাদ চলছে।');
      }
    } finally {
      if (mounted) setState(() => downloading = false);
    }
  }

  Future<String?> _mlkit(String text, bool fromBn) async {
    if (!modelReady) return null;
    try {
      final tr = OnDeviceTranslator(
        sourceLanguage:
            fromBn ? TranslateLanguage.bengali : TranslateLanguage.korean,
        targetLanguage:
            fromBn ? TranslateLanguage.korean : TranslateLanguage.bengali,
      );
      final out = await tr.translateText(text);
      await tr.close();
      return out.trim().isEmpty ? null : out.trim();
    } catch (_) {
      return null;
    }
  }

  Future<_Result> _runTranslate(String text, bool fromBn) async {
    final r = fromBn ? await _bnToKo(text, level) : await _koToBn(text);
    if (r.weak || r.text.trim().isEmpty) {
      final ml = await _mlkit(text, fromBn);
      if (ml != null) {
        r.text = ml;
        r.notes = ['অফলাইন মডেল অনুবাদ'];
        r.weak = false;
      } else {
        final on = await _online(text, fromBn);
        if (on != null && on.isNotEmpty) {
          r.text = on;
          r.notes = ['অনলাইন অনুবাদ'];
          r.weak = false;
        }
      }
    }
    if (r.text.trim().isEmpty) r.text = 'অনুবাদ করা যায়নি';
    return r;
  }

  Future<void> _speak(String text, bool korean) async {
    if (text.trim().isEmpty) return;
    await _tts.setLanguage(korean ? 'ko-KR' : 'bn-BD');
    await _tts.setSpeechRate(0.45);
    await _tts.speak(text);
  }

  Future<void> _translate() async {
    final text = _ctl.text.trim();
    if (text.isEmpty || busy) return;
    setState(() => busy = true);
    try {
      final r = await _runTranslate(text, bnToKo);
      setState(() {
        result = r.text;
        pron = bnToKo ? pronBnKo(r.text) : pronBnKo(text);
        notes = r.notes;
      });
      await _speak(r.text, bnToKo);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _listenOnce(bool fromBn, {bool offlineFirst = true}) async {
    final ok = await _stt.initialize(
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && mounted) {
            setState(() => listening = false);
          }
        },
        onError: (_) {
          if (!mounted) return;
          setState(() => listening = false);
          // অফলাইন ভয়েস প্যাক না থাকলে সাধারণভাবে আবার চেষ্টা
          if (offlineFirst) _listenOnce(fromBn, offlineFirst: false);
        });
    if (!ok) return;
    setState(() => listening = true);
    await _stt.listen(
      onDevice: offlineFirst,
      localeId: fromBn ? 'bn_BD' : 'ko_KR',
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 4),
      onResult: (res) async {
        if (!res.finalResult) return;
        setState(() => listening = false);
        final text = res.recognizedWords.trim();
        if (text.isEmpty) {
          if (liveOn && mode == 0) _listenOnce(fromBn);
          return;
        }
        setState(() => busy = true);
        final r = await _runTranslate(text, fromBn);
        if (!mounted) return;
        setState(() {
          history.add(_Turn(fromBn, text, r.text));
          busy = false;
        });
        await _speak(r.text, fromBn);
        if (liveOn && mode == 0 && mounted) _listenOnce(fromBn);
      },
    );
  }

  void _toggleLive() {
    if (liveOn) {
      setState(() => liveOn = false);
      _stt.stop();
      setState(() => listening = false);
    } else {
      setState(() => liveOn = true);
      _listenOnce(bnToKo);
    }
  }

  Future<void> _ensurePacks() async {
    if (packDownloading) return;
    if (await VoicePack.allReady()) {
      if (mounted) {
        setState(() => voiceStatus = 'ভয়েস প্যাক নামানো আছে। অফলাইন ভয়েস চলবে।');
      }
      return;
    }
    setState(() {
      packDownloading = true;
      voiceStatus = 'ভয়েস প্যাক নামানো হচ্ছে…';
    });
    final ok = await VoicePack.ensure((status, progress) {
      if (mounted) {
        setState(() {
          voiceStatus = status;
          packProgress = progress;
        });
      }
    });
    if (mounted) {
      setState(() {
        packDownloading = false;
        voiceStatus = ok
            ? 'ভয়েস প্যাক নামানো আছে। অফলাইন ভয়েস চলবে।'
            : 'ভয়েস প্যাক নামানো যায়নি। আবার চেষ্টা করুন।';
      });
    }
  }

  Future<void> _onHeard(String text, bool fromBn) async {
    if (!mounted || text.trim().isEmpty) return;
    setState(() {
      partialText = '';
      busy = true;
    });
    final r = await _runTranslate(text, fromBn);
    if (!mounted) return;
    setState(() {
      history.add(_Turn(fromBn, text, r.text));
      busy = false;
    });
    if (mode != 2) await _speak(r.text, fromBn);
  }

  Future<void> _startLive() async {
    setState(() {
      liveStarted = true;
      liveOn = true;
    });
    if (mode == 2) return;
    final session = await _voice.start(
      bnOnly: mode == 0 ? bnToKo : null,
      onText: _onHeard,
      onPartial: (partial, fromBn) {
        if (mounted) setState(() => partialText = partial);
      },
    );
    if (session != null) {
      _session = session;
      if (mounted) setState(() => listening = true);
    } else {
      // ভয়েস প্যাক না থাকলে ফোনের ভয়েস শোনা ব্যবহার হবে
      _listenOnce(bnToKo);
    }
  }

  Future<void> _stopLive() async {
    await _session?.stop();
    _session = null;
    _stt.stop();
    if (mounted) {
      setState(() {
        liveStarted = false;
        liveOn = false;
        listening = false;
        partialText = '';
      });
    }
  }

  void _openSettings() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('সেটিংস',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              const Text('কথার ধরন'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  _levelChip('সাধারণ', 0),
                  _levelChip('সম্মানসূচক', 1),
                  _levelChip('বন্ধুসুলভ', 2),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(Icons.download_outlined, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                      child: Text(modelStatus,
                          style: const TextStyle(fontSize: 13))),
                  if (!modelReady)
                    TextButton(
                      onPressed: downloading ? null : _downloadModels,
                      child: Text(downloading ? 'নামছে…' : 'নামান'),
                    ),
                ],
              ),
              Row(
                children: [
                  const Icon(Icons.mic_outlined, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                      child: Text(voiceStatus,
                          style: const TextStyle(fontSize: 13))),
                  TextButton(
                    onPressed: packDownloading ? null : _ensurePacks,
                    child: Text(packDownloading ? 'নামছে…' : 'নামান'),
                  ),
                ],
              ),
              if (packDownloading)
                LinearProgressIndicator(value: packProgress),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () async {
                  try {
                    await const MethodChannel('klearn/share')
                        .invokeMethod('openVoiceSettings');
                  } catch (_) {}
                },
                icon: const Icon(Icons.settings_voice),
                label: const Text('ফোনের ভয়েস সেটিংস'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const AnimatedBg(),
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: liveStarted && tab == 1
                      ? _activeLive()
                      : switch (tab) {
                          0 => _textTab(),
                          2 => _cameraTab(),
                          3 => _practiceTab(),
                          _ => _liveSetup(),
                        },
                ),
                if (!(liveStarted && tab == 1)) _tabBar(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(String title, {bool backToSetup = false}) {
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: backToSetup ? _stopLive : () => Navigator.pop(context),
        ),
        Expanded(
          child: Text(title,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        ),
        IconButton(
          icon: const Icon(Icons.tune),
          onPressed: _openSettings,
        ),
      ],
    );
  }

  Widget _langRow({bool withLabels = false}) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _langPill(bnToKo ? 'Bengali' : 'Korean')),
            IconButton(
              icon: const Icon(Icons.swap_horiz),
              onPressed: () => setState(() => bnToKo = !bnToKo),
            ),
            Expanded(child: _langPill(bnToKo ? 'Korean' : 'Bengali')),
          ],
        ),
        if (withLabels)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Expanded(
                    child: Text('Their language',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12))),
                SizedBox(width: 48),
                Expanded(
                    child: Text('Your language',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12))),
              ],
            ),
          ),
      ],
    );
  }

  Widget _textTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      children: [
        _header('Translate text'),
        const SizedBox(height: 12),
        const Text('Translate text',
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            onPressed: () async {
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              if (data?.text != null) {
                setState(() => _ctl.text = data!.text!);
              }
            },
            icon: const Icon(Icons.content_paste),
            label: const Text('Paste'),
          ),
        ),
        const SizedBox(height: 12),
        _textInputCard(),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16)),
            onPressed: busy ? null : _translate,
            child: Text(busy ? 'অপেক্ষা করুন…' : 'অনুবাদ করুন'),
          ),
        ),
        if (result.isNotEmpty) ...[
          const SizedBox(height: 10),
          _resultCard(),
        ],
        const SizedBox(height: 16),
        _langRow(),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _roundBtn(Icons.forum_outlined, 'Live translate',
                () => setState(() => tab = 1)),
            _roundBtn(Icons.camera_alt_outlined, 'Camera',
                () => setState(() => tab = 2)),
            _roundBtn(Icons.school_outlined, 'Practice',
                () => setState(() => tab = 3)),
            Material(
              color: const Color(0xFF1A73E8),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => _listenOnce(bnToKo),
                child: const Padding(
                  padding: EdgeInsets.all(22),
                  child: Icon(Icons.mic, size: 34, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
        if (listening)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('শোনা হচ্ছে…', textAlign: TextAlign.center),
          ),
      ],
    );
  }

  Widget _roundBtn(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Color(0xFFD3E3FD),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: const Color(0xFF0B57D0)),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _liveSetup() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      children: [
        _header('Live translate'),
        const SizedBox(height: 8),
        _langRow(withLabels: true),
        const SizedBox(height: 14),
        Container(
          height: 170,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [Color(0xFFD3E3FD), Color(0xFFE8F0FE)]),
            borderRadius: BorderRadius.circular(24),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Icon(Icons.person, size: 90, color: Color(0xFF1A73E8)),
              Icon(Icons.phone_android, size: 70, color: Color(0xFF0B57D0)),
              Icon(Icons.person, size: 90, color: Color(0xFFF9AB00)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _modeRow(0, Icons.headphones, 'Listening',
            'Connect headphones to hear real-time translations'),
        _modeRow(1, Icons.forum_outlined, 'Conversation',
            'Take turns speaking. Translations will play out loud.'),
        _modeRow(2, Icons.text_fields, 'Text only',
            'Read translations on your phone.'),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1A73E8),
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28)),
            ),
            icon: const Icon(Icons.mic),
            label: const Text('Start', style: TextStyle(fontSize: 18)),
            onPressed: _startLive,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Icon(Icons.mic_outlined, size: 18),
            const SizedBox(width: 6),
            Expanded(
                child: Text(voiceStatus,
                    style: const TextStyle(fontSize: 12))),
            if (packDownloading)
              SizedBox(
                width: 90,
                child: LinearProgressIndicator(value: packProgress),
              ),
          ],
        ),
      ],
    );
  }

  Widget _modeRow(int value, IconData icon, String title, String subtitle) {
    final selected = mode == value;
    return InkWell(
      onTap: () => setState(() => mode = value),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFD3E3FD)
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(icon, color: selected ? const Color(0xFF0B57D0) : null),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                  Text(subtitle, style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check, color: Color(0xFF0B57D0)),
          ],
        ),
      ),
    );
  }

  Widget _activeLive() {
    final modeLabel =
        mode == 0 ? 'Listening' : mode == 1 ? 'Conversation' : 'Text only';
    return Column(
      children: [
        _header('Live translate', backToSetup: true),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _langRow(),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            children: [
              if (mode == 2) ...[
                _textInputCard(),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: busy ? null : _translate,
                    child: Text(busy ? 'অপেক্ষা করুন…' : 'অনুবাদ করুন'),
                  ),
                ),
                if (result.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _resultCard(),
                ],
              ] else ...[
                _historyList(),
                if (partialText.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(partialText,
                        style: const TextStyle(
                            fontSize: 18, fontStyle: FontStyle.italic)),
                  ),
                if (history.isEmpty && partialText.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: Text('Tap mic to start',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 18)),
                  ),
              ],
            ],
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
                colors: [Color(0xFFD3E3FD), Color(0xFFE8F0FE)]),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                listening ? 'Listening...' : 'Tap mic to start',
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.forum_outlined,
                              color: Color(0xFF0B57D0)),
                          const SizedBox(width: 8),
                          Text(modeLabel,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Material(
                    color: const Color(0xFFD93025),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _stopLive,
                      child: const Padding(
                        padding: EdgeInsets.all(18),
                        child:
                            Icon(Icons.pause, size: 30, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cameraTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      children: [
        _header('Camera'),
        const SizedBox(height: 24),
        const Icon(Icons.camera_alt_outlined, size: 80),
        const SizedBox(height: 12),
        const Text(
          'কোরিয়ান লেখার ছবি তুলুন বা বেছে নিন। লেখা পড়ে বাংলা অনুবাদ করা হবে।',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _cameraTranslate,
          icon: const Icon(Icons.camera_alt),
          label: const Text('ছবি বেছে নিন'),
        ),
        if (result.isNotEmpty) ...[
          const SizedBox(height: 12),
          _resultCard(),
        ],
      ],
    );
  }

  Future<void> _cameraTranslate() async {
    setState(() => busy = true);
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(source: ImageSource.gallery);
      if (file == null) return;
      final recognizer =
          TextRecognizer(script: TextRecognitionScript.korean);
      final recognized =
          await recognizer.processImage(InputImage.fromFilePath(file.path));
      await recognizer.close();
      final text = recognized.text.trim();
      if (text.isEmpty) return;
      final r = await _runTranslate(text, false);
      if (!mounted) return;
      setState(() {
        result = r.text;
        pron = pronBnKo(text);
        notes = r.notes;
      });
      await _speak(r.text, false);
    } catch (_) {
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _practiceTab() {
    final entries = _phrasesBnKo.entries.toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      children: [
        _header('Practice'),
        const SizedBox(height: 8),
        for (final e in entries)
          Card(
            child: ListTile(
              title: Text(e.key),
              subtitle: Text('${e.value}\n${pronBnKo(e.value)}'),
              trailing: IconButton(
                icon: const Icon(Icons.volume_up),
                onPressed: () => _speak(e.value, true),
              ),
            ),
          ),
      ],
    );
  }

  Widget _tabBar() {
    Widget item(int value, IconData icon, String label) {
      final selected = tab == value;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => setState(() => tab = value),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFFD3E3FD) : Colors.transparent,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon,
                    color: selected ? const Color(0xFF0B57D0) : null),
                Text(label, style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          item(0, Icons.text_fields, 'Text'),
          item(1, Icons.graphic_eq, 'Live'),
          item(2, Icons.camera_alt_outlined, 'Camera'),
          item(3, Icons.school_outlined, 'Practice'),
        ],
      ),
    );
  }

  Widget _textInputCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: TextField(
          controller: _ctl,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: bnToKo ? 'বাংলা লিখুন' : '한국어를 쓰세요',
            border: InputBorder.none,
          ),
        ),
      ),
    );
  }

  Widget _resultCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(result,
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.bold)),
                ),
                IconButton(
                  icon: const Icon(Icons.volume_up),
                  onPressed: () => _speak(result, bnToKo),
                ),
              ],
            ),
            if (pron.isNotEmpty) Text(pron),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final n in notes) Text('• $n'),
            ],
          ],
        ),
      ),
    );
  }

  Widget _langPill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Text(label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
    );
  }

  Widget _historyList() {
    if (history.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (final t in history.reversed)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.fromBn ? 'বাংলা → কোরিয়ান' : 'কোরিয়ান → বাংলা',
                      style: const TextStyle(fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(t.src),
                  const Divider(),
                  Row(
                    children: [
                      Expanded(
                        child: Text(t.out,
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.volume_up),
                        onPressed: () => _speak(t.out, t.fromBn),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _levelChip(String label, int value) {
    return ChoiceChip(
      label: Text(label),
      selected: level == value,
      onSelected: (_) => setState(() => level = value),
    );
  }
}
