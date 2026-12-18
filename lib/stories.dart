import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'settings.dart';
import 'vocab.dart';

// গল্প পড়া: গল্প সার্ভারের data/stories.json থেকে আসে। নতুন গল্প সেখানে
// যোগ হলেই ইন্টারনেট থাকলে সব ব্যবহারকারী অটোমেটিক পেয়ে যাবেন, নতুন
// APK লাগবে না। শেষ সফল ডেটা ও ছবি ফোনে জমা থাকে, অফলাইনেও চলে।
// অডিওতে শুধু কোরিয়ান কণ্ঠ; বাংলা উচ্চারণ ও অর্থ শুধু লেখা।
// প্রতিটা বাক্যের কণ্ঠ সার্ভারে তৈরি অডিও (চরিত্র অনুযায়ী আলাদা কণ্ঠ),
// stories.json-এ লিংক থাকে; নতুন গল্প+অডিও যোগ হলেই অ্যাপ আপডেট ছাড়াই
// সবাই পেয়ে যাবেন। অডিও একবার নামলে ফোনে জমা থাকে, অফলাইনেও চলে।
// অডিও না পেলে ফোনের কোরিয়ান কণ্ঠে পড়ে শোনানো হয়।
const _storiesUrl =
    'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/stories.json';
const _cream = Color(0xFFFFF6E9);
const _brown = Color(0xFF5D3420);
const _brownLight = Color(0xFF9A7B66);
const _teal = Color(0xFF0E7C86);
const _purple = Color(0xFF6A1B9A); // বাংলা অর্থের রঙ (উচ্চারণ টিল)

String _bnNum(int n) => n.toString().replaceAllMapped(
    RegExp(r'[0-9]'), (m) => '০১২৩৪৫৬৭৮৯'[int.parse(m.group(0)!)]);

int storySerial(Map<String, dynamic> s) =>
    (s['serial'] as num?)?.toInt() ?? 0;

List<Map<String, dynamic>> _parseStories(String body) {
  try {
    final d = jsonDecode(body);
    if (d is Map && d['stories'] is List) {
      // একই id-র গল্প দুবার থাকলেও একবারই দেখাবে
      final seen = <String>{};
      final out = <Map<String, dynamic>>[];
      for (final s in d['stories'] as List) {
        if (s is! Map) continue;
        final m = Map<String, dynamic>.from(s);
        final id = (m['id'] ?? '').toString();
        if (id.isNotEmpty && !seen.add(id)) continue;
        out.add(m);
      }
      out.sort((a, b) => storySerial(a).compareTo(storySerial(b)));
      return out;
    }
  } catch (_) {}
  return [];
}

Future<String?> _cachedStories() async {
  try {
    final db = await Db.get();
    await db.execute(
        'CREATE TABLE IF NOT EXISTS settings(k TEXT PRIMARY KEY, v TEXT NOT NULL)');
    final rows =
        await db.query('settings', where: 'k = ?', whereArgs: ['storiesjson']);
    if (rows.isEmpty) return null;
    return rows.first['v'] as String;
  } catch (_) {
    return null;
  }
}

// একই ফাইল একসঙ্গে দুবার নামানো হয় না: পেছনে নামানো (prefetch) আর
// চালানোর সময় নামানো একই ফাইলে লিখলে ফাইল নষ্ট হয়ে অডিও বাজতে
// বাজতে থেমে যেত, তারপর ব্যাকআপ কণ্ঠে একই বাক্য আবার শোনা যেত —
// ডবল উচ্চারণের মূল কারণ এটাই ছিল।
final _inFlight = <String, Future<File?>>{};
Future<File?> _downloadOnce(String key, Future<File?> Function() task) {
  final existing = _inFlight[key];
  if (existing != null) return existing;
  final fut = task().whenComplete(() => _inFlight.remove(key));
  _inFlight[key] = fut;
  return fut;
}

// URL বদলালে নতুন ফাইল নামবে, পুরনো ক্যাশ আটকে থাকবে না
String _urlTag(String url) =>
    url.hashCode.toUnsigned(32).toRadixString(16);

