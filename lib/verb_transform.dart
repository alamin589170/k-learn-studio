import 'package:flutter/material.dart';

import 'vocab.dart';

// ভার্ব রূপান্তর: শব্দ লিখলেই সব গ্রামার রূপ, সম্পূর্ণ উদাহরণ বাক্য,
// বাক্যের অংশ ও সহজ বাংলা ব্যাখ্যাসহ ক্যাটাগরি অনুযায়ী দেখায়।

class FormEntry {
  final String category;
  final String name;
  final String pattern;
  final String ko;
  final String bn;
  final String en;
  final String example;
  final String exampleBn;
  final String explain;
  final List<List<String>> parts; // [কোরিয়ান অংশ, বাংলায় ভূমিকা]
  const FormEntry({
    required this.category,
    required this.name,
    required this.pattern,
    required this.ko,
    required this.bn,
    required this.en,
    required this.example,
    required this.exampleBn,
    required this.explain,
    required this.parts,
  });
}

class Lesson {
  final String typeBn;
  final String stemBn;
  final String ruleBn;
  final List<FormEntry> entries;
  const Lesson(this.typeBn, this.stemBn, this.ruleBn, this.entries);
}

class _Frame {
  final String comp; // বাক্যের সঙ্গী অংশ: 학교에 / 밥을 / 매일
  final String compBn;
  final String role;
  final bool subjectFrame;
  const _Frame(this.comp, this.compBn, this.role, {this.subjectFrame = false});
}

class _AdjFrame {
  final String subj;
  final String subjBn;
  final String noun;
  final String nounBn;
  const _AdjFrame(this.subj, this.subjBn, this.noun, this.nounBn);
}

// ---------- হ্যাঙ্গুল ভাঙা/গড়া ----------

List<int> _decomp(String ch) {
  final code = ch.codeUnitAt(0) - 0xAC00;
  return [code ~/ 588, (code % 588) ~/ 28, code % 28];
}

String _compose(int i, int v, int f) =>
    String.fromCharCode(0xAC00 + i * 588 + v * 28 + f);

bool _isHangul(String ch) {
  final c = ch.codeUnitAt(0);
  return c >= 0xAC00 && c <= 0xD7A3;
}

String _last(String s) => s.substring(s.length - 1);
String _head(String s) => s.substring(0, s.length - 1);
bool _batchim(String s) => _decomp(_last(s))[2] != 0;
int _vowel(String s) => _decomp(_last(s))[1];
bool _bright(String s) => _vowel(s) == 0 || _vowel(s) == 8; // ㅏ ㅗ

String _withFinal(String s, int f) {
  final d = _decomp(_last(s));
  return _head(s) + _compose(d[0], d[1], f);
}

String _withVowel(String s, int v) {
  final d = _decomp(_last(s));
  return _head(s) + _compose(d[0], v, d[2]);
}

// ---------- অনিয়মিত ভার্ব ----------

const _dIrr = {'듣다', '걷다', '묻다', '싣다', '깨닫다'};
const _bIrr = {
  '돕다', '춥다', '덥다', '쉽다', '어렵다', '가깝다', '무겁다', '가볍다',
  '즐겁다', '반갑다', '고맙다', '아름답다', '부럽다', '맵다', '싱겁다',
  '귀엽다', '무섭다',
};
const _sIrr = {'낫다', '젓다', '붓다', '긋다', '잇다'};
const _rIrr = {
  '모르다', '빠르다', '다르다', '부르다', '고르다', '마르다', '누르다',
  '흐르다', '자르다', '이르다', '서두르다',
};
const _hIrr = {
  '빨갛다', '노랗다', '파랗다', '하얗다', '까맣다', '어떻다', '그렇다',
  '이렇다', '저렇다',
};

bool _isHada(String dict) => dict.endsWith('하다') && dict.length >= 2;
String _hadaBase(String dict) => dict.substring(0, dict.length - 2);

// -아/어 লাগানো রূপ (반말 বর্তমানের মূল অংশ)
String _aeo(String dict) {
  if (_isHada(dict)) return '${_hadaBase(dict)}해';
  final stem = _head(dict); // 다 বাদ
  if (_dIrr.contains(dict)) {
    final s = _withFinal(stem, 8); // ㄷ -> ㄹ
    return s + (_bright(s) ? '아' : '어');
  }
  if (_bIrr.contains(dict)) {
    final s = _withFinal(stem, 0); // ㅂ বাদ
    return s + (_vowel(s) == 8 ? '와' : '워');
  }
  if (_sIrr.contains(dict)) {
    final s = _withFinal(stem, 0); // ㅅ বাদ
    return s + (_bright(s) ? '아' : '어');
  }
  if (_rIrr.contains(dict)) {
    final prev = _head(stem);
    final brightPrev = prev.isNotEmpty && _bright(prev);
    return _withFinal(prev, 8) + (brightPrev ? '라' : '러');
  }
  if (_hIrr.contains(dict)) {
    return _withVowel(_withFinal(stem, 0), 1); // ㅎ বাদ, ㅏ/ㅓ -> ㅐ
  }
  if (_batchim(stem)) return stem + (_bright(stem) ? '아' : '어');
  final v = _vowel(stem);
  switch (v) {
    case 0: // ㅏ : 가다 -> 가
    case 1: // ㅐ
    case 4: // ㅓ : 서다 -> 서
    case 5: // ㅔ
      return stem;
    case 8: // ㅗ -> ㅘ : 보다 -> 봐
      return _withVowel(stem, 9);
    case 13: // ㅜ -> ㅝ : 주다 -> 줘
      return _withVowel(stem, 14);
    case 20: // ㅣ -> ㅕ : 마시다 -> 마셔
      return _withVowel(stem, 6);
    case 11: // ㅚ -> ㅙ : 되다 -> 돼
      return _withVowel(stem, 10);
    case 18: // ㅡ : 쓰다 -> 써, 바쁘다 -> 바빠
      final prev = _head(stem);
      final brightPrev = prev.isNotEmpty && _bright(prev);
      return _withVowel(stem, brightPrev ? 0 : 4);
    default:
      return '$stem어';
  }
}

// অতীত মূল অংশ (갔, 먹었)
String _pastStem(String dict) {
  final core = _aeo(dict);
  return _withFinal(core, 20); // ㅆ
}

String _past(String dict) => '${_pastStem(dict)}어';

// -(으) লাগানোর আগের মূল অংশ
String _eu(String dict) {
  if (_isHada(dict)) return '${_hadaBase(dict)}하';
  final stem = _head(dict);
  if (_dIrr.contains(dict)) return '${_withFinal(stem, 8)}으';
  if (_bIrr.contains(dict)) return '${_withFinal(stem, 0)}우';
  if (_sIrr.contains(dict)) return '${_withFinal(stem, 0)}으';
  if (_hIrr.contains(dict)) return _withFinal(stem, 0);
  if (!_batchim(stem)) return stem;
  if (_decomp(_last(stem))[2] == 8) return stem; // ㄹ : 살면
  return '${stem}으';
}

String _formalStem(String dict) {
  if (_isHada(dict)) return '${_hadaBase(dict)}합';
  final stem = _head(dict);
  if (!_batchim(stem)) return _withFinal(stem, 17); // ㅂ : 갑
  if (_decomp(_last(stem))[2] == 8) return _withFinal(stem, 17); // 살 -> 삽
  return '${stem}습';
}

String _futureStem(String dict) {
  if (_isHada(dict)) return '${_hadaBase(dict)}할';
  final stem = _head(dict);
  if (_dIrr.contains(dict)) return '${_withFinal(stem, 8)}을';
  if (_bIrr.contains(dict)) return '${_withFinal(stem, 0)}울';
  if (_sIrr.contains(dict)) return '${_withFinal(stem, 0)}을';
  if (_hIrr.contains(dict)) return _withFinal(_withFinal(stem, 0), 8);
  if (!_batchim(stem)) return _withFinal(stem, 8); // ㄹ : 갈
  if (_decomp(_last(stem))[2] == 8) return stem; // 살
  return '${stem}을';
}

// বর্তমান বিশেষণ রূপ (가는 / 좋은)
String _presMod(String dict, bool verb) {
  if (_isHada(dict)) return '${_hadaBase(dict)}하는';
  final stem = _head(dict);
  if (verb) {
    if (_decomp(_last(stem))[2] == 8) return '${_withFinal(stem, 0)}는';
    return '${stem}는';
  }
  if (stem.endsWith('있') || stem.endsWith('없')) return '${stem}는';
  if (_bIrr.contains(dict)) return '${_withFinal(stem, 0)}운'; // 추운, 쉬운
  if (_hIrr.contains(dict)) return _withFinal(_withFinal(stem, 0), 4); // 빨간
  if (_batchim(stem)) return '${stem}은';
  return _withFinal(stem, 4); // ㄴ : 예쁜
}

String _plainPres(String dict, bool verb) {
  if (!verb) return dict;
  if (_isHada(dict)) return '${_hadaBase(dict)}한다';
  final stem = _head(dict);
  if (!_batchim(stem)) return '${_withFinal(stem, 4)}다'; // 간다
  if (_decomp(_last(stem))[2] == 8) return '${_withFinal(stem, 4)}다'; // 산다
  return '${stem}는다';
}

String _propositive(String dict) {
  if (_isHada(dict)) return '${_hadaBase(dict)}합시다';
  final stem = _head(dict);
  if (!_batchim(stem)) return '${_withFinal(stem, 17)}시다';
  if (_decomp(_last(stem))[2] == 8) return '${_withFinal(stem, 17)}시다';
  return '${stem}읍시다';
}

// ---------- বাংলা অর্থ রূপান্তর ----------

String _bnFirst(String bn) {
  var t = bn.replaceAll(RegExp(r'\([^)]*\)'), ' ');
  t = t.split(RegExp(r'[,;/।\n]')).first.trim();
  return t;
}

// বাংলা ক্রিয়ার মূল অংশ: যাওয়া -> যা, দেখা -> দেখ, ঘুমানো -> ঘুমা
String _bnStem(String word) {
  var w = word.trim();
  if (w.endsWith('ওয়া')) return w.substring(0, w.length - 3);
  if (w.endsWith('নো')) return w.substring(0, w.length - 2);
  if (w.endsWith('া')) return w.substring(0, w.length - 1);
  return w;
}

class _Bn {
  final String full; // যাওয়া / কাজ করা
  final String prefix; // কাজ (থাকলে)
  final String stem; // যা / কর
  const _Bn(this.full, this.prefix, this.stem);

  factory _Bn.of(String bn) {
    final f = _bnFirst(bn);
    final parts = f.split(' ');
    if (parts.length > 1) {
      return _Bn(f, parts.sublist(0, parts.length - 1).join(' '),
          _bnStem(parts.last));
    }
    return _Bn(f, '', _bnStem(f));
  }

  String _p(String x) => prefix.isEmpty ? x : '$prefix $x';
  bool get _vStem =>
      stem.endsWith('া') || stem.endsWith('ে') || stem.endsWith('ো');

  String get present {
    const ex = {'যা': 'যায়', 'হ': 'হয়', 'দে': 'দেয়', 'নে': 'নেয়'};
    if (ex.containsKey(stem)) return _p(ex[stem]!);
    return _p(_vStem ? '${stem}য়' : '${stem}ে');
  }

  String get past {
    const ex = {
      'যা': 'গেল', 'আস': 'এল', 'হ': 'হল', 'দে': 'দিল', 'নে': 'নিল',
      'পা': 'পেল', 'খা': 'খেল', 'ঘুমা': 'ঘুমাল', 'শোন': 'শুনল',
      'বোঝ': 'বুঝল', 'শেখ': 'শিখল', 'লেখ': 'লিখল',
    };
    if (ex.containsKey(stem)) return _p(ex[stem]!);
    return _p('${stem}ল');
  }

  String get pastHon {
    const ex = {'যা': 'গেলেন', 'আস': 'এলেন', 'হ': 'হলেন', 'দে': 'দিলেন', 'নে': 'নিলেন'};
    if (ex.containsKey(stem)) return _p(ex[stem]!);
    return _p('${past.split(' ').last}েন');
  }

  String get future {
    const ex = {'শেখ': 'শিখবে', 'লেখ': 'লিখবে', 'শোন': 'শুনবে', 'বোঝ': 'বুঝবে'};
    if (ex.containsKey(stem)) return _p(ex[stem]!);
    return _p('${stem}বে');
  }

  String get prog {
    const ex = {
      'যা': 'যাচ্ছে', 'খা': 'খাচ্ছে', 'হ': 'হচ্ছে', 'দে': 'দিচ্ছে',
      'নে': 'নিচ্ছে', 'পা': 'পাচ্ছে', 'ঘুমা': 'ঘুমাচ্ছে', 'শেখ': 'শিখছে',
      'লেখ': 'লিখছে', 'শোন': 'শুনছে', 'বোঝ': 'বুঝছে',
    };
    if (ex.containsKey(stem)) return _p(ex[stem]!);
    return _p('${stem}ছে');
  }

  String get hon {
    const ex = {'যা': 'যান', 'খা': 'খান', 'হ': 'হন', 'দে': 'দেন', 'নে': 'নেন', 'পা': 'পান', 'ঘুমা': 'ঘুমান'};
    if (ex.containsKey(stem)) return _p(ex[stem]!);
    return _p('${stem}েন');
  }

  String get imperative {
    const ex = {'যা': 'যান', 'খা': 'খান', 'হ': 'হন', 'দে': 'দিন', 'নে': 'নিন', 'পা': 'পান', 'ঘুমা': 'ঘুমান', 'শেখ': 'শিখুন', 'লেখ': 'লিখুন', 'শোন': 'শুনুন', 'বোঝ': 'বুঝুন'};
    if (ex.containsKey(stem)) return _p(ex[stem]!);
    return _p('${stem}ুন');
  }

