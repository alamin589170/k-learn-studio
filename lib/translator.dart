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
  final lines = <String>[];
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

  Future<void> _checkModels() async {
    try {
      final m = OnDeviceTranslatorModelManager();
      final bn = await m.isModelDownloaded(TranslateLanguage.bengali.bcpCode);
      final ko = await m.isModelDownloaded(TranslateLanguage.korean.bcpCode);
      if (mounted) setState(() => modelReady = bn && ko);
    } catch (_) {}
  }

  Future<void> _downloadModels() async {
    setState(() => downloading = true);
    try {
      final m = OnDeviceTranslatorModelManager();
      await m.downloadModel(TranslateLanguage.bengali.bcpCode,
          isWifiRequired: false);
      await m.downloadModel(TranslateLanguage.korean.bcpCode,
          isWifiRequired: false);
      await _checkModels();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('মডেল নামানো যায়নি, ইন্টারনেট দেখুন')));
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
        out = bnToKo ? _fixParticles(_level(result, level)) : result;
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
                          : 'অফলাইনের জন্য একবার ভাষার মডেল নামান (প্রায় ৬০ MB)'),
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