// ছবি একবার নামিয়ে ফোনে রেখে দেওয়া হয়, পরে অফলাইনেও দেখা যায়।
Future<File?> _storyImageFile(String id, String url) =>
    _downloadOnce('img:$url', () => _storyImageFileInner(id, url));

Future<File?> _storyImageFileInner(String id, String url) async {
  if (url.isEmpty) return null;
  try {
    final dir = await getApplicationDocumentsDirectory();
    // স্থায়ী নাম: অ্যাপ আবার খুললেও একই ক্যাশ ফাইল পাওয়া যাবে
    final safeId = id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final f = File('${dir.path}/story_$safeId.jpg');
    if (await f.exists() && await f.length() > 1000) {
      final head = await f.openRead(0, 3).first;
      if (head.length >= 2 && head[0] == 0xFF && head[1] == 0xD8) return f;
      await f.delete(); // নষ্ট ক্যাশ মুছে আবার নামানো হবে
    }
    // v2.0.0: ছবি অ্যাপের ভিতরেই বসানো — ইনস্টল করলেই ছবি দেখা
    // যাবে, সার্ভার থেকে নামার অপেক্ষা/নেটের ওপর নির্ভর নয়।
    try {
      final name = url.split('/').last;
      final data = await rootBundle.loadString('assets/story-img/$name');
      final bytes = base64Decode(data.replaceAll(RegExp(r'\s'), ''));
      if (bytes.length > 1000 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
        final tmp = File('${f.path}.part');
        await tmp.writeAsBytes(bytes, flush: true);
        await tmp.rename(f.path);
        return f;
      }
    } catch (_) {}
    // নতুন গল্পের ছবি (অ্যাপে বসানো নেই) সার্ভার থেকে নামবে।
    // নেট ধীর হলে একবারে হাল ছাড়া নয় — ৩ বার চেষ্টা
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final r = await http.get(Uri.parse(url), headers: const {
          'User-Agent': 'KLearnStudio/1.0 (Flutter learning app)'
        }).timeout(const Duration(seconds: 30));
        if (r.statusCode == 200 && r.bodyBytes.length > 1000) {
          final bytes = url.endsWith('.b64')
              ? base64Decode(
                  utf8.decode(r.bodyBytes).replaceAll(RegExp(r'\s'), ''))
              : r.bodyBytes;
          if (bytes.length < 1000 ||
              bytes[0] != 0xFF ||
              bytes[1] != 0xD8) {
            continue;
          }
          final tmp = File('${f.path}.part');
          await tmp.writeAsBytes(bytes, flush: true);
          await tmp.rename(f.path);
          return f;
        }
      } catch (_) {}
      await Future.delayed(Duration(seconds: 1 + attempt * 2));
    }
  } catch (_) {}
  return null;
}

// বাক্যের অডিও একবার নামিয়ে ফোনে রেখে দেওয়া হয়, পরে অফলাইনেও চলে।
Future<File?> _storyAudioFile(String url) =>
    _downloadOnce('aud:$url', () => _storyAudioFileInner(url));

Future<File?> _storyAudioFileInner(String url) async {
  if (url.isEmpty) return null;
  try {
    final dir = await getApplicationDocumentsDirectory();
    final name = url.split('/').last.replaceAll('.b64', '');
    final f = File('${dir.path}/storyaudio_${_urlTag(url)}_$name');
    if (await f.exists() && await f.length() > 1000) return f;
    final r = await http
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 25));
    if (r.statusCode == 200 && r.bodyBytes.length > 1000) {
      final bytes = url.endsWith('.b64')
          ? base64Decode(utf8.decode(r.bodyBytes).replaceAll(RegExp(r'\s'), ''))
          : r.bodyBytes;
      final tmp = File('${f.path}.part');
      await tmp.writeAsBytes(bytes);
      await tmp.rename(f.path);
      return f;
    }
  } catch (_) {}
  return null;
}