  String get infinitive {
    const ex = {
      'যা': 'যেতে', 'খা': 'খেতে', 'হ': 'হতে', 'দে': 'দিতে', 'নে': 'নিতে',
      'পা': 'পেতে', 'ঘুমা': 'ঘুমাতে', 'শেখ': 'শিখতে', 'লেখ': 'লিখতে',
      'শোন': 'শুনতে', 'বোঝ': 'বুঝতে',
    };
    if (ex.containsKey(stem)) return _p(ex[stem]!);
    return _p('${stem}তে');
  }

  String get participle {
    const ex = {
      'যা': 'গিয়ে', 'খা': 'খেয়ে', 'হ': 'হয়ে', 'দে': 'দিয়ে', 'নে': 'নিয়ে',
      'পা': 'পেয়ে', 'ঘুমা': 'ঘুমিয়ে', 'আস': 'এসে', 'শেখ': 'শিখে',
      'লেখ': 'লিখে', 'শোন': 'শুনে', 'বোঝ': 'বুঝে', 'জান': 'জেনে',
      'হাস': 'হেসে', 'থাক': 'থেকে',
    };
    if (ex.containsKey(stem)) return _p(ex[stem]!);
    return _p('${stem}ে');
  }

  String get conditional {
    const ex = {
      'যা': 'গেলে', 'খা': 'খেলে', 'হ': 'হলে', 'দে': 'দিলে', 'নে': 'নিলে',
      'পা': 'পেলে', 'ঘুমা': 'ঘুমালে', 'আস': 'এলে', 'শেখ': 'শিখলে',
      'লেখ': 'লিখলে', 'শোন': 'শুনলে', 'বোঝ': 'বুঝলে',
    };
    if (ex.containsKey(stem)) return _p(ex[stem]!);
    return _p('${stem}লে');
  }

  String get pastNeg => _p('${present.split(' ').last}নি');

  String get we {
    const ex = {'যা': 'যাই', 'খা': 'খাই', 'হ': 'হই', 'দে': 'দিই', 'নে': 'নিই', 'পা': 'পাই', 'ঘুমা': 'ঘুমাই', 'শেখ': 'শিখি', 'লেখ': 'লিখি', 'শোন': 'শুনি', 'বোঝ': 'বুঝি'};
    if (ex.containsKey(stem)) return _p(ex[stem]!);
    return _p('${stem}ই');
  }

  String get whileDoing {
    final inf = infinitive;
    final lastWord = inf.split(' ').last;
    return '$inf $lastWord';
  }
}

// ---------- বাংলা উচ্চারণ (হ্যাঙ্গুল -> বাংলা) ----------

const _ini = [
  'ক', 'ক', 'ন', 'দ', 'দ', 'র', 'ম', 'ব', 'ব', 'স',
  'স', '', 'জ', 'জ', 'ছ', 'খ', 'থ', 'ফ', 'হ',
];
const _vowI = [
  'আ', 'অ্যা', 'ইয়া', 'ইয়্যা', 'অ', 'এ', 'ইয়ো', 'ইয়ে', 'ও', 'ওয়া',
  'ওয়্যা', 'ওয়ে', 'ইয়ো', 'উ', 'উয়ো', 'উয়ে', 'উই', 'ইয়ু', 'উ', 'উই', 'ই',
];
const _vowS = [
  'া', '্যা', 'িয়া', 'িয়্যা', '', 'ে', 'িয়ো', 'িয়ে', 'ো', 'োয়া',
  'োয়্যা', 'োয়ে', 'িয়ো', 'ু', 'ুয়ো', 'ুয়ে', 'ুই', 'িয়ু', 'ু', 'ুই', 'ি',
];
const _fin = [
  '', 'ক', 'ক', 'ক', 'ন', 'ন', 'ন', 'ত', 'ল', 'ক', 'ম', 'ল', 'ল', 'ল',
  'প', 'ল', 'ম', 'প', 'প', 'ত', 'ত', 'ং', 'ত', 'ত', 'ক', 'ত', 'প', 'ত',
];

String pronBn(String text) => pronBnKo(text);

String _pronBnOld(String text) {
  final b = StringBuffer();
  var wordInitial = true;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (!_isHangul(ch)) {
      b.write(ch);
      wordInitial = true;
      continue;
    }
    final d = _decomp(ch);
    var cons = _ini[d[0]];
    if (d[0] == 0 && !wordInitial) cons = 'গ';
    if (cons.isNotEmpty) {
      b.write(d[1] == 4 ? cons : cons + _vowS[d[1]]);
    } else {
      b.write(_vowI[d[1]]);
    }
    b.write(_fin[d[2]]);
    wordInitial = false;
  }
  return b.toString();
}

// ---------- রূপের তালিকা তৈরি ----------

bool _isVerb(Word w) {
  final en = w.en.trim().toLowerCase();
  if (en.startsWith('to be ')) return false;
  if (en.startsWith('to ')) return true;
  if (w.ko == '있다' || w.ko == '없다') return false;
  final bn = _bnFirst(w.bn);
  return bn.endsWith('া') || bn.endsWith('ওয়া') || bn.endsWith('নো');
}

String _stemOf(String dict) =>
    _isHada(dict) ? '${_hadaBase(dict)}하' : _head(dict);

String _pastMod(String dict) => _withFinal(_futureStem(dict), 4);

String _ruleOf(String dict) {
  if (_isHada(dict)) return '하다 ক্রিয়া: 해 / 합니다 রূপ হয়';
  if (_dIrr.contains(dict)) return 'ㄷ অনিয়মিত: স্বরধ্বনির আগে ㄷ → ㄹ হয়';
  if (_bIrr.contains(dict)) return 'ㅂ অনিয়মিত: ㅂ → 우 / 워 হয়';
  if (_sIrr.contains(dict)) return 'ㅅ অনিয়মিত: স্বরধ্বনির আগে ㅅ বাদ যায়';
  if (_rIrr.contains(dict)) return '르 অনিয়মিত: 르 → 라 / 러 হয়';
  if (_hIrr.contains(dict)) return 'ㅎ অনিয়মিত: ㅎ বাদ গিয়ে ㅐ হয়';
  final stem = _head(dict);
  if (_batchim(stem) && _decomp(_last(stem))[2] == 8) {
    return 'ㄹ-শেষ মূল: কিছু রূপে ㄹ বাদ যায়';
  }
  return 'নিয়মিত (Regular)';
}

const _nounDa = {'바다'};

String _typeOf(Word w) {
  final ko = w.ko.trim();
  if (!ko.endsWith('다') || ko.length < 2) return 'noun';
  if (_nounDa.contains(ko)) return 'noun';
  return _isVerb(w) ? 'verb' : 'adj';
}

String _enBase(Word w, bool verb) {
  var en = w.en.trim().toLowerCase();
  if (en.startsWith('to be ')) en = en.substring(6);
  if (en.startsWith('to ')) en = en.substring(3);
  en = en.split(',').first.trim();
  return en;
}

String _enPast(String base) {
  const irr = {
    'go': 'went', 'eat': 'ate', 'see': 'saw', 'come': 'came',
    'buy': 'bought', 'read': 'read', 'write': 'wrote', 'speak': 'spoke',
    'take': 'took', 'give': 'gave', 'make': 'made', 'do': 'did',
    'run': 'ran', 'swim': 'swam', 'drink': 'drank', 'sing': 'sang',
    'sit': 'sat', 'stand': 'stood', 'meet': 'met', 'teach': 'taught',
    'think': 'thought', 'bring': 'brought', 'sleep': 'slept',
    'keep': 'kept', 'feel': 'felt', 'leave': 'left', 'say': 'said',
    'hear': 'heard', 'sell': 'sold', 'tell': 'told', 'win': 'won',
    'lose': 'lost', 'pay': 'paid', 'send': 'sent', 'build': 'built',
    'grow': 'grew', 'know': 'knew', 'drive': 'drove', 'forget': 'forgot',
    'begin': 'began', 'break': 'broke', 'choose': 'chose', 'wear': 'wore',
    'catch': 'caught', 'fight': 'fought', 'find': 'found', 'have': 'had',
    'get': 'got', 'put': 'put', 'cut': 'cut', 'hit': 'hit', 'set': 'set',
    'be': 'was',
  };
  if (irr.containsKey(base)) return irr[base]!;
  if (base.endsWith('e')) return '${base}d';
  if (base.length > 1 &&
      base.endsWith('y') &&
      !'aeiou'.contains(base[base.length - 2])) {
    return '${base.substring(0, base.length - 1)}ied';
  }
  return '${base}ed';
}

const _verbFrames = <String, _Frame>{
  '가다': _Frame('학교에', 'স্কুলে', 'স্থান + পার্টিকেল 에'),
  '오다': _Frame('집에', 'বাড়িতে', 'স্থান + পার্টিকেল 에'),
  '먹다': _Frame('밥을', 'ভাত', 'কর্ম + পার্টিকেল 을'),
  '마시다': _Frame('물을', 'পানি', 'কর্ম + পার্টিকেল 을'),
  '보다': _Frame('영화를', 'সিনেমা', 'কর্ম + পার্টিকেল 을'),
  '공부하다': _Frame('한국어를', 'কোরিয়ান ভাষা', 'কর্ম + পার্টিকেল 를'),
  '읽다': _Frame('책을', 'বই', 'কর্ম + পার্টিকেল 을'),
  '쓰다': _Frame('편지를', 'চিঠি', 'কর্ম + পার্টিকেল 를'),
  '듣다': _Frame('음악을', 'গান', 'কর্ম + পার্টিকেল 을'),
  '사다': _Frame('책을', 'বই', 'কর্ম + পার্টিকেল 을'),
  '만나다': _Frame('친구를', 'বন্ধুকে', 'কর্ম + পার্টিকেল 를'),
  '일하다': _Frame('공장에서', 'কারখানায়', 'কাজের স্থান + পার্টিকেল 에서'),
  '자다': _Frame('집에서', 'বাড়িতে', 'স্থান + পার্টিকেল 에서'),
  '일어나다': _Frame('아침에', 'সকালে', 'সময় + পার্টিকেল 에'),
  '운동하다': _Frame('공원에서', 'পার্কে', 'স্থান + পার্টিকেল 에서'),
  '요리하다': _Frame('음식을', 'খাবার', 'কর্ম + পার্টিকেল 을'),
  '전화하다': _Frame('친구에게', 'বন্ধুকে', 'গ্রহীতা + পার্টিকেল 에게'),
  '말하다': _Frame('한국어로', 'কোরিয়ান ভাষায়', 'মাধ্যম + পার্টিকেল 로'),
  '배우다': _Frame('한국어를', 'কোরিয়ান ভাষা', 'কর্ম + পার্টিকেল 를'),
  '가르치다': _Frame('한국어를', 'কোরিয়ান ভাষা', 'কর্ম + পার্টিকেল 를'),
  '도와주다': _Frame('친구를', 'বন্ধুকে', 'কর্ম + পার্টিকেল 를'),
  '돕다': _Frame('친구를', 'বন্ধুকে', 'কর্ম + পার্টিকেল 를'),
  '만들다': _Frame('음식을', 'খাবার', 'কর্ম + পার্টিকেল 을'),
  '열다': _Frame('문을', 'দরজা', 'কর্ম + পার্টিকেল 을'),
  '닫다': _Frame('문을', 'দরজা', 'কর্ম + পার্টিকেল 을'),
  '입다': _Frame('옷을', 'কাপড়', 'কর্ম + পার্টিকেল 을'),
  '신다': _Frame('신발을', 'জুতা', 'কর্ম + পার্টিকেল 을'),
  '타다': _Frame('버스를', 'বাস', 'কর্ম + পার্টিকেল 를'),
  '내리다': _Frame('버스에서', 'বাস থেকে', 'স্থান + পার্টিকেল 에서'),
  '걷다': _Frame('공원에서', 'পার্কে', 'স্থান + পার্টিকেল 에서'),
  '뛰다': _Frame('공원에서', 'পার্কে', 'স্থান + পার্টিকেল 에서'),
  '앉다': _Frame('의자에', 'চেয়ারে', 'স্থান + পার্টিকেল 에'),
  '서다': _Frame('여기에', 'এখানে', 'স্থান + পার্টিকেল 에'),
  '주다': _Frame('선물을', 'উপহার', 'কর্ম + পার্টিকেল 을'),
  '받다': _Frame('선물을', 'উপহার', 'কর্ম + পার্টিকেল 을'),
  '찾다': _Frame('길을', 'রাস্তা', 'কর্ম + পার্টিকেল 을'),
  '기다리다': _Frame('친구를', 'বন্ধুকে', 'কর্ম + পার্টিকেল 를'),
  '준비하다': _Frame('시험을', 'পরীক্ষা', 'কর্ম + পার্টিকেল 을'),
  '시작하다': _Frame('공부를', 'পড়াশোনা', 'কর্ম + পার্টিকেল 를'),
  '살다': _Frame('한국에서', 'কোরিয়ায়', 'স্থান + পার্টিকেল 에서'),
  '끝나다': _Frame('수업이', 'ক্লাস', 'কর্তা + পার্টিকেল 이', subjectFrame: true),
  '죽다': _Frame('사람은', 'মানুষ', 'বিষয় + পার্টিকেল 은', subjectFrame: true),
};

