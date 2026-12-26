import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:klearn_translate/klearn_translate.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'vocab.dart';
import 'translator.dart' as engine;

/// K-Learn Studio — Korean ⇄ Bangla premium translator.
///
/// pubspec.yaml dependencies:
/// klearn_translate: local plugin (own ML Kit channel; the
/// google_mlkit_translation plugin never registered on the user's phone)
/// flutter_tts: ^4.2.3
/// speech_to_text: ^7.0.0
///
/// Connect pronunciationBuilder to the app's existing PDF-based
/// Korean pronunciation engine. Do not replace it with generic transliteration.
/// onCameraTap may be connected to the existing camera/OCR page.
class TranslatorPage extends StatefulWidget {
  const TranslatorPage({super.key});
  @override
  State<TranslatorPage> createState() => _TranslatorPageState();
}

class _TranslatorPageState extends State<TranslatorPage> {
  static const navy = Color(0xFF17345F);
  static const blue = Color(0xFF3978D8);
  static const pale = Color(0xFFF0F5FF);
  static const page = Color(0xFFF5F8FD);
  static const ink = Color(0xFF25344D);
  static const muted = Color(0xFF8491A5);
  static const violet = Color(0xFF9568B5);

  final _input = TextEditingController();
  final _tts = FlutterTts();
  final _speech = stt.SpeechToText();
  bool _koToBn = true;
  bool _busy = false;
  bool _listening = false;
  bool _modelsReady = false;
  bool _checking = true;
  String _result = '';
  String _pronunciation = '';
  String _error = '';
  String _modelInfo = 'অফলাইন মডেল পরীক্ষা হচ্ছে…';
  String _mode = 'Text';
  String _status = 'Not Installed';
  double? _progress;
  int _request = 0;