// v2.0.2: বান্ডল ছবি সরাসরি মেমরি থেকে — ফাইল ক্যাশ/নেটের অপেক্ষা নয়,
// ইনস্টল করলেই ছবি। আগের পথে পুরনো নষ্ট ক্যাশ আটকে ফাঁকা দেখাত।
final _bundledImgCache = <String, Future<Uint8List?>>{};
Future<Uint8List?> _bundledStoryBytes(String id, String url) {
  final name = url.split('/').last;
  return _bundledImgCache.putIfAbsent(name, () async {
    for (final n in {name, '$id.jpg.b64'}) {
      if (n.isEmpty) continue;
      try {
        final data = await rootBundle.loadString('assets/story-img/$n');
        final bytes = base64Decode(data.replaceAll(RegExp(r'\s'), ''));
        if (bytes.length > 1000 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
          return Uint8List.fromList(bytes);
        }
      } catch (_) {}
    }
    return null;
  });
}

Widget _storyImage(Map<String, dynamic> s, double height) =>
    _StoryImage(story: s, height: height);

// কথোপকথন তালিকা থেকেও ছবিসহ দেখানোর জন্য
Widget storyImageWidget(Map<String, dynamic> s, double height) =>
    _StoryImage(story: s, height: height);

class _StoryImage extends StatefulWidget {
  final Map<String, dynamic> story;
  final double height;
  const _StoryImage({required this.story, required this.height});
  @override
  State<_StoryImage> createState() => _StoryImageState();
}

class _StoryImageState extends State<_StoryImage> {
  File? _file;
  Uint8List? _bytes;
  bool _tried = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_StoryImage old) {
    super.didUpdateWidget(old);
    if (old.story['id'] != widget.story['id']) {
      _file = null;
      _bytes = null;
      _tried = false;
      _load();
    }
  }

  Future<void> _load() async {
    final id = (widget.story['id'] ?? '').toString();
    final url = (widget.story['img'] ?? '').toString();
    final bytes = await _bundledStoryBytes(id, url);
    if (bytes != null) {
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _tried = true;
      });
      return;
    }
    final f = await _storyImageFile(id, url);
    if (!mounted) return;
    setState(() {
      _file = f;
      _tried = true;
    });
    // প্রথমবার না পেলে কিছুক্ষণ পর নিজে থেকে আবার চেষ্টা
    if (f == null) {
      await Future.delayed(const Duration(seconds: 5));
      if (mounted && _file == null) _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes != null) {
      return Image.memory(bytes,
          height: widget.height,
          width: double.infinity,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _imgPlaceholder(widget.height));
    }
    final f = _file;
    if (f != null) {
      return Image.file(f,
          height: widget.height,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _imgPlaceholder(widget.height));
    }
    // ছবি নামার সময় জায়গাটা ধরে রাখা হয়; .b64 লিংক সরাসরি
    // Image.network-এ দিলে ছবি আসে না, তাই সেটা করা হয় না।
    return _imgPlaceholder(widget.height, loading: !_tried);
  }
}

Widget _imgPlaceholder(double height, {bool loading = false}) => Container(
      height: height,
      width: double.infinity,
      color: const Color(0xFFF3E2C7),
      child: loading
          ? const Center(
              child: SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(strokeWidth: 3)))
          : const Icon(Icons.auto_stories, size: 48, color: _brownLight),
    );

