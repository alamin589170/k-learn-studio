import 'vocab.dart';
import 'verb_transform.dart';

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

// প্রতিটি শব্দের জন্য ২-৩টি সম্পূর্ণ উদাহরণ বাক্য (বাংলা অর্থসহ)
List<WordExample> examplesFor(Word w) {
  final ko = w.ko.trim();
  final bn = w.bn.trim();
  if (ko.isEmpty) return const [];
  // বাক্যাংশ / অভিব্যক্তি (죄송합니다, 안녕하세요 ইত্যাদি)
  if (ko.contains(' ') || ko.endsWith('요') || ko.endsWith('니다') || ko.endsWith('세요')) {
    final out = [WordExample('$ko.', bn)];
    if (ko.endsWith('요') || ko.endsWith('니다')) {
      out.add(WordExample('정말 $ko.', 'সত্যিই $bn'));
    }
    return out;
  }
  // ক্রিয়া / বিশেষণ: Verb Conjugation-এর উদাহরণ থেকে বর্তমান, অতীত, ভবিষ্যৎ
  if (ko.endsWith('다')) {
    final lesson = buildLesson(w);
    final picks = <WordExample>[];
    void pick(bool Function(FormEntry) test) {
      for (final e in lesson.entries) {
        if (test(e) && e.example.isNotEmpty && !picks.any((p) => p.ko == e.example)) {
          picks.add(WordExample(e.example, e.exampleBn));
          return;
        }
      }
    }
    pick((e) => e.name.contains('বর্তমান কাল (ভদ্র)'));
    pick((e) => e.name.contains('অতীত'));
    pick((e) => e.name.contains('ভবিষ্যৎ') || e.name.contains('ইচ্ছা'));
    for (final e in lesson.entries) {
      if (picks.length >= 3) break;
      if (e.example.isNotEmpty && !picks.any((p) => p.ko == e.example)) {
        picks.add(WordExample(e.example, e.exampleBn));
      }
    }
    return picks.take(3).toList();
  }
  // বিশেষ্য: কণা (particle) দিয়ে সম্পূর্ণ বাক্য
  final b = _hasBatchim(ko);
  final iga = b ? '이' : '가';
  final eul = b ? '을' : '를';
  final cop = b ? '이에요' : '예요';
  return [
    WordExample('저는 $ko$eul 좋아해요.', 'আমি $bn পছন্দ করি।'),
    WordExample('$ko$iga 있어요.', '$bn আছে।'),
    WordExample('이것은 $ko$cop.', 'এটি $bn।'),
  ];
}
