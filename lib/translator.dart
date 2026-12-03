
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'settings.dart';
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
  _Turn(this.src, this.out, this.fromBn, this.ts);
  final String src;
  final String out;
  final bool fromBn;
  final int ts;
  Map<String, dynamic> toJson() =>
      {'s': src, 'o': out, 'b': fromBn ? 1 : 0, 't': ts};
  factory _Turn.fromJson(Map<String, dynamic> j) => _Turn(
      j['s'] as String? ?? '',
      j['o'] as String? ?? '',
      (j['b'] as int? ?? 1) == 1,
      j['t'] as int? ?? 0);
}

class _TranslatorPageState extends State<TranslatorPage> {
  final _ctl = TextEditingController();
  final _stt = SpeechToText();
  final _tts = FlutterTts();

  bool bnToKo = true;
  int mode = 0; // 0 Text, 1 Conversation, 2 Live Listening
  int level = 0; // 0 সাধারণ, 1 সম্মানসূচক, 2 বন্ধুসুলভ
  bool autoSpeak = true;
  double speed = 0.45;
  double textSize = 22;
  bool listening = false;
  bool liveOn = false;
  bool busy = false;
  bool speaking = false;
  String status = '';
  String result = '';
  String pron = '';
  String lastSrc = '';
  List<String> notes = [];
  final List<_Turn> history = [];
  final List<_Turn> favorites = [];

  @override
  void initState() {
    super.initState();
    _tts.awaitSpeakCompletion(true);
    _tts.setCompletionHandler(() {
      if (mounted) setState(() => speaking = false);
    });
    _loadAll();
  }

  @override
  void dispose() {
    liveOn = false;
    _stt.stop();
    _tts.stop();
    _ctl.dispose();
    super.dispose();
  }

