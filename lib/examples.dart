
import 'examples_data.dart';
import 'vocab.dart';
import 'verb_transform.dart';

String _dictForm(String ko) {
  if (ko.endsWith('해요')) return '${ko.substring(0, ko.length - 2)}하다';
  if (ko.endsWith('입니다')) return '${ko.substring(0, ko.length - 3)}이다';
  for (final end in ['었어요', '았어요', '였어요', '어요', '아요', '여요', '세요', '니다', '요']) {
    if (ko.endsWith(end) && ko.length > end.length) {
      return '${ko.substring(0, ko.length - end.length)}다';
    }
  }
  return ko;
}


class WordExample {
  final String ko;
  final String bn;
  const WordExample(this.ko, this.bn);
  String get pron => pronBnKo(ko);
}

bool _hasBatchim(String s) {
  if (s.isEmpty) return false;
  final c = s.runes.last;
  if (c < 0xAC00 || c > 0xD7A3) return false;
  return (c - 0xAC00) % 28 != 0;
}

String _bnLoc(String noun) {
  if (noun.endsWith('ি') || noun.endsWith('ী')) return '$nounতে';
  if (noun.endsWith('া')) return '$nounয়';
  return '$nounএ';
}

bool _any(String hay, List<String> needles) {
  for (final n in needles) {
    if (hay.contains(n)) return true;
  }
  return false;
}