const _adjFrames = <String, _AdjFrame>{
  '맛있다': _AdjFrame('음식이', 'খাবার', '음식', 'খাবার'),
  '춥다': _AdjFrame('날씨가', 'আবহাওয়া', '날씨', 'আবহাওয়া'),
  '덥다': _AdjFrame('날씨가', 'আবহাওয়া', '날씨', 'আবহাওয়া'),
  '좋다': _AdjFrame('날씨가', 'আবহাওয়া', '날씨', 'আবহাওয়া'),
  '크다': _AdjFrame('집이', 'বাড়ি', '집', 'বাড়ি'),
  '작다': _AdjFrame('집이', 'বাড়ি', '집', 'বাড়ি'),
  '예쁘다': _AdjFrame('꽃이', 'ফুল', '꽃', 'ফুল'),
  '바쁘다': _AdjFrame('저는', 'আমি', '저', 'আমি'),
  '아프다': _AdjFrame('머리가', 'মাথা', '머리', 'মাথা'),
  '피곤하다': _AdjFrame('저는', 'আমি', '저', 'আমি'),
  '행복하다': _AdjFrame('저는', 'আমি', '저', 'আমি'),
  '어렵다': _AdjFrame('한국어가', 'কোরিয়ান ভাষা', '한국어', 'কোরিয়ান ভাষা'),
  '쉽다': _AdjFrame('한국어가', 'কোরিয়ান ভাষা', '한국어', 'কোরিয়ান ভাষা'),
  '비싸다': _AdjFrame('옷이', 'কাপড়', '옷', 'কাপড়'),
  '싸다': _AdjFrame('옷이', 'কাপড়', '옷', 'কাপড়'),
  '빠르다': _AdjFrame('차가', 'গাড়ি', '차', 'গাড়ি'),
  '느리다': _AdjFrame('차가', 'গাড়ি', '차', 'গাড়ি'),
  '많다': _AdjFrame('사람이', 'মানুষ', '사람', 'মানুষ'),
  '적다': _AdjFrame('사람이', 'মানুষ', '사람', 'মানুষ'),
  '가깝다': _AdjFrame('학교가', 'স্কুল', '학교', 'স্কুল'),
  '멀다': _AdjFrame('학교가', 'স্কুল', '학교', 'স্কুল'),
  '무겁다': _AdjFrame('가방이', 'ব্যাগ', '가방', 'ব্যাগ'),
  '가볍다': _AdjFrame('가방이', 'ব্যাগ', '가방', 'ব্যাগ'),
  '뜨겁다': _AdjFrame('물이', 'পানি', '물', 'পানি'),
  '차갑다': _AdjFrame('물이', 'পানি', '물', 'পানি'),
  '길다': _AdjFrame('길이', 'রাস্তা', '길', 'রাস্তা'),
  '짧다': _AdjFrame('시간이', 'সময়', '시간', 'সময়'),
};

// passive / causative: [রূপ, উদাহরণ বাক্য, বাংলায় অর্থ]
const _passive = <String, List<String>>{
  '열다': ['열려요', '문이 열려요.', 'দরজা খোলে।'],
  '닫다': ['닫혀요', '문이 닫혀요.', 'দরজা বন্ধ হয়।'],
  '보다': ['보여요', '산이 보여요.', 'পাহাড় দেখা যায়।'],
  '듣다': ['들려요', '소리가 들려요.', 'শব্দ শোনা যায়।'],
  '읽다': ['읽혀요', '책이 읽혀요.', 'বইটি পড়া হয়।'],
  '쓰다': ['쓰여요', '글씨가 쓰여요.', 'লেখাটি লেখা হয়।'],
  '만들다': ['만들어져요', '음식이 만들어져요.', 'খাবার তৈরি হয়।'],
};
const _causative = <String, List<String>>{
  '먹다': ['먹여요', '엄마가 아이에게 밥을 먹여요.', 'মা শিশুকে ভাত খাওয়ান।'],
  '입다': ['입혀요', '엄마가 아이에게 옷을 입혀요.', 'মা শিশুকে কাপড় পরান।'],
  '자다': ['재워요', '엄마가 아이를 재워요.', 'মা শিশুকে ঘুম পাড়ান।'],
  '웃다': ['웃겨요', '친구가 저를 웃겨요.', 'বন্ধু আমাকে হাসায়।'],
  '울다': ['울려요', '슬픈 영화가 저를 울려요.', 'দুঃখের সিনেমা আমাকে কাঁদায়।'],
  '알다': ['알려요', '선생님이 소식을 알려요.', 'শিক্ষক খবর জানান।'],
  '살다': ['살려요', '의사가 환자를 살려요.', 'ডাক্তার রোগীকে বাঁচান।'],
};

