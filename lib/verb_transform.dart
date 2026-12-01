import 'package:flutter/material.dart';

import 'vocab.dart';

// ভার্ব রূপান্তর: 가다 / যাওয়া লিখলেই সব গ্রামার রূপ সিরিয়াল অনুযায়ী।
// প্রতিটি রূপের সঙ্গে বাংলা উচ্চারণ ও বাংলা অর্থ থাকে।

class ConjForm {
  final String label; // বাংলায় গ্রামার নাম
  final String ko; // কোরিয়ান রূপ
  final String bn; // বাংলা অর্থ
  const ConjForm(this.label, this.ko, this.bn);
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

String pronBn(String text) {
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
  if (en.startsWith('to ')) return true;
  if (w.ko == '있다' || w.ko == '없다') return false;
  // ইংরেজি অর্থ না থাকলে বাংলা অর্থ দেখে আন্দাজ
  final bn = _bnFirst(w.bn);
  return bn.endsWith('া') || bn.endsWith('ওয়া') || bn.endsWith('নো');
}

List<ConjForm> buildForms(Word w) {
  final dict = w.ko.trim();
  final verb = _isVerb(w);
  final b = _Bn.of(w.bn);
  final hasBn = w.bn.trim().isNotEmpty;
  final adj = hasBn ? _bnFirst(w.bn) : '';
  final stem = _isHada(dict) ? '${_hadaBase(dict)}하' : _head(dict);
  final aeo = _aeo(dict);
  final past = _past(dict);
  final pastSt = _pastStem(dict);
  final eu = _eu(dict);
  final fut = _futureStem(dict);
  final presMod = _presMod(dict, verb);
  final plainPast = '${pastSt}다'; // 갔다, 맛있었다
  final repStem = _head(_plainPres(dict, true)); // 간, 먹는 (শোনা রূপের জন্য)
  final f = <ConjForm>[];
  void add(String label, String ko, String bn) => f.add(ConjForm(label, ko, bn));

  if (verb) {
    add('মূল রূপ (사전형)', dict, b.full);
    add('বর্তমান (반말)', aeo, b.present);
    add('ভদ্র বর্তমান (-아요/어요)', '$aeo요', b.present);
    add('আনুষ্ঠানিক বর্তমান (-ㅂ니다)', '${_formalStem(dict)}니다', b.hon);
    add('লিখিত বর্তমান (-ㄴ다)', _plainPres(dict, true), b.present);
    add('অতীত (반말)', past, b.past);
    add('ভদ্র অতীত (-았/었어요)', '$past요', b.past);
    add('আনুষ্ঠানিক অতীত', '${pastSt}습니다', b.pastHon);
    add('লিখিত অতীত (-았다/었다)', plainPast, b.past);
    add('অতীত অবাক (반말 -었네)', '$pastSt네', '${b.past} তো!');
    add('অতীত অবাক (-었네요)', '$pastSt네요', '${b.past} তো!');
    add('ভবিষ্যৎ (-ㄹ 거예요)', '$fut 거예요', b.future);
    add('ভবিষ্যৎ (반말)', '$fut 거야', b.future);
    add('আনুষ্ঠানিক ভবিষ্যৎ', '$fut 겁니다', b.future);
    add('না-বোধক (안)', '안 $aeo요', '${b.present} না');
    add('না-বোধক (반말 -지 않아)', '$stem지 않아', '${b.present} না');
    add('না-বোধক (-지 않아요)', '$stem지 않아요', '${b.present} না');
    add('অতীত না-বোধক (반말)', '$stem지 않았어', b.pastNeg);
    add('অতীত না-বোধক', '$stem지 않았어요', b.pastNeg);
    add('ভবিষ্যৎ না-বোধক (반말)', '$stem지 않을 거야', '${b.future} না');
    add('ভবিষ্যৎ না-বোধক', '$stem지 않을 거예요', '${b.future} না');
    add('পারি না (못)', '못 $aeo요', '${b.infinitive} পারে না');
    add('চলমান (-고 있어요)', '$stem고 있어요', b.prog);
    add('সম্মানসূচক বর্তমান (-세요)', '$eu세요', b.hon);
    add('সম্মানসূচক অতীত (-셨어요)', '$eu셨어요', b.pastHon);
    add('প্রশ্ন (ভদ্র)', '$aeo요?', '${b.present}?');
    add('প্রশ্ন (আনুষ্ঠানিক)', '${_formalStem(dict)}니까?', '${b.hon}?');
    add('আদেশ (ভদ্র)', '$eu세요', b.imperative);
    add('আদেশ (আনুষ্ঠানিক)', '$eu십시오', b.imperative);
    add('প্রস্তাব (-ㅂ시다)', _propositive(dict), 'চলুন ${b.we}');
    add('ইচ্ছা (-고 싶어요)', '$stem고 싶어요', '${b.infinitive} চাই');
    add('অবাক/উপলব্ধি (반말 -네)', '$stem네', '${b.present} তো!');
    add('অবাক/উপলব্ধি (-네요)', '$stem네요', '${b.present} তো!');
    add('উপলব্ধি (-구나)', '$presMod구나', '${b.present} বটে');
    add('উপলব্ধি (-군요)', '$presMod군요', '${b.present} বটে');
    add('জানাই আছে (반말 -잖아)', '$stem잖아', '${b.present} তো (জানাই আছে)');
    add('জানাই আছে (-잖아요)', '$stem잖아요', '${b.present} তো (জানাই আছে)');
    add('নিশ্চয়ই (반말 -지)', '$stem지', '${b.present} নিশ্চয়ই');
    add('নিশ্চয়ই (-지요)', '$stem지요', '${b.present} নিশ্চয়ই');
    add('শুনেছি (반말 -대)', '$repStem대', 'শুনেছি ${b.present}');
    add('শুনেছি (-대요)', '$repStem대요', 'শুনেছি ${b.present}');
    add('করে দেখা (반말)', '$aeo 봐', '${b.participle} দেখা');
    add('করে দেখা (-아/어 봐요)', '$aeo 봐요', '${b.participle} দেখা');
    add('অনুরোধ (-아/어 주세요)', '$aeo 주세요', '${b.participle} দিন');
    add('নিজে দেখেছি (반말 -더라)', '$stem더라', '${b.past} (নিজে দেখেছি)');
    add('নিজে দেখেছি (-더라고요)', '$stem더라고요', '${b.past} (নিজে দেখেছি)');
    add('মনে আছে (반말 -던데)', '$stem던데', '${b.past} তো');
    add('মনে আছে (-던데요)', '$stem던데요', '${b.past} তো');
    add('হয়তো (-겠다)', '$stem겠다', '${b.future} হয়তো');
    add('হয়তো (-겠어요)', '$stem겠어요', '${b.future} হয়তো');
    add('হয়তো অবাক (반말 -겠네)', '$stem겠네', '${b.future} তো!');
    add('হয়তো অবাক (-겠네요)', '$stem겠네요', '${b.future} তো!');
    add('হয়তো অতীত (-었겠다)', '$pastSt겠다', '${b.past} হয়তো');
    add('মনে হয় ভবিষ্যৎ (반말)', '$fut 것 같아', '${b.future} মনে হয়');
    add('মনে হয় ভবিষ্যৎ (-ㄹ 것 같아요)', '$fut 것 같아요', '${b.future} মনে হয়');
    add('মনে হয় বর্তমান (반말)', '$presMod 것 같아', '${b.present} মনে হয়');
    add('মনে হয় বর্তমান (-는 것 같아요)', '$presMod 것 같아요', '${b.present} মনে হয়');
    add('জোড়া: এবং (-고)', '$stem고', '${b.participle} (এবং/তারপর)');
    add('জোড়া: কারণে/তারপর (-아서/어서)', '$aeo서', '${b.participle} (কারণে/তারপর)');
    add('জোড়া: যদি (-면)', '$eu면', 'যদি ${b.conditional}');
    add('জোড়া: করতে করতে (-면서)', '$eu면서', b.whileDoing);
    add('জোড়া: বলে (-니까)', '$eu니까', '${b.participle} বলে (কারণ)');
    add('জোড়া: কিন্তু (-지만)', '$stem지만', '${b.present} কিন্তু');
    add('জোড়া: পটভূমি (-는데)', '$presMod데', '${b.present} তো');
    add('জোড়া: কারণে (-기 때문에)', '$stem기 때문에', '${b.full}র কারণে');
    add('জোড়া: উদ্দেশ্যে (-려고)', '$eu려고', '${b.infinitive}র জন্য');
  } else {
    // আঙুল-দেখানো তালিকার (맛있다 ১-৪২) সিরিয়াল অনুযায়ী প্রথম ৪২টি রূপ
    add('মূল রূপ (사전형)', dict, adj);
    add('বর্তমান (반말)', aeo, adj);
    add('ভদ্র বর্তমান (-아요/어요)', '$aeo요', adj);
    add('আনুষ্ঠানিক বর্তমান (-ㅂ니다)', '${_formalStem(dict)}니다', adj);
    add('অবাক/উপলব্ধি (반말 -네)', '$stem네', '$adj তো!');
    add('অবাক/উপলব্ধি (-네요)', '$stem네요', '$adj তো!');
    add('উপলব্ধি (-구나)', '$stem구나', '$adj বটে');
    add('উপলব্ধি (-군요)', '$stem군요', '$adj বটে');
    add('জানাই আছে (반말 -잖아)', '$stem잖아', '$adj তো (জানাই আছে)');
    add('জানাই আছে (-잖아요)', '$stem잖아요', '$adj তো (জানাই আছে)');
    add('নিশ্চয়ই (반말 -지)', '$stem지', '$adj নিশ্চয়ই');
    add('নিশ্চয়ই (-죠)', '$stem죠', '$adj নিশ্চয়ই');
    add('শুনেছি (반말 -대)', '$stem대', 'শুনেছি $adj');
    add('শুনেছি (-대요)', '$stem대요', 'শুনেছি $adj');
    add('মনে হয় (반말 -아/어 보여)', '$aeo 보여', '$adj মনে হয়');
    add('মনে হয় (-아/어 보여요)', '$aeo 보여요', '$adj মনে হয়');
    add('লিখিত অতীত (-았다/었다)', plainPast, '$adj ছিল');
    add('অতীত (반말)', past, '$adj ছিল');
    add('ভদ্র অতীত (-았/었어요)', '$past요', '$adj ছিল');
    add('আনুষ্ঠানিক অতীত', '${pastSt}습니다', '$adj ছিল');
    add('অতীত অবাক (반말 -었네)', '$pastSt네', '$adj ছিল তো!');
    add('অতীত অবাক (-었네요)', '$pastSt네요', '$adj ছিল তো!');
    add('নিজে দেখেছি (반말 -더라)', '$stem더라', '$adj ছিল (নিজে দেখেছি)');
    add('নিজে দেখেছি (-더라고요)', '$stem더라고요', '$adj ছিল (নিজে দেখেছি)');
    add('মনে আছে (반말 -던데)', '$stem던데', '$adj তো');
    add('মনে আছে (-던데요)', '$stem던데요', '$adj তো');
    add('হয়তো অতীত (-었겠다)', '$pastSt겠다', '$adj ছিল হয়তো');
    add('হয়তো (-겠다)', '$stem겠다', '$adj হবে হয়তো');
    add('হয়তো (-겠어요)', '$stem겠어요', '$adj হবে হয়তো');
    add('হয়তো অবাক (반말 -겠네)', '$stem겠네', '$adj হবে তো!');
    add('হয়তো অবাক (-겠네요)', '$stem겠네요', '$adj হবে তো!');
    add('ভবিষ্যৎ (반말)', '$fut 거야', '$adj হবে');
    add('ভবিষ্যৎ (-ㄹ 거예요)', '$fut 거예요', '$adj হবে');
    add('মনে হয় ভবিষ্যৎ (반말)', '$fut 것 같아', '$adj হবে মনে হয়');
    add('মনে হয় ভবিষ্যৎ (-ㄹ 것 같아요)', '$fut 것 같아요', '$adj হবে মনে হয়');
    add('মনে হয় বর্তমান (반말)', '$presMod 것 같아', '$adj মনে হয়');
    add('মনে হয় বর্তমান (-는 것 같아요)', '$presMod 것 같아요', '$adj মনে হয়');
    add('না-বোধক (반말 -지 않아)', '$stem지 않아', '$adj নয়');
    add('না-বোধক (-지 않아요)', '$stem지 않아요', '$adj নয়');
    add('অতীত না-বোধক (반말)', '$stem지 않았어', '$adj ছিল না');
    add('অতীত না-বোধক', '$stem지 않았어요', '$adj ছিল না');
    add('ভবিষ্যৎ না-বোধক (반말)', '$stem지 않을 거야', '$adj হবে না');
    // অতিরিক্ত দরকারি রূপ
    add('ভবিষ্যৎ না-বোধক', '$stem지 않을 거예요', '$adj হবে না');
    add('আনুষ্ঠানিক ভবিষ্যৎ', '$fut 겁니다', '$adj হবে');
    add('সম্মানসূচক অতীত (-셨어요)', '$eu셨어요', '$adj ছিল (সম্মান)');
    add('প্রশ্ন (ভদ্র)', '$aeo요?', '$adj?');
    add('জোড়া: এবং (-고)', '$stem고', '$adj এবং');
    add('জোড়া: বলে (-아서/어서)', '$aeo서', '$adj বলে');
    add('জোড়া: যদি (-면)', '$eu면', '$adj হলে');
    add('জোড়া: থাকতে থাকতে (-면서)', '$eu면서', '$adj থাকতে থাকতে');
    add('জোড়া: বলে (-니까)', '$eu니까', '$adj বলে (কারণ)');
    add('জোড়া: কিন্তু (-지만)', '$stem지만', '$adj কিন্তু');
    add('জোড়া: পটভূমি (-는데)', '$presMod데', '$adj তো');
    add('জোড়া: কারণে (-기 때문에)', '$stem기 때문에', '$adj বলে/কারণে');
  }
  return f;
}

// ---------- পেজ ----------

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
      if (!w.ko.endsWith('다') || w.ko.length < 2) continue;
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
      if (out.length == 1) {
        _selected = out.first;
      } else if (out.isEmpty && q.endsWith('다')) {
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
      appBar: AppBar(title: const Text('ভার্ব রূপান্তর')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: TextField(
              controller: _ctl,
              decoration: InputDecoration(
                hintText: 'কোরিয়ান (가다) বা বাংলা (যাওয়া) লিখুন',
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
              'পাওয়া যায়নি। কোরিয়ান মূল রূপ (যেমন 가다) বা বাংলা অর্থ (যেমন যাওয়া) লিখুন।',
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
                    '${w.pron.isNotEmpty ? '${w.pron} · ' : ''}${w.bn}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => setState(() => _selected = w),
              ),
            ),
        ],
      );
    }
    final forms = buildForms(sel);
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
        Card(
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
                Text(
                  sel.bn.trim().isEmpty
                      ? 'উচ্চারণ: ${pronBn(sel.ko)} · অর্থ অভিধানে পাওয়া যায়নি, শুধু রূপ দেখানো হচ্ছে'
                      : 'উচ্চারণ: ${sel.pron.isNotEmpty ? sel.pron : pronBn(sel.ko)} · অর্থ: ${sel.bn}',
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 4),
                Text('মোট ${forms.length}টি রূপ',
                    style: TextStyle(color: cs.onSurfaceVariant)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < forms.length; i++) _row(i + 1, forms[i], cs),
      ],
    );
  }

  Widget _row(int n, ConjForm form, ColorScheme cs) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: cs.primaryContainer,
              child: Text('$n',
                  style: TextStyle(
                      fontSize: 12, color: cs.onPrimaryContainer)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(form.ko,
                      style: const TextStyle(
                          fontSize: 21, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text('উচ্চারণ: ${pronBn(form.ko)}',
                      style: TextStyle(color: cs.onSurfaceVariant)),
                  Text('অর্থ: ${form.bn}',
                      style: const TextStyle(fontSize: 16)),
                  Text(form.label,
                      style: TextStyle(
                          fontSize: 12.5, color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.volume_up, size: 20),
              onPressed: () => speakKorean(form.ko),
            ),
          ],
        ),
      ),
    );
  }
}