bool _fontsReady = false;
// ফন্ট সার্ভার থেকে একবার নামিয়ে ফোনে জমা থাকে, পরে অফলাইনেও চলে।
Future<void> _loadStoryFonts() async {
  if (_fontsReady) return;
  _fontsReady = true;
  const fonts = {
    'Maplestory': 'MaplestoryBold.ttf',
    'BalooDa2': 'BalooDa2-Bold.ttf',
  };
  try {
    final dir = await getApplicationDocumentsDirectory();
    for (final e in fonts.entries) {
      final f = File('${dir.path}/${e.value}');
      if (!await f.exists() || await f.length() < 10000) {
        final r = await http
            .get(Uri.parse(
                'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/assets/fonts/${e.value}.b64'))
            .timeout(const Duration(seconds: 30));
        if (r.statusCode != 200) continue;
        await f.writeAsBytes(base64Decode(
            utf8.decode(r.bodyBytes).replaceAll(RegExp(r'\s'), '')));
      }
      final bytes = await f.readAsBytes();
      final loader = FontLoader(e.key)
        ..addFont(Future.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }
  } catch (_) {}
}

// কথোপকথন পেজ থেকেও একই গল্প ডেটা ব্যবহারের জন্য
Future<List<Map<String, dynamic>>> loadStoriesList() async {
  final cached = await _cachedStories();
  try {
    final r = await http
        .get(Uri.parse(
            '$_storiesUrl?t=${DateTime.now().millisecondsSinceEpoch}'))
        .timeout(const Duration(seconds: 12));
    if (r.statusCode == 200) {
      final body = utf8.decode(r.bodyBytes);
      await AppSettings.save('storiesjson', body);
      return _parseStories(body);
    }
  } catch (_) {}
  return cached == null ? [] : _parseStories(cached);
}

class StoryListPage extends StatefulWidget {
  const StoryListPage({super.key});
  @override
  State<StoryListPage> createState() => _StoryListPageState();
}

class _StoryListPageState extends State<StoryListPage> {
  List<Map<String, dynamic>> stories = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _loadStoryFonts().then((_) { if (mounted) setState(() {}); });
    load();
  }

  Future<void> load() async {
    final cached = await _cachedStories();
    if (cached != null && mounted) {
      setState(() {
        stories = _parseStories(cached);
        loading = false;
      });
    }
    try {
      final r = await http
          .get(Uri.parse(
              '$_storiesUrl?t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 12));
      if (r.statusCode == 200) {
        final body = utf8.decode(r.bodyBytes);
        await AppSettings.save('storiesjson', body);
        if (mounted) {
          setState(() {
            stories = _parseStories(body);
            loading = false;
          });
        }
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(minScaleFactor: 0.9, maxScaleFactor: 1.1)),
      child: Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
          title: const Text('গল্প পড়া'),
          backgroundColor: _cream,
          foregroundColor: _brown),
      body: RefreshIndicator(
        onRefresh: load,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : stories.isEmpty
                ? ListView(
                    children: const [
                      Padding(
                        padding: EdgeInsets.fromLTRB(24, 80, 24, 24),
                        child: Text(
                          'শীঘ্রই আসছে।\nইন্টারনেট চালু থাকলে নতুন গল্প নিজে থেকেই এখানে আসবে।',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 16, color: _brown),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    itemCount: stories.length,
                    itemBuilder: (context, i) {
                      final s = stories[i];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.brown.withOpacity(0.12),
                                blurRadius: 10,
                                offset: const Offset(0, 4)),
                          ],
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => StoryPlayerPage(story: s))),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(24)),
                                child: _storyImage(s, 120),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 10, 16, 14),
                                child: Row(
                                  children: [
                                    const Text('🇰🇷',
                                        style: TextStyle(fontSize: 20)),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                              (s['titleKo'] ?? '')
                                                      .toString()
                                                      .isEmpty
                                                  ? (s['titleBn'] ?? '')
                                                      .toString()
                                                  : (s['titleKo'] ?? '')
                                                      .toString(),
                                              style: TextStyle(
                                                  fontFamily: (s['titleKo'] ??
                                                              '')
                                                          .toString()
                                                          .isEmpty
                                                      ? 'BalooDa2'
                                                      : 'Maplestory',
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.bold,
                                                  color: _brown)),
                                          Text(
                                              (s['category'] ?? '')
                                                      .toString()
                                                      .isEmpty
                                                  ? '${_bnNum(storySerial(s))}. ${(s['titleBn'] ?? '').toString()}'
                                                  : '${_bnNum(storySerial(s))}. ${(s['titleBn'] ?? '').toString()} · ${(s['category'] ?? '').toString()}',
                                              style: const TextStyle(
                                                  fontFamily: 'BalooDa2',
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: _brownLight)),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.play_circle_fill,
                                        size: 34, color: _teal),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
      ),
    );
  }
}

class StoryPlayerPage extends StatefulWidget {
  final Map<String, dynamic> story;
  const StoryPlayerPage({super.key, required this.story});
  @override
  State<StoryPlayerPage> createState() => _StoryPlayerPageState();
}