Lesson buildLesson(Word w) {
  final type = _typeOf(w);
  if (type == 'noun') return _nounLesson(w);
  final dict = w.ko.trim();
  final verb = type == 'verb';
  final b = _Bn.of(w.bn);
  final adj = w.bn.trim().isEmpty ? '' : _bnFirst(w.bn);
  final stem = _stemOf(dict);
  final aeo = _aeo(dict);
  final past = _past(dict);
  final pastSt = _pastStem(dict);
  final eu = _eu(dict);
  final fut = _futureStem(dict);
  final presMod = _presMod(dict, verb);
  final pastMod = _pastMod(dict);
  final repStem = _head(_plainPres(dict, true));
  final enB = _enBase(w, verb);
  final entries = <FormEntry>[];

  String joinP(List<List<String>> ps) => ps.map((e) => e[0]).join(' ');

  void add(String cat, String name, String pattern, String ko, String bn,
      String en, List<List<String>> parts, String exBn, String explain,
      {String end = '.'}) {
    entries.add(FormEntry(
      category: cat,
      name: name,
      pattern: pattern,
      ko: ko,
      bn: bn,
      en: enB.isEmpty ? '' : en,
      example: '${joinP(parts)}$end',
      exampleBn: exBn,
      explain: explain,
      parts: parts,
    ));
  }

  if (verb) {
    final fr = _verbFrames[dict] ??
        const _Frame('매일', 'প্রতিদিন', 'সময় (প্রতিদিন)');
    String pastI() {
      final x = b.past.split(' ');
      x[x.length - 1] = '${x.last}ম';
      return x.join(' ');
    }

    String futI() {
      final x = b.future.split(' ');
      var l = x.last;
      if (l.endsWith('বে')) l = '${l.substring(0, l.length - 2)}ব';
      x[x.length - 1] = l;
      return x.join(' ');
    }

    String progI() {
      final x = b.prog.split(' ');
      var l = x.last;
      if (l.endsWith('চ্ছে')) {
        l = '${l.substring(0, l.length - 4)}চ্ছি';
      } else if (l.endsWith('ছে')) {
        l = '${l.substring(0, l.length - 2)}ছি';
      }
      x[x.length - 1] = l;
      return x.join(' ');
    }

    final presT = fr.subjectFrame ? b.present : b.we;
    final pastT = fr.subjectFrame ? b.past : pastI();
    final futT = fr.subjectFrame ? b.future : futI();
    String exB(String tail) =>
        fr.subjectFrame ? '${fr.compBn} $tail।' : 'আমি ${fr.compBn} $tail।';

    List<List<String>> vp(String form,
        {String subj = '저는',
        String subjBn = 'আমি',
        bool noSubj = false,
        List<List<String>> tail = const []}) {
      final ps = <List<String>>[];
      if (fr.subjectFrame) {
        ps.add([fr.comp, fr.role]);
      } else {
        if (!noSubj) ps.add([subj, 'কর্তা/বিষয় ($subjBn)']);
        ps.add([fr.comp, fr.role]);
      }
      ps.add([form, 'ক্রিয়ার রূপ']);
      ps.addAll(tail);
      return ps;
    }

    const cTense = 'কাল (Tense)';
    const cNeg = 'ইতিবাচক ও না-বোধক';
    const cType = 'বাক্যের ধরন';
    const cModal = 'ইচ্ছা, ক্ষমতা ও মডাল';
    const cConn = 'শর্ত ও সংযোগ';
    const cOther = 'অন্যান্য রূপ';
    const cLevel = 'ভদ্রতার স্তর';

    add(cTense, 'বর্তমান কাল (ভদ্র)', '-아/어요', '$aeo요', b.present,
        'I $enB', vp('$aeo요'), exB(presT),
        'বর্তমানের ভদ্র রূপ। দৈনন্দিন কথাবার্তায় সবচেয়ে বেশি ব্যবহৃত হয়।');
    add(cTense, 'অতীত কাল (ভদ্র)', '-았/었어요', '$past요', b.past,
        'I ${_enPast(enB)}', vp('$past요'), exB(pastT),
        'অতীতের ভদ্র রূপ। শেষ হয়ে যাওয়া কাজ বোঝায়।');
    add(cTense, 'ভবিষ্যৎ কাল', '-(으)ㄹ 거예요', '$fut 거예요', b.future,
        'I will $enB', vp('$fut 거예요'), exB(futT),
        'ভবিষ্যৎ পরিকল্পনা বা অনুমান বোঝায়।');
    add(cTense, 'অতীত অভিজ্ঞতা', '-(으)ㄴ 적이 있어요', '$pastMod 적이 있어요',
        '${b.full}র অভিজ্ঞতা আছে', 'I have done it before',
        vp('$pastMod 적이 있어요'), exB('${b.full}র অভিজ্ঞতা আছে'),
        'আগে কখনো এই কাজ করার অভিজ্ঞতা আছে বোঝায়।');
    add(cTense, 'চলমান কাজ', '-고 있어요', '$stem고 있어요', b.prog,
        'I am doing it now', vp('$stem고 있어요'),
        exB(fr.subjectFrame ? b.prog : progI()),
        'কাজটি এখন চলছে বোঝায়।');
    add(cTense, 'সম্পূর্ণ শেষ কাজ', '-아/어 버렸어요', '$aeo 버렸어요',
        '${b.participle} ফেলেছি', 'I have completely done it',
        vp('$aeo 버렸어요'), exB('${b.participle} ফেলেছি'),
        'কাজটি পুরোপুরি শেষ হয়ে গেছে বোঝায়।');

    add(cNeg, 'না-বোধক (안)', '안 + -아/어요', '안 $aeo요', '${b.present} না',
        'I do not $enB', vp('안 $aeo요'), exB('$presT না'),
        'ক্রিয়ার আগে 안 বসিয়ে সহজ না-বোধক করা হয়।');
    add(cNeg, 'না-বোধক (-지 않다)', '-지 않아요', '$stem지 않아요',
        '${b.present} না', 'I do not $enB', vp('$stem지 않아요'),
        exB('$presT না'), 'আনুষ্ঠানিক ও লেখায় বেশি ব্যবহৃত না-বোধক রূপ।');
    add(cNeg, 'অক্ষমতা (못)', '못 + -아/어요', '못 $aeo요',
        '${b.infinitive} পারে না', 'I cannot $enB', vp('못 $aeo요'),
        exB('${b.infinitive} পারি না'), 'পারি না / সম্ভব নয় বোঝায়।');
    add(cNeg, 'অক্ষমতা (-ㄹ 수 없다)', '-(으)ㄹ 수 없어요', '$fut 수 없어요',
        '${b.infinitive} পারে না', 'I cannot $enB', vp('$fut 수 없어요'),
        exB('${b.infinitive} পারি না'), 'ক্ষমতা বা সম্ভাবনা নেই বোঝায়।');
    add(cNeg, 'অতীত না-বোধক', '-지 않았어요', '$stem지 않았어요', b.pastNeg,
        'I did not $enB', vp('$stem지 않았어요'),
        exB(fr.subjectFrame ? b.pastNeg : '${b.we}নি'),
        'অতীতে কাজটি হয়নি বোঝায়।');

    add(cType, 'বর্ণনামূলক বাক্য (লিখিত)', '-ㄴ다/는다', _plainPres(dict, true),
        b.present, 'I $enB', vp(_plainPres(dict, true)), exB(presT),
        'বই-পুস্তক ও লিখিত ভাষার বর্ণনামূলক রূপ।');
    add(cType, 'প্রশ্নবোধক বাক্য', '-아/어요?', '$aeo요?', '${b.hon}?',
        'Do you $enB?', vp('$aeo요', noSubj: true),
        'আপনি ${fr.compBn} ${b.hon}?', 'ভদ্রভাবে প্রশ্ন করার রূপ।',
        end: '?');
    add(cType, 'আদেশমূলক বাক্য', '-(으)세요', '$eu세요', b.imperative,
        'Please $enB', vp('$eu세요', noSubj: true),
        '${fr.compBn} ${b.imperative}।', 'ভদ্রভাবে আদেশ বা অনুরোধ করা হয়।');
    add(cType, 'প্রস্তাবমূলক বাক্য', '-(으)ㅂ시다', _propositive(dict),
        'চলুন ${b.we}', "Let's $enB",
        [
          ['같이', 'একসঙ্গে'],
          [fr.comp, fr.role],
          [_propositive(dict), 'প্রস্তাবের রূপ'],
        ],
        'চলুন ${fr.compBn} ${b.we}।', 'একসঙ্গে কিছু করার প্রস্তাব দেওয়া হয়।');
    add(cType, 'বিস্ময়সূচক বাক্য', '-네요', '$stem네요', '${b.present} তো!',
        'Oh, I $enB!', vp('$stem네요', noSubj: true),
        '${fr.compBn} ${b.present} তো!',
        'নতুন কিছু দেখে অবাক হওয়া বা উপলব্ধি বোঝায়।',
        end: '!');

    add(cModal, 'ইচ্ছা', '-고 싶어요', '$stem고 싶어요', '${b.infinitive} চাই',
        'I want to $enB', vp('$stem고 싶어요'), exB('${b.infinitive} চাই'),
        'নিজের ইচ্ছা প্রকাশ করা হয়।');
    add(cModal, 'ক্ষমতা', '-(으)ㄹ 수 있어요', '$fut 수 있어요',
        '${b.infinitive} পারে', 'I can $enB', vp('$fut 수 있어요'),
        exB('${b.infinitive} পারি'), 'কাজটি করতে পারা বোঝায়।');
    add(cModal, 'বাধ্যবাধকতা', '-아/어야 해요', '$aeo야 해요',
        '${b.infinitive} হবে', 'I must $enB', vp('$aeo야 해요'),
        exB('${b.infinitive} হবে'), 'কাজটি অবশ্যই করতে হবে বোঝায়।');
    add(cModal, 'অনুমতি', '-아/어도 돼요', '$aeo도 돼요',
        '${b.conditional}ও হবে', 'I may $enB', vp('$aeo도 돼요'),
        exB('${b.infinitive} পারি (অনুমতি আছে)'),
        'কাজটি করা যাবে / অনুমতি আছে বোঝায়।');
    add(cModal, 'নিষেধ', '-(으)면 안 돼요', '$eu면 안 돼요', '${b.full} যাবে না',
        'I must not $enB', vp('$eu면 안 돼요'), exB('${b.full} যাবে না'),
        'কাজটি করা নিষেধ বোঝায়।');
    add(cModal, 'পরিকল্পনা/ইচ্ছা', '-(으)려고 해요', '$eu려고 해요',
        '${b.infinitive}র পরিকল্পনা', 'I plan to $enB', vp('$eu려고 해요'),
        exB('${b.infinitive} পরিকল্পনা করছি'), 'কাজটি করার পরিকল্পনা বোঝায়।');
    add(cModal, 'অনুমান', '-는 것 같아요', '$presMod 것 같아요',
        '${b.present} মনে হয়', 'It seems to $enB',
        vp('$presMod 것 같아요', subj: '친구가', subjBn: 'বন্ধু'),
        'বন্ধু ${fr.compBn} ${b.present} মনে হয়।',
        'দেখে মনে হয় এমন অনুমান বোঝায়।');
    add(cModal, 'সম্ভাবনা', '-(으)ㄹ 수도 있어요', '$fut 수도 있어요',
        '${b.infinitive}ও পারে', 'I might $enB', vp('$fut 수도 있어요'),
        exB('${b.infinitive}ও পারি'), 'হতে পারে এমন সম্ভাবনা বোঝায়।');
    add(cModal, 'অনুমান/ইচ্ছা (-겠다)', '-겠어요', '$stem겠어요',
        '${b.future} হয়তো', 'I will probably $enB', vp('$stem겠어요'),
        exB('${b.future} হয়তো'), 'অনুমান বা দৃঢ় ইচ্ছা বোঝায়।');

    add(cConn, 'শর্ত (যদি)', '-(으)면', '$eu면', 'যদি ${b.conditional}',
        'If I $enB', vp('$eu면', tail: [
          ['행복해요', 'মূল বাক্য (খুশি হই)']
        ]), 'আমি ${fr.compBn} ${b.conditional} আমি খুশি হই।',
        'শর্ত বোঝায়: যদি কাজটি হয়, তাহলে…');
    add(cConn, 'কারণ/ক্রম', '-아/어서', '$aeo서', '${b.participle} (কারণে)',
        'Because I $enB', vp('$aeo서', tail: [
          ['기분이', 'কর্তা (মন)'],
          ['좋아요', 'বিশেষণ (ভালো)']
        ]), 'আমি ${fr.compBn} ${b.participle} আমার মন ভালো লাগে।',
        'কারণ বা এক কাজের পর আরেক কাজ বোঝায়।');
    add(cConn, 'কারণ (বলে)', '-(으)니까', '$eu니까', '${b.participle} বলে',
        'Because I $enB', vp('$eu니까', tail: [
          ['지금', 'সময়'],
          ['바빠요', 'বিশেষণ (ব্যস্ত)']
        ]), 'আমি ${fr.compBn} ${b.participle} বলে এখন ব্যস্ত আছি।',
        'কারণ বোঝায়, বিশেষ করে আদেশ/প্রস্তাবের আগে।');
    add(cConn, 'বিপরীত (কিন্তু)', '-지만', '$stem지만', '${b.present} কিন্তু',
        'I $enB but...', vp('$stem지만', tail: [
          ['피곤해요', 'বিশেষণ (ক্লান্ত)']
        ]), 'আমি ${fr.compBn} $presT কিন্তু ক্লান্ত।',
        'দুটি বিপরীত কথা যুক্ত করে।');
    add(cConn, 'ক্রম (এবং/তারপর)', '-고', '$stem고', '${b.participle} (তারপর)',
        'I $enB and...', vp('$stem고', tail: [
          ['쉬어요', 'ক্রিয়া (বিশ্রাম নিই)']
        ]), 'আমি ${fr.compBn} ${b.participle} বিশ্রাম নিই।',
        'এক কাজের পর আরেক কাজ বোঝায়।');
    add(cConn, 'বিকল্প (অথবা)', '-거나', '$stem거나', '${b.conditional} অথবা',
        'I $enB or...', vp('$stem거나', tail: [
          ['집에', 'স্থান'],
          ['있어요', 'ক্রিয়া (আছি)']
        ]), 'আমি ${fr.compBn} $presT অথবা বাড়িতে থাকি।',
        'দুটি বিকল্পের একটি বোঝায়।');
    if (dict != '가다' && dict != '오다') {
      add(cConn, 'উদ্দেশ্য (করতে যাওয়া)', '-(으)러', '$eu러',
          '${b.infinitive}র জন্য', 'To $enB', vp('$eu러', tail: [
            ['가요', 'ক্রিয়া (যাই)']
          ]), 'আমি ${fr.compBn} ${b.infinitive} যাই।',
          'কাজটি করার উদ্দেশ্যে যাওয়া বোঝায়।');
    }
    add(cConn, 'উদ্দেশ্য (জন্য)', '-기 위해서', '$stem기 위해서',
        '${b.full}র জন্য', 'In order to $enB', vp('$stem기 위해서', tail: [
          ['열심히', 'ক্রিয়া-বিশেষণ (মন দিয়ে)'],
          ['해요', 'ক্রিয়া (করি)']
        ]), 'আমি ${fr.compBn} ${b.full}র জন্য মন দিয়ে চেষ্টা করি।',
        'কাজটির উদ্দেশ্য বোঝায়।');
    final beforeTail = dict == '먹다'
        ? [
            ['손을', 'কর্ম (হাত)'],
            ['씻어요', 'ক্রিয়া (ধুই)']
          ]
        : [
            ['밥을', 'কর্ম (ভাত)'],
            ['먹어요', 'ক্রিয়া (খাই)']
          ];
    add(cConn, 'আগে', '-기 전에', '$stem기 전에', '${b.full}র আগে',
        'Before I $enB', vp('$stem기 전에', tail: beforeTail),
        dict == '먹다'
            ? 'আমি ${fr.compBn} ${b.full}র আগে হাত ধুই।'
            : 'আমি ${fr.compBn} ${b.full}র আগে ভাত খাই।',
        'এক কাজের আগে আরেক কাজ বোঝায়।');
    add(cConn, 'পরে', '-(으)ㄴ 후에', '$pastMod 후에', '${b.full}র পরে',
        'After I $enB', vp('$pastMod 후에', tail: [
          ['쉬어요', 'ক্রিয়া (বিশ্রাম নিই)']
        ]), 'আমি ${fr.compBn} ${b.full}র পর বিশ্রাম নিই।',
        'এক কাজ শেষ হওয়ার পর আরেক কাজ বোঝায়।');
    final whileTail = dict == '듣다'
        ? [
            ['친구와', 'সঙ্গী (বন্ধুর সঙ্গে)'],
            ['이야기해요', 'ক্রিয়া (কথা বলি)']
          ]
        : [
            ['음악을', 'কর্ম (গান)'],
            ['들어요', 'ক্রিয়া (শুনি)']
          ];
    add(cConn, 'করতে করতে', '-(으)면서', '$eu면서', b.whileDoing,
        'While I $enB', vp('$eu면서', tail: whileTail),
        dict == '듣다'
            ? 'আমি ${fr.compBn} ${b.whileDoing} বন্ধুর সঙ্গে কথা বলি।'
            : 'আমি ${fr.compBn} ${b.whileDoing} গান শুনি।',
        'একই সময়ে দুটি কাজ বোঝায়।');
    add(cConn, 'পর্যন্ত', '-(으)ㄹ 때까지', '$fut 때까지', '${b.full} পর্যন্ত',
        'Until I $enB', vp('$fut 때까지', tail: [
          ['기다려요', 'ক্রিয়া (অপেক্ষা করি)']
        ]), 'আমি ${fr.compBn} ${b.full} পর্যন্ত অপেক্ষা করি।',
        'কাজটি হওয়া পর্যন্ত বোঝায়।');
    add(cConn, 'কারণে', '-기 때문에', '$stem기 때문에', '${b.full}র কারণে',
        'Because I $enB', vp('$stem기 때문에', tail: [
          ['행복해요', 'বিশেষণ (খুশি হই)']
        ]), 'আমি ${fr.compBn} ${b.full}র কারণে খুশি হই।',
        'স্পষ্ট কারণ বোঝায়।');

    add(cOther, 'শোনা কথা (Reported)', '-대요', '$repStem대요',
        'শুনেছি ${b.present}', 'I heard he/she will $enB',
        vp('$repStem대요', subj: '친구가', subjBn: 'বন্ধু'),
        'বন্ধু ${fr.compBn} ${b.present} বলে শুনেছি।',
        'অন্যের কাছ থেকে শোনা কথা জানায়।');
    add(cOther, 'উদ্ধৃতি (Quotation)', '-다고 했어요', '$repStem다고 했어요',
        '${b.future} বলে বলল', 'He/she said he/she would $enB',
        vp('$repStem다고 했어요', subj: '친구가', subjBn: 'বন্ধু'),
        'বন্ধু বলল সে ${fr.compBn} ${b.future}।',
        'অন্যের কথা উদ্ধৃত করা হয়।');
    add(cOther, 'বর্তমান বিশেষণ রূপ', '-는', presMod, '${b.present} এমন',
        'Who/that $enB',
        [
          [fr.comp, fr.role],
          [presMod, 'বিশেষণ রূপ'],
          ['사람이', 'কর্তা (মানুষ)'],
          ['제 친구예요', 'বিধেয় (আমার বন্ধু)'],
        ],
        '${fr.compBn} ${b.full} মানুষটি আমার বন্ধু।',
        'ক্রিয়াকে বিশেষণের মতো ব্যবহার করে বিশেষ্য বর্ণনা করে।');
    add(cOther, 'অতীত বিশেষণ রূপ', '-(으)ㄴ', pastMod, '${b.past} এমন',
        'Who/that did $enB',
        [
          [fr.comp, fr.role],
          [pastMod, 'অতীত বিশেষণ রূপ'],
          ['사람이', 'কর্তা (মানুষ)'],
          ['제 친구예요', 'বিধেয় (আমার বন্ধু)'],
        ],
        '${fr.compBn} ${b.past} মানুষটি আমার বন্ধু।',
        'অতীতে কাজটি করেছে এমন ব্যক্তি/বস্তু বোঝায়।');
    add(cOther, 'ভবিষ্যৎ বিশেষণ রূপ', '-(으)ㄹ', fut, '${b.future} এমন',
        'Who/that will $enB',
        [
          [fr.comp, fr.role],
          [fut, 'ভবিষ্যৎ বিশেষণ রূপ'],
          ['사람이', 'কর্তা (মানুষ)'],
          ['제 친구예요', 'বিধেয় (আমার বন্ধু)'],
        ],
        '${fr.compBn} ${b.future} মানুষটি আমার বন্ধু।',
        'ভবিষ্যতে কাজটি করবে এমন ব্যক্তি/বস্তু বোঝায়।');
    add(cOther, 'বিশেষ্য রূপ', '-기', '$stem기', b.full, 'Doing: $enB',
        vp('$stem기를', tail: [
          ['좋아해요', 'ক্রিয়া (পছন্দ করি)']
        ]), 'আমি ${fr.compBn} ${b.full} পছন্দ করি।',
        'ক্রিয়াকে বিশেষ্য হিসেবে ব্যবহার করা হয়।');
    add(cOther, 'সম্মানসূচক বর্তমান', '-(으)십니다', '$eu십니다', b.hon,
        'He/she (honored) does $enB',
        vp('$eu십니다', subj: '선생님이', subjBn: 'শিক্ষক'),
        'শিক্ষক ${fr.compBn} ${b.hon}।',
        'সম্মানিত ব্যক্তির কাজ বোঝাতে ব্যবহৃত হয়।');
    add(cOther, 'করে দেখা', '-아/어 봐요', '$aeo 봐요', '${b.participle} দেখা',
        'Try to $enB', vp('$aeo 봐요', noSubj: true),
        '${fr.compBn} ${b.participle} দেখুন।', 'কাজটি করে দেখার পরামর্শ দেয়।');
    add(cOther, 'অনুরোধ', '-아/어 주세요', '$aeo 주세요',
        '${b.participle} দিন', 'Please $enB for me',
        vp('$aeo 주세요', noSubj: true), '${fr.compBn} ${b.imperative} দয়া করে।',
        'ভদ্রভাবে অনুরোধ করা হয়।');
    add(cOther, 'নিজে দেখা স্মৃতি', '-더라고요', '$stem더라고요',
        '${b.past} (নিজে দেখেছি)', 'I saw him/her $enB',
        vp('$stem더라고요', subj: '친구가', subjBn: 'বন্ধু'),
        'বন্ধু ${fr.compBn} ${b.past} (নিজে দেখেছি)।',
        'নিজে দেখা অতীত ঘটনা মনে করে বলা হয়।');
    add(cOther, 'মনে থাকা পটভূমি', '-던데요', '$stem던데요', '${b.past} তো',
        'I recall he/she did $enB',
        vp('$stem던데요', subj: '친구가', subjBn: 'বন্ধু'),
        'বন্ধু ${fr.compBn} ${b.past} তো।',
        'মনে থাকা ঘটনা পটভূমি হিসেবে বলা হয়।');
    if (_passive.containsKey(dict)) {
      final pv = _passive[dict]!;
      final words = pv[1].replaceAll('.', '').split(' ');
      add(cOther, 'কর্মবাচ্য (Passive)', '피동', pv[0], '${b.present} (কর্মবাচ্য)',
          'It is done', [
        for (var i = 0; i < words.length; i++)
          [words[i], i == words.length - 1 ? 'কর্মবাচ্য রূপ' : 'বাক্যের অংশ'],
      ], pv[2], 'কাজটি নিজে থেকে হয় এমন ভাব বোঝায়।');
    }
    if (_causative.containsKey(dict)) {
      final cv = _causative[dict]!;
      final words = cv[1].replaceAll('.', '').split(' ');
      add(cOther, 'প্রযোজক (Causative)', '사동', cv[0], '${b.present} (করায়)',
          'Make someone $enB', [
        for (var i = 0; i < words.length; i++)
          [words[i], i == words.length - 1 ? 'প্রযোজক রূপ' : 'বাক্যের অংশ'],
      ], cv[2], 'অন্য কাউকে দিয়ে কাজ করানো বোঝায়।');
    }

    add(cLevel, 'বন্ধুসুলভ বর্তমান (반말)', '-아/어', aeo, b.present,
        'I $enB (casual)', vp(aeo, subj: '나는', subjBn: 'আমি (বন্ধুসুলভ)'),
        exB(presT), 'ঘনিষ্ঠ বন্ধুদের মধ্যে ব্যবহৃত অনানুষ্ঠানিক রূপ।');
    add(cLevel, 'বন্ধুসুলভ অতীত (반말)', '-았/었어', past, b.past,
        'I ${_enPast(enB)} (casual)',
        vp(past, subj: '나는', subjBn: 'আমি (বন্ধুসুলভ)'), exB(pastT),
        'অতীতের অনানুষ্ঠানিক রূপ।');
    add(cLevel, 'আনুষ্ঠানিক বর্তমান', '-ㅂ니다/습니다', '${_formalStem(dict)}니다',
        b.hon, 'I $enB (formal)', vp('${_formalStem(dict)}니다'), exB(presT),
        'অফিস, সংবাদ ও আনুষ্ঠানিক পরিস্থিতির রূপ।');
    add(cLevel, 'আনুষ্ঠানিক অতীত', '-았/었습니다', '${pastSt}습니다', b.pastHon,
        'I ${_enPast(enB)} (formal)', vp('${pastSt}습니다'), exB(pastT),
        'অতীতের আনুষ্ঠানিক রূপ।');
    add(cLevel, 'সম্মানসূচক অতীত', '-(으)셨어요', '$eu셨어요', b.pastHon,
        'He/she (honored) did $enB',
        vp('$eu셨어요', subj: '선생님이', subjBn: 'শিক্ষক'),
        'শিক্ষক ${fr.compBn} ${b.pastHon}।',
        'সম্মানিত ব্যক্তির অতীত কাজ বোঝায়।');

    const cEps = 'EPS TOPIK অতিরিক্ত রূপ';
    add(cEps, 'প্রতিশ্রুতি', '-(으)ㄹ게요', '$fut게요',
        'আমি ${b.future} (কথা দিচ্ছি)', 'I will do it (promise)',
        vp('$fut게요'), exB(futT), 'বক্তার প্রতিশ্রুতি বা সিদ্ধান্ত বোঝায়।');
    add(cEps, 'পরামর্শ চাওয়া', '-(으)ㄹ까요?', '$fut까요', '${b.we} কি?',
        'Shall we do it?', vp('$fut까요'),
        '${fr.subjectFrame ? fr.compBn : 'আমি ${fr.compBn}'} ${b.we} কি?',
        'পরামর্শ বা মতামত চাইতে ব্যবহৃত হয়।', end: '?');
    add(cEps, 'করার পরপরই', '-자마자', '$stem자마자', '${b.participle}ই',
        'As soon as', vp('$stem자마자', tail: [['쉬어요', 'মূল বাক্য (বিশ্রাম নিই)']]),
        exB('${b.participle}ই বিশ্রাম নিই'),
        'একটি কাজ শেষ হওয়ার সঙ্গে সঙ্গেই আরেকটি কাজ বোঝায়।');
    add(cEps, 'করার পরে', '-고 나서', '$stem고 나서', '${b.participle} তারপর',
        'After doing', vp('$stem고 나서', tail: [['쉬어요', 'মূল বাক্য (বিশ্রাম নিই)']]),
        exB('${b.participle} তারপর বিশ্রাম নিই'),
        'আগের কাজ শেষ করে পরের কাজ বোঝায়।');
    add(cEps, 'করার পরে (ক্রম)', '-(으)ㄴ 다음에', '$pastMod 다음에',
        '${b.participle} পরে', 'After doing',
        vp('$pastMod 다음에', tail: [['쉬어요', 'মূল বাক্য (বিশ্রাম নিই)']]),
        exB('${b.participle} পরে বিশ্রাম নিই'),
        'কাজের ক্রম বোঝায়: আগে এটি, পরে অন্যটি।');
    add(cEps, 'করার আগে', '-기 전에', '$stem기 전에', '${b.infinitive} আগে',
        'Before doing', vp('$stem기 전에', tail: [['준비해요', 'মূল বাক্য (প্রস্তুতি নিই)']]),
        exB('${b.infinitive} আগে প্রস্তুতি নিই'),
        'কাজটি করার আগের সময় বোঝায়।');
    add(cEps, 'করার সময়জুড়ে', '-는 동안', '$presMod 동안',
        '${b.whileDoing} সময়', 'While doing',
        vp('$presMod 동안', tail: [['음악을 들어요', 'মূল বাক্য (গান শুনি)']]),
        exB('${b.whileDoing} সময় গান শুনি'),
        'কাজ চলার পুরো সময়জুড়ে বোঝায়।');
    add(cEps, 'করার পর থেকে', '-(으)ㄴ 지', '$pastMod 지',
        '${b.participle} পর থেকে', 'Since doing',
        vp('$pastMod 지', tail: [['오래됐어요', 'মূল বাক্য (অনেকদিন হয়েছে)']]),
        exB('${b.participle} পর থেকে অনেকদিন হয়েছে'),
        'কাজের পর কত সময় কেটেছে বোঝায়।');
    add(cEps, 'যাতে (উদ্দেশ্য)', '-도록', '$stem도록', '${b.infinitive} জন্য',
        'So that', vp('$stem도록', tail: [['노력해요', 'মূল বাক্য (চেষ্টা করি)']]),
        exB('${b.infinitive} জন্য চেষ্টা করি'),
        'উদ্দেশ্য বা যাতে এমন হয় বোঝায়।');
    add(cEps, 'কোরো না', '-지 말고', '$stem지 말고', '${b.full} না করে',
        'Do not do, instead', vp('$stem지 말고', tail: [['쉬어요', 'মূল বাক্য (বিশ্রাম নিন)']]),
        exB('${b.full} না করে বিশ্রাম নিন'),
        'এটি না করে অন্যটি করতে বলা হয়।');
    add(cEps, 'করার কারণে', '-는 바람에', '$presMod 바람에',
        '${b.participle} কারণে', 'Because of (unexpected)',
        vp('$presMod 바람에', tail: [['늦었어요', 'মূল বাক্য (দেরি হয়েছে)']]),
        exB('${b.participle} কারণে দেরি হয়েছে'),
        'অপ্রত্যাশিত কারণে খারাপ ফল বোঝায়।');
    add(cEps, 'করার সুযোগে', '-는 김에', '$presMod 김에',
        '${b.participle} সুযোগে', 'While at it',
        vp('$presMod 김에', tail: [['청소해요', 'মূল বাক্য (পরিষ্কার করি)']]),
        exB('${b.participle} সুযোগে পরিষ্কার করি'),
        'এক কাজের সুযোগে আরেক কাজও করা বোঝায়।');
    add(cEps, 'করার বদলে', '-는 대신에', '$presMod 대신에', '${b.full} বদলে',
        'Instead of', vp('$presMod 대신에', tail: [['쉬어요', 'মূল বাক্য (বিশ্রাম নিই)']]),
        exB('${b.full} বদলে বিশ্রাম নিই'), 'একটির বদলে অন্যটি বোঝায়।');
    add(cEps, 'করার মতো করে', '-는 대로', '$presMod 대로',
        '${b.participle} মতো করে', 'As / according to',
        vp('$presMod 대로', tail: [['따라해요', 'মূল বাক্য (অনুসরণ করি)']]),
        exB('${b.participle} মতো করে অনুসরণ করি'),
        'যেভাবে বলা বা করা হয় ঠিক সেভাবে বোঝায়।');
    add(cEps, 'কারণ (ব্যাখ্যা)', '-거든요', '$stem거든요', 'কারণ ${b.present}',
        'Because (explanation)', vp('$stem거든요'), exB('কারণ $presT'),
        'আগের কথার কারণ ব্যাখ্যা করতে ব্যবহৃত হয়।');
    add(cEps, 'হবে হয়তো (আশঙ্কা)', '-(으)ㄹ 텐데', '$fut 텐데',
        '${b.future} হয়তো', 'Probably will, but',
        vp('$fut 텐데', tail: [['걱정돼요', 'মূল বাক্য (চিন্তা হয়)']]),
        exB('${b.future} হয়তো, চিন্তা হয়'),
        'অনুমানসহ আশঙ্কা বা বিপরীত ভাব বোঝায়।');
    add(cEps, 'করতে হবে (সিদ্ধান্ত)', '-아/어야겠다', '$aeo야겠다',
        '${b.infinitive}ই হবে', 'I must do it (decision)', vp('$aeo야겠다'),
        exB('${b.infinitive}ই হবে'), 'নিজের সিদ্ধান্তে করতে হবে বোঝায়।');

    return Lesson('ক্রিয়া (Verb)', '$stem (মূল অংশ)', _ruleOf(dict), entries);
  }

  // ---------- বিশেষণ ----------
  final af = _adjFrames[dict] ??
      const _AdjFrame('이것은', 'এটি', '이것', 'এটি');
  List<List<String>> ap(String form, {List<List<String>> tail = const []}) => [
        [af.subj, 'কর্তা (${af.subjBn})'],
        [form, 'বিশেষণ রূপ'],
        ...tail,
      ];
  String exA(String tail) => '${af.subjBn} $tail।';
  final enAdj = enB;

  const cTense = 'কাল (Tense)';
  const cNeg = 'না-বোধক রূপ';
  const cType = 'বাক্যের ধরন';
  const cCmp = 'তুলনা ও মাত্রা';
  const cConn = 'শর্ত ও সংযোগ';
  const cOther = 'অন্যান্য রূপ';
  const cLevel = 'ভদ্রতার স্তর';

  add(cTense, 'বর্তমান (ভদ্র)', '-아/어요', '$aeo요', adj, 'It is $enAdj',
      ap('$aeo요'), exA(adj), 'বর্তমানের ভদ্র রূপ।');
  add(cTense, 'অতীত (ভদ্র)', '-았/었어요', '$past요', '$adj ছিল',
      'It was $enAdj', ap('$past요'), exA('$adj ছিল'), 'অতীতের ভদ্র রূপ।');
  add(cTense, 'ভবিষ্যৎ', '-(으)ㄹ 거예요', '$fut 거예요', '$adj হবে',
      'It will be $enAdj', ap('$fut 거예요'), exA('$adj হবে'),
      'ভবিষ্যতে এমন হবে বোঝায়।');
  add(cTense, 'অনুমান (-겠다)', '-겠어요', '$stem겠어요', '$adj হবে হয়তো',
      'It will probably be $enAdj', ap('$stem겠어요'), exA('$adj হবে হয়তো'),
      'অনুমান বোঝায়।');

  add(cNeg, 'না-বোধক', '-지 않아요', '$stem지 않아요', '$adj নয়',
      'It is not $enAdj', ap('$stem지 않아요'), exA('$adj নয়'),
      'বিশেষণের না-বোধক রূপ।');
  add(cNeg, 'অতীত না-বোধক', '-지 않았어요', '$stem지 않았어요', '$adj ছিল না',
      'It was not $enAdj', ap('$stem지 않았어요'), exA('$adj ছিল না'),
      'অতীতে এমন ছিল না বোঝায়।');
  add(cNeg, 'ভবিষ্যৎ না-বোধক', '-지 않을 거예요', '$stem지 않을 거예요',
      '$adj হবে না', 'It will not be $enAdj', ap('$stem지 않을 거예요'),
      exA('$adj হবে না'), 'ভবিষ্যতে এমন হবে না বোঝায়।');
  add(cNeg, 'না-বোধক (안)', '안 + -아/어요', '안 $aeo요', '$adj নয়',
      'It is not $enAdj', ap('안 $aeo요'), exA('$adj নয়'),
      'সহজ কথ্য না-বোধক রূপ।');

  add(cType, 'প্রশ্নবোধক বাক্য', '-아/어요?', '$aeo요?', '$adj?',
      'Is it $enAdj?', ap('$aeo요'), '${af.subjBn} কি $adj?',
      'ভদ্রভাবে প্রশ্ন করার রূপ।', end: '?');
  add(cType, 'বিস্ময়সূচক বাক্য', '-네요', '$stem네요', '$adj তো!',
      'Oh, it is $enAdj!', ap('$stem네요'), exA('$adj তো!'),
      'দেখে অবাক হওয়া বা উপলব্ধি বোঝায়।', end: '!');
  add(cType, 'বর্ণনামূলক (আনুষ্ঠানিক)', '-ㅂ니다/습니다',
      '${_formalStem(dict)}니다', adj, 'It is $enAdj (formal)',
      ap('${_formalStem(dict)}니다'), exA(adj), 'আনুষ্ঠানিক বর্ণনার রূপ।');

  add(cCmp, 'তুলনা (চেয়ে)', '보다', '${af.noun}보다 $aeo요', 'বেশি $adj',
      'More $enAdj', [
    ['이것은', 'কর্তা (এটি)'],
    ['${af.noun}보다', 'তুলনা (চেয়ে)'],
    ['$aeo요', 'বিশেষণ রূপ'],
  ], 'এটি ${af.nounBn}-এর চেয়ে বেশি $adj।',
      'দুটি জিনিসের মধ্যে তুলনা করা হয়।');
  add(cCmp, 'সর্বোচ্চ মাত্রা', '가장', '가장 $aeo요', 'সবচেয়ে $adj',
      'The most $enAdj', [
    ['이것은', 'কর্তা (এটি)'],
    ['가장', 'সবচেয়ে'],
    ['$aeo요', 'বিশেষণ রূপ'],
  ], 'এটি সবচেয়ে $adj।', 'সবগুলোর মধ্যে সবচেয়ে বেশি বোঝায়।');
  add(cCmp, 'মাত্রা (খুব)', '너무', '너무 $aeo요', 'খুবই $adj',
      'Very $enAdj', [
    [af.subj, 'কর্তা (${af.subjBn})'],
    ['너무', 'মাত্রা (খুব)'],
    ['$aeo요', 'বিশেষণ রূপ'],
  ], exA('খুবই $adj'), 'মাত্রা বেশি বোঝায়।');
  add(cCmp, 'হয়ে ওঠা', '-아/어지다', '$aeo져요', '$adj হয়ে যায়',
      'It becomes $enAdj', ap('$aeo져요'), exA('$adj হয়ে যায়'),
      'অবস্থার পরিবর্তন বোঝায়।');

  add(cConn, 'শর্ত (যদি)', '-(으)면', '$eu면', '$adj হলে',
      'If it is $enAdj', ap('$eu면', tail: [
        ['행복해요', 'মূল বাক্য (খুশি হই)']
      ]), '${af.subjBn} $adj হলে আমি খুশি হই।', 'শর্ত বোঝায়।');
  add(cConn, 'কারণ', '-아/어서', '$aeo서', '$adj বলে', 'Because it is $enAdj',
      ap('$aeo서', tail: [
        ['행복해요', 'মূল বাক্য (খুশি হই)']
      ]), '${af.subjBn} $adj বলে আমি খুশি হই।', 'কারণ বোঝায়।');
  add(cConn, 'কারণ (বলে)', '-(으)니까', '$eu니까', '$adj বলে (কারণ)',
      'Because it is $enAdj', ap('$eu니까', tail: [
        ['행복해요', 'মূল বাক্য (খুশি হই)']
      ]), '${af.subjBn} $adj বলে আমি খুশি হই।', 'কারণ বোঝায়।');
  add(cConn, 'বিপরীত (কিন্তু)', '-지만', '$stem지만', '$adj কিন্তু',
      'It is $enAdj but...', ap('$stem지만', tail: [
        ['조금', 'একটু'],
        ['아쉬워요', 'বিশেষণ (আফসোস হয়)']
      ]), '${af.subjBn} $adj কিন্তু একটু আফসোস হয়।',
      'দুটি বিপরীত কথা যুক্ত করে।');
  add(cConn, 'এবং', '-고', '$stem고', '$adj এবং', 'It is $enAdj and...',
      ap('$stem고', tail: [
        [dict == '좋다' ? '행복해요' : '좋아요', 'বিশেষণ (ভালো)']
      ]), '${af.subjBn} $adj এবং ভালো।', 'দুটি গুণ একসঙ্গে বোঝায়।');
  add(cConn, 'কারণে', '-기 때문에', '$stem기 때문에', '$adj বলে/কারণে',
      'Because it is $enAdj', ap('$stem기 때문에', tail: [
        ['행복해요', 'মূল বাক্য (খুশি হই)']
      ]), '${af.subjBn} $adj বলে আমি খুশি হই।', 'স্পষ্ট কারণ বোঝায়।');
  add(cConn, 'পটভূমি', '-는데', '$presMod데', '$adj তো',
      'It is $enAdj, and...', ap('$presMod데', tail: [
        ['조금', 'একটু'],
        ['아쉬워요', 'বিশেষণ (আফসোস হয়)']
      ]), '${af.subjBn} $adj তো, একটু আফসোস হয়।',
      'পটভূমি দিয়ে পরের কথা বলা হয়।');

  add(cOther, 'বিশেষণ রূপ (বিশেষ্যের আগে)', '-(으)ㄴ', presMod, '$adj এমন',
      'The $enAdj thing', [
    [presMod, 'বিশেষণ রূপ'],
    ['것이', 'কর্তা (জিনিসটি)'],
    ['좋아요', 'বিশেষণ (ভালো)'],
  ], '$adj জিনিসটি ভালো।', 'বিশেষ্যের আগে বসে বর্ণনা করে।');
  add(cOther, 'শোনা কথা (Reported)', '-대요', '$stem대요', 'শুনেছি $adj',
      'I heard it is $enAdj', ap('$stem대요'), 'শুনেছি ${af.subjBn} $adj।',
      'অন্যের কাছ থেকে শোনা কথা জানায়।');
  add(cOther, 'উদ্ধৃতি (Quotation)', '-다고 해요', '$stem다고 해요',
      '$adj বলে বলে', 'They say it is $enAdj', ap('$stem다고 해요'),
      '${af.subjBn} $adj বলে বলে।', 'অন্যের কথা উদ্ধৃত করা হয়।');
  add(cOther, 'অনুমান (মনে হয়)', '-는 것 같아요', '$presMod 것 같아요',
      '$adj মনে হয়', 'It seems $enAdj', ap('$presMod 것 같아요'),
      exA('$adj মনে হয়'), 'দেখে মনে হয় এমন অনুমান বোঝায়।');
  add(cOther, 'মনে হওয়া (দেখায়)', '-아/어 보여요', '$aeo 보여요',
      '$adj মনে হয়', 'It looks $enAdj', ap('$aeo 보여요'), exA('$adj মনে হয়'),
      'চেহারা দেখে মনে হওয়া বোঝায়।');
  add(cOther, 'নিজে দেখা স্মৃতি', '-더라고요', '$stem더라고요',
      '$adj ছিল (নিজে দেখেছি)', 'It was $enAdj (I saw it)',
      ap('$stem더라고요'), exA('$adj ছিল (নিজে দেখেছি)'),
      'নিজে দেখা অতীত অবস্থা মনে করে বলা হয়।');
  add(cOther, 'সম্মানসূচক প্রশ্ন', '-(으)세요?', '$eu세요?', '$adj কি?',
      'Is it $enAdj? (honored)', [
    ['$eu세요', 'সম্মানসূচক রূপ'],
  ], '$adj কি?', 'সম্মানিত ব্যক্তিকে জিজ্ঞেস করার রূপ।', end: '?');

  add(cLevel, 'বন্ধুসুলভ বর্তমান (반말)', '-아/어', aeo, adj,
      'It is $enAdj (casual)', ap(aeo), exA(adj),
      'ঘনিষ্ঠ বন্ধুদের মধ্যে ব্যবহৃত অনানুষ্ঠানিক রূপ।');
  add(cLevel, 'বন্ধুসুলভ অতীত (반말)', '-았/었어', past, '$adj ছিল',
      'It was $enAdj (casual)', ap(past), exA('$adj ছিল'),
      'অতীতের অনানুষ্ঠানিক রূপ।');
  add(cLevel, 'আনুষ্ঠানিক অতীত', '-았/었습니다', '${pastSt}습니다', '$adj ছিল',
      'It was $enAdj (formal)', ap('${pastSt}습니다'), exA('$adj ছিল'),
      'অতীতের আনুষ্ঠানিক রূপ।');

  return Lesson('বিশেষণ (Adjective)', '$stem (মূল অংশ)', _ruleOf(dict), entries);
}

