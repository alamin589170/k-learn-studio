import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'style.dart';
import 'ui.dart';
import 'vocab.dart';

// বাংলা <-> কোরিয়ান ভয়েস অনুবাদক: অনলাইন ও অফলাইন দুটোতেই চলে।
// অফলাইনের জন্য একবার ভাষার মডেল নামাতে হয় (প্রায় ৩০ MB করে)।
// EPS ও কর্মক্ষেত্রের সাধারণ বাক্যের জন্য যাচাই করা বাক্য তালিকা আছে,
// যেগুলো সবসময় নির্ভুল অনুবাদ দেয়।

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

String _norm(String s) => s
    .replaceAll(RegExp(r'[।?!.…\s]+'), '')
    .toLowerCase();

String? _phrase(String input, bool bnToKo) {
  final n = _norm(input);
  if (bnToKo) {
    for (final e in _phrasesBnKo.entries) {
      if (_norm(e.key) == n) return e.value;
    }
  } else {
    for (final e in _phrasesBnKo.entries) {
      if (_norm(e.value) == n) return e.key;
    }
  }
  return null;
}

// ভাষার স্তর: 0 সাধারণ (요), 1 সম্মানসূচক (합니다), 2 বন্ধুসুলভ (반말)
String _level(String ko, int level) {
  if (level == 0) return ko;
  var s = ko;
  if (level == 1) {
    const map = {
      '해 주세요': '해 주십시오',
      '주세요': '주십시오',
      '이에요': '입니다',
      '예요': '입니다',
      '해요': '합니다',
      '있어요': '있습니다',
      '없어요': '없습니다',
      '가요': '갑니다',
      '와요': '옵니다',
      '돼요': '됩니다',
      '봐요': '봅니다',
      '먹어요': '먹습니다',
    };
    for (final e in map.entries) {
      s = s.replaceAll(e.key, e.value);
    }
    s = s.replaceAll('어요', '습니다').replaceAll('아요', '습니다');
    return s;
  }
  // বন্ধুসুলভ
  s = s
      .replaceAll('해 주세요', '해 줘')
      .replaceAll('이에요', '이야')
      .replaceAll('예요', '야')
      .replaceAll('해요', '해');
  if (s.endsWith('요')) s = s.substring(0, s.length - 1);
  return s;
}


// ---------- ব্যাকরণ ইঞ্জিন: পার্টিকেল ঠিক করা ও বাক্য ভাঙা ----------
bool _batchim(String ch) {
  if (ch.isEmpty) return false;
  final c = ch.codeUnitAt(0);
  if (c < 0xAC00 || c > 0xD7A3) return false;
  return (c - 0xAC00) % 28 != 0;
}

bool _rieul(String ch) {
  if (ch.isEmpty) return false;
  final c = ch.codeUnitAt(0);
  if (c < 0xAC00 || c > 0xD7A3) return false;
  return (c - 0xAC00) % 28 == 8; // ㄹ 받침
}

// শব্দের শেষ ধ্বনি অনুযায়ী পার্টিকেল ঠিক করে (을/를, 은/는, 이/가, 와/과, 으로/로)
String _fixParticles(String ko) {
  final toks = ko.split(' ');
  final out = <String>[];
  for (final t in toks) {
    var w = t;
    if (w.length >= 2) {
      final stem = w.substring(0, w.length - 1);
      final last = w[w.length - 1];
      final prev = stem[stem.length - 1];
      if (last == '를' && _batchim(prev)) w = '${stem}을';
      if (last == '을' && !_batchim(prev)) w = '${stem}를';
      if (last == '는' && _batchim(prev)) w = '${stem}은';
      if (last == '은' && !_batchim(prev)) w = '${stem}는';
      if (last == '가' && _batchim(prev)) w = '${stem}이';
      if (last == '이' && !_batchim(prev) && stem.length > 1) w = '${stem}가';
      if (last == '와' && _batchim(prev)) w = '${stem}과';
      if (last == '과' && !_batchim(prev)) w = '${stem}와';
    }
    if (w.endsWith('으로') && w.length >= 3) {
      final stem = w.substring(0, w.length - 2);
      final prev = stem[stem.length - 1];
      if (!_batchim(prev) || _rieul(prev)) w = '${stem}로';
    } else if (w.endsWith('로') && w.length >= 2 && !w.endsWith('으로')) {
      final stem = w.substring(0, w.length - 1);
      final prev = stem[stem.length - 1];
      if (_batchim(prev) && !_rieul(prev)) w = '${stem}으로';
    }
    out.add(w);
  }
  return out.join(' ');
}