  Future<String?> _get(String k) async {
    try {
      final db = await Db.get();
      await db.execute(
          'CREATE TABLE IF NOT EXISTS settings(k TEXT PRIMARY KEY, v TEXT NOT NULL)');
      final rows =
          await db.query('settings', where: 'k = ?', whereArgs: [k]);
      if (rows.isEmpty) return null;
      return rows.first['v'] as String;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadAll() async {
    final dir = await _get('trdir');
    final lvl = await _get('trlevel');
    final asp = await _get('trautospeak');
    final spd = await _get('trspeed');
    final tsz = await _get('trtextsize');
    final hist = await _get('trhist');
    final fav = await _get('trfav');
    if (!mounted) return;
    setState(() {
      bnToKo = dir != 'ko';
      level = int.tryParse(lvl ?? '') ?? 0;
      autoSpeak = asp != '0';
      speed = double.tryParse(spd ?? '') ?? 0.45;
      textSize = double.tryParse(tsz ?? '') ?? 22;
      history
        ..clear()
        ..addAll(_decodeTurns(hist));
      favorites
        ..clear()
        ..addAll(_decodeTurns(fav));
    });
  }

  List<_Turn> _decodeTurns(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => _Turn.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveTurns() async {
    await AppSettings.save(
        'trhist', jsonEncode(history.map((t) => t.toJson()).toList()));
    await AppSettings.save(
        'trfav', jsonEncode(favorites.map((t) => t.toJson()).toList()));
  }

  Future<void> _speak(String text, bool korean) async {
    if (text.trim().isEmpty) return;
    setState(() => speaking = true);
    await _tts.setLanguage(korean ? 'ko-KR' : 'bn-BD');
    await _tts.setSpeechRate(speed);
    await _tts.speak(text);
    if (mounted) setState(() => speaking = false);
  }

  Future<void> _translateText(String text, bool fromBn) async {
    final clean = text.trim();
    if (clean.isEmpty || busy) return;
    setState(() {
      busy = true;
      status = 'অনুবাদ করা হচ্ছে…';
    });
    try {
      var r = fromBn ? await _bnToKo(clean, level) : await _koToBn(clean);
      if (r.weak || r.text.trim().isEmpty) {
        final on = await _online(clean, fromBn);
        if (on != null && on.isNotEmpty) {
          r.text = on;
          r.notes = ['অনলাইন অনুবাদ'];
          r.weak = false;
        }
      }
      if (r.text.trim().isEmpty) r.text = 'অনুবাদ করা যায়নি';
      if (!mounted) return;
      setState(() {
        result = r.text;
        pron = fromBn ? pronBnKo(r.text) : pronBnKo(clean);
        notes = r.notes;
        lastSrc = clean;
        status = '';
        history.insert(
            0, _Turn(clean, r.text, fromBn, DateTime.now().millisecondsSinceEpoch));
        if (history.length > 100) history.removeLast();
      });
      await _saveTurns();
      if (autoSpeak) await _speak(r.text, fromBn);
    } catch (_) {
      if (mounted) setState(() => status = 'অনুবাদ করা যায়নি, আবার চেষ্টা করুন');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _listen(bool fromBn,
      {bool offlineFirst = true, bool continuous = false}) async {
    final ok = await _stt.initialize(
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') && mounted) {
          setState(() {
            listening = false;
            if (status == 'শোনা হচ্ছে…') status = '';
          });
        }
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => listening = false);
        if (offlineFirst) {
          _listen(fromBn, offlineFirst: false, continuous: continuous);
        } else {
          setState(() => status = 'শোনা যায়নি, মাইক অনুমতি দেখুন');
        }
      },
    );
    if (!ok) {
      if (mounted) setState(() => status = 'মাইক অনুমতি দরকার');
      return;
    }
    setState(() {
      listening = true;
      status = 'শোনা হচ্ছে…';
    });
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
          if (continuous && liveOn && mounted) {
            _listen(fromBn, continuous: true);
          }
          return;
        }
        setState(() => _ctl.text = text);
        await _translateText(text, fromBn);
        if (continuous && liveOn && mounted) {
          _listen(fromBn, continuous: true);
        }
      },
    );
  }

  void _toggleLive() {
    if (liveOn) {
      setState(() {
        liveOn = false;
        listening = false;
        status = '';
      });
      _stt.stop();
    } else {
      setState(() => liveOn = true);
      _listen(bnToKo, continuous: true);
    }
  }

  bool get _isFav =>
      favorites.any((t) => t.src == lastSrc && t.out == result);

  Future<void> _toggleFav() async {
    if (result.isEmpty) return;
    setState(() {
      if (_isFav) {
        favorites.removeWhere((t) => t.src == lastSrc && t.out == result);
      } else {
        favorites.insert(
            0,
            _Turn(lastSrc, result, bnToKo,
                DateTime.now().millisecondsSinceEpoch));
      }
    });
    await _saveTurns();
  }

  Future<void> _share() async {
    if (result.isEmpty) return;
    try {
      await const MethodChannel('klearn/share').invokeMethod('shareText',
          {'text': '$lastSrc\n$result'});
    } catch (_) {}
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _TranslatorSettingsPage(
          history: history,
          favorites: favorites,
          level: level,
          autoSpeak: autoSpeak,
          speed: speed,
          textSize: textSize,
          bnToKo: bnToKo,
          onLevel: (v) async {
            setState(() => level = v);
            await AppSettings.save('trlevel', '$v');
          },
          onAutoSpeak: (v) async {
            setState(() => autoSpeak = v);
            await AppSettings.save('trautospeak', v ? '1' : '0');
          },
          onSpeed: (v) async {
            setState(() => speed = v);
            await AppSettings.save('trspeed', '$v');
          },
          onTextSize: (v) async {
            setState(() => textSize = v);
            await AppSettings.save('trtextsize', '$v');
          },
          onDefaultDir: (v) async {
            setState(() => bnToKo = v);
            await AppSettings.save('trdir', v ? 'bn' : 'ko');
          },
          onClearHistory: () async {
            setState(() => history.clear());
            await _saveTurns();
          },
          onPick: (t) {
            setState(() {
              _ctl.text = t.src;
              result = t.out;
              lastSrc = t.src;
              bnToKo = t.fromBn;
              pron = t.fromBn ? pronBnKo(t.out) : pronBnKo(t.src);
            });
          },
          onSpeak: _speak,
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
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const Expanded(
                      child: Text('Translator',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.settings),
                      onPressed: _openSettings,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: _langCard(bnToKo ? 'Bengali' : 'Korean')),
                    IconButton(
                      icon: const Icon(Icons.swap_horiz),
                      onPressed: () async {
                        setState(() => bnToKo = !bnToKo);
                        await AppSettings.save('trdir', bnToKo ? 'bn' : 'ko');
                      },
                    ),
                    Expanded(child: _langCard(bnToKo ? 'Korean' : 'Bengali')),
                  ],
                ),
                const SizedBox(height: 12),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(
                        value: 0,
                        icon: Icon(Icons.text_fields),
                        label: Text('Text')),
                    ButtonSegment(
                        value: 1,
                        icon: Icon(Icons.forum_outlined),
                        label: Text('Conversation')),
                    ButtonSegment(
                        value: 2,
                        icon: Icon(Icons.hearing),
                        label: Text('Live')),
                  ],
                  selected: {mode},
                  onSelectionChanged: (v) {
                    _stt.stop();
                    setState(() {
                      mode = v.first;
                      liveOn = false;
                      listening = false;
                    });
                  },
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _ctl,
                            maxLines: 4,
                            decoration: InputDecoration(
                              hintText:
                                  bnToKo ? 'বাংলা লিখুন' : '한국어를 쓰세요',
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () => setState(() {
                            _ctl.clear();
                            result = '';
                            pron = '';
                            notes = [];
                            lastSrc = '';
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (mode == 0) ...[
                  Row(
                    children: [
                      Material(
                        color: listening
                            ? Theme.of(context).colorScheme.error
                            : const Color(0xFF1A73E8),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () =>
                              listening ? _stt.stop() : _listen(bnToKo),
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Icon(listening ? Icons.stop : Icons.mic,
                                size: 30, color: Colors.white),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 18)),
                          onPressed:
                              busy ? null : () => _translateText(_ctl.text, bnToKo),
                          child: Text(busy ? 'অপেক্ষা করুন…' : 'অনুবাদ করুন'),
                        ),
                      ),
                    ],
                  ),
                ],
                if (mode == 1)
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 18)),
                          icon: const Icon(Icons.mic),
                          label: const Text('বাংলা বলুন'),
                          onPressed: listening ? null : () => _listen(true),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 18)),
                          icon: const Icon(Icons.mic),
                          label: const Text('한국어 말하기'),
                          onPressed: listening ? null : () => _listen(false),
                        ),
                      ),
                    ],
                  ),
                if (mode == 2)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            liveOn ? const Color(0xFFD93025) : const Color(0xFF1A73E8),
                        padding: const EdgeInsets.symmetric(vertical: 18),
                      ),
                      icon: Icon(liveOn ? Icons.pause : Icons.mic),
                      label: Text(liveOn ? 'Stop' : 'Start Listening'),
                      onPressed: _toggleLive,
                    ),
                  ),
                if (status.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (busy || listening)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        if (busy || listening) const SizedBox(width: 8),
                        Text(status),
                      ],
                    ),
                  ),
                if (result.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _resultCard(),
                ],
                if (mode != 0 && history.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text('কথোপকথন',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  for (final t in history.take(10))
                    Card(
                      child: ListTile(
                        title: Text(t.src),
                        subtitle: Text(t.out),
                        trailing: IconButton(
                          icon: const Icon(Icons.volume_up),
                          onPressed: () => _speak(t.out, t.fromBn),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _langCard(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
    );
  }

  Widget _resultCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(result,
                style: TextStyle(
                    fontSize: textSize, fontWeight: FontWeight.bold)),
            if (pron.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(pron),
            ],
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final n in notes) Text('• $n'),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.volume_up),
                  tooltip: 'শুনুন',
                  onPressed: () => _speak(result, bnToKo),
                ),
                IconButton(
                  icon: const Icon(Icons.pause),
                  tooltip: 'থামান',
                  onPressed: speaking
                      ? () async {
                          await _tts.pause();
                          if (mounted) setState(() => speaking = false);
                        }
                      : null,
                ),
                IconButton(
                  icon: const Icon(Icons.replay),
                  tooltip: 'আবার শুনুন',
                  onPressed: () => _speak(result, bnToKo),
                ),
                IconButton(
                  icon: const Icon(Icons.copy),
                  tooltip: 'কপি',
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: result)),
                ),
                IconButton(
                  icon: const Icon(Icons.edit),
                  tooltip: 'সম্পাদনা',
                  onPressed: () => setState(() => _ctl.text = lastSrc),
                ),
                IconButton(
                  icon: const Icon(Icons.share),
                  tooltip: 'শেয়ার',
                  onPressed: _share,
                ),
                IconButton(
                  icon: Icon(_isFav ? Icons.star : Icons.star_border),
                  tooltip: 'সংরক্ষণ',
                  onPressed: _toggleFav,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TranslatorSettingsPage extends StatelessWidget {
  const _TranslatorSettingsPage({
    required this.history,
    required this.favorites,
    required this.level,
    required this.autoSpeak,
    required this.speed,
    required this.textSize,
    required this.bnToKo,
    required this.onLevel,
    required this.onAutoSpeak,
    required this.onSpeed,
    required this.onTextSize,
    required this.onDefaultDir,
    required this.onClearHistory,
    required this.onPick,
    required this.onSpeak,
  });

  final List<_Turn> history;
  final List<_Turn> favorites;
  final int level;
  final bool autoSpeak;
  final double speed;
  final double textSize;
  final bool bnToKo;
  final ValueChanged<int> onLevel;
  final ValueChanged<bool> onAutoSpeak;
  final ValueChanged<double> onSpeed;
  final ValueChanged<double> onTextSize;
  final ValueChanged<bool> onDefaultDir;
  final VoidCallback onClearHistory;
  final ValueChanged<_Turn> onPick;
  final Future<void> Function(String, bool) onSpeak;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Translator Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Translation Settings',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('কথার ধরন (Speech Level)'),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                  label: const Text('সাধারণ'),
                  selected: level == 0,
                  onSelected: (_) => onLevel(0)),
              ChoiceChip(
                  label: const Text('সম্মানসূচক'),
                  selected: level == 1,
                  onSelected: (_) => onLevel(1)),
              ChoiceChip(
                  label: const Text('বন্ধুসুলভ'),
                  selected: level == 2,
                  onSelected: (_) => onLevel(2)),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Default Language'),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('বাংলা → 한국어')),
              ButtonSegment(value: false, label: Text('한국어 → বাংলা')),
            ],
            selected: {bnToKo},
            onSelectionChanged: (v) => onDefaultDir(v.first),
          ),
          const SizedBox(height: 20),
          const Text('Voice Settings',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          SwitchListTile(
            title: const Text('Auto Speak'),
            subtitle: const Text('অনুবাদের পর নিজে থেকে শোনাবে'),
            value: autoSpeak,
            onChanged: onAutoSpeak,
          ),
          const Text('Speaking Speed'),
          Slider(
            value: speed,
            min: 0.2,
            max: 0.9,
            divisions: 7,
            label: speed.toStringAsFixed(2),
            onChanged: onSpeed,
          ),
          ListTile(
            leading: const Icon(Icons.mic),
            title: const Text('Microphone Permission'),
            subtitle: const Text('ফোনের সেটিংসে মাইক অনুমতি দেখুন'),
            onTap: () async {
              try {
                await const MethodChannel('klearn/share')
                    .invokeMethod('openAppSettings');
              } catch (_) {}
            },
          ),
          const SizedBox(height: 12),
          const Text('Text Size'),
          Slider(
            value: textSize,
            min: 16,
            max: 30,
            divisions: 7,
            label: textSize.round().toString(),
            onChanged: onTextSize,
          ),
          const ListTile(
            leading: Icon(Icons.cloud_off_outlined),
            title: Text('Offline Availability'),
            subtitle: Text(
                'লেখা অনুবাদ অফলাইনে অ্যাপের অভিধান দিয়ে চলবে। ভয়েস শোনা ফোনের ভয়েস সেবা ব্যবহার করে।'),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(
                child: Text('Translation History',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              ),
              TextButton(
                onPressed: history.isEmpty ? null : onClearHistory,
                child: const Text('Clear History'),
              ),
            ],
          ),
          if (history.isEmpty)
            const Text('এখনো কোনো অনুবাদ নেই।')
          else
            for (final t in history)
              ListTile(
                title: Text(t.src),
                subtitle: Text(t.out),
                trailing: IconButton(
                  icon: const Icon(Icons.volume_up),
                  onPressed: () => onSpeak(t.out, t.fromBn),
                ),
                onTap: () {
                  onPick(t);
                  Navigator.pop(context);
                },
              ),
          const SizedBox(height: 20),
          const Text('Saved / Favorite Translations',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          if (favorites.isEmpty)
            const Text('সংরক্ষিত অনুবাদ নেই। ফলাফলের তারকা বাটনে সংরক্ষণ করুন।')
          else
            for (final t in favorites)
              ListTile(
                leading: const Icon(Icons.star),
                title: Text(t.src),
                subtitle: Text(t.out),
                trailing: IconButton(
                  icon: const Icon(Icons.volume_up),
                  onPressed: () => onSpeak(t.out, t.fromBn),
                ),
                onTap: () {
                  onPick(t);
                  Navigator.pop(context);
                },
              ),
        ],
      ),
    );
  }
}