Lesson _nounLesson(Word w) {
  final ko = w.ko.trim();
  final bn = w.bn.trim().isEmpty ? ko : _bnFirst(w.bn);
  final en = w.en.trim();
  final hasB = ko.isNotEmpty && _isHangul(_last(ko)) && _batchim(ko);
  final entries = <FormEntry>[];
  void add(String cat, String name, String pattern, String form, String bnM,
      String enM, List<List<String>> parts, String exBn, String explain,
      {String end = '.'}) {
    entries.add(FormEntry(
      category: cat,
      name: name,
      pattern: pattern,
      ko: form,
      bn: bnM,
      en: en.isEmpty ? '' : enM,
      example: '${parts.map((e) => e[0]).join(' ')}$end',
      exampleBn: exBn,
      explain: explain,
      parts: parts,
    ));
  }

  const cCop = 'মূল রূপ ও কপুলা';
  const cPart = 'পার্টিকেল (조사)';
  final cop = hasB ? '이에요' : '예요';
  final pastCop = hasB ? '이었어요' : '였어요';
  final negCop = hasB ? '이 아니에요' : '가 아니에요';

  add(cCop, 'ভদ্র পরিচয় রূপ', '이에요/예요', '$ko$cop', '$bn (হয়)',
      'It is $en', [
    ['이것은', 'কর্তা (এটি)'],
    ['$ko$cop', 'বিশেষ্য + কপুলা'],
  ], 'এটি $bn।', 'কোনো কিছু কী তা ভদ্রভাবে বলা হয়।');
  add(cCop, 'আনুষ্ঠানিক রূপ', '입니다', '$ko입니다', '$bn (হয়)',
      'It is $en (formal)', [
    ['이것은', 'কর্তা (এটি)'],
    ['$ko입니다', 'বিশেষ্য + কপুলা'],
  ], 'এটি $bn।', 'আনুষ্ঠানিক পরিচয়ের রূপ।');
  add(cCop, 'অতীত রূপ', '이었어요/였어요', '$ko$pastCop', '$bn ছিল',
      'It was $en', [
    ['이것은', 'কর্তা (এটি)'],
    ['$ko$pastCop', 'বিশেষ্য + অতীত কপুলা'],
  ], 'এটি $bn ছিল।', 'অতীতে এমন ছিল বোঝায়।');
  add(cCop, 'না-বোধক রূপ', '이/가 아니에요', '$ko$negCop', '$bn নয়',
      'It is not $en', [
    ['이것은', 'কর্তা (এটি)'],
    ['$ko$negCop', 'বিশেষ্য + না-বোধক কপুলা'],
  ], 'এটি $bn নয়।', 'কোনো কিছু নয় বোঝায়।');

  final topic = hasB ? '은' : '는';
  final subjP = hasB ? '이' : '가';
  final objP = hasB ? '을' : '를';
  final withP = hasB ? '과' : '와';
  final lastFinal = ko.isNotEmpty && _isHangul(_last(ko))
      ? _decomp(_last(ko))[2]
      : 0;
  final dirP = (!hasB || lastFinal == 8) ? '로' : '으로';

  add(cPart, 'বিষয় পার্টিকেল', '은/는', '$ko$topic', '$bn (বিষয় হিসেবে)',
      '$en (topic)', [
    ['$ko$topic', 'বিষয় + পার্টিকেল $topic'],
    ['중요합니다', 'বিশেষণ (গুরুত্বপূর্ণ)'],
  ], '$bn গুরুত্বপূর্ণ।', 'বাক্যের আলোচ্য বিষয় বোঝায়। 받침 থাকলে 은, না থাকলে 는।');
  add(cPart, 'কর্তা পার্টিকেল', '이/가', '$ko$subjP', '$bn (কর্তা হিসেবে)',
      '$en (subject)', [
    ['$ko$subjP', 'কর্তা + পার্টিকেল $subjP'],
    ['있습니다', 'ক্রিয়া (আছে)'],
  ], '$bn আছে।', 'বাক্যের কর্তা বোঝায়। 받침 থাকলে 이, না থাকলে 가।');
  add(cPart, 'কর্ম পার্টিকেল', '을/를', '$ko$objP', '$bn (কর্ম হিসেবে)',
      '$en (object)', [
    ['저는', 'কর্তা (আমি)'],
    ['$ko$objP', 'কর্ম + পার্টিকেল $objP'],
    ['좋아해요', 'ক্রিয়া (পছন্দ করি)'],
  ], 'আমি $bn পছন্দ করি।', 'ক্রিয়ার কর্ম বোঝায়। 받침 থাকলে 을, না থাকলে 를।');
  add(cPart, 'গন্তব্য/সময় পার্টিকেল', '에', '$ko에', '$bn-তে', 'to/at $en', [
    ['저는', 'কর্তা (আমি)'],
    ['$ko에', 'বিশেষ্য + পার্টিকেল 에'],
    ['관심이 있어요', 'বিধেয় (আগ্রহী)'],
  ], 'আমি $bnে আগ্রহী।', 'গন্তব্য, সময় বা অবস্থান বোঝায়।');
  add(cPart, 'কাজের স্থান পার্টিকেল', '에서', '$ko에서', '$bn-তে (কাজের স্থান)',
      'at/in $en', [
    ['저는', 'কর্তা (আমি)'],
    ['$ko에서', 'স্থান + পার্টিকেল 에서'],
    ['한국어를 공부해요', 'কর্ম + ক্রিয়া (কোরিয়ান পড়ি)'],
  ], 'আমি $bnে কোরিয়ান পড়াশোনা করি।', 'কোনো কাজ কোথায় হয় তা বোঝায়।');
  add(cPart, 'গ্রহীতা পার্টিকেল', '에게', '$ko에게', '$bn-কে', 'to $en', [
    ['저는', 'কর্তা (আমি)'],
    ['$ko에게', 'গ্রহীতা + পার্টিকেল 에게'],
    ['선물을 줘요', 'কর্ম + ক্রিয়া (উপহার দিই)'],
  ], 'আমি $bnকে উপহার দিই।', 'কাউকে কিছু দেওয়া বোঝায়।');
  add(cPart, 'সঙ্গ পার্টিকেল', '와/과', '$ko$withP', '$bn-এর সঙ্গে',
      'with $en', [
    ['저는', 'কর্তা (আমি)'],
    ['$ko$withP', 'সঙ্গ + পার্টিকেল $withP'],
    ['함께 가요', 'ক্রিয়া (একসঙ্গে যাই)'],
  ], 'আমি $bn-এর সঙ্গে যাই।', 'সঙ্গে বোঝায়। 받침 থাকলে 과, না থাকলে 와।');
  add(cPart, 'সম্বন্ধ পার্টিকেল', '의', '$ko의', '$bn-এর', "of $en", [
    ['$ko의', 'সম্বন্ধ + পার্টিকেল 의'],
    ['이름이', 'কর্তা (নাম)'],
    ['뭐예요', 'প্রশ্ন (কী)'],
  ], '$bn-এর নাম কী?', 'মালিকানা বা সম্বন্ধ বোঝায়।', end: '?');
  add(cPart, 'দিক/মাধ্যম পার্টিকেল', '으로/로', '$ko$dirP', '$bn-এর দিকে',
      'toward/by $en', [
    ['저는', 'কর্তা (আমি)'],
    ['$ko$dirP', 'দিক + পার্টিকেল $dirP'],
    ['가요', 'ক্রিয়া (যাই)'],
  ], 'আমি $bn-এর দিকে যাই।', 'দিক বা মাধ্যম বোঝায়। ㄹ 받침 হলে 로।');
  add(cPart, 'ও পার্টিকেল', '도', '$ko도', '$bn-ও', '$en too', [
    ['$ko도', 'বিশেষ্য + পার্টিকেল 도'],
    ['중요합니다', 'বিশেষণ (গুরুত্বপূর্ণ)'],
  ], '$bnও গুরুত্বপূর্ণ।', 'ও/এবং বোঝায়।');
  add(cPart, 'শুধু পার্টিকেল', '만', '$ko만', 'শুধু $bn', 'only $en', [
    ['저는', 'কর্তা (আমি)'],
    ['$ko만', 'বিশেষ্য + পার্টিকেল 만'],
    ['좋아해요', 'ক্রিয়া (পছন্দ করি)'],
  ], 'আমি শুধু $bn পছন্দ করি।', 'শুধু এটাই বোঝায়।');
  add(cPart, 'থেকে পার্টিকেল', '부터', '$ko부터', '$bn থেকে', 'from $en', [
    ['$ko부터', 'বিশেষ্য + পার্টিকেল 부터'],
    ['시작해요', 'ক্রিয়া (শুরু করি)'],
  ], '$bn থেকে শুরু করি।', 'শুরু বোঝায়।');
  add(cPart, 'পর্যন্ত পার্টিকেল', '까지', '$ko까지', '$bn পর্যন্ত', 'until $en',
      [
        ['$ko까지', 'বিশেষ্য + পার্টিকেল 까지'],
        ['걸어가요', 'ক্রিয়া (হেঁটে যাই)'],
      ], '$bn পর্যন্ত হেঁটে যাই।', 'শেষ সীমা বোঝায়।');
  add(cPart, 'তুলনা পার্টিকেল', '보다', '$ko보다', '$bn-এর চেয়ে',
      'than $en', [
    ['이것은', 'কর্তা (এটি)'],
    ['$ko보다', 'তুলনা + পার্টিকেল 보다'],
    ['큽니다', 'বিশেষণ (বড়)'],
  ], 'এটি $bn-এর চেয়ে বড়।', 'তুলনায় চেয়ে বোঝায়।');
  add(cPart, 'মতো পার্টিকেল', '처럼', '$ko처럼', '$bn-এর মতো', 'like $en', [
    ['저는', 'কর্তা (আমি)'],
    ['$ko처럼', 'বিশেষ্য + পার্টিকেল 처럼'],
    ['되고 싶어요', 'ক্রিয়া (হতে চাই)'],
  ], 'আমি $bn-এর মতো হতে চাই।', 'মতো/সদৃশ বোঝায়।');

  return Lesson('বিশেষ্য (Noun)', hasB ? '받침 আছে' : '받침 নেই',
      'পার্টিকেল 받침 অনুযায়ী বদলায়', entries);
}