// ---------- বইয়ের ব্যাকরণ অনুযায়ী কাল/ভাব ঠিক করা ----------
// বাংলা বাক্যের কাল বুঝে কোরিয়ান শেষাংশ ঠিক করে (EPS বইয়ের নিয়ম)
String _grammarFix(String bn, String ko) {
  var s = ko;
  bool has(List<String> ms) => ms.any(bn.contains);
  String swap(Map<String, String> m) {
    for (final e in m.entries) {
      if (s.contains(e.key)) return s.replaceAll(e.key, e.value);
    }
    return s;
  }

  // অতীত কাল: 았어요/었어요/했어요
  if (has(['ছিল', 'করেছি', 'করেছিল', 'গিয়েছি', 'গিয়েছিল', 'খেয়েছি', 'হয়েছে', 'দেখেছি', 'এসেছি', 'পড়েছি', 'কিনেছি']) &&
      !s.contains('었') && !s.contains('았') && !s.contains('했')) {
    s = swap({'해요': '했어요', '가요': '갔어요', '와요': '왔어요', '먹어요': '먹었어요', '있어요': '있었어요', '봐요': '봤어요', '줘요': '줬어요', '돼요': '됐어요', '어요': '었어요', '아요': '았어요'});
  }
  // ভবিষ্যৎ কাল: ㄹ 거예요
  else if (has(['করব', 'যাব', 'খাব', 'আসব', 'আগামী', 'হবে', 'দেব', 'নেব']) &&
      !s.contains('거예요') && !s.contains('겠')) {
    s = swap({'해요': '할 거예요', '가요': '갈 거예요', '와요': '올 거예요', '먹어요': '먹을 거예요', '봐요': '볼 거예요', '줘요': '줄 거예요', '어요': '을 거예요'});
  }
  // চলমান কাজ: 고 있어요
  if (has(['করছি', 'যাচ্ছি', 'খাচ্ছি', 'পড়ছি', 'করছে', 'যাচ্ছে', 'খাচ্ছে']) &&
      !s.contains('고 있')) {
    s = swap({'해요': '하고 있어요', '가요': '가고 있어요', '와요': '오고 있어요', '먹어요': '먹고 있어요', '봐요': '보고 있어요', '읽어요': '읽고 있어요'});
  }
  // ইচ্ছা: 고 싶어요
  if (has(['চাই', 'চায়', 'ইচ্ছা']) && !s.contains('싶')) {
    s = swap({'해요': '하고 싶어요', '가요': '가고 싶어요', '먹어요': '먹고 싶어요', '봐요': '보고 싶어요', '사요': '사고 싶어요'});
  }
  // সক্ষমতা: 수 있어요 / 수 없어요
  if (has(['পারি না', 'পারব না', 'পারে না']) && !s.contains('수 없')) {
    s = swap({'해요': '할 수 없어요', '가요': '갈 수 없어요', '먹어요': '먹을 수 없어요'});
  } else if (has(['পারি', 'পারে', 'পারব']) && !s.contains('수 있')) {
    s = swap({'해요': '할 수 있어요', '가요': '갈 수 있어요', '먹어요': '먹을 수 있어요'});
  }
  // বাধ্যবাধকতা: 아야 해요
  if (has(['করতে হবে', 'যেতে হবে', 'হতেই হবে', 'অবশ্যই']) && !s.contains('아야') && !s.contains('어야')) {
    s = swap({'해요': '해야 해요', '가요': '가야 해요', '먹어요': '먹어야 해요'});
  }
  // নিষেধ: 면 안 돼요
  if (has(['করা যাবে না', 'করলে হবে না', 'যাওয়া যাবে না']) && !s.contains('면 안')) {
    s = swap({'해요': '하면 안 돼요', '가요': '가면 안 돼요', '먹어요': '먹으면 안 돼요'});
  }
  // না-বোধক: 안
  if (has([' না', 'নি', 'নেই', 'নয়']) &&
      !s.contains('안 ') && !s.contains('지 않') && !s.contains('없') && !s.contains('못')) {
    final toks = s.split(' ');
    if (toks.isNotEmpty && toks.last.endsWith('요')) {
      toks[toks.length - 1] = '안 ${toks.last}';
      s = toks.join(' ');
    }
  }
  // প্রশ্ন
  if (has(['কি', 'কোথায়', 'কখন', 'কেন', 'কীভাবে', 'কত', '?']) && !s.endsWith('?')) {
    s = '$s?';
  }
  return s;
}

