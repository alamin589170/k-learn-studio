
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'settings.dart';
import 'style.dart';
import 'ui.dart';
import 'offline_voice.dart';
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
  'আমি ভাত খাই': '저는 밥을 먹어요',
  'আমি এখন ভাত খাই': '저는 지금 밥을 먹어요',
  'আমি কোরিয়ান ভাষা অধ্যয়ন করছি': '저는 한국어를 공부하고 있어요',
  'আমি কোরিয়ান ভাষা পড়ছি': '저는 한국어를 공부하고 있어요',
  'আমি কোরিয়ান বলতে পারি না': '저는 한국어를 할 수 없어요',
  'আমি কাজ করছি': '저는 일하고 있어요',
  'আমি স্কুলে যাই': '저는 학교에 가요',
  'আমি বাড়ি যাচ্ছি': '저는 집에 가고 있어요',
  'বাড়িতে যেতে চাই': '집에 가고 싶어요',
  'আমি বাড়িতে যেতে চাই': '저는 집에 가고 싶어요',
  'আপনি কেমন আছেন': '잘 지내세요?',
  'আমি এখন কাজে যাচ্ছি': '저는 지금 일하러 가요',
  'আমি কাল কাজে যাব': '저는 내일 일하러 가요',
  'আমি গতকাল কাজ করেছি': '저는 어제 일했어요',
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

const _bnInfMap = {
  'যেতে': 'যাওয়া', 'খেতে': 'খাওয়া', 'পড়তে': 'পড়া', 'করতে': 'করা',
  'দেখতে': 'দেখা', 'আসতে': 'আসা', 'থাকতে': 'থাকা', 'হতে': 'হওয়া',
  'দিতে': 'দেওয়া', 'নিতে': 'নেওয়া', 'জানতে': 'জানা', 'বুঝতে': 'বোঝা',
  'শিখতে': 'শেখা', 'কিনতে': 'কেনা', 'লিখতে': 'লেখা', 'শুনতে': 'শোনা',
  'ঘুমাতে': 'ঘুমানো', 'খেলতে': 'খেলা', 'বলতে': 'বলা', 'চাইতে': 'চাওয়া',
  'পেতে': 'পাওয়া', 'বসতে': 'বসা', 'উঠতে': 'ওঠা', 'দাঁড়াতে': 'দাঁড়ানো',
  'হাঁটতে': 'হাঁটা', 'দৌড়াতে': 'দৌড়ানো', 'গাইতে': 'গাওয়া',
  'থামতে': 'থামা', 'হাসতে': 'হাসা', 'কাঁদতে': 'কাঁদা', 'ধরতে': 'ধরা',
  'ছাড়তে': 'ছাড়া', 'রাখতে': 'রাখা', 'নামতে': 'নামা', 'ঢুকতে': 'ঢোকা',
  'বানাতে': 'বানানো', 'চালাতে': 'চালানো', 'পড়াতে': 'পড়ানো',
  'শেখাতে': 'শেখানো', 'রাঁধতে': 'রান্না করা', 
  'বেচতে': 'বেচা', 'দৌড়তে': 'দৌড়ানো', 'ফিরতে': 'ফেরা',
  'মরতে': 'মরা', 'বাঁচতে': 'বাঁচা', 'তুলতে': 'তোলা',
};

List<String> _bnVerbCandidates(String t) {
  final out = <String>{t};
  final inf = _bnInfMap[t];
  if (inf != null) out.add(inf);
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
  bool verbFound = false;
}

Future<bool> _isVerbKo(String ko) async {
  final rows = await Db.search(ko);
  return rows.any((w) => w.ko == ko && w.ko.endsWith('다'));
}

Future<_Result> _bnToKo(String input, int level) async {
  final clauses = input
      .split(RegExp(r'[,।]'))
      .map((c) => c.trim())
      .where((c) => c.isNotEmpty)
      .toList();
  if (clauses.length > 1) {
    final r = _Result();
    final outs = <String>[];
    for (final c in clauses) {
      final one = await _bnToKoOne(c, level);
      if (one.text.isNotEmpty) outs.add(one.text.replaceAll(RegExp(r'[.?!]+$'), ''));
      r.weak = r.weak || one.weak;
      r.verbFound = r.verbFound || one.verbFound;
      r.notes.addAll(one.notes);
    }
    r.text = outs.isEmpty ? '' : '${outs.join('. ')}.';
    return r;
  }
  return _bnToKoOne(input, level);
}