class _StoryPlayerPageState extends State<StoryPlayerPage> {
  final _tts = FlutterTts();
  final _player = AudioPlayer();
  final _scroll = ScrollController();
  late final List<Map<String, dynamic>> lines;
  late final List<Map<String, dynamic>> words;
  late final List<GlobalKey> _keys;
  int current = -1;
  bool playing = false;
  bool showWords = false;
  double speed = 1.0; // 0.8 ধীর, 1.0 স্বাভাবিক, 1.25 দ্রুত
  int _run = 0;
  bool _autoStarted = false;

  @override
  void initState() {
    super.initState();
    lines = widget.story['lines'] is List
        ? [
            for (final l in widget.story['lines'] as List)
              if (l is Map) Map<String, dynamic>.from(l),
          ]
        : [];
    words = widget.story['words'] is List
        ? [
            for (final w in widget.story['words'] as List)
              if (w is Map) Map<String, dynamic>.from(w),
          ]
        : [];
    _keys = [for (var i = 0; i < lines.length; i++) GlobalKey()];
    _initTts();
    // সব বাক্যের অডিও পেছনে নামিয়ে রাখা হয়, যাতে বিরতি ছাড়া চলে
    // ও পরে অফলাইনেও শোনা যায়।
    () async {
      await _storyAudioFile((widget.story['titleAudio'] ?? '').toString());
      for (final l in lines) {
        await _storyAudioFile((l['audio'] ?? '').toString());
      }
      for (final w in words) {
        await _storyAudioFile((w['audio'] ?? '').toString());
      }
    }();
  }

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('ko-KR');
      await _tts.awaitSpeakCompletion(true);
    } catch (_) {}
    // পেজ খুললেই অটো-প্লে শুরু — একবারই, ডবল ট্রিগার নয়
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_autoStarted || !mounted) return;
      _autoStarted = true;
      _playFrom(0);
    });
  }

  @override
  void dispose() {
    _run++;
    _tts.stop();
    _player.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // সার্ভারের তৈরি অডিও চালানো হয় (চরিত্র অনুযায়ী আলাদা সুন্দর কণ্ঠ,
  // বিষয় অনুযায়ী ভাবসহ)। অডিও না পেলে ফোনের কোরিয়ান কণ্ঠে পড়া হয়।
  bool _audioBusy = false;

  Future<bool> _playAudioUrl(String url) async {
    if (url.isEmpty) return false;
    final f = await _storyAudioFile(url);
    if (f == null) return false; // অডিও নেই — তখনই কেবল TTS ব্যাকআপ
    if (_audioBusy) {
      // আগেরটা পুরোপুরি থামিয়ে তারপর নতুনটা; দুটো একসঙ্গে বাজবে না
      try { await _player.stop(); } catch (_) {}
      try { await _tts.stop(); } catch (_) {}
    }
    _audioBusy = true;
    var started = false;
    try {
      await _tts.stop();
      await _player.stop();
      await _player.setSource(DeviceFileSource(f.path));
      final dur = await _player.getDuration();
      await _player.setPlaybackRate(speed);
      final sw = Stopwatch()..start();
      final done = _player.onPlayerComplete.first;
      await _player.resume();
      started = true;
      // আগের বাক্যের পুরনো complete ইভেন্ট এলে সেটা উপেক্ষা করা হয়,
      // নইলে পরের বাক্য আগেরটার উপর চেপে ডবল শোনায়।
      final minMs = dur == null
          ? 600
          : (dur.inMilliseconds / speed * 0.75).round();
      await done.timeout(const Duration(seconds: 60), onTimeout: () {});
      final remain = minMs - sw.elapsedMilliseconds;
      if (remain > 0) {
        await Future.delayed(Duration(milliseconds: remain));
      }
      return true;
    } catch (_) {
      // বাজা শুরু হয়ে গেলে আর TTS নয় — নইলে একই বাক্য দুবার শোনা যায়
      return started;
    } finally {
      _audioBusy = false;
    }
  }

  Future<void> _speakLine(Map<String, dynamic> l) async {
    final audioUrl = (l['audio'] ?? '').toString();
    if (audioUrl.isNotEmpty) {
      // সার্ভার অডিও থাকলে শুধু কোরিয়ান একবারই বাজবে; ফোনের TTS
      // ব্যাকআপ বাজবে না, বাংলা উচ্চারণ/অর্থ মুখে পড়া হবে না।
      if (await _playAudioUrl(audioUrl)) return;
      await _playAudioUrl(audioUrl); // ডাউনলোড ব্যর্থ হলে একবার আবার চেষ্টা
      return;
    }
    final female = (l['voice'] ?? 'f').toString() != 'm';
    final mood = (l['mood'] ?? '').toString();
    var pitch = female ? 1.15 : 0.85;
    var rate = 0.40 * speed;
    switch (mood) {
      case 'pain':
        pitch -= 0.12;
        rate *= 0.82;
        break;
      case 'hurry':
        rate *= 1.18;
        break;
      case 'happy':
        pitch += 0.08;
        rate *= 1.05;
        break;
      case 'nervous':
        rate *= 0.9;
        break;
      case 'relief':
        rate *= 0.92;
        break;
    }
    try {
      await _tts.setPitch(pitch.clamp(0.5, 2.0));
      await _tts.setSpeechRate(rate.clamp(0.1, 1.0));
      await _tts.speak((l['ko'] ?? '').toString());
    } catch (_) {}
  }

  void _scrollTo(int i) {
    if (i < 0 || i >= _keys.length) return;
    final ctx = _keys[i].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx,
          alignment: 0.25,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOut);
    }
  }

  Future<void> _playFrom(int start) async {
    final run = ++_run;
    // আগের লুপের কণ্ঠ পুরোপুরি থামানো হয়, যাতে দুটো লুপ একসঙ্গে না বাজে
    try { await _tts.stop(); } catch (_) {}
    try { await _player.stop(); } catch (_) {}
    if (!mounted || run != _run) return;
    setState(() {
      playing = true;
      showWords = false;
    });
    if (start == 0) {
      await _playAudioUrl((widget.story['titleAudio'] ?? '').toString());
      if (!mounted || run != _run || !playing) return;
      await Future.delayed(const Duration(milliseconds: 700));
    }
    for (var i = start; i < lines.length; i++) {
      if (!mounted || run != _run || !playing) return;
      setState(() => current = i);
      _scrollTo(i);
      await _speakLine(lines[i]);
      if (!mounted || run != _run || !playing) return;
      // বাক্যের মাঝে বিরতি, যাতে বাংলা লেখা পড়া যায়
      await Future.delayed(const Duration(milliseconds: 900));
    }
    if (mounted && run == _run) {
      setState(() {
        playing = false;
        showWords = true;
      });
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeInOut);
      }
    }
  }

  Future<void> _pause() async {
    _run++;
    setState(() => playing = false);
    try {
      await _tts.stop();
      await _player.stop();
    } catch (_) {}
  }

  Color _labelColor(String who, int i) {
    const palette = [
      Color(0xFFC0392B),
      Color(0xFF2456A6),
      Color(0xFF2E7D6B),
      Color(0xFF8E44AD),
    ];
    // একই চরিত্রের লেবেলের রঙ সবসময় একই
    final chars = <String>[];
    for (final l in lines) {
      final w = (l['who'] ?? '').toString();
      if (!chars.contains(w)) chars.add(w);
    }
    final idx = chars.indexOf(who);
    return palette[(idx < 0 ? i : idx) % palette.length];
  }

  Widget _lineWidget(int i) {
    final l = lines[i];
    final active = i == current;
    final who = (l['who'] ?? '').toString();
    return InkWell(
      key: _keys[i],
      onTap: () => _playFrom(i),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
        color: active ? const Color(0xFFFFE9C9) : Colors.transparent,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (who.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 4, right: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: _labelColor(who, i),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(who,
                    style: const TextStyle(
                        fontFamily: 'BalooDa2',
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white)),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text((l['ko'] ?? '').toString(),
                      style: TextStyle(
                          fontFamily: 'Maplestory',
                          fontSize: 17,
                          height: 1.2,
                          color: active ? _brown : _brownLight)),
                  if (active) ...[
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(
                            fontFamily: 'BalooDa2',
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold),
                        children: [
                          TextSpan(
                              text: (l['pron'] ?? '').toString(),
                              style: const TextStyle(color: _teal)),
                          const TextSpan(text: '  '),
                          TextSpan(
                              text: (l['bn'] ?? '').toString(),
                              style: const TextStyle(color: _purple)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Text((l['icon'] ?? '').toString(),
                style: const TextStyle(fontSize: 16)),
          ],
        ),
      ),
    );
  }

  Widget _wordsWidget() {
    if (words.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('মূল শব্দ',
              style: TextStyle(
                  fontFamily: 'BalooDa2',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: _brown)),
          const SizedBox(height: 8),
          for (final w in words)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Text((w['ko'] ?? '').toString(),
                      style: const TextStyle(
                          fontFamily: 'Maplestory',
                          fontSize: 16,
                          color: _brown)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(
                            fontFamily: 'BalooDa2', fontSize: 12.5),
                        children: [
                          TextSpan(
                              text: (w['pron'] ?? '').toString(),
                              style: const TextStyle(color: _teal)),
                          const TextSpan(
                              text: ' = ',
                              style: TextStyle(color: _brownLight)),
                          TextSpan(
                              text: (w['bn'] ?? '').toString(),
                              style: const TextStyle(color: _purple)),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.volume_up, color: _teal),
                    onPressed: () async {
                      final wa = (w['audio'] ?? '').toString();
                      if (wa.isNotEmpty) {
                        await _playAudioUrl(wa);
                      } else {
                        speakKorean((w['ko'] ?? '').toString());
                      }
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.story;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(minScaleFactor: 0.9, maxScaleFactor: 1.1)),
      child: Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
          title: Text(storySerial(s) > 0
              ? '${_bnNum(storySerial(s))}. ${(s['titleBn'] ?? 'গল্প পড়া').toString()}'
              : (s['titleBn'] ?? 'গল্প পড়া').toString()),
          backgroundColor: _cream,
          foregroundColor: _brown),
      body: Column(
        children: [
          // ছবি + শিরোনাম উপরে স্থির, ডায়লগ নিচে স্ক্রল হয়
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: _storyImage(s, 125),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('🇰🇷', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                      (s['titleKo'] ?? '').toString().isEmpty
                          ? (s['titleBn'] ?? '').toString()
                          : (s['titleKo'] ?? '').toString(),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontFamily: (s['titleKo'] ?? '').toString().isEmpty
                              ? 'BalooDa2'
                              : 'Maplestory',
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: _brown)),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                for (var i = 0; i < lines.length; i++) _lineWidget(i),
                if (showWords) _wordsWidget(),
              ],
            ),
          ),
          Container(
            color: const Color(0xFFFFEFD8),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  iconSize: 34,
                  color: _brown,
                  icon: const Icon(Icons.replay),
                  tooltip: 'আবার শুরু',
                  onPressed: () => _playFrom(0),
                ),
                IconButton(
                  iconSize: 34,
                  color: _brown,
                  icon: const Icon(Icons.skip_previous),
                  tooltip: 'আগের বাক্য',
                  onPressed: () =>
                      _playFrom(current > 0 ? current - 1 : 0),
                ),
                IconButton(
                  iconSize: 48,
                  color: _teal,
                  icon: Icon(playing ? Icons.pause_circle_filled
                      : Icons.play_circle_filled),
                  tooltip: playing ? 'বিরতি' : 'চালু',
                  onPressed: () =>
                      playing ? _pause() : _playFrom(current < 0 ? 0 : current),
                ),
                IconButton(
                  iconSize: 34,
                  color: _brown,
                  icon: const Icon(Icons.skip_next),
                  tooltip: 'পরের বাক্য',
                  onPressed: () => _playFrom(
                      current + 1 < lines.length ? current + 1 : current),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    speed = speed == 0.8
                        ? 1.0
                        : speed == 1.0
                            ? 1.25
                            : 0.8;
                  }),
                  child: Text(
                      speed == 0.8
                          ? 'ধীর'
                          : speed == 1.0
                              ? 'স্বাভাবিক'
                              : 'দ্রুত',
                      style: const TextStyle(
                          fontFamily: 'BalooDa2',
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _brown)),
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}