// বাক্য ভাঙা: কর্তা, কর্ম, স্থান/সময়, ক্রিয়া ও পার্টিকেল
List<String> _breakdown(String ko) {
  final toks = ko.replaceAll(RegExp(r'[.?!]'), '').split(' ');
  String? subj, obj, place;
  final parts = <String>[];
  for (final t in toks) {
    if (t.endsWith('은') || t.endsWith('는') || t.endsWith('이') || t.endsWith('가')) {
      subj ??= t;
      parts.add('$t: কর্তা পার্টিকেল');
    } else if (t.endsWith('을') || t.endsWith('를')) {
      obj ??= t;
      parts.add('$t: কর্ম পার্টিকেল');
    } else if (t.endsWith('에서')) {
      place ??= t;
      parts.add('$t: স্থান (থেকে/তে)');
    } else if (t.endsWith('에게') || t.endsWith('한테')) {
      parts.add('$t: যাকে (কে)');
    } else if (t.endsWith('에')) {
      place ??= t;
      parts.add('$t: স্থান/সময় (তে/য়)');
    } else if (t.endsWith('으로') || t.endsWith('로')) {
      parts.add('$t: দিক/উপায় (দিয়ে/দিকে)');
    } else if (t.endsWith('와') || t.endsWith('과') || t.endsWith('하고')) {
      parts.add('$t: সঙ্গে/এবং');
    } else if (t.endsWith('도')) {
      parts.add('$t: ও (also)');
    }
  }
  const patterns = {
    '보다': '보다: তুলনা (চেয়ে)',
    '때': '때: সময়ে/যখন',
    '고 나서': '고 나서: করার পরে',
    '때문에': '때문에: কারণে',
    '기로': '기로 하다: সিদ্ধান্ত নেওয়া',
    '아야': '아야 하다: করতেই হবে',
    '어야': '어야 하다: করতেই হবে',
    '면 안': '면 안 되다: করলে হবে না',
    '고 있': '고 있다: চলমান কাজ',
    '고 싶': '고 싶다: ইচ্ছা (তে চাই)',
    '수 있': '수 있다: সক্ষমতা (পারা যায়)',
    '수 없': '수 없다: পারা যায় না',
    '주세요': '주세요: দয়া করে দিন/করুন',
    '으세요': '으세요: আদেশ/অনুরোধ',
    '세요': '세요: আদেশ/অনুরোধ',
    '은데': '은데/는데: তবে/তাই (ভূমিকা)',
    '는데': '은데/는데: তবে/তাই (ভূমিকা)',
    '마다': '마다: প্রতিটি/প্রতি',
    '거예요': 'ㄹ 거예요: ভবিষ্যৎ কাল',
    '었어요': '었어요: অতীত কাল',
    '았어요': '았어요: অতীত কাল',
    '했어요': '했어요: অতীত কাল',
    '입니다': '입니다: হয় (সম্মানসূচক)',
    '이에요': '이에요/예요: হয় (সাধারণ)',
    '예요': '이에요/예요: হয় (সাধারণ)',
    '없어요': '없어요: নাই',
    '있어요': '있어요: আছে',
  };
  final lines = <String>[];
  patterns.forEach((k, v) {
    if (ko.contains(k)) lines.add(v);
  });
  if (subj != null) lines.add('কর্তা: $subj');
  if (obj != null) lines.add('কর্ম: $obj');
  if (place != null) lines.add('স্থান/সময়: $place');
  if (toks.isNotEmpty) lines.add('ক্রিয়া: ${toks.last}');
  lines.addAll(parts);
  return lines;
}

class TranslatorPage extends StatefulWidget {
  const TranslatorPage({super.key});
  @override
  State<TranslatorPage> createState() => _TranslatorPageState();
}

class _TranslatorPageState extends State<TranslatorPage> {
  final _input = TextEditingController();
  final _stt = SpeechToText();
  final _tts = FlutterTts();
  bool bnToKo = true;
  int level = 0;
  String out = '';
  String pron = '';
  List<String> breakdown = [];
  bool busy = false;
  bool listening = false;
  bool modelReady = false;
  bool downloading = false;
  String modelStatus = '';

