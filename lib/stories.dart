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
import 'package:image_picker/image_picker.dart';
import 'devsync.dart';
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
// v2.0.7: প্লেয়ার হুবহু স্যাম্পল v2 স্টাইলে — চরিত্র লেবেল/প্লেট
// নেই, চলতি বাক্য গাঢ় বাদামি মোটা, উচ্চারণ+অর্থ টিল এক লাইনে;
// ভয়েস BytesSource+media AudioContext-এ, নীরব হলে TTS ব্যাকআপ।
// v2.0.8 ভয়েস নীরবতার মূল কারণ ঠিক: rev6-এ বাক্যের অডিও লিংক
// stories-audio-v2 ফোল্ডারে গেলেও (ক) সেই ফাইল সার্ভারে ছিল না
// (404), (খ) বান্ডল-খোঁজা শুধু stories-audio/ লিংকে মিলত — তাই
// অ্যাপের ভিতরের ১৭০৩ অডিও কখনো বাজত না, প্রতিবার মৃত লিংক
// ব্যর্থ হয়ে ফোনের TTS-এ পড়ত, কোরিয়ান কণ্ঠ না থাকলে সম্পূর্ণ
// নীরব। এখন: লিংকের ফোল্ডার যাই হোক, ফাইলের নাম মিললেই বান্ডল
// অডিও বাজে; সার্ভারের নতুন কণ্ঠ নামলে সেটাই আগে; audioBak
// ব্যাকআপ; BytesSource নীরব হলে ফাইল থেকে আবার চেষ্টা; কোরিয়ান
// TTS না থাকলে বাংলা-মুখে পড়া হয় না। উপরে ছোট ভয়েস-স্ট্যাটাস
// ও 🔊 টেস্ট বাটন, যাতে বোঝা যায় কোন কণ্ঠ বাজছে।
// v2.0.3 শব্দ-কারাওকে: বাজতে থাকা বাক্যে যে শব্দটা এখন পড়া হচ্ছে
// সেটাই সিলেক্ট/হাইলাইট থাকে (কোরিয়ান + বাংলা উচ্চারণে একই শব্দ),
// রেফারেন্স ভিডিওর মতো। সময় মেলানো হয় অডিওর আসল position ও
// দৈর্ঘ্য ধরে, শব্দের অক্ষর-দৈর্ঘ্যের অনুপাতে ভাগ করে; গল্পের
// ডেটায় wordTimes (প্রতি শব্দের শুরুর মিলিসেকেন্ড) থাকলে সেটাই
// হুবহু ব্যবহার হয়। আবেগ: প্রতি বাক্যে voice (চরিত্রের কণ্ঠ) ও
// mood (pain/happy/hurry/nervous/relief/calm) ডেটায় থাকে; সার্ভার
// অডিও সেই অনুযায়ী তৈরি, ফোনের ব্যাকআপ কণ্ঠেও mood অনুযায়ী
// pitch/গতি বদলায় (ব্যথায় ধীর-নিচু, খুশিতে উজ্জ্বল, তাড়ায় দ্রুত)।
const _storiesUrl =
    'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/stories.json';
const _cream = Color(0xFFFFF6E9);
const _brown = Color(0xFF5D3420);
const _brownLight = Color(0xFF9A7B66);
const _teal = Color(0xFF0E7C86);
const _brownMid = Color(0xFF8C5A3C); // বাকি বাক্যের বাদামি (স্যাম্পল v2)
const _wordHi = Color(0xFFFFE3A3); // চলতি শব্দের হালকা হাইলাইট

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

// টোকেন ছাড়া গল্প বদলালে শুধু এই ফোনেই থাকে (local override);
// ডেভেলপার টোকেন থাকলে সংশোধন সার্ভারে যায়, local কপি মুছে যায়।
Future<Map<String, dynamic>> _storyLocal() async {
  try {
    final raw = await AppSettings.get('storylocal');
    if (raw == null || raw.isEmpty) return {};
    final d = jsonDecode(raw);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  } catch (_) {
    return {};
  }
}

Future<List<Map<String, dynamic>>> _applyStoryLocal(
    List<Map<String, dynamic>> list) async {
  final local = await _storyLocal();
  if (local.isEmpty) return list;
  return [
    for (final s in list)
      if (local['${s['id']}'] is Map)
        () {
          final m =
              Map<String, dynamic>.from(local['${s['id']}'] as Map);
          // পুরনো local কপিতে lineWords না থাকলে সার্ভারেরটাই থাকবে —
          // নইলে শব্দার্থ শুধু মূল ৫ শব্দে আটকে যেত (v2.0.10 ঠিক)
          if (m['lineWords'] == null && s['lineWords'] != null) {
            m['lineWords'] = s['lineWords'];
          }
          return m;
        }()
      else
        s
  ];
}

Future<void> _saveStoryLocal(Map<String, dynamic> story) async {
  final local = await _storyLocal();
  local['${story['id']}'] = story;
  await AppSettings.save('storylocal', jsonEncode(local));
}

Future<void> _clearStoryLocal(String id) async {
  final local = await _storyLocal();
  if (local.remove(id) != null) {
    await AppSettings.save('storylocal', jsonEncode(local));
  }
}

Future<File> _storiesCacheFile() async {
  final dir = await getApplicationDocumentsDirectory();
  return File('${dir.path}/stories_cache.json');
}