  String get _sourceCode => _koToBn ? 'ko' : 'bn';
  String get _targetCode => _koToBn ? 'bn' : 'ko';

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    await _tts.setSpeechRate(0.35); // স্বাভাবিক ধীর গতি
    await _tts.setVolume(1);
    await _tts.setPitch(1);
    await _checkModels();
  }

  Future<void> _checkModels() async {
    try {
      final ko = await KLearnTranslate.isModelDownloaded('ko')
          .timeout(const Duration(seconds: 15));
      final bn = await KLearnTranslate.isModelDownloaded('bn')
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      setState(() {
        _modelsReady = ko && bn;
        _checking = false;
        _status = _modelsReady ? 'Ready' : 'Not Installed';
        _modelInfo = _modelsReady
            ? 'অফলাইন অনুবাদ প্রস্তুত (Ready)'
            : 'অফলাইন অভিধান-ইঞ্জিন প্রস্তুত — ML Kit মডেল নামালে অনুবাদ আরো ভালো হবে (প্রথমবার ইন্টারনেট লাগবে)';
      });
    } catch (_) {
      if (mounted) setState(() {
        _checking = false;
        _modelsReady = false;
        _status = 'Not Installed';
        _modelInfo =
            'অফলাইন অভিধান-ইঞ্জিন প্রস্তুত — ML Kit মডেল নামালে অনুবাদ আরো ভালো হবে (প্রথমবার ইন্টারনেট লাগবে)';
      });
    }
  }

  // ML Kit মডেল: নিজস্ব klearn/translate channel দিয়ে একবারে
  // কোরিয়ান+বাংলা দুটোই নামে (downloadModelIfNeeded)। আগের
  // google_mlkit_translation প্লাগইন এই ফোনে handler-ই বসাতে
  // পারত না (MissingPluginException), তাই এই পথ।
  Future<void> _prepareModels() async {
    if (!mounted || _checking && _status == 'Downloading') return;
    setState(() {
      _checking = true;
      _error = '';
      _status = 'Downloading';
      _progress = null;
      _modelInfo = 'কোরিয়ান + বাংলা মডেল ডাউনলোড হচ্ছে… (Downloading)';
    });
    try {
      final ok = await KLearnTranslate.downloadModels()
          .timeout(const Duration(minutes: 5));
      if (!ok) {
        throw Exception(
            'মডেল নামেনি — ইন্টারনেট ও Google Play Services আপডেট আছে কিনা দেখুন');
      }
      if (!mounted) return;
      setState(() {
        _status = 'Installing';
        _modelInfo = 'ইনস্টল যাচাই হচ্ছে… (Installing)';
      });
      await _checkModels();
      if (mounted && !_modelsReady) {
        setState(() {
          _status = 'Error';
          _error =
              'মডেল ডাউনলোডের পরও পাওয়া যাচ্ছে না। ইন্টারনেট ভালো হলে আবার চেষ্টা করুন (Retry)।';
        });
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _progress = null;
        _status = 'Error';
        _error =
            'অফলাইন মডেল এখনো নামেনি। তবে অ্যাপের নিজের অভিধান ও অনলাইন অনুবাদ এখনই চলবে — ইন্টারনেট ভালো হলে আবার চেষ্টা করুন (Retry)।';
        _modelInfo = 'অফলাইন অভিধান-ইঞ্জিন প্রস্তুত (ML Kit মডেল বাকি)';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _progress = null;
        _status = 'Error';
        _error =
            'অফলাইন মডেল এখনো নামেনি। তবে অ্যাপের নিজের অভিধান ও অনলাইন অনুবাদ এখনই চলবে — ইন্টারনেট ভালো হলে আবার চেষ্টা করুন (Retry)।';
        _modelInfo = 'অফলাইন অভিধান-ইঞ্জিন প্রস্তুত (ML Kit মডেল বাকি)';
      });
    }
  }

  Future<void> _deleteModels() async {
    try {
      await KLearnTranslate.deleteModels();
      await _checkModels();
      _snack('অফলাইন মডেল মুছে ফেলা হয়েছে');
    } catch (_) {
      _snack('মডেল মোছা যায়নি');
    }
  }

  @override
  void dispose() {
    _tts.stop();
    _speech.stop();
    _input.dispose();
    super.dispose();
  }

  Future<void> _translate() async {
    final text = _input.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'অনুবাদের জন্য আগে কিছু লিখুন।');
      return;
    }
    final id = ++_request;
    setState(() {
      _busy = true;
      _error = '';
      _result = '';
      _pronunciation = '';
    });
    try {
      var translated = '';
      if (_modelsReady) {
        try {
          translated = await KLearnTranslate.translate(text,
                  source: _sourceCode, target: _targetCode)
              .timeout(const Duration(seconds: 20));
        } catch (_) {
          translated = '';
        }
      }
      var sourceLabel = 'অফলাইন মডেল (ডিভাইসেই)';
      if (translated.trim().isEmpty || translated.trim() == text) {
        // অফলাইন অভিধান-ইঞ্জিন (অ্যাপের নিজের, মডেল ছাড়াই চলে)।
        // weak ফল (আংশিক/প্রতিধ্বনি) অনুবাদ বলে চালানো হবে না।
        final dict = await engine.offlineDictTranslateDetailed(text,
            koToBn: _koToBn);
        if (!dict.weak && dict.text.isNotEmpty) {
          translated = dict.text;
          sourceLabel = 'অফলাইন অভিধান-ইঞ্জিন (ডিভাইসেই)';
        } else {
          translated = '';
        }
      }
      if (translated.trim().isEmpty) {
        // শেষ ভরসা: কী-ছাড়া অনলাইন ফলব্যাক (ইন্টারনেট লাগবে)।
        final on = await engine.onlineTranslate(text, koToBn: _koToBn);
        if (on != null && on.trim().isNotEmpty) {
          translated = on;
          sourceLabel = 'অনলাইন অনুবাদ (ইন্টারনেটে হয়েছে)';
        }
      }
      if (translated.trim().isEmpty) {
        throw Exception('empty');
      }
      if (!mounted || id != _request) return;
      setState(() {
        _result = translated.trim();
        _busy = false;
        _modelInfo = 'অনুবাদ সম্পন্ন • $sourceLabel';
      });
      final koText = _koToBn ? text : translated.trim();
      if (koText.isNotEmpty) await _makePronunciation(koText, id);
    } catch (_) {
      if (!mounted || id != _request) return;
      setState(() {
        _busy = false;
        _error =
            'এই লেখাটা অনুবাদ করা যায়নি। ইন্টারনেট চালু করে আবার চেষ্টা করুন, অথবা ছোট শব্দ/বাক্যে ভেঙে লিখুন।';
        _modelInfo = 'অনুবাদে সমস্যা হয়েছে';
      });
    }
  }

  // অ্যাপের বিদ্যমান উচ্চারণ ইঞ্জিন (বইয়ের ব্যাচিম নিয়ম, vocab.dart)
  Future<void> _makePronunciation(String korean, int id) async {
    try {
      final value = pronBnKo(korean);
      if (mounted && id == _request) setState(() => _pronunciation = value);
    } catch (_) {
      if (mounted && id == _request) {
        setState(() => _pronunciation = '');
      }
    }
  }

  Future<void> _swap() async {
    setState(() {
      _koToBn = !_koToBn;
      _input.clear();
      _result = '';
      _pronunciation = '';
      _error = '';
    });
  }

  Future<void> _speakResult() async {
    if (_result.isEmpty) return;
    try {
      await _tts.stop();
      await _tts.setLanguage(_koToBn ? 'bn-BD' : 'ko-KR');
      await _tts.speak(_result);
    } catch (_) {
      _snack('এই ফোনে নির্বাচিত ভাষার ভয়েস পাওয়া যাচ্ছে না।');
    }
  }

  bool _speechReady = false;

  Future<void> _listen() async {
    try {
      if (_listening) {
        await _speech.stop();
        if (mounted) setState(() => _listening = false);
        return;
      }
      if (!_speechReady) {
        _speechReady = await _speech.initialize(
          onError: (e) {
            if (!mounted) return;
            setState(() => _listening = false);
            _snack(e.errorMsg.contains('permission') ||
                    e.errorMsg.contains('not_allowed')
                ? 'মাইক্রোফোনের অনুমতি দিন: ফোনের সেটিংসে অ্যাপের মাইক্রোফোন অনুমতি চালু করুন'
                : 'কথা শোনা যায়নি — আবার মাইকে চাপ দিয়ে স্পষ্ট করে বলুন');
          },
          onStatus: (status) {
            if (!mounted) return;
            if (status == 'done' || status == 'notListening') {
              setState(() => _listening = false);
            }
          },
        );
      }
      if (!_speechReady) {
        _snack(
            'এই ফোনে ভয়েস সার্ভিস প্রস্তুত নেই। Google অ্যাপ আপডেট করে আবার চেষ্টা করুন');
        return;
      }
      // ফোনে সত্যি আছে এমন locale-ই ব্যবহার হবে; না থাকলে কাছেরটা,
      // তাও না থাকলে ফোনের নিজের ভাষা (ভুল locale দিলে শোনাই বন্ধ হয়)।
      String? localeId;
      try {
        final locales = await _speech.locales();
        final want = _koToBn ? 'ko' : 'bn';
        for (final l in locales) {
          if (l.localeId.toLowerCase().startsWith(want)) {
            localeId = l.localeId;
            break;
          }
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _listening = true;
        _error = '';
      });
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          localeId: localeId,
          listenFor: const Duration(seconds: 40),
          pauseFor: const Duration(seconds: 4),
          partialResults: true,
          cancelOnError: false,
          listenMode: stt.ListenMode.dictation,
        ),
        onResult: (r) {
          if (!mounted) return;
          setState(() {
            _input.text = r.recognizedWords;
            _input.selection =
                TextSelection.collapsed(offset: _input.text.length);
            if (r.finalResult) _listening = false;
          });
          // এক বাক্য শেষ হলেই নিজে নিজে অনুবাদ
          if (r.finalResult && r.recognizedWords.trim().isNotEmpty) {
            _translate();
          }
        },
        onSoundLevelChange: (_) {},
      );
    } catch (_) {
      if (mounted) setState(() => _listening = false);
      _snack('ভয়েস ইনপুট চালু করা যায়নি। মাইক্রোফোনের অনুমতি আছে কিনা দেখুন');
    }
  }

  void _clear() {
    _request++;
    _input.clear();
    setState(() {
      _result = '';
      _pronunciation = '';
      _error = '';
    });
  }

  void _copy(String value) {
    Clipboard.setData(ClipboardData(text: value));
    _snack('কপি করা হয়েছে');
  }

  void _snack(String message) {
    // পপ-আপ নোটিফিকেশন: গাঢ় সবুজ পটভূমিতে সাদা মোটা লেখা,
    // যাতে থিমের রঙের সঙ্গে মিলিয়ে না যায় ও লেখা স্পষ্ট বোঝা যায়।
    // (শুধু রঙ বদল — অনুবাদের কাজে কোনো হাত দেওয়া হয়নি)
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message,
          style: const TextStyle(
              color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF0B4F3A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFFFC94D), width: 1.4),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: page,
      appBar: AppBar(
        backgroundColor: page,
        foregroundColor: navy,
        elevation: 0,
        centerTitle: true,
        title: const Text('অনুবাদক',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            onPressed: _showSettings,
            icon: const Icon(Icons.tune_rounded),
          ),
          const SizedBox(width: 5),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _languageBar(),
            const SizedBox(height: 15),
            _modeBar(),
            const SizedBox(height: 15),
            _inputCard(),
            const SizedBox(height: 14),
            _translateButton(),
            if (_error.isNotEmpty) ...[
              const SizedBox(height: 10),
              _notice(_error, error: true),
            ],
            if (_result.isNotEmpty) ...[
              const SizedBox(height: 15),
              _resultCard(),
            ],
            const SizedBox(height: 14),
            _offlineCard(),
            const SizedBox(height: 14),
            _phraseCard(),
          ],
        ),
      ),
      bottomNavigationBar: _bottomBar(),
    );
  }

  Widget _languageBar() => Container(
    padding: const EdgeInsets.all(11),
    decoration: _decoration(),
    child: Row(children: [
      Expanded(child: _languagePill(_koToBn ? '🇰🇷' : '🇧🇩',
          _koToBn ? 'Korean' : 'Bengali')),
      Material(
        color: pale,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _swap,
          child: const Padding(
            padding: EdgeInsets.all(11),
            child: Icon(Icons.swap_horiz_rounded, color: blue, size: 26),
          ),
        ),
      ),
      Expanded(child: _languagePill(_koToBn ? '🇧🇩' : '🇰🇷',
          _koToBn ? 'Bengali' : 'Korean')),
    ]),
  );

  Widget _languagePill(String flag, String name) => Container(
    padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 7),
    decoration: BoxDecoration(color: pale, borderRadius: BorderRadius.circular(14)),
    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(flag, style: const TextStyle(fontSize: 19)),
      const SizedBox(width: 7),
      Flexible(child: Text(name, overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: navy, fontSize: 15, fontWeight: FontWeight.w800))),
    ]),
  );

  Widget _modeBar() {
    final items = [
      ['Text', Icons.text_fields_rounded],
      ['Voice', Icons.graphic_eq_rounded],
      ['Camera', Icons.photo_camera_outlined],
      ['Practice', Icons.school_outlined],
    ];
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: _decoration(),
      child: Row(children: items.map((e) {
        final name = e[0] as String;
        final selected = _mode == name;
        return Expanded(child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => _selectMode(name),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFFEAF1FF) : Colors.transparent,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Column(children: [
              Icon(e[1] as IconData, color: selected ? blue : muted, size: 21),
              const SizedBox(height: 4),
              Text(name, style: TextStyle(
                color: selected ? navy : muted, fontSize: 11,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
            ]),
          ),
        ));
      }).toList()),
    );
  }

  // ক্যামেরা/OCR নতুন ডিজাইনেই: ছবি তুলে কোরিয়ান লেখা পড়ে
  // ইনপুটে বসিয়ে সঙ্গে সঙ্গে অনুবাদ।
  Future<void> _cameraOcr() async {
    try {
      final img = await ImagePicker().pickImage(
          source: ImageSource.camera, maxWidth: 2200, imageQuality: 92);
      if (img == null) return;
      _snack('ছবির লেখা পড়া হচ্ছে…');
      final recognizer =
          TextRecognizer(script: TextRecognitionScript.korean);
      final String text;
      try {
        final recognized =
            await recognizer.processImage(InputImage.fromFilePath(img.path));
        text = recognized.text.trim();
      } finally {
        await recognizer.close();
      }
      if (!mounted) return;
      if (text.isEmpty) {
        _snack('ছবিতে কোরিয়ান লেখা পাওয়া যায়নি');
        return;
      }
      setState(() {
        _koToBn = true;
        _mode = 'Camera';
        _input.text = text;
      });
      await _translate();
    } on PlatformException catch (e) {
      if (mounted) {
        _snack(e.code.contains('denied') || e.code.contains('permission')
            ? 'ক্যামেরার অনুমতি দিন: ফোনের সেটিংসে অ্যাপের ক্যামেরা অনুমতি চালু করুন'
            : 'ক্যামেরা/ছবি পড়া যায়নি (${e.code})');
      }
    } catch (_) {
      if (mounted) {
        _snack('ক্যামেরা/ছবি পড়া যায়নি। স্পষ্ট ছাপা কোরিয়ান লেখার ছবি নিন');
      }
    }
  }

  void _selectMode(String name) {
    setState(() => _mode = name);
    if (name == 'Voice') _listen();
    if (name == 'Camera') {
      _cameraOcr();
    }
    if (name == 'Practice') {
      _snack('অনুশীলনের জন্য বাক্য লিখে অনুবাদ করুন।');
    }
  }

  Widget _inputCard() => Container(
    padding: const EdgeInsets.all(17),
    decoration: _decoration(),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(_koToBn ? 'কোরিয়ান লিখুন' : 'বাংলা লিখুন',
          style: const TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w800))),
        if (_input.text.isNotEmpty)
          TextButton.icon(onPressed: _clear,
            icon: const Icon(Icons.close_rounded, size: 16),
            label: const Text('মুছুন')),
      ]),
      TextField(
        controller: _input,
        minLines: 5,
        maxLines: 8,
        style: const TextStyle(color: ink, fontSize: 18, height: 1.55),
        decoration: InputDecoration(
          hintText: _koToBn
              ? 'এখানে কোরিয়ান শব্দ বা বাক্য লিখুন…'
              : 'এখানে বাংলা শব্দ বা বাক্য লিখুন…',
          hintStyle: const TextStyle(color: Color(0xFFA1ACBC)),
          border: InputBorder.none,
        ),
        onChanged: (_) { if (_error.isNotEmpty) setState(() => _error = ''); },
      ),
      const Divider(height: 20, color: Color(0xFFEDF1F7)),
      Row(children: [
        _textAction(Icons.content_paste_rounded, 'Paste', () async {
          final clip = await Clipboard.getData('text/plain');
          if (clip?.text != null) setState(() => _input.text = clip!.text!);
        }),
        const Spacer(),
        _circleAction(_listening ? Icons.stop_rounded : Icons.mic_none_rounded,
          _listen, active: _listening),
      ]),
    ]),
  );

  Widget _translateButton() => SizedBox(
    height: 55,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF245BAA), Color(0xFF4B86E3)]),
        borderRadius: BorderRadius.circular(17),
        boxShadow: [BoxShadow(color: blue.withOpacity(.22), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: ElevatedButton.icon(
        onPressed: _busy ? null : _translate,
        icon: _busy
            ? const SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.translate_rounded),
        label: Text(_busy ? 'অনুবাদ হচ্ছে…' : 'অনুবাদ করুন',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
        ),
      ),
    ),
  );

  Widget _resultCard() => Container(
    padding: const EdgeInsets.all(17),
    decoration: _decoration(border: const Color(0xFFDCE8FA)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.check_circle_rounded, color: blue),
        const SizedBox(width: 8),
        const Expanded(child: Text('অনুবাদের ফলাফল',
          style: TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w800))),
        IconButton(onPressed: () => _copy(_result),
          icon: const Icon(Icons.copy_rounded, color: muted)),
        IconButton(onPressed: _speakResult,
          icon: const Icon(Icons.volume_up_rounded, color: blue)),
      ]),
      SelectableText(_result, style: const TextStyle(
        color: ink, fontSize: 21, height: 1.55, fontWeight: FontWeight.w600)),
      if (_pronunciation.isNotEmpty) ...[
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: const Color(0xFFF8F4FC),
            borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('বাংলা উচ্চারণ', style: TextStyle(
              color: violet, fontSize: 12, fontWeight: FontWeight.w800)),
            const SizedBox(height: 5),
            Text(_pronunciation, style: const TextStyle(color: ink, fontSize: 17, height: 1.5)),
          ]),
        ),
      ],
    ]),
  );

  Widget _offlineCard() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: _modelsReady ? const Color(0xFFEAF7F0) : const Color(0xFFFFF7E8),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _modelsReady ? const Color(0xFFD4EDDF) : const Color(0xFFF4E5C5)),
    ),
    child: Column(children: [
      if (_progress != null) ...[
        LinearProgressIndicator(value: _progress),
        const SizedBox(height: 8),
        Text('ডাউনলোড ${(_progress! * 100).round()}%',
            style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
      ],
      Row(children: [
      Icon(_modelsReady ? Icons.offline_bolt_rounded : Icons.cloud_download_outlined,
        color: _modelsReady ? const Color(0xFF27845A) : const Color(0xFFB17A25), size: 23),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_modelInfo, style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
        const SizedBox(height: 3),
        const Text('মডেল ডাউনলোডের পর অনুবাদ ডিভাইসেই চলবে।',
          style: TextStyle(color: muted, fontSize: 11)),
      ])),
      if (!_modelsReady && !_checking)
        TextButton(onPressed: _prepareModels,
            child: Text(_status == 'Error' ? 'আবার চেষ্টা (Retry)' : 'ডাউনলোড করুন')),
      if (_modelsReady && !_checking)
        TextButton(onPressed: _deleteModels, child: const Text('মুছুন')),
      if (_checking) const SizedBox(width: 18, height: 18,
        child: CircularProgressIndicator(strokeWidth: 2)),
      ]),
    ]),
  );

  Widget _phraseCard() => Container(
    padding: const EdgeInsets.all(16),
    decoration: _decoration(),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('দ্রুত ব্যবহার', style: TextStyle(color: navy, fontSize: 15, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _phrase('안녕하세요'), _phrase('감사합니다'), _phrase('사랑해요'),
        _phrase('কেমন আছেন?'), _phrase('ধন্যবাদ'),
      ]),
    ]),
  );

  Widget _phrase(String value) => ActionChip(
    label: Text(value),
    backgroundColor: pale,
    side: BorderSide.none,
    labelStyle: const TextStyle(color: navy, fontSize: 12, fontWeight: FontWeight.w700),
    onPressed: () => setState(() {
      _input.text = value; _result = ''; _pronunciation = ''; _error = '';
    }),
  );

  Widget _bottomBar() => SafeArea(
    top: false,
    child: Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: _decoration(),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _bottomItem(Icons.text_fields_rounded, 'Text'),
        _bottomItem(Icons.graphic_eq_rounded, 'Voice'),
        _bottomItem(Icons.camera_alt_outlined, 'Camera'),
        _bottomItem(Icons.school_outlined, 'Practice'),
      ]),
    ),
  );

  Widget _bottomItem(IconData icon, String label) => InkWell(
    onTap: () => _selectMode(label),
    borderRadius: BorderRadius.circular(12),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: _mode == label ? blue : muted, size: 22),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(color: _mode == label ? navy : muted,
          fontSize: 11, fontWeight: FontWeight.w700)),
      ]),
    ),
  );

  Widget _textAction(IconData icon, String label, VoidCallback onTap) => InkWell(
    onTap: onTap, borderRadius: BorderRadius.circular(10),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
      child: Row(children: [
        Icon(icon, color: muted, size: 19), const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: muted, fontSize: 13, fontWeight: FontWeight.w600)),
      ]),
    ),
  );

  Widget _circleAction(IconData icon, VoidCallback onTap, {bool active = false}) =>
      Material(
        color: active ? const Color(0xFFFFE9EC) : pale,
        shape: const CircleBorder(),
        child: InkWell(onTap: onTap, customBorder: const CircleBorder(),
          child: Padding(padding: const EdgeInsets.all(10),
            child: Icon(icon, color: active ? Colors.redAccent : blue, size: 21))),
      );

  Widget _notice(String text, {bool error = false}) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: error ? const Color(0xFFFFF0F0) : pale,
      borderRadius: BorderRadius.circular(13)),
    child: Text(text, style: TextStyle(color: error ? Colors.red.shade700 : navy, fontSize: 12)),
  );

  BoxDecoration _decoration({Color border = const Color(0xFFE5ECF6)}) => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(21),
    border: Border.all(color: border),
    boxShadow: [BoxShadow(color: navy.withOpacity(.045), blurRadius: 18, offset: const Offset(0, 7))],
  );

  void _showSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        decoration: const BoxDecoration(color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('অনুবাদ সেটিংস', style: TextStyle(color: navy, fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.offline_bolt_rounded, color: blue),
            title: const Text('অফলাইন ভাষা মডেল'),
            subtitle: Text(_modelInfo),
            trailing: TextButton(onPressed: () { Navigator.pop(ctx); _prepareModels(); },
              child: const Text('প্রস্তুত করুন')),
          ),
          const Divider(),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.record_voice_over_rounded, color: blue),
            title: Text('বাংলা উচ্চারণ'),
            subtitle: Text('বইয়ের ব্যাচিম নিয়মের উচ্চারণ ইঞ্জিন ব্যবহার হচ্ছে।'),
          ),
        ]),
      ),
    );
  }
}