Future<_Result> _bnToKoOne(String input, int level) async {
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
  var unresolved = 0;
  const skip = {
    'না', 'কি', 'কী', 'চাই', 'চায়', 'চান', 'পারি', 'পারে', 'পারেন',
    'পারবো', 'হবে', 'দরকার', 'লাগবে', 'ইচ্ছা', 'আছে', 'ছিল', 'করে',
  };
  for (var i = 0; i < tokens.length; i++) {
    final t = tokens[i];
    // দুই/তিন শব্দের নামবাচক পদ একসাথে: কোরিয়ান ভাষা -> 한국어
    if (i + 1 < tokens.length) {
      String? pn;
      var used = 0;
      if (i + 2 < tokens.length) {
        pn = await _findNounKo('${tokens[i]} ${tokens[i + 1]} ${tokens[i + 2]}');
        if (pn != null) used = 2;
      }
      if (pn == null) {
        pn = await _findNounKo('${tokens[i]} ${tokens[i + 1]}');
        if (pn != null) used = 1;
      }
      if (pn != null) {
        parts.add('$pn${_objParticle(pn)}');
        i += used;
        continue;
      }
    }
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
      unresolved++;
    }
  }
  // 공부 + 하다 -> 공부하다: নামবাচক পদের সঙ্গে 하다 মিলিয়ে এক ক্রিয়া
  if (verbKo == '하다') {
    for (var j = 0; j < parts.length; j++) {
      final part = parts[j];
      String? base;
      if (part.endsWith('을') || part.endsWith('를')) {
        base = part.substring(0, part.length - 1);
      }
      if (base != null && await _isVerbKo('$base하다')) {
        parts.removeAt(j);
        verbKo = '$base하다';
        break;
      }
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
  r.verbFound = true;
  r.weak = unresolved >= 2;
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

// ── কোরিয়ান → বাংলা: স্বাভাবিক বাক্য গঠন ──
// person: 0 আমি, 1 আপনি, 2 সে, 3 আমরা, 4 তুমি
String _bnStemOf(String bn) {
  const special = {
    'যাওয়া': 'যা', 'খাওয়া': 'খা', 'আসা': 'আস', 'হওয়া': 'হ',
    'দেওয়া': 'দি', 'নেওয়া': 'নি', 'বোঝা': 'বুঝ', 'শেখা': 'শিখ',
    'কেনা': 'কিন', 'লেখা': 'লিখ', 'শোনা': 'শুন', 'চাওয়া': 'চা',
    'পাওয়া': 'পা', 'ওঠা': 'উঠ', 'ফেরা': 'ফির', 'তোলা': 'তুল',
    'ঢোকা': 'ঢুক', 'ঘুমানো': 'ঘুমা', 'দাঁড়ানো': 'দাঁড়া',
    'দৌড়ানো': 'দৌড়া', 'গাওয়া': 'গা', 'বানানো': 'বানা',
    'চালানো': 'চালা', 'পড়ানো': 'পড়া', 'শেখানো': 'শেখা',
  };
  final sp = special[bn];
  if (sp != null) return sp;
  var b = bn;
  if (b.endsWith('ওয়া')) b = b.substring(0, b.length - 3);
  else if (b.endsWith('য়া')) b = b.substring(0, b.length - 2);
  else if (b.endsWith('ানো')) b = b.substring(0, b.length - 2);
  else if (b.endsWith('া')) b = b.substring(0, b.length - 1);
  return b;
}

bool _bnAStem(String st) => st.endsWith('া') || st == 'হ';

String _bnPres(String bn, int person) {
  final st = _bnStemOf(bn);
  if (_bnAStem(st)) {
    return switch (person) { 1 => '$stন', 2 => '$stয়', 4 => '$stও', _ => '$stই' };
  }
  return switch (person) { 1 => '$stএন', 2 => '$stএ', 4 => '$stও', _ => '$stি' };
}

String _bnPast(String bn, int person) {
  const special = {'যাওয়া': 'গে', 'আসা': 'এ', 'খাওয়া': 'খে', 'হওয়া': 'হ'};
  final st = special[bn] ?? _bnStemOf(bn);
  final base = _bnAStem(st) || st == 'গে' || st == 'এ' ? '${st}ল' : '$stল';
  return switch (person) { 1 => '$baseেন', 2 => '$baseো', 4 => '$baseে', _ => '$baseাম' };
}

String _bnProg(String bn, int person) {
  final st = _bnStemOf(bn);
  final base = _bnAStem(st) ? '$stচ্ছ' : '$stছ';
  return switch (person) { 1 => '$baseেন', 2 => '$baseে', 4 => '$baseো', _ => '$baseি' };
}

String _bnFut(String bn, int person) {
  final st = _bnStemOf(bn);
  final base = st == 'হ' ? 'হ' : st;
  return switch (person) { 1 => '$baseবেন', 2 => '$baseবে', 4 => '$baseবে', _ => '$baseব' };
}

String _bnInf(String bn) {
  for (final e in _bnInfMap.entries) {
    if (e.value == bn) return e.key;
  }
  final st = _bnStemOf(bn);
  return _bnAStem(st) ? '$stতে' : '$stতে';
}

String _bnLoc(String noun) {
  if (noun.endsWith('ি') || noun.endsWith('ী')) return '$nounতে';
  if (noun.endsWith('া')) return '$nounয়';
  return '$nounএ';
}

String? _koStemDict(String stem) {
  const special = {
    '들': '듣다', '도와': '돕다', '몰라': '모르다', '걸어': '걷다',
    '지어': '짓다', '나아': '낫다', '빨라': '빠르다', '불러': '부르다',
    '골라': '고르다', '눌러': '누르다', '올라': '오르다', '내려': '내리다',
    '갔': '가다', '왔': '오다', '했': '하다', '봤': '보다', '잤': '자다',
    '샀': '사다', '썼': '쓰다', '탔': '타다', '마셨': '마시다',
    '가': '가다', '오': '오다', '보': '보다', '하': '하다', '자': '자다',
    '사': '사다', '타': '타다', '마셔': '마시다', '배워': '배우다',
    '들어': '듣다', '써': '쓰다', '공부해': '공부하다', '공부했': '공부하다',
    '일해': '일하다', '일했': '일하다', '운동해': '운동하다',
  };
  if (special.containsKey(stem)) return special[stem];
  if (stem.endsWith('했')) return '${stem.substring(0, stem.length - 1)}하다';
  if (stem.endsWith('해')) return '${stem.substring(0, stem.length - 1)}하다';
  if (stem.endsWith('었')) return '${stem.substring(0, stem.length - 1)}다';
  if (stem.endsWith('았')) return '${stem.substring(0, stem.length - 1)}다';
  if (stem.endsWith('였')) return '${stem.substring(0, stem.length - 1)}다';
  return '$stem다';
}

Future<String?> _bnOfKoVerb(String stem) async {
  final dict = _koStemDict(stem);
  if (dict == null) return null;
  final rows = await Db.search(dict);
  for (final w in rows) {
    if (w.ko == dict) return w.bn.split(',').first.split('(').first.trim();
  }
  return await _findBn(dict);
}

Future<_Result> _koToBn(String input) async {
  final r = _Result();
  final question = input.contains('?');
  final clean = input.trim().replaceAll(RegExp(r'[.?!]+$'), '');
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
  final tokens = clean
      .split(RegExp(r'\s+'))
      .map((t) => t.replaceAll('?', ''))
      .where((t) => t.isNotEmpty)
      .toList();
  if (tokens.isEmpty) return r;

  // subject / person
  var person = question ? 1 : 0;
  String? subjectBn;
  var startIdx = 0;
  const subjMap = {
    '저는': (0, 'আমি'), '제가': (0, 'আমি'), '나는': (0, 'আমি'),
    '내가': (0, 'আমি'), '당신은': (1, 'আপনি'), '당신이': (1, 'আপনি'),
    '그는': (2, 'সে'), '그녀는': (2, 'সে'), '우리는': (3, 'আমরা'),
    '너는': (4, 'তুমি'), '네가': (4, 'তুমি'),
  };
  if (subjMap.containsKey(tokens.first)) {
    person = subjMap[tokens.first]!.$1;
    subjectBn = subjMap[tokens.first]!.$2;
    startIdx = 1;
  }

  // detect final predicate pattern
  final last = tokens.last;
  final joined = tokens.join(' ');
  String? verbStem;
  var pattern = 'present';
  var neg = false;
  var endIdx = tokens.length; // tokens before predicate are complements

  String stripEnd(String t, List<String> ends) {
    for (final e in ends) {
      if (t.endsWith(e) && t.length > e.length) {
        return t.substring(0, t.length - e.length);
      }
    }
    return t;
  }

  if (joined.contains('고 싶') || last.startsWith('싶')) {
    pattern = 'desire';
    final i = tokens.indexWhere((t) => t.endsWith('고'));
    if (i >= 0) {
      verbStem = tokens[i].substring(0, tokens[i].length - 1);
      endIdx = i;
    }
    if (joined.contains('싶지 않')) neg = true;
  } else if (joined.contains('고 있')) {
    pattern = 'progressive';
    final i = tokens.indexWhere((t) => t.endsWith('고'));
    if (i >= 0) {
      verbStem = tokens[i].substring(0, tokens[i].length - 1);
      endIdx = i;
    }
  } else if (joined.contains('수 있') || joined.contains('수 없')) {
    pattern = 'ability';
    neg = joined.contains('수 없');
    final i = tokens.indexWhere((t) => t == '수');
    if (i > 0) {
      verbStem = stripEnd(tokens[i - 1], ['을', 'ㄹ']);
      if (verbStem.endsWith('ㄹ')) {
        verbStem = verbStem.substring(0, verbStem.length - 1);
      }
      // remove ㄹ batchim: 갈 -> 가
      if (verbStem.isNotEmpty) {
        final code = verbStem.codeUnitAt(verbStem.length - 1);
        if (code >= 0xAC00 && (code - 0xAC00) % 28 == 8) {
          verbStem =
              '${verbStem.substring(0, verbStem.length - 1)}${String.fromCharCode(code - 8)}';
        }
      }
      endIdx = i - 1;
    }
  } else if (joined.contains('거예요') ||
      joined.contains('겁니다') ||
      joined.contains('거야')) {
    pattern = 'future';
    final i = tokens.indexWhere(
        (t) => t.endsWith('거예요') || t.endsWith('겁니다') || t.endsWith('거야'));
    if (i > 0) {
      verbStem = tokens[i - 1];
      if (verbStem.isNotEmpty) {
        final code = verbStem.codeUnitAt(verbStem.length - 1);
        if (code >= 0xAC00 && (code - 0xAC00) % 28 == 8) {
          verbStem =
              '${verbStem.substring(0, verbStem.length - 1)}${String.fromCharCode(code - 8)}';
        }
      }
      endIdx = i - 1;
    }
  } else if (last.endsWith('야 해요') ||
      last.endsWith('야합니다') ||
      last.endsWith('야 해') ||
      joined.contains('야 해요') ||
      joined.contains('야합니다')) {
    pattern = 'obligation';
    final i = tokens.indexWhere((t) => t.endsWith('야'));
    if (i >= 0) {
      verbStem = stripEnd(tokens[i], ['아야', '어야', '여야', '야']);
      endIdx = i;
    }
  } else if (joined.contains('지 않')) {
    pattern = 'present';
    neg = true;
    final i = tokens.indexWhere((t) => t.endsWith('지'));
    if (i >= 0) {
      verbStem = tokens[i].substring(0, tokens[i].length - 1);
      endIdx = i;
    }
  } else if (last.endsWith('았어요') ||
      last.endsWith('었어요') ||
      last.endsWith('였어요') ||
      last.endsWith('았습니다') ||
      last.endsWith('었습니다') ||
      last.endsWith('였') ||
      last.endsWith('았어') ||
      last.endsWith('었어') ||
      last.endsWith('였어') ||
      last.endsWith('았다') ||
      last.endsWith('었다') ||
      last.endsWith('였다')) {
    pattern = 'past';
    verbStem = stripEnd(last,
        ['았어요', '었어요', '였어요', '았습니다', '었습니다', '았어', '었어', '였어', '았다', '었다', '였다', '았', '었', '였']);
    endIdx = tokens.length - 1;
  } else if (last == '있어요' || last == '있습니다' || last == '있어' ||
      last == '없어요' || last == '없습니다' || last == '없어') {
    pattern = 'existence';
    neg = last.startsWith('없');
    endIdx = tokens.length - 1;
  } else if (last.endsWith('이에요') ||
      last.endsWith('예요') ||
      last.endsWith('입니다') ||
      last.endsWith('이다')) {
    pattern = 'copula';
    verbStem = stripEnd(last, ['이에요', '예요', '입니다', '이다']);
    endIdx = tokens.length - 1;
  } else {
    // present / plain
    var stem = stripEnd(last, ['습니다', 'ㅂ니다', '어요', '아요', '여요', '요', '어', '아', '다']);
    if (stem == last && last.length > 1) stem = last;
    verbStem = stem;
    endIdx = tokens.length - 1;
    if (tokens.length >= 2 && tokens[tokens.length - 2] == '안') {
      neg = true;
      endIdx = tokens.length - 2;
    }
    if (tokens.length >= 2 && tokens[tokens.length - 2] == '못') {
      pattern = 'ability';
      neg = true;
      endIdx = tokens.length - 2;
    }
  }

  // complements: nouns with particles -> natural Bengali
  final parts = <String>[];
  if (subjectBn != null) parts.add(subjectBn);
  for (var i = startIdx; i < endIdx; i++) {
    var t = tokens[i];
    if (t == '안' || t == '못') continue;
    String? particle;
    var base = t;
    for (final p in particles) {
      if (t.endsWith(p) && t.length > p.length) {
        final cand = t.substring(0, t.length - p.length);
        if (await _findBn(cand) != null || _pronKo.containsKey(cand)) {
          particle = p;
          base = cand;
          break;
        }
      }
    }
    var bn = _pronKo[base] ?? await _findBn(base);
    if (bn == null) {
      r.weak = true;
      parts.add(t);
      continue;
    }
    bn = bn.split(',').first.split('(').first.trim();
    switch (particle) {
      case '에':
        parts.add(_bnLoc(bn));
      case '에서':
        parts.add('$bn থেকে');
      case '에게':
      case '한테':
        parts.add('$bnকে');
      case '으로':
      case '로':
        parts.add('$bn দিকে');
      case '부터':
        parts.add('$bn থেকে');
      case '까지':
        parts.add('$bn পর্যন্ত');
      case '보다':
        parts.add('$bn চেয়ে');
      case '와':
      case '과':
        parts.add('$bn সঙ্গে');
      case '도':
        parts.add('$bnও');
      case '만':
        parts.add('শুধু $bn');
      default:
        parts.add(bn);
    }
  }

  // predicate
  String? pred;
  if (pattern == 'existence') {
    pred = neg ? 'নেই' : 'আছে';
  } else if (pattern == 'copula' && verbStem != null) {
    final bn = await _findBn(verbStem);
    if (bn != null) pred = bn.split(',').first.split('(').first.trim();
  } else if (verbStem != null && verbStem.isNotEmpty) {
    final vbn = await _bnOfKoVerb(verbStem);
    if (vbn != null) {
      final inf = _bnInf(vbn);
      pred = switch (pattern) {
        'desire' => '$inf ${switch (person) { 1 => 'চান', 2 => 'চায়', 4 => 'চাও', _ => 'চাই' }}${neg ? ' না' : ''}',
        'progressive' => _bnProg(vbn, person),
        'past' => _bnPast(vbn, person),
        'future' => _bnFut(vbn, person),
        'ability' =>
          '$inf ${switch (person) { 1 => 'পারেন', 2 => 'পারে', 4 => 'পারো', _ => 'পারি' }}${neg ? ' না' : ''}',
        'obligation' => '$inf হবে',
        _ => '${_bnPres(vbn, person)}${neg ? ' না' : ''}',
      };
    }
  }
  if (pred != null) parts.add(pred);

  var text = parts.join(' ').trim();
  if (text.isEmpty) {
    r.weak = true;
    r.text = clean;
    return r;
  }
  if (question) {
    if (subjectBn != null && !text.contains('কি')) {
      text = text.replaceFirst(subjectBn, '$subjectBn কি');
    }
    text = '$text?';
  }
  r.text = text;
  r.notes.add(switch (pattern) {
    'desire' => 'ইচ্ছা: -고 싶다',
    'progressive' => 'চলমান: -고 있다',
    'past' => 'অতীত কাল',
    'future' => 'ভবিষ্যৎ: -(으)ㄹ 거예요',
    'ability' => 'সক্ষমতা: -(으)ㄹ 수 있다',
    'obligation' => 'বাধ্যবাধকতা: -아/어야 하다',
    _ => 'স্বাভাবিক বাক্য',
  });
  return r;
}

// অনলাইন ফলব্যাক (কী লাগে না): ১) MyMemory, ২) Google-এর
// translate_a/gtx এন্ডপয়েন্ট। দ্বিতীয়টি আনুষ্ঠানিক API নয় —
// যেকোনো সময় বন্ধ হতে পারে, তাই এটা শুধু শেষ ভরসা; মূল
// পথ অফলাইন অভিধান-ইঞ্জিনই। কোনোটাই না চললে null ফেরে
// এবং পেজ সৎ বার্তা দেখায়, ভুয়া ফল নয়।
bool _badOnline(String t, String src) {
  final low = t.toLowerCase();
  return t.isEmpty ||
      t == src.trim() ||
      low.contains('invalid') ||
      low.contains('mymemory warning') ||
      low.contains('query length limit') ||
      low.contains('quota') ||
      low.contains('please select two distinct languages');
}

Future<String?> _onlineMyMemory(String text, bool bnToKo) async {
  try {
    final pair = bnToKo ? 'bn|ko' : 'ko|bn';
    final uri = Uri.parse(
        'https://api.mymemory.translated.net/get?q=${Uri.encodeComponent(text)}&langpair=$pair');
    final res = await http.get(uri).timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    // MyMemory কোটা শেষ হলে HTTP 200 দিয়েই সতর্কবার্তা পাঠায়;
    // responseStatus না দেখলে ওই বার্তাই "অনুবাদ" হয়ে যেত।
    final status = int.tryParse('${data['responseStatus']}') ?? 200;
    if (status != 200) return null;
    final t = (data['responseData']?['translatedText'] ?? '').toString().trim();
    if (_badOnline(t, text)) return null;
    return t;
  } catch (_) {
    return null;
  }
}

Future<String?> _onlineGtx(String text, bool bnToKo) async {
  try {
    final sl = bnToKo ? 'bn' : 'ko';
    final tl = bnToKo ? 'ko' : 'bn';
    final uri = Uri.parse(
        'https://translate.googleapis.com/translate_a/single?client=gtx&sl=$sl&tl=$tl&dt=t&q=${Uri.encodeComponent(text)}');
    final res = await http.get(uri).timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body);
    if (data is! List || data.isEmpty || data.first is! List) return null;
    final buf = StringBuffer();
    for (final seg in data.first as List) {
      if (seg is List && seg.isNotEmpty) buf.write('${seg.first ?? ''}');
    }
    final t = buf.toString().trim();
    if (_badOnline(t, text)) return null;
    return t;
  } catch (_) {
    return null;
  }
}

Future<String?> _online(String text, bool bnToKo) async {
  // লম্বা লেখা MyMemory-র সীমা (৫০০ অক্ষর) ছাড়ালে সরাসরি gtx।
  if (text.length <= 450) {
    final a = await _onlineMyMemory(text, bnToKo);
    if (a != null) return a;
  }
  return _onlineGtx(text, bnToKo);
}

// translator_new.dart-এর জন্য public অনলাইন ফলব্যাক।
Future<String?> onlineTranslate(String text, {required bool koToBn}) =>
    _online(text.trim(), !koToBn);


// ── নতুন অনুবাদক পেজের জন্য অফলাইন অভিধান-ইঞ্জিন (public) ──
// ML Kit মডেল নামতে না পারলেও অ্যাপের নিজের অভিধান+ব্যাকরণ
// ইঞ্জিনে অফলাইন অনুবাদ চলবে।
// weak=true মানে অভিধানে পুরো বাক্য মেলেনি (আংশিক/প্রতিধ্বনি হতে
// পারে)। ডাকার পেজ তখন অনলাইন ফলব্যাক চেষ্টা করবে, না হলে
// সৎ বার্তা দেখাবে — মূল লেখাকেই অনুবাদ বলে চালাবে না।
Future<({String text, bool weak})> offlineDictTranslateDetailed(
    String text, {required bool koToBn}) async {
  try {
    final r = koToBn ? await _koToBn(text) : await _bnToKo(text, 1);
    final out = r.text.trim();
    final echo = out == text.trim();
    return (text: echo ? '' : out, weak: r.weak || echo || out.isEmpty);
  } catch (_) {
    return (text: '', weak: true);
  }
}

Future<String> offlineDictTranslate(String text, {required bool koToBn}) async {
  final r = await offlineDictTranslateDetailed(text, koToBn: koToBn);
  return r.weak ? '' : r.text;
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
  final _offline = OfflineVoice();
  VoiceSession? _session;
  final _tts = FlutterTts();

  bool bnToKo = true;
  int tab = 0; // 0 Text, 1 Live, 2 Camera, 3 Practice
  int liveMode = 0; // 0 Listening, 1 Conversation, 2 Text only
  bool liveActive = false;
  bool ocrBusy = false;
  String ocrText = '';
  Timer? _debounce;
  int level = 0; // 0 সাধারণ, 1 সম্মানসূচক, 2 বন্ধুসুলভ
  bool autoSpeak = true;
  double speed = 0.45;
  double textSize = 22;
  bool listening = false;
  bool liveOn = false;
  bool busy = false;
  bool speaking = false;
  String status = '';
  String _partial = '';
  int _listenSeq = 0;
  bool _listenFromBn = true;
  Timer? _listenTimeout;

  Color get _ink => Theme.of(context).colorScheme.onSurface;
  Color get _soft => palOf(context).soft;
  Color get _accent => Theme.of(context).colorScheme.primary;
  Color get _card => palOf(context).card;
  Color get _border => palOf(context).border;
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
    _debounce?.cancel();
    _listenTimeout?.cancel();
    _listenSeq++;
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
      // নিজের অভিধান-ইঞ্জিনের ফল থাকলে অনলাইন দিয়ে বদলানো হবে না:
      // অফলাইনে একই ফল আসবে, কথ্য ভদ্র রূপ (해요체) ঠিক থাকবে।
      if (r.text.trim().isEmpty || (r.weak && !r.verbFound)) {
        final on = await _online(clean, fromBn);
        if (on != null && on.isNotEmpty) {
          r.text = on;
          r.notes = ['অনলাইন অনুবাদ'];
          r.weak = false;
        }
      }
      if (r.text.trim().isEmpty || (r.weak && !r.verbFound)) {
        // অফলাইনেও মেলেনি, অনলাইনেও হয়নি: মূল লেখা/আংশিক ফলকে
        // অনুবাদ বলে দেখানো, ইতিহাসে রাখা বা ভয়েসে পড়া হবে না।
        if (!mounted) return;
        setState(() {
          result = '';
          pron = '';
          notes = [];
          status =
              'এই লেখাটা অনুবাদ করা যায়নি। ইন্টারনেট চালু করে আবার চেষ্টা করুন, অথবা ছোট শব্দ/বাক্যে ভেঙে লিখুন।';
        });
        return;
      }
      if (!mounted) return;
      setState(() {
        result = r.text;
        pron = fromBn ? pronBnKo(r.text) : pronBnKo(clean);
        notes = r.notes;
        lastSrc = clean;
        status = '';
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        final turn = _Turn(clean, r.text, fromBn, nowMs);
        if (history.isNotEmpty &&
            history.first.fromBn == fromBn &&
            nowMs - history.first.ts < 15000 &&
            (clean.startsWith(history.first.src) ||
                history.first.src.startsWith(clean))) {
          history[0] = turn;
        } else {
          history.insert(0, turn);
        }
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

  Future<String> _localeFor(bool fromBn) async {
    try {
      final locales = await _stt.locales();
      final ids = locales.map((l) => l.localeId).toList();
      if (fromBn) {
        if (ids.contains('bn_BD')) return 'bn_BD';
        if (ids.contains('bn_IN')) return 'bn_IN';
        for (final id in ids) {
          if (id.startsWith('bn')) return id;
        }
        return 'bn_BD';
      }
      if (ids.contains('ko_KR')) return 'ko_KR';
      for (final id in ids) {
        if (id.startsWith('ko')) return id;
      }
      return 'ko_KR';
    } catch (_) {
      return fromBn ? 'bn_BD' : 'ko_KR';
    }
  }

  Future<void> _listen(bool fromBn,
      {bool offlineFirst = false, bool continuous = false}) async {
    final seq = ++_listenSeq;
    _listenFromBn = fromBn;
    // অ্যাপের নিজের ভয়েস প্যাক থাকলে ফোনেই শুনুন (অফলাইন)
    if (await VoicePack.ready(fromBn)) {
      if (seq != _listenSeq || !mounted) return;
      final session = await _offline.start(
        bnOnly: fromBn,
        onPartial: (t, fb) {
          if (seq != _listenSeq || !mounted) return;
          if (t.trim().isNotEmpty) setState(() => _partial = t.trim());
        },
        onText: (t, fb) async {
          if (seq != _listenSeq || !mounted) return;
          _listenTimeout?.cancel();
          await _session?.stop();
          _session = null;
          setState(() {
            listening = false;
            _partial = '';
          });
          final text = t.trim();
          if (text.isEmpty) {
            if (continuous && liveOn && mounted) {
              _listen(fromBn, continuous: true);
            } else if (liveMode == 1 && liveOn && mounted) {
              _listen(fromBn);
            }
            return;
          }
          setState(() => _ctl.text = text);
          await _translateText(text, fromBn);
          if (continuous && liveOn && mounted) {
            _listen(fromBn, continuous: true);
          } else if (liveMode == 1 && liveOn && mounted) {
            _listen(!fromBn);
          }
        },
      );
      if (session != null) {
        if (seq != _listenSeq || !mounted) {
          await session.stop();
          return;
        }
        _session = session;
        setState(() {
          listening = true;
          _partial = '';
          status = 'শোনা হচ্ছে…';
        });
        _listenTimeout?.cancel();
        _listenTimeout = Timer(const Duration(seconds: 25), () {
          if (seq != _listenSeq || !mounted) return;
          _session?.stop();
          _session = null;
          setState(() {
            listening = false;
            if (status == 'শোনা হচ্ছে…') {
              status = 'কিছু শোনা যায়নি, আবার বলুন';
            }
          });
        });
        return;
      }
    }
    final ok = await _stt.initialize(
      onStatus: (s) {
        if (seq != _listenSeq || !mounted) return;
        if (s == 'done' || s == 'notListening') {
          _listenTimeout?.cancel();
          setState(() {
            listening = false;
            if (status == 'শোনা হচ্ছে…') status = '';
          });
        }
      },
      onError: (e) {
        if (seq != _listenSeq || !mounted) return;
        _listenTimeout?.cancel();
        setState(() => listening = false);
        if (!offlineFirst) {
          _listen(fromBn, offlineFirst: true, continuous: continuous);
        } else {
          setState(() => status =
              'শোনা যায়নি। মাইকের অনুমতি ও ইন্টারনেট বা বাংলা/কোরিয়ান ভয়েস প্যাক দেখুন');
        }
      },
    );
    if (seq != _listenSeq || !mounted) return;
    if (!ok) {
      setState(() => status = 'মাইকের অনুমতি দিন: ফোনের সেটিংসে অ্যাপের মাইক অনুমতি চালু করুন');
      return;
    }
    final locale = await _localeFor(fromBn);
    if (seq != _listenSeq || !mounted) return;
    setState(() {
      listening = true;
      _partial = '';
      status = 'শোনা হচ্ছে…';
    });
    _listenTimeout?.cancel();
    _listenTimeout = Timer(const Duration(seconds: 25), () {
      if (seq != _listenSeq || !mounted) return;
      _stt.stop();
      setState(() {
        listening = false;
        if (status == 'শোনা হচ্ছে…') {
          status = 'কিছু শোনা যায়নি, আবার বলুন';
        }
      });
    });
    await _stt.listen(
      onDevice: offlineFirst,
      localeId: locale,
      listenFor: const Duration(seconds: 20),
      pauseFor: const Duration(seconds: 3),
      partialResults: true,
      onResult: (res) async {
        if (seq != _listenSeq || !mounted) return;
        final text = res.recognizedWords.trim();
        if (!res.finalResult) {
          if (text.isNotEmpty) setState(() => _partial = text);
          return;
        }
        _listenTimeout?.cancel();
        setState(() {
          listening = false;
          _partial = '';
        });
        if (text.isEmpty) {
          if (!liveOn) {
            setState(() => status = 'কিছু শোনা যায়নি, আবার বলুন');
          }
          if (continuous && liveOn && mounted) {
            _listen(fromBn, continuous: true);
          } else if (liveMode == 1 && liveOn && mounted) {
            _listen(fromBn);
          }
          return;
        }
        setState(() => _ctl.text = text);
        await _translateText(text, fromBn);
        if (continuous && liveOn && mounted) {
          _listen(fromBn, continuous: true);
        } else if (liveMode == 1 && liveOn && mounted) {
          // Conversation: এক পক্ষ শেষ হলে অন্য পক্ষের কথা নিজে থেকে শুনুন
          _listen(!fromBn);
        }
      },
    );
  }

  void _stopListening() {
    _listenSeq++;
    _listenTimeout?.cancel();
    _session?.stop();
    _session = null;
    _stt.stop();
    if (mounted) {
      setState(() {
        listening = false;
        _partial = '';
        if (status == 'শোনা হচ্ছে…') status = '';
      });
    }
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

  void _onTextChanged(String v) {
    _debounce?.cancel();
    if (v.trim().isEmpty) {
      setState(() {
        result = '';
        pron = '';
        notes = [];
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 600), () {
      if (mounted && tab == 0) _translateText(_ctl.text, bnToKo);
    });
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final t = data?.text?.trim() ?? '';
    if (t.isEmpty) return;
    setState(() => _ctl.text = t);
    _translateText(t, bnToKo);
  }

  Future<void> _swap() async {
    final oldResult = result;
    setState(() {
      bnToKo = !bnToKo;
      if (oldResult.isNotEmpty) {
        _ctl.text = oldResult;
        result = '';
        pron = '';
        notes = [];
      }
    });
    await AppSettings.save('trdir', bnToKo ? 'bn' : 'ko');
    if (oldResult.isNotEmpty) _translateText(oldResult, bnToKo);
  }

  Future<void> _ocr(bool camera) async {
    try {
      setState(() => ocrBusy = true);
      final picker = ImagePicker();
      // বড় ছবি সরাসরি দিলে ধীর হয়/মেমরি শেষ হতে পারে (ocr.dart-এর মতো সীমা)।
      final img = await picker.pickImage(
          source: camera ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 2200,
          imageQuality: 92);
      if (img == null) {
        if (mounted) setState(() => ocrBusy = false);
        return;
      }
      final recognizer =
          TextRecognizer(script: TextRecognitionScript.korean);
      final String text;
      try {
        final recognized =
            await recognizer.processImage(InputImage.fromFilePath(img.path));
        text = recognized.text.trim();
      } finally {
        // ব্যর্থ হলেও recognizer বন্ধ হবে (আগে close() শুধু সফল পথে ছিল)।
        await recognizer.close();
      }
      if (!mounted) return;
      setState(() {
        ocrBusy = false;
        ocrText = text;
      });
      if (text.isNotEmpty) {
        setState(() {
          bnToKo = false;
          _ctl.text = text;
        });
        await _translateText(text, false);
      } else {
        setState(() => status = 'ছবিতে কোরিয়ান লেখা পাওয়া যায়নি');
      }
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() {
          ocrBusy = false;
          status = e.code.contains('denied') || e.code.contains('permission')
              ? 'ক্যামেরার অনুমতি দিন: ফোনের সেটিংসে অ্যাপের ক্যামেরা অনুমতি চালু করুন'
              : 'ছবি পড়া যায়নি (${e.code})। আবার চেষ্টা করুন';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          ocrBusy = false;
          status = 'ছবি পড়া যায়নি। স্পষ্ট ছাপা কোরিয়ান লেখার ছবি নিয়ে আবার চেষ্টা করুন';
        });
      }
    }
  }

  void _startLive() {
    setState(() => liveActive = true);
    if (liveMode == 0) {
      setState(() => liveOn = true);
      _listen(bnToKo, continuous: true);
    } else if (liveMode == 1) {
      setState(() => liveOn = true);
      _listen(true);
    }
  }

  void _stopLive() {
    _stopListening();
    setState(() {
      liveActive = false;
      liveOn = false;
      status = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final ink = _ink;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  icon: Icon(Icons.arrow_back, color: ink),
                  onPressed: () => Navigator.pop(context),
                ),
                Expanded(
                  child: Text('Translator',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w600,
                          color: ink)),
                ),
                IconButton(
                  icon: Icon(Icons.settings_outlined, color: ink),
                  onPressed: _openSettings,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Row(
                children: [
                  Expanded(child: _langPill(bnToKo ? 'Bengali' : 'Korean')),
                  IconButton(
                    icon: Icon(Icons.swap_horiz, color: ink),
                    onPressed: _swap,
                  ),
                  Expanded(child: _langPill(bnToKo ? 'Korean' : 'Bengali')),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                children: [
                  if (tab == 0) ..._textTab(),
                  if (tab == 1) ..._liveTab(),
                  if (tab == 2) ..._cameraTab(),
                  if (tab == 3) ..._practiceTab(),
                ],
              ),
            ),
            _bottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _langPill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        color: _card,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Text(label,
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: _ink)),
    );
  }

  List<Widget> _textTab() {
    return [
      Row(
        children: [
          const Text('কথার ধরন: ',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(width: 4),
          ChoiceChip(
            label: const Text('সাধারণ'),
            selected: level == 0,
            onSelected: (_) async {
              setState(() => level = 0);
              await AppSettings.save('trlevel', '0');
              if (_ctl.text.trim().isNotEmpty) _translateText(_ctl.text, bnToKo);
            },
          ),
          const SizedBox(width: 6),
          ChoiceChip(
            label: const Text('মার্জিত'),
            selected: level == 1,
            onSelected: (_) async {
              setState(() => level = 1);
              await AppSettings.save('trlevel', '1');
              if (_ctl.text.trim().isNotEmpty) _translateText(_ctl.text, bnToKo);
            },
          ),
          const SizedBox(width: 6),
          ChoiceChip(
            label: const Text('বন্ধুসুলভ'),
            selected: level == 2,
            onSelected: (_) async {
              setState(() => level = 2);
              await AppSettings.save('trlevel', '2');
              if (_ctl.text.trim().isNotEmpty) _translateText(_ctl.text, bnToKo);
            },
          ),
        ],
      ),
      const SizedBox(height: 10),
      Container(
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(28),
        ),
        padding: const EdgeInsets.fromLTRB(18, 10, 10, 8),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctl,
                    maxLines: 6,
                    minLines: 3,
                    onChanged: _onTextChanged,
                    style: TextStyle(
                        fontSize: 24, color: _ink),
                    decoration: InputDecoration(
                      hintText: bnToKo
                          ? 'যা খুশি অনুবাদ করুন'
                          : '무엇이든 번역하세요',
                      hintStyle: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                          color: _ink),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                if (_ctl.text.isNotEmpty)
                  IconButton(
                    icon: Icon(Icons.clear, color: _soft),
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
            Row(
              children: [
                TextButton.icon(
                  onPressed: _paste,
                  icon: Icon(Icons.content_paste,
                      color: _ink, size: 20),
                  label: Text('Paste',
                      style: TextStyle(
                          color: _ink, fontSize: 15)),
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(listening ? Icons.stop : Icons.mic,
                      color: listening
                          ? const Color(0xFFD93025)
                          : _ink,
                      size: 26),
                  onPressed: () =>
                      listening ? _stopListening() : _listen(bnToKo),
                ),
              ],
            ),
          ],
        ),
      ),
      if (status.isNotEmpty) _statusRow(),
      if (result.isNotEmpty) ...[
        const SizedBox(height: 12),
        _resultCard(),
      ],
    ];
  }

  Widget _statusRow() {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (busy || listening || ocrBusy)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          if (busy || listening || ocrBusy) const SizedBox(width: 8),
          Text(status, style: TextStyle(color: _soft)),
        ],
      ),
    );
  }

  List<Widget> _liveTab() {
    if (!liveActive) {
      return [
        Text('Live translate',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: _ink)),
        const SizedBox(height: 12),
        _liveModeRow(0, Icons.hearing, 'Listening',
            'এক ভাষা শুনে অন্য ভাষায় অনুবাদ'),
        _liveModeRow(1, Icons.forum_outlined, 'Conversation',
            'দুজন পালাক্রমে কথা বলুন'),
        _liveModeRow(2, Icons.text_fields, 'Text only',
            'শুধু লেখা দেখাবে, কণ্ঠ নয়'),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _accent,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28)),
            ),
            onPressed: _startLive,
            child: Text('Start', style: TextStyle(fontSize: 17)),
          ),
        ),
        if (status.isNotEmpty) _statusRow(),
      ];
    }
    return [
      Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back, color: _ink),
            onPressed: _stopLive,
          ),
          Expanded(
            child: Text(
              liveMode == 0
                  ? (listening ? 'Listening…' : 'Live translate')
                  : liveMode == 1
                      ? 'Conversation'
                      : 'Text only',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: _ink),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
      if (liveMode == 1)
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                icon: Icon(listening && _listenFromBn
                    ? Icons.stop
                    : Icons.mic),
                label: Text(listening && _listenFromBn
                    ? 'থামান'
                    : 'বাংলা বলুন'),
                onPressed: () => (listening && _listenFromBn)
                    ? _stopListening()
                    : _listen(true),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                icon: Icon(listening && !_listenFromBn
                    ? Icons.stop
                    : Icons.mic),
                label: Text(listening && !_listenFromBn
                    ? 'থামান'
                    : '한국어 말하기'),
                onPressed: () => (listening && !_listenFromBn)
                    ? _stopListening()
                    : _listen(false),
              ),
            ),
          ],
        ),
      if (liveMode == 2) ..._textTab(),
      if (_partial.isNotEmpty)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: Text(_partial,
              style: TextStyle(fontSize: 17, color: _ink)),
        ),
      if (status.isNotEmpty) _statusRow(),
      if (result.isNotEmpty && liveMode != 2) ...[
        const SizedBox(height: 12),
        _resultCard(),
      ],
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFD93025),
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28)),
          ),
          icon: Icon(Icons.pause),
          label: Text('Stop'),
          onPressed: _stopLive,
        ),
      ),
      if (history.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text('কথোপকথন',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: _ink)),
        const SizedBox(height: 8),
        for (final t in history.take(10))
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ListTile(
              title: Text(t.src,
                  style: TextStyle(color: _ink)),
              subtitle: Text(t.out,
                  style: TextStyle(color: _soft)),
              trailing: IconButton(
                icon: Icon(Icons.volume_up, color: _accent),
                onPressed: () => _speak(t.out, t.fromBn),
              ),
            ),
          ),
      ],
    ];
  }

  Widget _liveModeRow(int v, IconData icon, String title, String sub) {
    final selected = liveMode == v;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: selected ? _accent.withOpacity(0.28) : _card,
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        leading: Icon(icon,
            color: selected
                ? _accent
                : _soft),
        title: Text(title,
            style: TextStyle(
                fontWeight: FontWeight.w600, color: _ink)),
        subtitle:
            Text(sub, style: TextStyle(color: _soft)),
        trailing: selected
            ? Icon(Icons.check, color: _accent)
            : null,
        onTap: () => setState(() => liveMode = v),
      ),
    );
  }

  List<Widget> _cameraTab() {
    return [
      Text('ছবি থেকে কোরিয়ান লেখা অনুবাদ করুন',
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: _ink)),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              icon: Icon(Icons.camera_alt),
              label: Text('ক্যামেরা'),
              onPressed: ocrBusy ? null : () => _ocr(true),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              icon: Icon(Icons.photo_library),
              label: Text('গ্যালারি'),
              onPressed: ocrBusy ? null : () => _ocr(false),
            ),
          ),
        ],
      ),
      if (status.isNotEmpty) _statusRow(),
      if (ocrText.isNotEmpty) ...[
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.all(14),
          child: Text(ocrText,
              style: TextStyle(
                  fontSize: 18, color: _ink)),
        ),
      ],
      if (result.isNotEmpty) ...[
        const SizedBox(height: 12),
        _resultCard(),
      ],
    ];
  }

  List<Widget> _practiceTab() {
    final items = _phrasesBnKo.entries.toList();
    return [
      Text('প্রতিদিনের কথাবার্তা',
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: _ink)),
      const SizedBox(height: 4),
      Text('সবসময় বলা হয় এমন বাক্য শুনুন ও অনুশীলন করুন',
          style: TextStyle(color: _soft)),
      const SizedBox(height: 10),
      for (final e in items)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(16),
          ),
          child: ListTile(
            title: Text(e.key,
                style: TextStyle(color: _ink)),
            subtitle: Text(e.value,
                style: TextStyle(color: _soft)),
            trailing: IconButton(
              icon: Icon(Icons.volume_up, color: _accent),
              onPressed: () => _speak(e.value, true),
            ),
            onTap: () {
              setState(() {
                tab = 0;
                bnToKo = true;
                _ctl.text = e.key;
              });
              _translateText(e.key, true);
            },
          ),
        ),
    ];
  }

  Widget _bottomBar() {
    Widget item(int v, IconData icon, String label) {
      final selected = tab == v;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            _stopListening();
            setState(() {
              tab = v;
              if (v != 1) {
                liveActive = false;
                liveOn = false;
                listening = false;
              }
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: selected ? _accent.withOpacity(0.28) : Colors.transparent,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon,
                    size: 22,
                    color: selected
                        ? _accent
                        : _soft),
                Text(label,
                    style: TextStyle(
                        fontSize: 12,
                        color: selected
                            ? _accent
                            : _soft)),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _card,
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

  Widget _resultCard() {
    final ink = _ink;
    return Container(
      decoration: BoxDecoration(
        color: _accent.withOpacity(0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (tab == 1 && lastSrc.isNotEmpty) ...[
            Text(lastSrc,
                style: TextStyle(fontSize: 15, color: _soft)),
            const SizedBox(height: 6),
          ],
          Text(result,
              style: TextStyle(
                  fontSize: textSize,
                  fontWeight: FontWeight.w600,
                  color: ink)),
          if (pron.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(pron, style: TextStyle(color: _soft)),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final n in notes)
              Text('• $n',
                  style: TextStyle(color: _soft)),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              IconButton(
                icon: Icon(Icons.volume_up, color: ink),
                tooltip: 'শুনুন',
                onPressed: () => _speak(result, bnToKo),
              ),
              IconButton(
                icon: Icon(Icons.pause, color: ink),
                tooltip: 'থামান',
                onPressed: speaking
                    ? () async {
                        await _tts.pause();
                        if (mounted) setState(() => speaking = false);
                      }
                    : null,
              ),
              IconButton(
                icon: Icon(Icons.replay, color: ink),
                tooltip: 'আবার শুনুন',
                onPressed: () => _speak(result, bnToKo),
              ),
              IconButton(
                icon: Icon(Icons.copy, color: ink),
                tooltip: 'কপি',
                onPressed: () =>
                    Clipboard.setData(ClipboardData(text: result)),
              ),
              IconButton(
                icon: Icon(Icons.edit, color: ink),
                tooltip: 'সম্পাদনা',
                onPressed: () => setState(() => _ctl.text = lastSrc),
              ),
              IconButton(
                icon: Icon(Icons.share, color: ink),
                tooltip: 'শেয়ার',
                onPressed: _share,
              ),
              IconButton(
                icon: Icon(_isFav ? Icons.star : Icons.star_border,
                    color: ink),
                tooltip: 'সংরক্ষণ',
                onPressed: _toggleFav,
              ),
            ],
          ),
        ],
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
            leading: const Icon(Icons.download_outlined),
            title: const Text('ভয়েস প্যাক নামান'),
            subtitle: const Text(
                'অফলাইনে শোনার জন্য বাংলা ও কোরিয়ান ভয়েস প্যাক ফোনে একবার নামান'),
            onTap: () async {
              var msg = 'নামানো শুরু হচ্ছে…';
              var prog = 0.0;
              var done = false;
              await showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (ctx) => StatefulBuilder(
                  builder: (ctx, setD) {
                    if (!done) {
                      done = true;
                      VoicePack.ensure((st, pr) {
                        if (ctx.mounted) {
                          setD(() {
                            msg = st;
                            prog = pr;
                          });
                        }
                      }).then((ok) {
                        if (ctx.mounted) {
                          setD(() {
                            msg = ok
                                ? 'ভয়েস প্যাক নামানো শেষ। এখন অফলাইনেও ভয়েস চলবে।'
                                : 'নামানো যায়নি। ভালো ইন্টারনেটে আবার চেষ্টা করুন।';
                            prog = ok ? 1 : prog;
                          });
                        }
                      });
                    }
                    return AlertDialog(
                      title: const Text('ভয়েস প্যাক নামানো'),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          LinearProgressIndicator(
                              value: prog > 0 ? prog : null),
                          const SizedBox(height: 12),
                          Text(msg),
                        ],
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('বন্ধ করুন'),
                        ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.record_voice_over_outlined),
            title: const Text('কণ্ঠের ভয়েস নামান'),
            subtitle: const Text(
                'ভালো উচ্চারণের জন্য বাংলা ও কোরিয়ান TTS ভয়েস নামান'),
            onTap: () async {
              try {
                await const MethodChannel('klearn/share')
                    .invokeMethod('openTtsSettings');
              } catch (_) {}
            },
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