// ---------- পেজ ----------


// ── সব রূপের সিরিয়াল তালিকা (ছবির ১–৪২ তালিকার মতো) ──────────────
List<List<String>> serialForms(Word w) {
  final type = _typeOf(w);
  final dict = w.ko.trim();
  if (type == 'noun') {
    return [for (final e in buildLesson(w).entries) [e.ko, e.bn]];
  }
  final verb = type == 'verb';
  final b = _Bn.of(w.bn);
  final adj = w.bn.trim().isEmpty ? '' : _bnFirst(w.bn);
  final stem = _stemOf(dict);
  final aeo = _aeo(dict);
  final past = _past(dict);
  final pastSt = _pastStem(dict);
  final eu = _eu(dict);
  final fut = _futureStem(dict);
  final presMod = _presMod(dict, verb);
  final pastMod = _pastMod(dict);
  final formal = '${_formalStem(dict)}니다';
  final reported =
      verb ? '${_head(_plainPres(dict, true))}대' : '$stem대';
  if (!verb) {
    return [
      [dict, adj],
      [aeo, adj],
      ['$aeo요', adj],
      [formal, adj],
      ['$aeo네', '$adj তো'],
      ['$aeo네요', '$adj তো'],
      ['$aeo구나', '$adj বটে'],
      ['$aeo군요', '$adj বটে'],
      ['$aeo잖아', '$adj তো (জানোই)'],
      ['$aeo잖아요', '$adj তো (জানোই)'],
      ['$aeo지', '$adj তো'],
      ['$aeo죠', '$adj তো'],
      [reported, 'নাকি $adj'],
      ['$reported요', 'নাকি $adj'],
      ['$aeo 보여', '$adj দেখাচ্ছে'],
      ['$aeo 보여요', '$adj দেখাচ্ছে'],
      ['$pastSt다', '$adj ছিল'],
      [past, '$adj ছিল'],
      ['$past요', '$adj ছিল'],
      ['$pastSt습니다', '$adj ছিল'],
      ['$pastSt네', '$adj ছিল তো'],
      ['$pastSt네요', '$adj ছিল তো'],
      ['$stem더라', '$adj ছিল (দেখেছি)'],
      ['$stem더라고요', '$adj ছিল (দেখেছি)'],
      ['$stem던데', '$adj ছিল তো'],
      ['$stem던데요', '$adj ছিল তো'],
      ['$pastSt겠다', '$adj হয়ে থাকবে'],
      ['$stem겠다', '$adj হবে হয়তো'],
      ['$stem겠어요', '$adj হবে হয়তো'],
      ['$stem겠네', '$adj হবে তো'],
      ['$stem겠네요', '$adj হবে তো'],
      ['$fut 거야', '$adj হবে'],
      ['$fut 거예요', '$adj হবে'],
      ['$fut 것 같아', '$adj হবে মনে হয়'],
      ['$fut 것 같아요', '$adj হবে মনে হয়'],
      ['$presMod 것 같아', '$adj মনে হয়'],
      ['$presMod 것 같아요', '$adj মনে হয়'],
      ['$stem지 않아', '$adj নয়'],
      ['$stem지 않아요', '$adj নয়'],
      ['$stem지 않았어', '$adj ছিল না'],
      ['$stem지 않았어요', '$adj ছিল না'],
      ['$stem지 않을 거야', '$adj হবে না'],
      ['$stem거든요', 'কারণ $adj'],
      ['$fut 텐데', '$adj হবে হয়তো'],
      ['$aeo져요', '$adj হয়ে যাচ্ছে'],
      ['$presMod 대로', '$adj মতো'],
      ['$stem지만', '$adj কিন্তু'],
      ['$eu면', '$adj হলে'],
      ['$aeo서', '$adj বলে'],
      ['$eu니까', '$adj বলে'],
      ['$stem고', '$adj এবং'],
      ['$stem거나', '$adj অথবা'],
      ['$aeo도', '$adj হলেও'],
      ['가장 $aeo요', 'সবচেয়ে $adj'],
      ['너무 $aeo요', 'খুবই $adj'],
    ];
  }
  return [
    [dict, b.full],
    [_plainPres(dict, true), b.present],
    [aeo, b.present],
    ['$aeo요', b.present],
    [formal, b.hon],
    ['$aeo네', '${b.present} তো'],
    ['$aeo네요', '${b.present} তো'],
    ['$aeo구나', '${b.present} বটে'],
    ['$aeo군요', '${b.present} বটে'],
    ['$aeo잖아', '${b.present} তো (জানোই)'],
    ['$aeo잖아요', '${b.present} তো (জানোই)'],
    ['$aeo지', '${b.present} তো'],
    ['$aeo죠', '${b.present} তো'],
    [reported, 'নাকি ${b.present}'],
    ['$reported요', 'নাকি ${b.present}'],
    ['$pastSt다', b.past],
    [past, b.past],
    ['$past요', b.past],
    ['$pastSt습니다', b.pastHon],
    ['$pastSt네', '${b.past} তো'],
    ['$pastSt네요', '${b.past} তো'],
    ['$stem더라', '${b.past} (দেখেছি)'],
    ['$stem더라고요', '${b.past} (দেখেছি)'],
    ['$stem던데', '${b.past} তো'],
    ['$stem던데요', '${b.past} তো'],
    ['$pastSt겠다', '${b.past} হয়ে থাকবে'],
    ['$stem겠다', '${b.future} হয়তো'],
    ['$stem겠어요', '${b.future} হয়তো'],
    ['$stem겠네', '${b.future} তো'],
    ['$stem겠네요', '${b.future} তো'],
    ['$fut 거야', b.future],
    ['$fut 거예요', b.future],
    ['$fut 것 같아', '${b.future} মনে হয়'],
    ['$fut 것 같아요', '${b.future} মনে হয়'],
    ['$presMod 것 같아', '${b.present} মনে হয়'],
    ['$presMod 것 같아요', '${b.present} মনে হয়'],
    ['$stem지 않아', '${b.present} না'],
    ['$stem지 않아요', '${b.present} না'],
    ['$stem지 않았어', b.pastNeg],
    ['$stem지 않았어요', b.pastNeg],
    ['$stem지 않을 거야', '${b.future} না'],
    ['$stem고 싶어', '${b.infinitive} চাই'],
    ['$stem고 싶어요', '${b.infinitive} চাই'],
    ['$fut 수 있어', '${b.infinitive} পারি'],
    ['$fut 수 있어요', '${b.infinitive} পারি'],
    ['$fut 수 없어', '${b.infinitive} পারি না'],
    ['$aeo야 해', '${b.infinitive}ই হবে'],
    ['$aeo야 해요', '${b.infinitive}ই হবে'],
    ['$aeo도 돼', '${b.participle}ও হয়'],
    ['$eu면 안 돼', '${b.participle} হয় না'],
    ['$stem려고 해', '${b.infinitive} যাচ্ছি'],
    ['$stem기로 했어', '${b.full} ঠিক করেছি'],
    ['$aeo 봤어', '${b.participle} দেখেছি'],
    ['$pastMod 적이 있어요', '${b.full}র অভিজ্ঞতা আছে'],
    ['$stem고 있어', b.prog],
    ['$stem고 있어요', b.prog],
    ['$aeo 버렸어', '${b.participle} ফেলেছি'],
    ['$stem게 됐어', '${b.participle} গেছি'],
    ['$fut게요', '${b.future} (কথা দিচ্ছি)'],
    ['$fut까요', '${b.we} কি?'],
    ['$stem자마자', '${b.participle}ই'],
    ['$stem고 나서', '${b.participle} তারপর'],
    ['$pastMod 다음에', '${b.participle} পরে'],
    ['$stem기 전에', '${b.infinitive} আগে'],
    ['$presMod 동안', '${b.whileDoing} সময়'],
    ['$pastMod 지', '${b.participle} পর থেকে'],
    ['$stem도록', '${b.infinitive} জন্য'],
    ['$stem지 말고', '${b.full} না করে'],
    ['$presMod 바람에', '${b.participle} কারণে'],
    ['$presMod 김에', '${b.participle} সুযোগে'],
    ['$presMod 대신에', '${b.full} বদলে'],
    ['$presMod 대로', '${b.participle} মতো করে'],
    ['$stem거든요', 'কারণ ${b.present}'],
    ['$fut 텐데', '${b.future} হয়তো'],
    ['$aeo야겠다', '${b.infinitive}ই হবে'],
    ['$eu면', b.conditional],
    ['$aeo서', b.participle],
    ['$eu니까', '${b.participle} বলে'],
    ['$stem지만', '${b.present} কিন্তু'],
    ['$stem고', '${b.participle} এবং'],
    ['$stem거나', '${b.participle} অথবা'],
    ['$eu면서', '${b.whileDoing}'],
    ['$stem기 위해서', '${b.infinitive} জন্য'],
    ['$aeo 주세요', '${b.participle} দিন'],
  ];
}