Future<String?> _cachedStories() async {
  // v2.0.10: cache ফাইলে থাকে। আগে ১.২MB JSON SQLite-এর এক row-তে
  // থাকত — Android CursorWindow সীমায় পড়তে ব্যর্থ হয়ে পুরনো/খালি
  // ডেটা থেকে যেত, তাই নতুন lineWords ফোনে দেখাত না।
  try {
    final f = await _storiesCacheFile();
    if (await f.exists() && await f.length() > 1000) {
      return await f.readAsString();
    }
  } catch (_) {}
  // আগের সংস্করণের SQLite cache (একবারের জন্য)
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

Future<void> _saveStoriesCache(String body) async {
  try {
    final f = await _storiesCacheFile();
    final tmp = File('${f.path}.part');
    await tmp.writeAsString(body, flush: true);
    await tmp.rename(f.path);
  } catch (_) {}
  // পুরনো বড় SQLite row মুছে ফেলা হয়, যাতে settings পড়া আটকে না যায়
  try {
    final db = await Db.get();
    await db.delete('settings', where: 'k = ?', whereArgs: ['storiesjson']);
  } catch (_) {}
}

// সার্ভার থেকে নতুন stories.json: ধীর নেটেও যাতে নামে, লম্বা timeout
// ও একবার আবার চেষ্টা (আগে ১২ সেকেন্ডে ব্যর্থ হয়ে পুরনো cache চলত)
Future<String?> _fetchStoriesBody() async {
  for (var attempt = 0; attempt < 2; attempt++) {
    try {
      final r = await http
          .get(Uri.parse(
              '$_storiesUrl?t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 60));
      if (r.statusCode == 200) {
        final body = utf8.decode(r.bodyBytes);
        if (_parseStories(body).isNotEmpty) {
          await _saveStoriesCache(body);
          return body;
        }
      }
    } catch (_) {}
  }
  return null;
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

// URL বদলালে নতুন ফাইল নামবে, পুরনো ক্যাশ আটকে থাকবে না।
// hashCode প্রতি রানে বদলাতে পারে, তাই স্থায়ী FNV হ্যাশ — নইলে
// অ্যাপ আবার খুললে ক্যাশ ফাইল খুঁজে পাওয়া যায় না, বারবার নামে।
String _urlTag(String url) {
  var h = 0x811c9dc5;
  for (final c in url.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h.toRadixString(16);
}

// সত্যিকারের MP3 কিনা: ID3 ট্যাগ বা ফ্রেম সিঙ্ক দিয়ে শুরু হতে হবে।
// নষ্ট/অর্ধেক নামা ক্যাশ এই যাচাইয়ে ধরা পড়ে মুছে আবার নামবে —
// আগে শুধু সাইজ দেখা হতো, নষ্ট ফাইল আটকে থেকে ভয়েসই আসত না।
bool _isMp3Head(List<int> b) =>
    b.length >= 3 &&
    ((b[0] == 0x49 && b[1] == 0x44 && b[2] == 0x33) || // ID3
        (b[0] == 0xFF && (b[1] & 0xE0) == 0xE0)); // ফ্রেম সিঙ্ক

bool _isMp3(List<int> b) => b.length > 1000 && _isMp3Head(b);

// ছবি একবার নামিয়ে ফোনে রেখে দেওয়া হয়, পরে অফলাইনেও দেখা যায়।
Future<File?> _storyImageFile(String id, String url) =>
    _downloadOnce('img:$url', () => _storyImageFileInner(id, url));

Future<File?> _storyImageFileInner(String id, String url) async {
  if (url.isEmpty) return null;
  // নিজের ফোনে বাছা ছবি (local পথ, টোকেন ছাড়া বদল)
  if (!url.startsWith('http')) {
    final lf = File(url);
    return await lf.exists() ? lf : null;
  }
  try {
    final dir = await getApplicationDocumentsDirectory();
    // স্থায়ী নাম: অ্যাপ আবার খুললেও একই ক্যাশ ফাইল পাওয়া যাবে
    final safeId = id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final f = File('${dir.path}/story_${safeId}_${_urlTag(url)}.jpg');
    if (await f.exists() && await f.length() > 1000) {
      final head = await f.openRead(0, 3).first;
      if (head.length >= 2 && head[0] == 0xFF && head[1] == 0xD8) return f;
      await f.delete(); // নষ্ট ক্যাশ মুছে আবার নামানো হবে
    }
    // v2.0.0: ছবি অ্যাপের ভিতরেই বসানো — ইনস্টল করলেই ছবি দেখা
    // যাবে, সার্ভার থেকে নামার অপেক্ষা/নেটের ওপর নির্ভর নয়।
    try {
      final name = url.split('/').last;
      // সংশোধিত ছবি (অন্য ফোল্ডার/নাম) হলে বান্ডল পুরনো ছবি বসবে না
      if (!url.contains('/data/stories-img/') && name != '$id.jpg.b64') {
        throw StateError('corrected image: skip bundle');
      }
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


// ক্যাশ ফাইলের পথ (URL অনুযায়ী স্থায়ী নাম)
Future<File> _audioCacheFile(String url) async {
  final dir = await getApplicationDocumentsDirectory();
  final name = url.split('/').last.replaceAll('.b64', '');
  return File('${dir.path}/storyaudio2_${_urlTag(url)}_$name');
}

// শুধু ক্যাশে থাকলে ফাইল, না থাকলে null (নামানো হয় না)
Future<File?> _cachedAudioFile(String url) async {
  if (url.isEmpty) return null;
  try {
    final f = await _audioCacheFile(url);
    if (await f.exists() && await f.length() > 1000) {
      final head = await f.openRead(0, 3).first.catchError((_) => <int>[]);
      if (_isMp3Head(head)) return f;
    }
  } catch (_) {}
  return null;
}

// v2.0.8 মূল ঠিক: অ্যাপের ভিতরে বান্ডল করা অডিও ফাইলের নাম ধরে
// খোঁজা হয় — লিংক stories-audio/ হোক বা stories-audio-v2/,
// নাম মিললেই বাজবে, ইন্টারনেট ছাড়াই। আগে ফোল্ডার মিলতে হতো
// বলে rev6-এর লিংকে বান্ডল কখনো মিলত না, ভয়েস নীরব থাকত।
Future<Uint8List?> _bundledAudioBytes(String url) async {
  final name = url.split('/').last.replaceAll('.b64', '');
  if (name.isEmpty) return null;
  try {
    final data = await rootBundle
        .loadString('data/stories-audio/$name.b64')
        .timeout(const Duration(seconds: 3));
    final bytes = base64Decode(data.replaceAll(RegExp(r'\s'), ''));
    if (_isMp3(bytes)) return Uint8List.fromList(bytes);
  } catch (_) {}
  return null;
}

// বাক্যের অডিও একবার নামিয়ে ফোনে রেখে দেওয়া হয়, পরে অফলাইনেও চলে।
Future<File?> _storyAudioFile(String url) =>
    _downloadOnce('aud:$url', () => _storyAudioFileInner(url));

bool _oldAudioCacheCleaned = false;

Future<File?> _storyAudioFileInner(String url) async {
  if (url.isEmpty) return null;
  try {
    final dir = await getApplicationDocumentsDirectory();
    // v2.0.3: নতুন ক্যাশ নাম (storyaudio2_) — আগের সংস্করণে নষ্ট হয়ে
    // আটকে থাকা ক্যাশ আর পড়া হবে না, পুরনোগুলো একবার মুছে ফেলা হয়।
    if (!_oldAudioCacheCleaned) {
      _oldAudioCacheCleaned = true;
      () async {
        try {
          await for (final e in dir.list()) {
            final n = e.path.split('/').last;
            if (e is File &&
                n.startsWith('storyaudio_') &&
                !n.startsWith('storyaudio2_')) {
              await e.delete();
            }
          }
        } catch (_) {}
      }();
    }
    final name = url.split('/').last.replaceAll('.b64', '');
    final f = File('${dir.path}/storyaudio2_${_urlTag(url)}_$name');
    if (await f.exists()) {
      final head = await f.openRead(0, 3).first.catchError((_) => <int>[]);
      if (await f.length() > 1000 && _isMp3Head(head)) {
        return f;
      }
      await f.delete(); // নষ্ট ক্যাশ মুছে আবার নামানো হবে
    }
    // v2.0.8: বান্ডল অডিও এখানে ক্যাশে লেখা হয় না (লিখলে সার্ভারের
    // নতুন কণ্ঠ আর কখনো নামত না)। বান্ডল আলাদা পথে বাজে
    // (_bundledAudioBytes), এই ফাংশন শুধু ক্যাশ/সার্ভার দেখে।
    // নেট ধীর হলে একবারে হাল ছাড়া নয় — ২ বার চেষ্টা, অল্প সময়ে
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final r = await http.get(Uri.parse(url), headers: const {
          'User-Agent': 'KLearnStudio/1.0 (Flutter learning app)'
        }).timeout(const Duration(seconds: 8));
        if (r.statusCode == 200 && r.bodyBytes.length > 1000) {
          final bytes = url.endsWith('.b64')
              ? base64Decode(
                  utf8.decode(r.bodyBytes).replaceAll(RegExp(r'\s'), ''))
              : r.bodyBytes;
          if (!_isMp3(bytes)) continue;
          final tmp = File(
              '${f.path}.${DateTime.now().microsecondsSinceEpoch}.part');
          await tmp.writeAsBytes(bytes, flush: true);
          try {
            await tmp.rename(f.path);
          } catch (_) {
            // এর মধ্যে অন্য পথে ফাইল তৈরি হয়ে গেলে সেটাই চলবে
            try {
              await tmp.delete();
            } catch (_) {}
            if (!await f.exists()) rethrow;
          }
          return f;
        }
      } catch (_) {}
      await Future.delayed(Duration(seconds: 1 + attempt * 2));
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
    if (old.story['id'] != widget.story['id'] ||
        old.story['img'] != widget.story['img']) {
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
  final body = await _fetchStoriesBody();
  if (body != null) return await _applyStoryLocal(_parseStories(body));
  final cached = await _cachedStories();
  if (cached == null) return [];
  return await _applyStoryLocal(_parseStories(cached));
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
      final local = await _applyStoryLocal(_parseStories(cached));
      if (mounted) {
        setState(() {
          stories = local;
          loading = false;
        });
      }
    }
    final body = await _fetchStoriesBody();
    if (body != null) {
      final local = await _applyStoryLocal(_parseStories(body));
      if (mounted) {
        setState(() {
          stories = local;
          loading = false;
        });
      }
      return;
    }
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
          title: const Text('গল্প পড়া',
              style: TextStyle(
                  color: _brown, fontSize: 20, fontWeight: FontWeight.bold)),
          backgroundColor: _cream,
          foregroundColor: _brown,
          iconTheme: const IconThemeData(color: _brown)),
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
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined,
                                          size: 22, color: _brownLight),
                                      tooltip: 'গল্প সংশোধন',
                                      onPressed: () =>
                                          _editStory(context, s, load),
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
  // শব্দ-কারাওকে: current বাক্যের কোন শব্দটা এখন পড়া হচ্ছে (-1 = নেই)
  int currentWord = -1;
  bool playing = false;
  bool showWords = true; // শব্দার্থ সবসময় নিচে থাকে (v2.0.10)
  final _wordsKey = GlobalKey();
  List<List<Map<String, dynamic>>> _lineWords = [];
  double speed = 1.0; // 0.8 ধীর, 1.0 স্বাভাবিক, 1.25 দ্রুত
  int _run = 0;
  bool _autoStarted = false;
  // v2.0.8: ছোট ভয়েস-স্ট্যাটাস (কোন কণ্ঠ বাজছে/কেন বাজছে না)
  String _voiceStatus = '';
  bool? _koTtsAvailable;
  // সার্ভার অডিও একবার ব্যর্থ হলে কিছুক্ষণ বান্ডলই বাজে, প্রতি
  // বাক্যে মৃত লিংকের অপেক্ষায় গল্প আটকে থাকে না
  DateTime? _audioNetBadUntil;

  static List<List<Map<String, dynamic>>> _parseLineWords(dynamic raw) => [
        if (raw is List)
          for (final l in raw)
            if (l is List)
              [
                for (final w in l)
                  if (w is Map) Map<String, dynamic>.from(w),
              ],
      ];

  // পুরনো cache থেকে খোলা গল্পে lineWords না থাকলে সার্ভার থেকে নতুন
  // ডেটা এনে শুধু শব্দার্থটুকু মিলিয়ে দেওয়া হয় (গল্প/অডিও অক্ষত)
  Future<void> _healLineWords() async {
    final body = await _fetchStoriesBody();
    if (body == null || !mounted) return;
    for (final s in _parseStories(body)) {
      if ('${s['id']}' == '${widget.story['id']}') {
        final lw = _parseLineWords(s['lineWords']);
        if (lw.isNotEmpty && mounted) setState(() => _lineWords = lw);
        return;
      }
    }
  }

  void _setVoiceStatus(String v) {
    if (!mounted || _voiceStatus == v) return;
    setState(() => _voiceStatus = v);
  }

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
    _lineWords = _parseLineWords(widget.story['lineWords']);
    if (_lineWords.isEmpty) _healLineWords();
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
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
      // ফোনে কোরিয়ান কণ্ঠ আদৌ আছে কিনা — না থাকলে TTS নীরব
      // থাকে, সেটা আগে থেকে জানা থাকলে স্ট্যাটাসে বলা যায়
      final avail = await _tts.isLanguageAvailable('ko-KR');
      _koTtsAvailable = avail == true || avail == 1;
    } catch (_) {}
    await _ensureAudioContext();
    // পেজ খুললেই অটো-প্লে শুরু — একবারই, ডবল ট্রিগার নয়
    // (প্রথম ৫ গল্পের প্রসেস হুবহু)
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

  // ---- শব্দ ধরে হাইলাইট (কারাওকে) ----
  List<String> _koWords(Map<String, dynamic> l) =>
      (l['ko'] ?? '').toString().trim().split(RegExp(r'\s+'))
        ..removeWhere((w) => w.isEmpty);

  // শব্দের ওজন = কোরিয়ান অক্ষর (সিলেবল) সংখ্যা; যতিচিহ্নে সামান্য
  // বিরতি যোগ হয়, যাতে হাইলাইট কণ্ঠের সঙ্গে তাল মেলায়।
  double _wordWeight(String w) {
    var n = 0;
    for (final c in w.runes) {
      if ((c >= 0xAC00 && c <= 0xD7A3) || // হাঙ্গুল সিলেবল
          (c >= 0x30 && c <= 0x39) ||
          (c >= 0x41 && c <= 0x5A) ||
          (c >= 0x61 && c <= 0x7A)) {
        n++;
      }
    }
    var weight = (n == 0 ? 1 : n).toDouble();
    if (w.contains(',')) weight += 0.7;
    if (w.endsWith('?') || w.endsWith('!')) weight += 0.4;
    return weight;
  }

  // ডেটায় হুবহু শব্দ-সময় থাকলে সেটা: wordTimes = প্রতি শব্দের
  // শুরুর সময় (মিলিসেকেন্ড, অডিওর শুরু থেকে)।
  List<int>? _exactWordTimes(Map<String, dynamic> l, int wordCount) {
    final raw = l['wordTimes'];
    if (raw is! List || raw.length != wordCount) return null;
    final out = <int>[];
    for (final v in raw) {
      if (v is! num) return null;
      out.add(v.toInt());
    }
    return out;
  }

  int _wordIndexAt(Map<String, dynamic> l, Duration pos, Duration? dur) {
    final words = _koWords(l);
    if (words.isEmpty) return -1;
    if (words.length == 1) return 0;
    final exact = _exactWordTimes(l, words.length);
    if (exact != null) {
      var idx = 0;
      for (var i = 0; i < exact.length; i++) {
        if (pos.inMilliseconds >= exact[i]) idx = i;
      }
      return idx;
    }
    if (dur == null || dur.inMilliseconds <= 0) return -1;
    // অডিওর শুরু/শেষের সামান্য নীরবতা বাদ দিয়ে ভাগ করা হয়
    var frac = pos.inMilliseconds / dur.inMilliseconds;
    frac = ((frac - 0.02) / 0.96).clamp(0.0, 1.0);
    final weights = [for (final w in words) _wordWeight(w)];
    final total = weights.fold<double>(0, (a, b) => a + b);
    var acc = 0.0;
    for (var i = 0; i < words.length; i++) {
      acc += weights[i] / total;
      if (frac < acc) return i;
    }
    return words.length - 1;
  }

  void _setWord(int lineIndex, int wordIndex) {
    if (!mounted || current != lineIndex || currentWord == wordIndex) return;
    setState(() => currentWord = wordIndex);
  }

  // v2.0.7: স্পিকারে media/music পথে বাজানো নিশ্চিত করা হয় —
  // আগে ডিফল্ট AudioContext-এ কিছু ফোনে ভয়েস নীরব থাকত।
  bool _audioContextReady = false;
  Future<void> _ensureAudioContext() async {
    if (_audioContextReady) return;
    try {
      await _player.setAudioContext(AudioContext(
        android: AudioContextAndroid(
          isSpeakerphoneOn: true,
          stayAwake: true,
          contentType: AndroidContentType.music,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.gain,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
          options: const {AVAudioSessionOptions.defaultToSpeaker},
        ),
      ));
      _audioContextReady = true;
    } catch (_) {}
  }

  // v2.0.8 ভয়েস পথ (নির্ভরযোগ্য ক্রম, একবারই বাজে, ডবল নয়):
  // ১) ক্যাশে নামানো সার্ভারের নতুন কণ্ঠ, ২) সার্ভার থেকে নামিয়ে
  // (অল্প অপেক্ষা; দেরি/ব্যর্থ হলে সঙ্গে সঙ্গে ৩) অ্যাপের ভিতরের
  // বান্ডল কণ্ঠ — ইন্টারনেট ছাড়াই বাজে, নামানো পেছনে চলতে থাকে
  // যাতে পরের বাক্য থেকে নতুন কণ্ঠ আসে, ৪) audioBak লিংক একই
  // ক্রমে। সব ব্যর্থ/নীরব হলেই false — তখন কলার ফোনের কোরিয়ান
  // TTS চালায় (থাকলে)। আংশিক শোনা গেলে true, ডবল হবে না।
  Future<bool> _playAudioUrl(String url,
      {int? run,
      String bakUrl = '',
      void Function(Duration pos, Duration? dur)? onProgress}) async {
    final urls = <String>[
      if (url.isNotEmpty) url,
      if (bakUrl.isNotEmpty && bakUrl != url) bakUrl,
    ];
    for (final u in urls) {
      if (run != null && run != _run) return true; // নতুন প্লে শুরু
      // ১) ক্যাশ
      final cached = await _cachedAudioFile(u);
      if (cached != null) {
        final bytes = await _readMp3(cached);
        if (bytes != null) {
          _setVoiceStatus('ভয়েস: নতুন কণ্ঠ বাজছে');
          if (await _playBytes(bytes, run: run, onProgress: onProgress)) {
            return true;
          }
          continue; // নীরব — পরের উৎস
        }
      }
      final bundle = await _bundledAudioBytes(u);
      final netBad = _audioNetBadUntil != null &&
          DateTime.now().isBefore(_audioNetBadUntil!);
      if (bundle != null && !netBad) {
        // ২) সার্ভারের নতুন কণ্ঠের জন্য অল্প অপেক্ষা, তারপর বান্ডল
        _setVoiceStatus('ভয়েস লোড হচ্ছে…');
        File? f;
        var timedOut = false;
        try {
          f = await _storyAudioFile(u)
              .timeout(const Duration(seconds: 4), onTimeout: () {
            timedOut = true;
            return null;
          });
        } catch (_) {
          f = null;
        }
        if (run != null && run != _run) return true;
        if (f != null) {
          final bytes = await _readMp3(f);
          if (bytes != null) {
            _setVoiceStatus('ভয়েস: নতুন কণ্ঠ বাজছে');
            if (await _playBytes(bytes, run: run, onProgress: onProgress)) {
              return true;
            }
            continue;
          }
        }
        // নামানো ব্যর্থ/দেরি: কিছুক্ষণ বান্ডলই বাজবে (পেছনে নামানো
        // চললে ক্যাশে জমবে, পরের বাক্যে নতুন কণ্ঠ আসতে পারে)
        _audioNetBadUntil =
            DateTime.now().add(Duration(seconds: timedOut ? 45 : 180));
      } else if (bundle == null) {
        // বান্ডলে নেই (নতুন গল্প): সার্ভার থেকে নামিয়ে বাজানো
        _setVoiceStatus('ভয়েস লোড হচ্ছে…');
        final f = await _storyAudioFile(u);
        if (run != null && run != _run) return true;
        if (f != null) {
          final bytes = await _readMp3(f);
          if (bytes != null) {
            _setVoiceStatus('ভয়েস: নতুন কণ্ঠ বাজছে');
            if (await _playBytes(bytes, run: run, onProgress: onProgress)) {
              return true;
            }
            continue;
          }
        }
        continue;
      }
      // ৩) বান্ডল কণ্ঠ
      if (bundle != null) {
        _setVoiceStatus('ভয়েস: অ্যাপের ভিতরের কণ্ঠ বাজছে');
        if (await _playBytes(bundle, run: run, onProgress: onProgress)) {
          return true;
        }
      }
    }
    return false;
  }

  Future<Uint8List?> _readMp3(File f) async {
    try {
      final bytes = await f.readAsBytes();
      if (_isMp3(bytes)) return bytes;
      await f.delete(); // নষ্ট ক্যাশ মুছে পরেরবার আবার নামবে
    } catch (_) {}
    return null;
  }

  // বাইট বাজানো: প্রথমে BytesSource, সম্পূর্ণ নীরব হলে (কিছুই
  // শোনা যায়নি) ফাইলে লিখে DeviceFileSource দিয়ে আরেকবার —
  // কিছু ফোনে এক পথ নীরব হলেও অন্য পথ বাজে। আংশিক শোনা গেলে
  // আর চেষ্টা নয়, ডবল হবে না।
  Future<bool> _playBytes(Uint8List bytes,
      {int? run,
      void Function(Duration pos, Duration? dur)? onProgress}) async {
    if (await _playSource(BytesSource(bytes, mimeType: 'audio/mpeg'),
        run: run, onProgress: onProgress)) {
      return true;
    }
    if (run != null && run != _run) return true;
    File? tmp;
    try {
      final dir = await getApplicationDocumentsDirectory();
      tmp = File(
          '${dir.path}/storyvoice_${DateTime.now().microsecondsSinceEpoch}.mp3');
      await tmp.writeAsBytes(bytes, flush: true);
      return await _playSource(DeviceFileSource(tmp.path),
          run: run, onProgress: onProgress);
    } catch (_) {
      return false;
    } finally {
      try {
        await tmp?.delete();
      } catch (_) {}
    }
  }

  // একটা সোর্স বাজিয়ে শেষ পর্যন্ত অপেক্ষা। position না এগোলে
  // (নীরব) false; আংশিক শোনা গেলে/নতুন প্লে শুরু হলে true।
  Future<bool> _playSource(Source source,
      {int? run,
      void Function(Duration pos, Duration? dur)? onProgress}) async {
    if (_audioBusy) {
      try {
        await _player.stop();
      } catch (_) {}
      try {
        await _tts.stop();
      } catch (_) {}
    }
    _audioBusy = true;
    StreamSubscription<Duration>? posSub;
    var maxPosMs = 0;
    var lastProgressAt = DateTime.now();
    var completed = false;
    try {
      await _ensureAudioContext();
      await _tts.stop();
      await _player.stop();
      await _player.setPlayerMode(PlayerMode.mediaPlayer);
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.setVolume(1.0);
      await _player.setSource(source);
      Duration? dur;
      try {
        dur = await _player
            .getDuration()
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        dur = null;
      }
      await _player.setPlaybackRate(speed);
      await _player.setVolume(1.0);
      _player.onPlayerComplete.first.then((_) => completed = true);
      posSub = _player.onPositionChanged.listen((pos) {
        if (pos.inMilliseconds > maxPosMs) {
          maxPosMs = pos.inMilliseconds;
          lastProgressAt = DateTime.now();
        }
        if (run == null || run == _run) onProgress?.call(pos, dur);
      });
      final sw = Stopwatch()..start();
      await _player.resume();
      // position পাহারা: নীরব/আটকে গেলে ৬০ সেকেন্ড ঝুলে থাকা নয়
      while (!completed) {
        await Future.delayed(const Duration(milliseconds: 200));
        if (run != null && run != _run) {
          // নতুন প্লে শুরু হয়েছে — ব্যাকআপ নয়, ডবল হবে না
          try {
            await _player.stop();
          } catch (_) {}
          return true;
        }
        final elapsed = sw.elapsedMilliseconds;
        final expectedMs =
            dur == null ? null : (dur.inMilliseconds / speed).round();
        if (maxPosMs < 250 && elapsed > 3000) {
          // ৩ সেকেন্ডেও position এগোয়নি = নীরব; পরের পথের জন্য
          try {
            await _player.stop();
          } catch (_) {}
          return false;
        }
        if (maxPosMs >= 250 &&
            DateTime.now().difference(lastProgressAt).inMilliseconds >
                4500) {
          // আংশিক শোনার পর আটকেছে — থামিয়ে পরের বাক্যে, ডবল নয়
          try {
            await _player.stop();
          } catch (_) {}
          return true;
        }
        if (expectedMs != null && elapsed > expectedMs + 5000) {
          try {
            await _player.stop();
          } catch (_) {}
          break; // complete খবর মিস হলেও বাজা শেষ ধরা হয়
        }
        if (elapsed > 60000) {
          try {
            await _player.stop();
          } catch (_) {}
          break;
        }
      }
      final elapsed = sw.elapsedMilliseconds;
      // সঙ্গে সঙ্গে "শেষ" অথচ position শূন্য = নীরব ব্যর্থতা
      if (dur != null &&
          dur.inMilliseconds > 2000 &&
          maxPosMs < 250 &&
          elapsed < dur.inMilliseconds / speed * 0.4) {
        return false;
      }
      if (maxPosMs >= 250 && dur != null) {
        final minMs = (dur.inMilliseconds / speed * 0.75).round();
        final remain = minMs - elapsed;
        if (remain > 0) {
          await Future.delayed(Duration(milliseconds: remain));
        }
      }
      if (onProgress != null && dur != null) onProgress(dur, dur);
      return true;
    } catch (_) {
      // আংশিক শোনা গেলে true (ডবল নয়), একদম না বাজলে false
      return maxPosMs >= 250;
    } finally {
      await posSub?.cancel();
      _audioBusy = false;
    }
  }

  Future<void> _speakLine(Map<String, dynamic> l,
      {int? run, int lineIndex = -1}) async {
    final audioUrl = (l['audio'] ?? '').toString();
    final bakUrl = (l['audioBak'] ?? '').toString();
    if (audioUrl.isNotEmpty || bakUrl.isNotEmpty) {
      // সার্ভার অডিওতে শুধু কোরিয়ান, একবারই। লিংক থাকলেও অডিও
      // না বাজলে/নীরব হলে নিচে ফোনের কোরিয়ান কণ্ঠে একবার পড়া
      // হয় — চুপ করে থাকা নয়, একই অডিও আবার চেষ্টা করে ডবলও নয়,
      // বাংলা মুখে পড়া হয় না।
      if (await _playAudioUrl(audioUrl, run: run, bakUrl: bakUrl,
          onProgress: lineIndex < 0
              ? null
              : (pos, dur) {
                  final idx = _wordIndexAt(l, pos, dur);
                  if (idx >= 0) _setWord(lineIndex, idx);
                })) {
        return;
      }
      if (run != null && run != _run) return;
      // অডিও ব্যর্থ — নিচের TTS পথে একবারই পড়া হবে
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
      await _tts.setLanguage('ko-KR');
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
      await _tts.setPitch(pitch.clamp(0.5, 2.0));
      await _tts.setSpeechRate(rate.clamp(0.1, 1.0));
      // ফোনের কণ্ঠেও শব্দ ধরে হাইলাইট: ইঞ্জিনের progress খবর
      // পেলে হুবহু শব্দ, না পেলে অক্ষর-ওজন ধরে আনুমানিক তাল।
      final koText = (l['ko'] ?? '').toString();
      var progressSeen = false;
      Timer? estimate;
      var totalW = _koWords(l)
          .fold<double>(0, (a, w) => a + _wordWeight(w));
      if (lineIndex >= 0) {
        try {
          _tts.setProgressHandler((text, start, end, word) {
            progressSeen = true;
            estimate?.cancel();
            if (run != null && run != _run) return;
            final before = koText.substring(0, start.clamp(0, koText.length));
            final idx = before.trim().isEmpty
                ? 0
                : before.trim().split(RegExp(r'\s+')).length -
                    (before.endsWith(' ') ? 0 : 1);
            final wc = _koWords(l).length;
            if (wc > 0) _setWord(lineIndex, idx.clamp(0, wc - 1));
          });
        } catch (_) {}
        // আনুমানিক তাল: ধীর স্পষ্ট পড়ায় প্রতি অক্ষরে ~৩৮০ms,
        // mood অনুযায়ী rate বদলালে সেই অনুপাতে।
        final words = _koWords(l);
        final weights = [for (final w in words) _wordWeight(w)];
        totalW = weights.fold<double>(0, (a, b) => a + b);
        final totalMs = (totalW * 380 / (rate / 0.40)).round();
        final t0 = DateTime.now();
        estimate = Timer.periodic(const Duration(milliseconds: 90), (t) {
          if (progressSeen || (run != null && run != _run) || !mounted) {
            t.cancel();
            return;
          }
          final elapsed = DateTime.now().difference(t0).inMilliseconds;
          _setWord(
              lineIndex,
              _wordIndexAt(l, Duration(milliseconds: elapsed),
                  Duration(milliseconds: totalMs)));
          if (elapsed >= totalMs) t.cancel();
        });
      }
      if (_koTtsAvailable == false) {
        // ফোনে কোরিয়ান কণ্ঠ নেই: বাংলা-মুখে পড়া হবে না, শুধু
        // হাইলাইটের তালে অপেক্ষা — স্ট্যাটাসে কারণটা দেখা যাবে
        _setVoiceStatus('ভয়েস পাওয়া যায়নি — ইন্টারনেট চালু করে আবার চালান');
        final waitMs = (totalW * 380 / (rate / 0.40)).round();
        await Future.delayed(Duration(milliseconds: waitMs.clamp(600, 8000)));
      } else {
        _setVoiceStatus('ভয়েস: ফোনের কোরিয়ান কণ্ঠে পড়া হচ্ছে');
        // শুধু কোরিয়ান বাক্যটাই, একবার; আটকে গেলে লুপ থেমে থাকবে না
        if (koText.trim().isNotEmpty) await _tts.speak(koText);
      }
      estimate?.cancel();
      try {
        _tts.setProgressHandler((a, b, c, d) {});
      } catch (_) {}
    } catch (_) {}
  }

  // মূল শব্দের ব্যাকআপও এই পেজের কোরিয়ান TTS-এ, volume পুরো
  Future<void> _speakWordTts(String ko) async {
    if (ko.trim().isEmpty) return;
    if (_koTtsAvailable == false) {
      _setVoiceStatus('ভয়েস পাওয়া যায়নি — ইন্টারনেট চালু করে আবার চালান');
      return;
    }
    try {
      await _player.stop();
      await _tts.stop();
      await _tts.setLanguage('ko-KR');
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
      await _tts.setPitch(1.1);
      await _tts.setSpeechRate((0.40 * speed).clamp(0.1, 1.0));
      try {
        _tts.setProgressHandler((a, b, c, d) {});
      } catch (_) {}
      await _tts.speak(ko);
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
    try { await _tts.stop(); } catch (_) {}
    try { await _player.stop(); } catch (_) {}
    if (!mounted || run != _run) return;
    setState(() {
      playing = true;
    });
    if (start == 0) {
      final titleAudio = (widget.story['titleAudio'] ?? '').toString();
      final titleBak = (widget.story['titleAudioBak'] ?? '').toString();
      final titleKo = (widget.story['titleKo'] ?? '').toString();
      var titlePlayed = false;
      if (titleAudio.isNotEmpty || titleBak.isNotEmpty) {
        titlePlayed =
            await _playAudioUrl(titleAudio, run: run, bakUrl: titleBak);
      }
      // শিরোনামের অডিও না থাকলে/না বাজলে ফোনের কোরিয়ান কণ্ঠে একবার
      if (!titlePlayed &&
          titleKo.isNotEmpty &&
          mounted &&
          run == _run &&
          playing) {
        await _speakLine({'ko': titleKo, 'voice': 'f', 'mood': 'calm'},
            run: run);
      }
      if (!mounted || run != _run || !playing) return;
      await Future.delayed(const Duration(milliseconds: 700));
    }
    for (var i = start; i < lines.length; i++) {
      if (!mounted || run != _run || !playing) return;
      setState(() {
        current = i;
        currentWord = 0;
      });
      _scrollTo(i);
      await _speakLine(lines[i], run: run, lineIndex: i);
      if (!mounted || run != _run || !playing) return;
      // বাক্যের মাঝে বিরতি, যাতে বাংলা লেখা পড়া যায়
      await Future.delayed(const Duration(milliseconds: 900));
    }
    if (mounted && run == _run) {
      setState(() {
        playing = false;
        currentWord = -1;
        showWords = true;
      });
      // গল্প শেষ: পেজ নিজে থেকে স্ক্রল হয়ে শব্দার্থ অংশ চোখে পড়বে।
      // layout শেষ হওয়ার পর স্ক্রল (আগে layout-এর আগেই maxScrollExtent
      // ধরা হতো বলে শব্দার্থ পর্যন্ত পৌঁছাত না)।
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _wordsKey.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(ctx,
              alignment: 0.05,
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeInOut);
        } else if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeInOut);
        }
      });
    }
  }

  // 🔊 ভয়েস টেস্ট: গল্প থামিয়ে প্রথম বাক্যের কণ্ঠ একবার বাজে,
  // স্ট্যাটাসে দেখা যায় কোন কণ্ঠ বাজল — সমস্যা হলে ব্যবহারকারী
  // স্ট্যাটাসের লেখাটা জানাতে পারবেন।
  Future<void> _voiceTest() async {
    await _pause();
    final run = ++_run;
    _setVoiceStatus('ভয়েস টেস্ট হচ্ছে…');
    var ok = false;
    if (lines.isNotEmpty) {
      ok = await _playAudioUrl((lines.first['audio'] ?? '').toString(),
          run: run, bakUrl: (lines.first['audioBak'] ?? '').toString());
    }
    if (!ok && run == _run && _koTtsAvailable != false) {
      _setVoiceStatus('ভয়েস: ফোনের কোরিয়ান কণ্ঠে পড়া হচ্ছে');
      try {
        await _tts.setLanguage('ko-KR');
        await _tts.setVolume(1.0);
        await _tts.speak('안녕하세요');
        ok = true;
      } catch (_) {}
    }
    if (!ok && run == _run) {
      _setVoiceStatus('ভয়েস পাওয়া যায়নি — ইন্টারনেট চালু করে আবার চালান');
    }
  }

  Future<void> _pause() async {
    _run++;
    setState(() {
      playing = false;
      currentWord = -1;
    });
    try {
      await _tts.stop();
      await _player.stop();
    } catch (_) {}
  }

  // স্যাম্পল v2 হুবহু: চরিত্র লেবেল নেই, প্লেট/ব্যানার নেই। সব বাক্য
  // বামে বাদামি, চলতি বাক্য গাঢ় বাদামি মোটা + চলতি শব্দ হাইলাইট,
  // তার নিচে উচ্চারণ+অর্থ দুটোই টিল এক লাইনে, আইকন ডান দিকে।
  // বাংলা অর্থের শব্দগুলো; চলতি কোরিয়ান শব্দের অনুপাতে
  // সংশ্লিষ্ট বাংলা শব্দে হলুদ মার্কিং।
  List<TextSpan> _bnMarkedSpans(String bn, int koCount) {
    final words = bn.trim().split(RegExp(r'\s+'))
      ..removeWhere((w) => w.isEmpty);
    if (words.isEmpty) return [TextSpan(text: bn)];
    var idx = -1;
    if (currentWord >= 0 && koCount > 0) {
      idx = (currentWord * words.length / koCount).floor();
      if (idx >= words.length) idx = words.length - 1;
    }
    return [
      for (var i = 0; i < words.length; i++) ...[
        if (i > 0) const TextSpan(text: ' '),
        TextSpan(
          text: words[i],
          style: TextStyle(
            color: const Color(0xFF6A1B9A),
            backgroundColor: i == idx ? _wordHi : null,
          ),
        ),
      ],
    ];
  }

  Widget _lineWidget(int i) {
    final l = lines[i];
    final active = i == current;
    final koWords = _koWords(l);
    final pronWords = (l['pron'] ?? '').toString().trim().split(RegExp(r'\s+'))
      ..removeWhere((w) => w.isEmpty);
    final bn = (l['bn'] ?? '').toString();
    return InkWell(
      key: _keys[i],
      onTap: () => _playFrom(i),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 5, 14, 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(
                          fontFamily: 'Maplestory',
                          fontSize: 17,
                          height: 1.25),
                      children: [
                        for (var wi = 0; wi < koWords.length; wi++) ...[
                          if (wi > 0) const TextSpan(text: ' '),
                          TextSpan(
                            text: koWords[wi],
                            style: TextStyle(
                              color: active ? _brown : _brownMid,
                              fontWeight: active
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              backgroundColor: null,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (active && (pronWords.isNotEmpty || bn.isNotEmpty))
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: RichText(
                        text: TextSpan(
                          style: const TextStyle(
                              fontFamily: 'BalooDa2',
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: _teal),
                          children: [
                            TextSpan(text: pronWords.join(' ')),
                            if (bn.isNotEmpty) ...[
                              const TextSpan(text: '  '),
                              // হলুদ মার্কিং শুধু বাংলা অর্থে, কোরিয়ান
                              // পড়ার সঙ্গে শব্দ ধরে এগোয় (অনুপাতে মেলানো)
                              ..._bnMarkedSpans(bn, koWords.length),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 30,
              child: Text((l['icon'] ?? '').toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20, height: 1.25)),
            ),
          ],
        ),
      ),
    );
  }

  // স্যাম্পল v2-র নিচের কোণ: বামে ছোট আইকন, ডানে গল্পের ছবির
  // ছোট গোল-কোণা রূপ — বাক্যগুলোর পরেই আসে, লেখা ঢাকে না।
  Widget _bottomSceneWidget() {
    final s = widget.story;
    var icon = (s['icon'] ?? '').toString();
    if (icon.isEmpty) {
      for (final l in lines) {
        icon = (l['icon'] ?? '').toString();
        if (icon.isNotEmpty) break;
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(icon.isEmpty ? '🇰🇷' : icon,
              style: const TextStyle(fontSize: 26)),
          const Spacer(),
          SizedBox(
            width: 168,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _storyImage(s, 88),
            ),
          ),
        ],
      ),
    );
  }

  // লাইন বাই লাইন সব ওয়ার্ডের শব্দার্থ (গল্প/অডিও/প্লেয়ারে হাত নয়,
  // শুধু নিচের এই অংশ)। ডেটা: story['lineWords'] সার্ভার sync থেকে;
  // না থাকলে আগের মূল শব্দই দেখায়।
  Widget _wordsWidget() {
    final lineWords = _lineWords;
    if (lineWords.isEmpty && words.isEmpty) return const SizedBox.shrink();
    Widget wordRow(Map<String, dynamic> w) => Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 118,
                child: Text((w['ko'] ?? '').toString(),
                    style: const TextStyle(
                        fontFamily: 'Maplestory', fontSize: 15, color: _brown)),
              ),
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
                          style: const TextStyle(color: _teal)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
    return Padding(
      key: _wordsKey,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('লাইন বাই লাইন শব্দার্থ',
              style: TextStyle(
                  fontFamily: 'BalooDa2',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: _brown)),
          const SizedBox(height: 8),
          if (lineWords.isNotEmpty)
            for (var i = 0; i < lineWords.length; i++) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                    '${_bnNum(i + 1)}. ${i < lines.length ? (lines[i]['ko'] ?? '') : ''}',
                    style: const TextStyle(
                        fontFamily: 'Maplestory',
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: _brown)),
              ),
              for (final w in lineWords[i]) wordRow(w),
            ]
          else
            for (final w in words) wordRow(w),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.story;
    // স্যাম্পল v2: উপরে মার্জিনসহ বড় গোল-কোণা কার্টুন ছবি
    final imgH =
        (MediaQuery.sizeOf(context).height * 0.23).clamp(150.0, 205.0);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(minScaleFactor: 0.9, maxScaleFactor: 1.1)),
      child: Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
          title: Text(
              storySerial(s) > 0
                  ? '${_bnNum(storySerial(s))}. ${(s['titleBn'] ?? 'গল্প পড়া').toString()}'
                  : (s['titleBn'] ?? 'গল্প পড়া').toString(),
              style: const TextStyle(
                  color: _brown, fontSize: 20, fontWeight: FontWeight.bold)),
          backgroundColor: _cream,
          foregroundColor: _brown,
          iconTheme: const IconThemeData(color: _brown),
          actions: [
            IconButton(
              icon: const Icon(Icons.volume_up, color: _brown),
              tooltip: 'ভয়েস টেস্ট',
              onPressed: _voiceTest,
            ),
          ]),
      body: Column(
        children: [
          // ছবি + শিরোনাম উপরে স্থির, ডায়লগ নিচে স্ক্রল হয়
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: _storyImage(s, imgH),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('🇰🇷', style: TextStyle(fontSize: 22)),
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
                          fontSize: 27,
                          fontWeight: FontWeight.bold,
                          color: _brown)),
                ),
              ],
            ),
          ),
          // ছোট ভয়েস-স্ট্যাটাস: কোন কণ্ঠ বাজছে তা এক লাইনে
          SizedBox(
            height: 20,
            child: Center(
              child: Text(_voiceStatus,
                  style: const TextStyle(
                      fontFamily: 'BalooDa2',
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _teal)),
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                for (var i = 0; i < lines.length; i++) _lineWidget(i),
                _bottomSceneWidget(),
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

// গল্প সংশোধন: ডেভেলপার টোকেন থাকলে সার্ভারে (সবাই পাবেন),
// না থাকলে শুধু এই ফোনে (local)। বাক্যের কোরিয়ান বদলালে সেই
// বাক্যের পুরনো সার্ভার-অডিও বাদ যায়, ফোনের কণ্ঠে পড়া হয়।
Future<void> _editStory(BuildContext context, Map<String, dynamic> story,
    Future<void> Function() reload) async {
  final messenger = ScaffoldMessenger.of(context);
  final r = await showDialog<(Map<String, dynamic>, String?)>(
    context: context,
    builder: (_) => _StoryEditor(story: story),
  );
  if (r == null) return;
  var (edited, picked) = r;
  final id = '${edited['id']}';
  if (await DevSync.enabled()) {
    if (picked != null) {
      final url =
          await DevSync.uploadImageB64('data/story-img-corr/$id.jpg.b64', picked);
      if (url == null) {
        messenger.showSnackBar(
            const SnackBar(content: Text('ছবি সার্ভারে পাঠানো যায়নি')));
        return;
      }
      edited['img'] = url;
    }
    final msg = await DevSync.pushStory(edited);
    if (msg.contains('✔')) {
      await _clearStoryLocal(id);
      messenger.showSnackBar(SnackBar(content: Text(msg)));
    } else {
      await _saveStoryLocal(edited);
      messenger.showSnackBar(
          SnackBar(content: Text('$msg — সংশোধন এই ফোনে সেভ আছে')));
    }
  } else {
    if (picked != null) {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final dest = '${dir.path}/story_local_$id.jpg';
        await File(picked).copy(dest);
        edited['img'] = dest;
      } catch (_) {}
    }
    await _saveStoryLocal(edited);
    messenger.showSnackBar(const SnackBar(
        content: Text('শুধু এই ফোনে সেভ হয়েছে (সার্ভারে যায়নি)')));
  }
  await reload();
}

class _StoryEditor extends StatefulWidget {
  final Map<String, dynamic> story;
  const _StoryEditor({required this.story});
  @override
  State<_StoryEditor> createState() => _StoryEditorState();
}

class _StoryEditorState extends State<_StoryEditor> {
  late final Map<String, dynamic> s =
      jsonDecode(jsonEncode(widget.story)) as Map<String, dynamic>;
  late final titleKo = TextEditingController(text: '${s['titleKo'] ?? ''}');
  late final titleBn = TextEditingController(text: '${s['titleBn'] ?? ''}');
  late final category = TextEditingController(text: '${s['category'] ?? ''}');
  late final img = TextEditingController(text: '${s['img'] ?? ''}');
  final lineCtls = <List<TextEditingController>>[];
  final wordCtls = <List<TextEditingController>>[];
  late final TextEditingController quizQ;
  late final TextEditingController quizA;
  String? picked;

  @override
  void initState() {
    super.initState();
    for (final l in (s['lines'] as List? ?? [])) {
      final m = l as Map;
      lineCtls.add([
        TextEditingController(text: '${m['who'] ?? ''}'),
        TextEditingController(text: '${m['ko'] ?? ''}'),
        TextEditingController(text: '${m['pron'] ?? ''}'),
        TextEditingController(text: '${m['bn'] ?? ''}'),
      ]);
    }
    for (final w in (s['words'] as List? ?? [])) {
      final m = w as Map;
      wordCtls.add([
        TextEditingController(text: '${m['ko'] ?? ''}'),
        TextEditingController(text: '${m['pron'] ?? ''}'),
        TextEditingController(text: '${m['bn'] ?? ''}'),
      ]);
    }
    final q = s['quiz'] is Map ? s['quiz'] as Map : const {};
    quizQ = TextEditingController(text: '${q['question_bn'] ?? ''}');
    quizA = TextEditingController(text: '${q['answer_ko'] ?? ''}');
  }

  @override
  void dispose() {
    for (final c in [titleKo, titleBn, category, img, quizQ, quizA]) {
      c.dispose();
    }
    for (final r in [...lineCtls, ...wordCtls]) {
      for (final c in r) {
        c.dispose();
      }
    }
    super.dispose();
  }

  Widget field(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: TextField(
          controller: c,
          decoration: InputDecoration(
              labelText: label, border: const OutlineInputBorder()),
        ),
      );

  Future<void> pick() async {
    try {
      final x = await ImagePicker()
          .pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 90);
      if (x != null && mounted) setState(() => picked = x.path);
    } catch (_) {}
  }

  void save() {
    if (titleKo.text.trim() != '${s['titleKo'] ?? ''}') {
      s['titleAudio'] = '';
    }
    s['titleKo'] = titleKo.text.trim();
    s['titleBn'] = titleBn.text.trim();
    s['category'] = category.text.trim();
    if (picked == null) s['img'] = img.text.trim();
    final lines = (s['lines'] as List? ?? []);
    for (var i = 0; i < lines.length && i < lineCtls.length; i++) {
      final m = Map<String, dynamic>.from(lines[i] as Map);
      if (lineCtls[i][1].text.trim() != '${m['ko'] ?? ''}') m['audio'] = '';
      m['who'] = lineCtls[i][0].text.trim();
      m['ko'] = lineCtls[i][1].text.trim();
      m['pron'] = lineCtls[i][2].text.trim();
      m['bn'] = lineCtls[i][3].text.trim();
      lines[i] = m;
    }
    s['lines'] = lines;
    final words = (s['words'] as List? ?? []);
    for (var i = 0; i < words.length && i < wordCtls.length; i++) {
      final m = Map<String, dynamic>.from(words[i] as Map);
      if (wordCtls[i][0].text.trim() != '${m['ko'] ?? ''}') m['audio'] = '';
      m['ko'] = wordCtls[i][0].text.trim();
      m['pron'] = wordCtls[i][1].text.trim();
      m['bn'] = wordCtls[i][2].text.trim();
      words[i] = m;
    }
    s['words'] = words;
    if (quizQ.text.trim().isNotEmpty || quizA.text.trim().isNotEmpty) {
      s['quiz'] = {
        'question_bn': quizQ.text.trim(),
        'answer_ko': quizA.text.trim(),
      };
    }
    Navigator.pop(context, (s, picked));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('গল্প সংশোধন'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (picked != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(File(picked!),
                      height: 120, width: double.infinity, fit: BoxFit.cover),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  avatar: const Icon(Icons.photo_library, size: 18),
                  label: const Text('গ্যালারি থেকে ছবি'),
                  onPressed: pick,
                ),
              ),
              field(titleKo, 'কোরিয়ান নাম'),
              field(titleBn, 'বাংলা নাম'),
              field(category, 'ক্যাটাগরি'),
              field(img, 'ছবির লিংক'),
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text('বাক্যগুলো',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              for (var i = 0; i < lineCtls.length; i++)
                ExpansionTile(
                  title: Text('${i + 1}. ${lineCtls[i][1].text}',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  children: [
                    field(lineCtls[i][0], 'কে বলছে'),
                    field(lineCtls[i][1], 'কোরিয়ান বাক্য'),
                    field(lineCtls[i][2], 'বাংলা উচ্চারণ'),
                    field(lineCtls[i][3], 'বাংলা অর্থ'),
                    const SizedBox(height: 8),
                  ],
                ),
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text('শব্দগুলো',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              for (var i = 0; i < wordCtls.length; i++)
                ExpansionTile(
                  title: Text('${i + 1}. ${wordCtls[i][0].text}',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  children: [
                    field(wordCtls[i][0], 'কোরিয়ান শব্দ'),
                    field(wordCtls[i][1], 'বাংলা উচ্চারণ'),
                    field(wordCtls[i][2], 'বাংলা অর্থ'),
                    const SizedBox(height: 8),
                  ],
                ),
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text('কুইজ',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              field(quizQ, 'প্রশ্ন (বাংলা)'),
              field(quizA, 'উত্তর (কোরিয়ান)'),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('বাতিল')),
        FilledButton(onPressed: save, child: const Text('সংরক্ষণ')),
      ],
    );
  }
}