  @override
  void initState() {
    super.initState();
    _checkModels();
  }

  @override
  void dispose() {
    _input.dispose();
    _stt.stop();
    _tts.stop();
    super.dispose();
  }

  // বাংলা<->কোরিয়ান অনুবাদে ML Kit ইংরেজিকে মাঝখানে ব্যবহার করে,
  // তাই ইংরেজি মডেলও লাগে। তিনটাই নামানো থাকলেই অফলাইন তৈরি।
  Future<void> _checkModels() async {
    try {
      final m = OnDeviceTranslatorModelManager();
      final bn = await m.isModelDownloaded(TranslateLanguage.bengali.bcpCode);
      final ko = await m.isModelDownloaded(TranslateLanguage.korean.bcpCode);
      final en = await m.isModelDownloaded(TranslateLanguage.english.bcpCode);
      if (mounted) {
        setState(() {
          modelReady = bn && ko && en;
          modelStatus = modelReady
              ? ''
              : 'বাকি আছে: ${[!bn ? 'বাংলা' : '', !ko ? 'কোরিয়ান' : '', !en ? 'ইংরেজি' : ''].where((e) => e.isNotEmpty).join(', ')}';
        });
      }
    } catch (_) {}
  }

  Future<bool> _downloadOne(OnDeviceTranslatorModelManager m, String code) async {
    var ok = await m.downloadModel(code, isWifiRequired: false);
    if (!ok) {
      // নষ্ট/অর্ধেক নামা মডেল থাকলে মুছে আবার চেষ্টা
      try {
        await m.deleteModel(code);
      } catch (_) {}
      ok = await m.downloadModel(code, isWifiRequired: false);
    }
    return ok;
  }

  Future<void> _downloadModels() async {
    setState(() {
      downloading = true;
      modelStatus = 'মডেল নামছে, একটু অপেক্ষা করুন…';
    });
    try {
      final m = OnDeviceTranslatorModelManager();
      final en = await _downloadOne(m, TranslateLanguage.english.bcpCode);
      final bn = await _downloadOne(m, TranslateLanguage.bengali.bcpCode);
      final ko = await _downloadOne(m, TranslateLanguage.korean.bcpCode);
      await _checkModels();
      if (mounted && !(en && bn && ko)) {
        setState(() => modelStatus =
            'মডেল নামানো যায়নি। ভালো ইন্টারনেটে আবার চেষ্টা করুন, ফোনে জায়গা আছে কিনা দেখুন।');
      }
    } catch (_) {
      if (mounted) {
        setState(() => modelStatus =
            'মডেল নামানো যায়নি। ভালো ইন্টারনেটে আবার চেষ্টা করুন, ফোনে জায়গা আছে কিনা দেখুন।');
      }
    }
    if (mounted) setState(() => downloading = false);
  }