String _norm(String s) {
  var t = s.replaceAll(' ', '').trim();
  const map = {'খ': 'গ', 'ছ': 'জ', 'থ': 'দ', 'ফ': 'ব', 'ট': 'ড'};
  map.forEach((k, v) => t = t.replaceAll(k, v));
  return t;
}

class VerbTransformPage extends StatefulWidget {
  const VerbTransformPage({super.key});

  @override
  State<VerbTransformPage> createState() => _VerbTransformPageState();
}

class _VerbTransformPageState extends State<VerbTransformPage> {
  final _ctl = TextEditingController();
  List<Word> _all = [];
  List<Word> _candidates = [];
  Word? _selected;
  bool _loading = true;
  bool _searched = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final all = await Db.search('');
    if (!mounted) return;
    setState(() {
      _all = all;
      _loading = false;
    });
    _search('가다');
  }

  void _search(String raw) {
    final q = raw.trim();
    if (q.isEmpty) return;
    final nq = _norm(q);
    final seen = <String>{};
    final out = <Word>[];
    for (final w in _all) {
      if (w.ko.isEmpty) continue;
      final hit = w.ko == q ||
          w.ko.startsWith(q) ||
          _bnFirst(w.bn) == q ||
          w.bn.contains(q) ||
          _norm(w.pron) == nq ||
          _norm(w.pron).startsWith(nq);
      if (!hit) continue;
      if (!seen.add('${w.ko}|${w.bn}')) continue;
      out.add(w);
      if (out.length >= 30) break;
    }
    setState(() {
      _searched = true;
      _candidates = out;
      out.sort((a, b) => (a.ko == q ? 0 : 1).compareTo(b.ko == q ? 0 : 1));
      if (out.length == 1) {
        _selected = out.first;
      } else if (out.isEmpty &&
          q.runes.every((r) => r >= 0xAC00 && r <= 0xD7A3)) {
        _selected = Word(ko: q, bn: '');
      } else {
        _selected = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Verb Conjugation')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: TextField(
              controller: _ctl,
              decoration: InputDecoration(
                hintText: 'কোরিয়ান (가다, 학교) বা বাংলা (যাওয়া, স্কুল) লিখুন',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: () => _search(_ctl.text),
                ),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              onSubmitted: _search,
              onChanged: (v) {
                if (v.trim().length >= 2) _search(v);
              },
            ),
          ),
          Expanded(child: _body(cs)),
        ],
      ),
    );
  }

  Widget _body(ColorScheme cs) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final sel = _selected;
    if (sel == null) {
      if (!_searched) {
        return const Center(child: Text('শব্দ লিখে খুঁজুন'));
      }
      if (_candidates.isEmpty) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'পাওয়া যায়নি। কোরিয়ান মূল রূপ (যেমন 가다, 학교) বা বাংলা অর্থ (যেমন যাওয়া, স্কুল) লিখুন।',
              textAlign: TextAlign.center,
            ),
          ),
        );
      }
      return ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('কোনটি দেখবেন? বেছে নিন:',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          for (final w in _candidates)
            Card(
              child: ListTile(
                title: Text(w.ko,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold)),
                subtitle: Text(
                    '${pronBn(w.ko)} · ${w.bn}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => setState(() => _selected = w),
              ),
            ),
        ],
      );
    }
    final lesson = buildLesson(sel);
    final cats = <String>[];
    for (final e in lesson.entries) {
      if (!cats.contains(e.category)) cats.add(e.category);
    }
    var n = 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
        _infoCard(sel, lesson, cs),
        const SizedBox(height: 10),
        _structureCard(sel, lesson, cs),
        const SizedBox(height: 10),
        _serialCard(sel, cs),
        for (var ci = 0; ci < cats.length; ci++)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ExpansionTile(
              initiallyExpanded: ci == 0,
              title: Text(cats[ci],
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                  '${lesson.entries.where((e) => e.category == cats[ci]).length}টি রূপ'),
              children: [
                for (final e in lesson.entries.where((e) => e.category == cats[ci]))
                  _entryCard(++n, e, cs),
              ],
            ),
          ),
      ],
    );
  }

  Widget _infoRow(String label, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 15))),
        ],
      ),
    );
  }

  Widget _infoCard(Word sel, Lesson lesson, ColorScheme cs) {
    return Card(
      color: cs.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(sel.ko,
                      style: const TextStyle(
                          fontSize: 30, fontWeight: FontWeight.bold)),
                ),
                IconButton(
                  icon: const Icon(Icons.volume_up),
                  onPressed: () => speakKorean(sel.ko),
                ),
              ],
            ),
            _infoRow('উচ্চারণ',
                pronBn(sel.ko)),
            _infoRow(
                'বাংলা অর্থ',
                sel.bn.trim().isEmpty
                    ? 'অভিধানে পাওয়া যায়নি, শুধু রূপ দেখানো হচ্ছে'
                    : sel.bn),
            _infoRow('English', sel.en),
            _infoRow('শব্দের ধরন', lesson.typeBn),
            _infoRow('মূল অংশ', lesson.stemBn),
            _infoRow('নিয়ম', lesson.ruleBn),
            _infoRow('মোট রূপ', '${lesson.entries.length}টি'),
          ],
        ),
      ),
    );
  }


  Widget _serialCard(Word sel, ColorScheme cs) {
    final rows = serialForms(sel);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        initiallyExpanded: true,
        title: const Text('সব রূপের তালিকা (সিরিয়াল)',
            style: TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${rows.length}টি রূপ একসাথে'),
        children: [
          for (var i = 0; i < rows.length; i++)
            ListTile(
              dense: true,
              leading: CircleAvatar(
                radius: 14,
                child: Text('${i + 1}',
                    style: const TextStyle(fontSize: 11)),
              ),
              title: Text(rows[i][0],
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600)),
              subtitle:
                  Text('${pronBn(rows[i][0])} · ${rows[i][1]}'),
              trailing: IconButton(
                icon: const Icon(Icons.volume_up, size: 20),
                onPressed: () => speakKorean(rows[i][0]),
              ),
            ),
        ],
      ),
    );
  }