// শব্দের অর্থ/ভাব অনুযায়ী স্বাভাবিক উদাহরণ বাক্য
List<WordExample> examplesFor(Word w) {
  final ko = w.ko.trim();
  final bn = w.bn.trim();
  final en = w.en.toLowerCase();
  if (ko.isEmpty) return const [];
  final b = _hasBatchim(ko);
  final iga = b ? '이' : '가';
  final eul = b ? '을' : '를';
  final loc = _bnLoc(bn);

  // অভিধানের আসল উদাহরণ থাকলে সেটাই আগে
  final curated = curatedExamples[ko] ?? curatedExamples[_dictForm(ko)];
  if (curated != null && curated.isNotEmpty) {
    return curated.map((e) => WordExample(e[0], e[1])).toList();
  }

  // অভিবাদন / নির্দিষ্ট অভিব্যক্তি
  if (_any(en, ['hello', 'thank', 'sorry', 'goodbye', 'welcome', 'congratulation']) ||
      _any(ko, ['안녕하세요', '감사합니다', '죄송합니다', '안녕히'])) {
    return [WordExample('$ko.', bn)];
  }

  // রূপান্তরিত রূপ (먹어요, 갔어요 ইত্যাদি)
  if (ko.endsWith('요') || ko.endsWith('니다') || ko.endsWith('세요')) {
    if (bn.isEmpty) return [WordExample('$ko.', bn)];
    return [
      WordExample('저는 $ko.', 'আমি $bn।'),
      WordExample('$ko.', bn),
    ];
  }
  if (ko.contains(' ')) {
    return [WordExample('$ko.', bn)];
  }

  // ক্রিয়া / বিশেষণ: ভিন্ন ভিন্ন ধরনের উদাহরণ
  if (ko.endsWith('다')) {
    final lesson = buildLesson(w);
    final picks = <WordExample>[];
    void pick(bool Function(FormEntry) test) {
      for (final e in lesson.entries) {
        if (test(e) &&
            e.example.isNotEmpty &&
            !picks.any((p) => p.ko == e.example)) {
          picks.add(WordExample(e.example, e.exampleBn));
          return;
        }
      }
    }

    pick((e) => e.name.contains('বর্তমান কাল (ভদ্র)'));
    pick((e) => e.name.contains('চলমান') || e.pattern.contains('고 있'));
    pick((e) => e.name.contains('অতীত'));
    pick((e) => e.name.contains('ইচ্ছা') || e.pattern.contains('고 싶'));
    for (final e in lesson.entries) {
      if (picks.length >= 3) break;
      if (e.example.isNotEmpty && !picks.any((p) => p.ko == e.example)) {
        picks.add(WordExample(e.example, e.exampleBn));
      }
    }
    return picks.take(3).toList();
  }

  // ক্রিয়াবিশেষণ
  const adverbs = <String, List<List<String>>>{
    '제발': [
      ['제발 도와주세요.', 'দয়া করে সাহায্য করুন।'],
      ['제발 기다려 주세요.', 'দয়া করে অপেক্ষা করুন।'],
      ['제발 조용히 해 주세요.', 'দয়া করে চুপ করুন।'],
    ],
    '빨리': [
      ['저는 빨리 가요.', 'আমি তাড়াতাড়ি যাই।'],
      ['빨리 오세요.', 'তাড়াতাড়ি আসুন।'],
      ['저는 빨리 일해요.', 'আমি দ্রুত কাজ করি।'],
    ],
    '천천히': [
      ['천천히 말해 주세요.', 'ধীরে ধীরে বলুন।'],
      ['저는 천천히 걸어요.', 'আমি ধীরে ধীরে হাঁটি।'],
      ['천천히 드세요.', 'ধীরে ধীরে খান।'],
    ],
    '자주': [
      ['저는 자주 운동해요.', 'আমি প্রায়ই ব্যায়াম করি।'],
      ['저는 자주 한국 음식을 먹어요.', 'আমি প্রায়ই কোরিয়ান খাবার খাই।'],
      ['자주 만나요.', 'প্রায়ই দেখা হয়।'],
    ],
    '가끔': [
      ['가끔 영화를 봐요.', 'মাঝে মাঝে সিনেমা দেখি।'],
      ['가끔 친구를 만나요.', 'মাঝে মাঝে বন্ধুর সঙ্গে দেখা করি।'],
      ['가끔 비가 와요.', 'মাঝে মাঝে বৃষ্টি হয়।'],
    ],
    '항상': [
      ['저는 항상 일찍 일어나요.', 'আমি সবসময় তাড়াতাড়ি উঠি।'],
      ['항상 감사해요.', 'সবসময় ধন্যবাদ।'],
      ['저는 항상 한국어를 공부해요.', 'আমি সবসময় কোরিয়ান পড়ি।'],
    ],
    '열심히': [
      ['저는 열심히 일해요.', 'আমি মন দিয়ে কাজ করি।'],
      ['저는 열심히 공부해요.', 'আমি মন দিয়ে পড়াশোনা করি।'],
      ['열심히 하세요.', 'মন দিয়ে করুন।'],
    ],
    '조용히': [
      ['조용히 말해 주세요.', 'আস্তে কথা বলুন।'],
      ['저는 조용히 책을 읽어요.', 'আমি চুপচাপ বই পড়ি।'],
      ['조용히 하세요.', 'চুপ করুন।'],
    ],
    '많이': [
      ['저는 많이 먹어요.', 'আমি অনেক খাই।'],
      ['많이 드세요.', 'বেশি করে খান।'],
      ['저는 많이 공부해요.', 'আমি অনেক পড়াশোনা করি।'],
    ],
    '조금': [
      ['저는 조금 먹어요.', 'আমি অল্প খাই।'],
      ['조금 기다려 주세요.', 'একটু অপেক্ষা করুন।'],
      ['저는 한국어를 조금 해요.', 'আমি অল্প কোরিয়ান পারি।'],
    ],
    '정말': [
      ['정말 감사합니다.', 'সত্যিই ধন্যবাদ।'],
      ['정말 맛있어요.', 'সত্যিই মজা।'],
      ['정말 좋아요.', 'সত্যিই ভালো।'],
    ],
    '함께': [
      ['저는 친구와 함께 가요.', 'আমি বন্ধুর সঙ্গে যাই।'],
      ['함께 먹어요.', 'একসঙ্গে খাই।'],
      ['함께 공부해요.', 'একসঙ্গে পড়াশোনা করি।'],
    ],
    '혼자': [
      ['저는 혼자 가요.', 'আমি একা যাই।'],
      ['저는 혼자 밥을 먹어요.', 'আমি একা ভাত খাই।'],
      ['저는 혼자 살아요.', 'আমি একা থাকি।'],
    ],
    '지금': [
      ['저는 지금 일해요.', 'আমি এখন কাজ করি।'],
      ['지금 가요.', 'এখন যাই।'],
      ['저는 지금 밥을 먹어요.', 'আমি এখন ভাত খাই।'],
    ],
    '오늘': [
      ['오늘은 날씨가 좋아요.', 'আজ আবহাওয়া ভালো।'],
      ['저는 오늘 학교에 가요.', 'আমি আজ স্কুলে যাই।'],
      ['오늘은 바빠요.', 'আজ ব্যস্ত।'],
    ],
    '내일': [
      ['저는 내일 학교에 가요.', 'আমি আগামীকাল স্কুলে যাব।'],
      ['내일 만나요.', 'আগামীকাল দেখা হবে।'],
      ['저는 내일 일해요.', 'আমি আগামীকাল কাজ করব।'],
    ],
    '어제': [
      ['저는 어제 학교에 갔어요.', 'আমি গতকাল স্কুলে গিয়েছিলাম।'],
      ['어제는 비가 왔어요.', 'গতকাল বৃষ্টি হয়েছিল।'],
      ['저는 어제 일했어요.', 'আমি গতকাল কাজ করেছিলাম।'],
    ],
  };
  final adv = adverbs[ko];
  if (adv != null) {
    return adv.map((e) => WordExample(e[0], e[1])).toList();
  }
  if (_any(en, ['please', 'quickly', 'slowly', 'often', 'sometimes', 'always', 'really', 'very', 'together', 'alone', 'quietly', 'now'])) {
    return [
      WordExample('저는 $ko 공부해요.', 'আমি $bn পড়াশোনা করি।'),
      WordExample('$ko 가요.', '$bn যাই।'),
      WordExample('저는 $ko 일해요.', 'আমি $bn কাজ করি।'),
    ];
  }

  // সর্বনাম / প্রশ্নবোধক শব্দ
  const pronouns = <String, List<List<String>>>{
    '어디': [
      ['어디에 가요?', 'কোথায় যান?'],
      ['어디에서 왔어요?', 'কোথা থেকে এসেছেন?'],
      ['화장실이 어디예요?', 'টয়লেট কোথায়?'],
    ],
    '누구': [
      ['누구예요?', 'কে?'],
      ['누구를 만나요?', 'কার সঙ্গে দেখা করেন?'],
      ['이 사람은 누구예요?', 'এই মানুষটি কে?'],
    ],
    '무엇': [
      ['이것은 무엇이에요?', 'এটি কী?'],
      ['무엇을 먹어요?', 'কী খান?'],
      ['무엇을 해요?', 'কী করেন?'],
    ],
    '뭐': [
      ['뭐예요?', 'কী?'],
      ['뭐 먹어요?', 'কী খান?'],
      ['뭐 해요?', 'কী করেন?'],
    ],
    '언제': [
      ['언제 가요?', 'কখন যান?'],
      ['언제 왔어요?', 'কখন এসেছেন?'],
      ['생일이 언제예요?', 'জন্মদিন কখন?'],
    ],
    '왜': [
      ['왜 왔어요?', 'কেন এসেছেন?'],
      ['왜 공부해요?', 'কেন পড়াশোনা করেন?'],
      ['왜 그래요?', 'কেন এমন?'],
    ],
    '어떻게': [
      ['어떻게 가요?', 'কীভাবে যান?'],
      ['어떻게 해요?', 'কীভাবে করেন?'],
      ['어떻게 지내요?', 'কেমন আছেন?'],
    ],
    '얼마': [
      ['얼마예요?', 'কত দাম?'],
      ['이것은 얼마예요?', 'এটির দাম কত?'],
      ['얼마나 걸려요?', 'কতক্ষণ লাগে?'],
    ],
    '여기': [
      ['여기에 있어요.', 'এখানে আছে।'],
      ['여기에서 기다려요.', 'এখানে অপেক্ষা করি।'],
      ['여기가 좋아요.', 'এখানটা ভালো।'],
    ],
    '거기': [
      ['거기에 있어요.', 'ওখানে আছে।'],
      ['거기에서 만나요.', 'ওখানে দেখা করি।'],
      ['거기가 좋아요.', 'ওখানটা ভালো।'],
    ],
    '저기': [
      ['저기에 있어요.', 'ওইখানে আছে।'],
      ['저기에서 만나요.', 'ওইখানে দেখা করি।'],
      ['저기가 좋아요.', 'ওইখানটা ভালো।'],
    ],
    '이것': [
      ['이것은 책이에요.', 'এটি বই।'],
      ['이것을 주세요.', 'এটি দিন।'],
      ['이것이 좋아요.', 'এটি ভালো।'],
    ],
    '그것': [
      ['그것은 책이에요.', 'সেটি বই।'],
      ['그것을 주세요.', 'সেটি দিন।'],
      ['그것이 좋아요.', 'সেটি ভালো।'],
    ],
    '저것': [
      ['저것은 책이에요.', 'ওটি বই।'],
      ['저것을 주세요.', 'ওটি দিন।'],
      ['저것이 좋아요.', 'ওটি ভালো।'],
    ],
  };
  final pron = pronouns[ko];
  if (pron != null) {
    return pron.map((e) => WordExample(e[0], e[1])).toList();
  }

  // ভাষা শেখার শব্দ
  if (_any(ko, ['모음', '자음', '글자', '문법', '발음', '문장', '한글', '알파벳']) ||
      _any(en, ['vowel', 'consonant', 'letter', 'grammar', 'pronunciation', 'sentence', 'alphabet'])) {
    return [
      WordExample('저는 $ko$eul 공부해요.', 'আমি $bn পড়াশোনা করি।'),
      WordExample('$ko$iga 중요해요.', '$bn গুরুত্বপূর্ণ।'),
      WordExample('$ko$iga 어려워요.', '$bn কঠিন।'),
    ];
  }

  // স্থান
  if (_any(ko, ['학교', '병원', '시장', '회사', '집', '식당', '역', '공항', '은행', '가게', '공원', '도서관', '공장', '방', '도시', '나라', '마을', '호텔', '대학교', '부엌', '화장실', '길', '다리', '바다', '산', '사무실', '약국', '우체국', '교실', '기숙사', '아파트', '백화점', '슈퍼', '편의점', '카페', '극장', '운동장', '수영장', '농장', '강', '호수', '섬', '항구', '정류장', '터미널', '교회', '절', '대사관', '경찰서', '소방서', '시청', '세탁소', '미용실', '목욕탕', '노래방', '체육관', '박물관', '미술관', '동물원', '놀이공원', '장소', '곳', '센터', '건물', '주차장', '주유소', '빵집', '서점', '학원', '유치원', '초등학교', '중학교', '고등학교', '보건소', '마트', '정원', '마당', '옥상', '지하', '숲', '들판', '논', '밭']) ||
      _any(en, ['school', 'hospital', 'market', 'office', 'home', 'house', 'restaurant', 'station', 'airport', 'bank', 'shop', 'store', 'park', 'library', 'factory', 'company', 'room', 'city', 'country', 'village', 'place', 'center', 'hotel', 'university', 'kitchen', 'bathroom', 'toilet', 'street', 'road', 'bridge', 'sea', 'mountain', 'pharmacy', 'post office', 'classroom', 'building', 'church', 'temple', 'embassy', 'museum', 'zoo', 'cafe', 'theater', 'gym', 'pool', 'farm', 'river', 'lake', 'island', 'port', 'terminal', 'academy', 'kindergarten', 'garden', 'forest', 'field']) ||
      _any(bn, ['স্কুল', 'হাসপাতাল', 'বাজার', 'অফিস', 'বাড়ি', 'রেস্তোরাঁ', 'স্টেশন', 'বিমানবন্দর', 'ব্যাংক', 'দোকান', 'পার্ক', 'লাইব্রেরি', 'কারখানা', 'কোম্পানি', 'ঘর', 'শহর', 'দেশ', 'গ্রাম', 'জায়গা', 'কেন্দ্র', 'হোটেল', 'বিশ্ববিদ্যালয়', 'রান্নাঘর', 'বাথরুম', 'রাস্তা', 'সেতু', 'সমুদ্র', 'পাহাড়', 'মাঠ', 'ক্লাসরুম', 'ভবন', 'গির্জা', 'মন্দির', 'দূতাবাস', 'থানা', 'জাদুঘর', 'চিড়িয়াখানা', 'ক্যাফে', 'জিম', 'খামার', 'নদী', 'হ্রদ', 'দ্বীপ', 'বন্দর', 'টার্মিনাল', 'কোচিং', 'ফার্মেসি', 'ডাকঘর', 'এলাকা', 'অঞ্চল', 'স্থান', 'বাগান', 'বন'])) {
    if (ko == '화장실') {
      return [
        WordExample('화장실이 어디예요?', 'টয়লেট কোথায়?'),
        WordExample('저는 화장실에 가요.', 'আমি টয়লেটে যাই।'),
        WordExample('화장실이 깨끗해요.', 'টয়লেট পরিষ্কার।'),
      ];
    }
    if (ko == '방') {
      return [
        WordExample('저는 방에서 자요.', 'আমি ঘরে ঘুমাই।'),
        WordExample('방이 깨끗해요.', 'ঘর পরিষ্কার।'),
        WordExample('방이 커요.', 'ঘর বড়।'),
      ];
    }
    if (ko == '부엌') {
      return [
        WordExample('저는 부엌에서 요리해요.', 'আমি রান্নাঘরে রান্না করি।'),
        WordExample('부엌이 깨끗해요.', 'রান্নাঘর পরিষ্কার।'),
        WordExample('부엌이 커요.', 'রান্নাঘর বড়।'),
      ];
    }
    return [
      WordExample('저는 매일 $ko에 가요.', 'আমি প্রতিদিন $loc যাই।'),
      WordExample('저는 $ko에서 시간을 보내요.', 'আমি $loc সময় কাটাই।'),
      WordExample('$ko$iga 집에서 가까워요.', '$bn বাড়ি থেকে কাছে।'),
    ];
  }

  // মানুষ / সম্পর্ক
  if (_any(en, ['man', 'woman', 'friend', 'teacher', 'student', 'doctor', 'nurse', 'worker', 'person', 'child', 'mother', 'father', 'brother', 'sister', 'family', 'boss', 'colleague', 'customer', 'police', 'people', 'baby', 'boy', 'girl', 'husband', 'wife', 'son', 'daughter', 'grandmother', 'grandfather', 'neighbor', 'guest', 'manager', 'employee', 'farmer', 'driver', 'cook', 'singer', 'actor', 'player', 'member', 'leader', 'president', 'soldier', 'officer', 'engineer', 'writer', 'artist', 'scientist', 'patient', 'visitor', 'tourist', 'passenger', 'seller', 'buyer', 'owner', 'parent', 'adult', 'foreigner']) ||
      _any(bn, ['পুরুষ', 'মহিলা', 'বন্ধু', 'শিক্ষক', 'ছাত্র', 'ডাক্তার', 'নার্স', 'শ্রমিক', 'মানুষ', 'শিশু', 'মা', 'বাবা', 'ভাই', 'বোন', 'পরিবার', 'বস', 'সহকর্মী', 'ক্রেতা', 'পুলিশ', 'লোক', 'বাচ্চা', 'ছেলে', 'মেয়ে', 'স্বামী', 'স্ত্রী', 'দাদি', 'দাদা', 'নানি', 'নানা', 'প্রতিবেশী', 'অতিথি', 'ম্যানেজার', 'কর্মী', 'কৃষক', 'চালক', 'রাঁধুনি', 'গায়ক', 'অভিনেতা', 'খেলোয়াড়', 'সদস্য', 'নেতা', 'রাষ্ট্রপতি', 'সৈনিক', 'অফিসার', 'ইঞ্জিনিয়ার', 'লেখক', 'শিল্পী', 'বিজ্ঞানী', 'রোগী', 'দর্শনার্থী', 'পর্যটক', 'যাত্রী', 'বিক্রেতা', 'মালিক', 'অভিভাবক', 'বিদেশি', 'কর্মচারী', 'স্যার', 'ম্যাডাম', 'আপা', 'ভাইয়া', 'চাচা', 'মামা', 'খালা', 'ফুফু'])) {
    return [
      WordExample('저는 $ko$eul 만나요.', 'আমি $bn-এর সঙ্গে দেখা করি।'),
      WordExample('$ko$iga 왔어요.', '$bn এসেছেন।'),
      WordExample('저는 $ko${b ? '와' : '과'} 이야기해요.', 'আমি $bn-এর সঙ্গে কথা বলি।'),
    ];
  }

  // খাবার / পানীয়
  final isDrink = _any(ko, ['물', '커피', '차', '우유', '주스', '맥주', '술', '음료수', '콜라', '소주', '와인', '녹차', '홍차']) ||
      _any(en, ['water', 'coffee', 'tea', 'milk', 'juice', 'beer', 'drink', 'cola', 'wine']) ||
      (bn == 'চা' || _any(bn, ['পানি', 'কফি', 'দুধ', 'জুস', 'বিয়ার', 'পানীয়', 'কোলা', 'মদ']));
  if (isDrink ||
      _any(en, ['rice', 'bread', 'meat', 'fish', 'fruit', 'apple', 'banana', 'egg', 'soup', 'noodle', 'kimchi', 'food', 'vegetable', 'sugar', 'salt', 'cake', 'snack', 'ice cream', 'chicken', 'pork', 'beef', 'orange', 'grape', 'watermelon', 'strawberry', 'potato', 'onion', 'garlic', 'pepper', 'oil', 'cheese', 'butter', 'chocolate', 'candy', 'meal', 'breakfast', 'lunch', 'dinner']) ||
      _any(bn, ['ভাত', 'রুটি', 'মাংস', 'মাছ', 'ফল', 'আপেল', 'কলা', 'ডিম', 'স্যুপ', 'নুডল', 'খাবার', 'সবজি', 'চিনি', 'লবণ', 'কেক', 'বিস্কুট', 'আইসক্রিম', 'মুরগি', 'কমলা', 'আঙুর', 'তরমুজ', 'স্ট্রবেরি', 'আলু', 'পেঁয়াজ', 'রসুন', 'মরিচ', 'তেল', 'চিজ', 'মাখন', 'চকলেট', 'মিষ্টি', 'তরকারি', 'ডাল', 'শাক', 'নাস্তা']) ||
      _any(ko, ['밥', '빵', '고기', '생선', '과일', '사과', '바나나', '계란', '국', '국수', '김치', '음식', '채소', '설탕', '소금', '케이크', '과자', '아이스크림', '닭고기', '돼지고기', '소고기', '오렌지', '포도', '수박', '딸기', '감자', '양파', '마늘', '고추', '기름', '치즈', '버터', '초콜릿', '사탕', '떡', '만두', '라면', '비빔밥', '불고기', '된장', '고추장', '간장', '쌀', '콩', '옥수수', '당근', '오이', '토마토', '배추', '무', '파', '생강', '버섯', '두부', '햄', '소시지', '잼', '꿀', '아침', '점심', '저녁', '식사', '간식', '반찬', '찌개', '탕', '샐러드', '피자', '햄버거', '샌드위치'])) {
    if (isDrink) {
      return [
        WordExample('저는 $ko$eul 마셔요.', 'আমি $bn পান করি।'),
        WordExample('$ko$iga 시원해요.', '$bn ঠান্ডা।'),
        WordExample('저는 $ko$eul 좋아해요.', 'আমি $bn পছন্দ করি।'),
      ];
    }
    return [
      WordExample('저는 $ko$eul 먹어요.', 'আমি $bn খাই।'),
      WordExample('$ko$iga 맛있어요.', '$bn মজা।'),
      WordExample('저는 $ko$eul 좋아해요.', 'আমি $bn পছন্দ করি।'),
    ];
  }

  // শরীর
  if (_any(en, ['eye', 'hand', 'head', 'leg', 'arm', 'face', 'mouth', 'ear', 'nose', 'hair', 'heart', 'body', 'foot', 'finger', 'tooth', 'stomach', 'back', 'neck', 'shoulder', 'knee', 'blood', 'bone', 'skin', 'brain', 'chest', 'waist', 'ankle', 'wrist', 'elbow', 'chin', 'cheek', 'forehead', 'lip', 'tongue', 'throat']) ||
      _any(bn, ['চোখ', 'হাত', 'মাথা', 'পা', 'মুখ', 'কান', 'নাক', 'চুল', 'হৃদয়', 'শরীর', 'আঙুল', 'দাঁত', 'পেট', 'পিঠ', 'ঘাড়', 'কাঁধ', 'হাঁটু', 'রক্ত', 'হাড়', 'ত্বক', 'মস্তিষ্ক', 'বুক', 'কোমর', 'গোড়ালি', 'কব্জি', 'কনুই', 'চিবুক', 'গাল', 'কপাল', 'ঠোঁট', 'জিহ্বা', 'গলা'])) {
    return [
      WordExample('$ko$iga 아파요.', '$bn ব্যথা করে।'),
      WordExample('저는 $ko$eul 씻어요.', 'আমি $bn ধুই।'),
      WordExample('$ko$iga 건강해요.', '$bn সুস্থ।'),
    ];
  }

  // প্রাণী
  if (_any(en, ['dog', 'cat', 'bird', 'horse', 'cow', 'pig', 'chicken', 'duck', 'goat', 'sheep', 'rabbit', 'mouse', 'snake', 'frog', 'butterfly', 'bee', 'ant', 'spider', 'tiger', 'lion', 'elephant', 'monkey', 'bear', 'wolf', 'fox', 'deer', 'animal', 'pet']) ||
      _any(bn, ['কুকুর', 'বিড়াল', 'পাখি', 'ঘোড়া', 'গরু', 'শূকর', 'মুরগি', 'হাঁস', 'ছাগল', 'ভেড়া', 'খরগোশ', 'ইঁদুর', 'সাপ', 'ব্যাঙ', 'প্রজাপতি', 'মৌমাছি', 'পিঁপড়া', 'মাকড়সা', 'বাঘ', 'সিংহ', 'হাতি', 'বানর', 'ভালুক', 'নেকড়ে', 'শিয়াল', 'হরিণ', 'প্রাণী'])) {
    return [
      WordExample('$ko$iga 귀여워요.', '$bn খুব মিষ্টি।'),
      WordExample('저는 $ko$eul 키워요.', 'আমি $bn পালি।'),
      WordExample('$ko$iga 빨라요.', '$bn দ্রুত।'),
    ];
  }

  // পড়া / দেখা / শোনা যায় এমন
  if (_any(ko, ['책', '영화', '노래', '음악', '이야기', '편지', '사진', '뉴스', '신문', '잡지', '소설', '시', '동화', '만화', '드라마', '방송', '라디오', '텔레비전', '비디오', '그림', '지도', '사전', '교과서', '노트', '일기', '메모', '문서', '서류', '계약서', '영수증', '표', '티켓', '여권', '신분증'])) {
    final verb = _any(ko, ['영화', '사진', '드라마', '방송', '비디오', '그림', '지도', '텔레비전'])
        ? '봐요'
        : _any(ko, ['노래', '음악', '이야기', '라디오'])
            ? '들어요'
            : '읽어요';
    final verbBn = verb == '봐요'
        ? 'দেখি'
        : verb == '들어요'
            ? 'শুনি'
            : 'পড়ি';
    return [
      WordExample('저는 $ko$eul $verb.', 'আমি $bn $verbBn।'),
      WordExample('$ko$iga 재미있어요.', '$bn মজার।'),
      WordExample('저는 $ko$eul 좋아해요.', 'আমি $bn পছন্দ করি।'),
    ];
  }

  // ভাষা / নাম / শব্দ
  if (_any(ko, ['한국어', '언어', '단어', '말', '이름', '영어', '한국말']) ||
      _any(en, ['language', 'word', 'name', 'korean', 'english'])) {
    if (ko == '이름') {
      return [
        WordExample('$ko$iga 뭐예요?', 'আপনার $bn কী?'),
        WordExample('저는 $ko$eul 말해요.', 'আমি $bn বলি।'),
        WordExample('$ko$iga 예뻐요.', '$bn সুন্দর।'),
      ];
    }
    return [
      WordExample('저는 $ko$eul 공부해요.', 'আমি $bn পড়াশোনা করি।'),
      WordExample('$ko$iga 어려워요.', '$bn কঠিন।'),
      WordExample('저는 $ko$eul 잘해요.', 'আমি $bn ভালো পারি।'),
    ];
  }

  // টাকা / দাম
  if (_any(ko, ['돈', '가격', '월급', '급여', '임금', '수당', '보너스', '세금', '요금', '비용', '값', '현금', '카드', '통장', '계좌', '대출', '이자', '저축', '보험', '연금', '퇴직금', '수수료', '벌금', '등록금', '학비', '생활비', '교통비', '식비']) ||
      _any(en, ['money', 'price', 'salary', 'wage', 'tax', 'fee', 'cost', 'cash', 'card', 'account', 'loan', 'interest', 'savings', 'insurance'])) {
    return [
      WordExample('$ko$iga 필요해요.', '$bn দরকার।'),
      WordExample('$ko$iga 비싸요.', '$bn বেশি।'),
      WordExample('저는 $ko$eul 모아요.', 'আমি $bn জমাই।'),
    ];
  }

  // সময় / আবহাওয়া / প্রকৃতি
  if (_any(ko, ['시간', '아침', '저녁', '밤', '주말', '휴일', '방학', '휴가', '생일', '명절', '설날', '추석', '새해', '하루', '월요일', '화요일', '수요일', '목요일', '금요일', '토요일', '일요일', '날짜', '계절', '봄', '여름', '가을', '겨울', '눈', '비', '바람', '구름', '하늘', '태양', '달', '별', '꽃', '나무', '풀', '날씨', '기온']) ||
      _any(en, ['time', 'morning', 'evening', 'night', 'weekend', 'holiday', 'vacation', 'birthday', 'season', 'spring', 'summer', 'autumn', 'winter', 'snow', 'rain', 'wind', 'cloud', 'sky', 'sun', 'moon', 'star', 'flower', 'tree', 'grass', 'weather', 'date', 'day', 'week', 'month', 'year'])) {
    return [
      WordExample('$ko$iga 빨리 지나가요.', '$bn তাড়াতাড়ি কেটে যায়।'),
      WordExample('저는 $ko에 집에 있어요.', 'আমি $loc বাড়িতে থাকি।'),
      WordExample('$ko$iga 중요해요.', '$bn গুরুত্বপূর্ণ।'),
    ];
  }

  // পোশাক / পরার জিনিস
  if (_any(ko, ['옷', '바지', '치마', '신발', '모자', '양말', '장갑', '코트', '셔츠', '원피스', '넥타이', '안경', '가방', '시계', '반지', '목걸이', '귀걸이', '우산', '수건', '잠옷', '운동화', '구두', '벨트', '스카프']) ||
      _any(en, ['clothes', 'pants', 'skirt', 'shoes', 'hat', 'socks', 'gloves', 'coat', 'shirt', 'dress', 'tie', 'glasses', 'bag', 'watch', 'ring', 'necklace', 'earring', 'umbrella', 'towel', 'belt', 'scarf']) ||
      _any(bn, ['পোশাক', 'প্যান্ট', 'স্কার্ট', 'জুতা', 'টুপি', 'মোজা', 'গ্লাভস', 'কোট', 'শার্ট', 'পোশাক', 'টাই', 'চশমা', 'ব্যাগ', 'ঘড়ি', 'আংটি', 'হার', 'কানের দুল', 'ছাতা', 'তোয়ালে', 'বেল্ট', 'ওড়না'])) {
    final verb = _any(ko, ['신발', '운동화', '구두', '양말'])
        ? '신어요'
        : _any(ko, ['모자', '안경', '시계', '반지', '목걸이', '귀걸이', '장갑'])
            ? '써요'
            : '입어요';
    final verbBn = verb == '신어요'
        ? 'পরি'
        : verb == '써요'
            ? 'পরি'
            : 'পরি';
    return [
      WordExample('저는 $ko$eul $verb.', 'আমি $bn $verbBn।'),
      WordExample('$ko$iga 예뻐요.', '$bn সুন্দর।'),
      WordExample('저는 $ko$eul 샀어요.', 'আমি $bn কিনেছি।'),
    ];
  }

  // যানবাহন
  if (_any(ko, ['버스', '지하철', '택시', '비행기', '배', '자전거', '오토바이', '기차', '자동차', '트럭', '전철', 'KTX']) ||
      _any(en, ['bus', 'subway', 'taxi', 'airplane', 'ship', 'bicycle', 'motorcycle', 'train', 'car', 'truck', 'boat']) ||
      _any(bn, ['বাস', 'পাতালরেল', 'ট্যাক্সি', 'বিমান', 'জাহাজ', 'সাইকেল', 'মোটরসাইকেল', 'ট্রেন', 'গাড়ি', 'ট্রাক', 'নৌকা'])) {
    return [
      WordExample('저는 $ko$eul 타요.', 'আমি $bn-তে চড়ি।'),
      WordExample('$ko$iga 빨라요.', '$bn দ্রুত।'),
      WordExample('$ko$iga 커요.', '$bn বড়।'),
    ];
  }

  // সাধারণ বিশেষ্য
  return [
    WordExample('$ko$iga 중요해요.', '$bn গুরুত্বপূর্ণ।'),
    WordExample('저는 $ko$eul 알아요.', 'আমি $bn জানি।'),
    WordExample('$ko$iga 필요해요.', '$bn দরকার।'),
  ];
}