  Future<void> _translate() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    setState(() => busy = true);
    String? result = _phrase(text, bnToKo);
    // অ্যাপের নিজের অভিধানে শব্দ থাকলে সেটাই সবচেয়ে নির্ভুল
    if (result == null && bnToKo && !text.contains(' ')) {
      try {
        final hits = await Db.search(text);
        for (final w in hits) {
          if (w.bn == text) {
            result = w.ko;
            break;
          }
        }
      } catch (_) {}
    }
    if (result == null) {
      try {
        final tr = OnDeviceTranslator(
          sourceLanguage:
              bnToKo ? TranslateLanguage.bengali : TranslateLanguage.korean,
          targetLanguage:
              bnToKo ? TranslateLanguage.korean : TranslateLanguage.bengali,
        );
        result = await tr.translateText(text);
        await tr.close();
      } catch (_) {
        result = null;
      }
      // অফলাইন মডেল না থাকলে অনলাইনে অনুবাদ (দ্রুত)
      if (result == null || result.isEmpty) {
        try {
          final pair = bnToKo ? 'bn|ko' : 'ko|bn';
          final uri = Uri.parse(
              'https://api.mymemory.translated.net/get?q=${Uri.encodeComponent(text)}&langpair=$pair');
          final r = await http.get(uri).timeout(const Duration(seconds: 12));
          if (r.statusCode == 200) {
            final j = jsonDecode(r.body) as Map<String, dynamic>;
            final t = (j['responseData'] as Map?)?['translatedText'] as String?;
            if (t != null && t.isNotEmpty) result = t;
          }
        } catch (_) {}
      }
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      if (result == null || result.isEmpty) {
        out = 'অনুবাদ করা যায়নি, ইন্টারনেট দেখুন';
        pron = '';
        breakdown = [];
      } else {
        out = bnToKo ? _fixParticles(_grammarFix(text, _level(result, level))) : result;
        pron = bnToKo ? pronBnKo(out) : pronBnKo(text);
        breakdown = bnToKo ? _breakdown(out) : _breakdown(text);
      }
    });
  }

  Future<void> _listen() async {
    if (listening) {
      await _stt.stop();
      if (mounted) setState(() => listening = false);
      return;
    }
    final ok = await _stt.initialize(
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') && mounted) {
          setState(() => listening = false);
        }
      },
      onError: (_) {
        if (mounted) setState(() => listening = false);
      },
    );
    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('মাইক্রোফোন ব্যবহার করা যাচ্ছে না')));
      }
      return;
    }
    setState(() => listening = true);
    await _stt.listen(
      localeId: bnToKo ? 'bn_BD' : 'ko_KR',
      onResult: (r) {
        _input.text = r.recognizedWords;
        if (r.finalResult) {
          if (mounted) setState(() => listening = false);
          _translate();
        }
      },
    );
  }

  Future<void> _speak(String text, String lang) async {
    if (text.isEmpty) return;
    try {
      await _tts.setLanguage(lang);
      await _tts.speak(text);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ভয়েস অনুবাদক')),
      body: Stack(
        children: [
          const Positioned.fill(child: AnimatedBg()),
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _dirBtn(true, 'বাংলা → কোরিয়ান'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _dirBtn(false, 'কোরিয়ান → বাংলা'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Glass(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    TextField(
                      controller: _input,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText:
                            bnToKo ? 'বাংলা লিখুন বা বলুন' : 'কোরিয়ান লিখুন বা বলুন',
                        border: InputBorder.none,
                      ),
                    ),
                    Row(
                      children: [
                        IconButton.filled(
                          onPressed: _listen,
                          icon: Icon(listening ? Icons.stop : Icons.mic),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () => _speak(_input.text,
                              bnToKo ? 'bn-BD' : 'ko-KR'),
                          icon: const Icon(Icons.volume_up),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: busy ? null : _translate,
                          child: Text(busy ? 'অনুবাদ হচ্ছে…' : 'অনুবাদ করুন'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (bnToKo) ...[
                const Text('ভাষার স্তর',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    _levelChip(0, 'সাধারণ'),
                    _levelChip(1, 'সম্মানসূচক'),
                    _levelChip(2, 'বন্ধুসুলভ'),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              if (out.isNotEmpty)
                Glass(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(out,
                          style: const TextStyle(
                              fontSize: 24, fontWeight: FontWeight.bold)),
                      if (pron.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(pron,
                            style: TextStyle(
                                fontSize: 16, color: softText(context))),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          IconButton.filled(
                            onPressed: () =>
                                _speak(out, bnToKo ? 'ko-KR' : 'bn-BD'),
                            icon: const Icon(Icons.volume_up),
                          ),
                          const SizedBox(width: 8),
                          const Text('শুনুন'),
                        ],
                      ),
                      if (breakdown.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        const Text('বাক্য ভাঙা',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        for (final l in breakdown) Text(l),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              Glass(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(modelReady ? Icons.check_circle : Icons.download),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(modelReady
                          ? 'অফলাইন অনুবাদ তৈরি'
                          : 'অফলাইনের জন্য একবার ভাষার মডেল নামান (প্রায় ৯০ MB)${modelStatus.isEmpty ? '' : '\n$modelStatus'}'),
                    ),
                    if (!modelReady)
                      FilledButton(
                        onPressed: downloading ? null : _downloadModels,
                        child: Text(downloading ? 'নামছে…' : 'নামান'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dirBtn(bool v, String label) {
    final sel = bnToKo == v;
    return FilledButton.tonal(
      onPressed: () => setState(() {
        bnToKo = v;
        out = '';
        pron = '';
      }),
      style: FilledButton.styleFrom(
        backgroundColor: sel ? Theme.of(context).colorScheme.primary : null,
        foregroundColor: sel ? Colors.white : null,
      ),
      child: Text(label),
    );
  }

  Widget _levelChip(int v, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: level == v,
      onSelected: (_) {
        setState(() => level = v);
        if (out.isNotEmpty) _translate();
      },
    );
  }
}