// বাংলা ক্রিয়ার অভিধান রূপ থেকে বর্তমান প্রথম পুরুষ রূপ (খাওয়া→খাই, করা→করি)
String _bnPres1(String bn) {
  final t = bn.trim();
  const special = {
    'দেওয়া': 'দিই', 'নেওয়া': 'নিই', 'হওয়া': 'হই', 'থাকা': 'থাকি',
    'আসা': 'আসি', 'বসা': 'বসি', 'দেখা': 'দেখি', 'শেখা': 'শিখি',
    'বোঝা': 'বুঝি', 'শোনা': 'শুনি', 'ঘুমানো': 'ঘুমাই', 'খাওয়া': 'খাই',
    'যাওয়া': 'যাই', 'পাওয়া': 'পাই', 'চাওয়া': 'চাই', 'গাওয়া': 'গাই',
    'খেলা': 'খেলি', 'বলা': 'বলি', 'চলা': 'চলি', 'পড়া': 'পড়ি',
    'লেখা': 'লিখি', 'কেনা': 'কিনি', 'বেচা': 'বেচি', 'ধরা': 'ধরি',
    'করা': 'করি', 'হাঁটা': 'হাঁটি', 'দৌড়ানো': 'দৌড়াই', 'সাঁতার কাটা': 'সাঁতার কাটি',
  };
  if (special.containsKey(t)) return special[t]!;
  if (t.endsWith('ানো')) return '${t.substring(0, t.length - 3)}াই';
  if (t.endsWith('ওয়া')) return '${t.substring(0, t.length - 3)}ই';
  if (t.endsWith('া')) return '${t.substring(0, t.length - 1)}ি';
  return t;
}

  Widget _structureCard(Word sel, Lesson lesson, ColorScheme cs) {
    final ko = sel.ko.trim();
    final bn = sel.bn.trim();
    final b = ko.isNotEmpty && (ko.runes.last - 0xAC00) % 28 != 0;
    final iga = b ? '이' : '가';
    final eul = b ? '을' : '를';
    String sentence;
    String sentenceBn;
    List<List<String>> parts;
    final present = lesson.entries.where(
        (e) => e.name.contains('বর্তমান কাল (ভদ্র)') && e.ko.isNotEmpty);
    final presentForm = present.isNotEmpty ? present.first.ko : '';
    if (ko.endsWith('다') && _verbFrames.containsKey(ko)) {
      final f = _verbFrames[ko]!;
      final verb = presentForm.isNotEmpty ? presentForm : ko;
      if (f.subjectFrame) {
        sentence = '오늘 ${f.comp} $verb.';
        sentenceBn = 'আজ ${f.compBn} ${_bnPres1(bn)}।';
        parts = [
          ['오늘', 'সময় (আজ)'],
          [f.comp, f.role],
          [verb, 'ক্রিয়া (${_bnPres1(bn)})'],
        ];
      } else {
        sentence = '저는 오늘 ${f.comp} $verb.';
        sentenceBn = 'আমি আজ ${f.compBn} ${_bnPres1(bn)}।';
        parts = [
          ['저는', 'কর্তা (আমি)'],
          ['오늘', 'সময় (আজ)'],
          [f.comp, f.role],
          [verb, 'ক্রিয়া (${_bnPres1(bn)})'],
        ];
      }
    } else if (ko.endsWith('다') && _adjFrames.containsKey(ko)) {
      final f = _adjFrames[ko]!;
      final verb = presentForm.isNotEmpty ? presentForm : ko;
      sentence = '오늘 ${f.subj} $verb.';
      sentenceBn = 'আজ ${f.subjBn} $bn।';
      parts = [
        ['오늘', 'সময় (আজ)'],
        [f.subj, 'কর্তা (${f.subjBn})'],
        [verb, 'বিশেষণ ($bn)'],
      ];
    } else if (ko.endsWith('다')) {
      final verb = presentForm.isNotEmpty ? presentForm : ko;
      sentence = '저는 오늘 $verb.';
      sentenceBn = 'আমি আজ ${_bnPres1(bn)}।';
      parts = [
        ['저는', 'কর্তা (আমি)'],
        ['오늘', 'সময় (আজ)'],
        [verb, 'ক্রিয়া (${_bnPres1(bn)})'],
      ];
    } else {
      // বিশেষ্য: শব্দটিকেই বাক্যের কেন্দ্রে রাখুন
      const places = ['학교', '병원', '시장', '회사', '집', '식당', '역', '공항', '은행', '가게', '공원', '도서관', '공장', '도시', '마을', '호텔', '대학교', '사무실', '약국', '교실', '카페', '마트', '학원'];
      if (places.contains(ko)) {
        sentence = '저는 오늘 $ko에 가요.';
        sentenceBn = 'আমি আজ $bn-তে যাই।';
        parts = [
          ['저는', 'কর্তা (আমি)'],
          ['오늘', 'সময় (আজ)'],
          ['$ko에', 'স্থান ($bn)'],
          ['가요', 'ক্রিয়া (যাই)'],
        ];
      } else {
        sentence = '저는 오늘 $ko$eul 봐요.';
        sentenceBn = 'আমি আজ $bn দেখি।';
        parts = [
          ['저는', 'কর্তা (আমি)'],
          ['오늘', 'সময় (আজ)'],
          ['$ko$eul', 'কর্ম ($bn)'],
          ['봐요', 'ক্রিয়া (দেখি)'],
        ];
      }
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('বাক্যের গঠন',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text('কর্তা + সময় + স্থান/কর্ম + ক্রিয়া'),
            const SizedBox(height: 6),
            Text(sentence,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600)),
            Text('উচ্চারণ: ${pronBn(sentence)}',
                style: TextStyle(color: cs.onSurfaceVariant)),
            Text('অর্থ: $sentenceBn'),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in parts)
                  Chip(
                    label: Text('${p[0]} = ${p[1]}',
                        style: const TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
                'মনে রাখুন: কোরিয়ান বাক্যে ক্রিয়া বা বিশেষণ সাধারণত বাক্যের শেষে বসে, আর পার্টিকেল শব্দের পরে বসে তার ভূমিকা বোঝায়।',
                style: TextStyle(color: cs.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }

  Widget _entryCard(int n, FormEntry e, ColorScheme cs) {
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: cs.primaryContainer,
                child: Text('$n',
                    style: TextStyle(
                        fontSize: 11, color: cs.onPrimaryContainer)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(e.name,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold)),
              ),
              Chip(
                label: Text(e.pattern, style: const TextStyle(fontSize: 11)),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Text(e.ko,
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.bold)),
              ),
              IconButton(
                icon: const Icon(Icons.volume_up, size: 20),
                onPressed: () => speakKorean(e.ko),
              ),
            ],
          ),
          Text('উচ্চারণ: ${pronBn(e.ko)}',
              style: TextStyle(color: cs.onSurfaceVariant)),
          Text('বাংলা অর্থ: ${e.bn}', style: const TextStyle(fontSize: 15)),
          if (e.en.trim().isNotEmpty)
            Text('English: ${e.en}',
                style: TextStyle(color: cs.onSurfaceVariant)),
          const Divider(height: 18),
          Row(
            children: [
              const Expanded(
                child: Text('উদাহরণ বাক্য',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              IconButton(
                icon: const Icon(Icons.volume_up, size: 20),
                onPressed: () => speakKorean(e.example),
              ),
            ],
          ),
          Text(e.example,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          Text('উচ্চারণ: ${pronBn(e.example)}',
              style: TextStyle(color: cs.onSurfaceVariant)),
          Text('অর্থ: ${e.exampleBn}', style: const TextStyle(fontSize: 15)),
          const SizedBox(height: 6),
          const Text('বাক্যের অংশ',
              style: TextStyle(fontWeight: FontWeight.bold)),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in e.parts)
                Chip(
                  label: Text('${p[0]} = ${p[1]}',
                      style: const TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text('ব্যাখ্যা: ${e.explain}',
              style: TextStyle(color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }
}
