// বইয়ের ভিতরে অডিও: অধ্যায় তালিকা + বই খুললে ওপরে ট্র্যাক বার।
// কোন বইয়ে কোন অধ্যায়ে কোন ট্র্যাক, তা সার্ভারের data/booktracks.json
// থেকে আসে — নতুন বইয়ের অডিও এলে শুধু ওই ফাইলে এন্ট্রি যোগ করলেই
// অ্যাপ আপডেট ছাড়া অধ্যায়/ট্র্যাক চলে আসবে।
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart' as pdf;
import 'pdfvault.dart';
import 'reader.dart';
import 'style.dart';

const String kBookTracksUrl =
    'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/booktracks.json';

class BookChapterInfo {
  final int no;
  final String title;
  final int page; // PDF-এর পৃষ্ঠা (0 = জানা নেই, প্রথম পৃষ্ঠা থেকে খুলবে)
  final List<int> tracks;
  final String bn; // অধ্যায়ের বাংলা অর্থ (ডেটায় থাকলে)
  final String pron; // বাংলা উচ্চারণ (বইয়ের নিয়মে; অনিশ্চিত হলে খালি)
  // সার্ভারে অধ্যায়ের আলাদা (split) PDF থাকলে তার Drive আইডি/লিংক;
  // খালি থাকলে পুরো বই থেকে পেজ-রেঞ্জ আলাদা করে সেভ হয়।
  final String pdf;
  // সার্ভারে শুধু এই অধ্যায়ের অডিও zip থাকলে তার Drive আইডি/লিংক।
  final String audio;
  final int pdfSize;
  final int audioSize;
  // বইয়ের chapter bundle zip-এর ভিতরে এই অধ্যায়ের ফাইলের অবস্থান
  // (Range ডাউনলোডে শুধু অধ্যায়ের অংশটুকু নামবে)
  final int pdfOffset;
  final int audioOffset;
  const BookChapterInfo(this.no, this.title, this.page, this.tracks,
      [this.bn = '',
      this.pron = '',
      this.pdf = '',
      this.audio = '',
      this.pdfSize = 0,
      this.audioSize = 0,
      this.pdfOffset = -1,
      this.audioOffset = -1]);
}

class BookAudioPack {
  final String id;
  final String zipUrl;
  final int size;
  final String prefix; // ট্র্যাক ফাইলের নামের শুরু, যেমন track / basic_
  final int count; // মোট ট্র্যাক (0 থেকে count-1)
  // ট্র্যাক -> ওই অধ্যায়ের আলাদা অডিও zip (থাকলে পুরো প্যাক না নামিয়ে
  // শুধু অধ্যায়ের অডিও নামবে)
  final Map<int, String> chapterAudioByTrack;
  final String bundle; // chapter bundle zip-এর Drive আইডি/লিংক
  final Map<int, List<int>> chapterAudioRangeByTrack; // track -> [offset,size]
  const BookAudioPack(
      {required this.id,
      required this.zipUrl,
      this.size = 0,
      this.prefix = 'track',
      this.count = 0,
      this.chapterAudioByTrack = const {},
      this.bundle = '',
      this.chapterAudioRangeByTrack = const {}});
  String fileName(int track) =>
      '$prefix${track.toString().padLeft(2, '0')}.mp3';
}

class BookTrackInfo {
  final String key;
  final BookAudioPack? pack;
  final List<BookChapterInfo> chapters;
  final String bundle;
  final int bundleSize;
  const BookTrackInfo(this.key, this.pack, this.chapters,
      [this.bundle = '', this.bundleSize = 0]);
  List<int> get allTracks => pack == null
      ? const []
      : [for (var i = 0; i < pack!.count; i++) i];
}

class BookTracks {
  static List<Map>? _cache;

  static Future<List<Map>> _load() async {
    if (_cache != null) return _cache!;
    try {
      final r = await http
          .get(Uri.parse(
              '$kBookTracksUrl?t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 12));
      if (r.statusCode == 200) {
        final d = jsonDecode(utf8.decode(r.bodyBytes));
        if (d is Map && d['books'] is List) {
          _cache = [for (final e in d['books'] as List) if (e is Map) e];
          return _cache!;
        }
      }
    } catch (_) {}
    return const [];
  }

  // cid (Drive আইডি), key বা বইয়ের নাম মিললেই এন্ট্রি পাওয়া যাবে
  static Future<BookTrackInfo?> forBook(
      {String? cid, String? key, String? title}) async {
    final books = await _load();
    for (final e in books) {
      final match = <String>{
        '${e['key'] ?? ''}',
        if ('${e['title'] ?? ''}'.isNotEmpty) '${e['title']}',
        if ('${e['titleBn'] ?? ''}'.isNotEmpty) '${e['titleBn']}',
        if (e['match'] is List)
          for (final m in e['match'] as List) '$m',
      };
      if ((cid != null && match.contains(cid)) ||
          (key != null && match.contains(key)) ||
          (title != null && match.contains(title))) {
        BookAudioPack? pack;
        final a = e['audio'];
        if (a is Map && '${a['zip'] ?? ''}'.isNotEmpty) {
          pack = BookAudioPack(
            id: '${a['id'] ?? e['key']}',
            zipUrl: '${a['zip']}',
            size: int.tryParse('${a['size']}') ?? 0,
            prefix: '${a['prefix'] ?? 'track'}',
            count: int.tryParse('${a['count']}') ?? 0,
          );
        }
        final chapters = <BookChapterInfo>[];
        if (e['chapters'] is List) {
          for (final c in e['chapters'] as List) {
            // তালিকা রূপ: [নম্বর, নাম, পৃষ্ঠা, [ট্র্যাক...], "বাংলা অর্থ"]
            // (বাংলা অর্থ/ট্র্যাকের ক্রম বদলালেও চলবে)
            // ম্যাপ রূপ: {no, title, page, tracks, bn/meaning/titleBn}
            if (c is List && c.length >= 2) {
              var page = 0;
              var tracks = const <int>[];
              var bn = '';
              var pron = '';
              var pdfRef = '';
              var audioRef = '';
              for (var i = 2; i < c.length; i++) {
                final v = c[i];
                if (v is List) {
                  tracks = [
                    for (final t in v)
                      if (int.tryParse('$t') != null) int.parse('$t')
                  ];
                } else if (v is num) {
                  if (page == 0) page = v.toInt();
                } else if ('$v'.trim().isNotEmpty &&
                    int.tryParse('$v') == null) {
                  // প্রথম লেখা = বাংলা অর্থ, দ্বিতীয় লেখা = উচ্চারণ
                  if (bn.isEmpty) {
                    bn = '$v'.trim();
                  } else if (pron.isEmpty) {
                    pron = '$v'.trim();
                  } else if (pdfRef.isEmpty) {
                    pdfRef = '$v'.trim();
                  } else if (audioRef.isEmpty) {
                    audioRef = '$v'.trim();
                  }
                } else if (page == 0) {
                  page = int.tryParse('$v') ?? 0;
                }
              }
              chapters.add(BookChapterInfo(
                int.tryParse('${c[0]}') ?? chapters.length + 1,
                '${c[1]}',
                page,
                tracks,
                bn,
                pron,
                pdfRef,
                audioRef,
              ));
            } else if (c is Map) {
              final rawTracks = c['tracks'] ?? c['track'];
              chapters.add(BookChapterInfo(
                int.tryParse('${c['no'] ?? c['n'] ?? ''}') ??
                    chapters.length + 1,
                '${c['title'] ?? c['ko'] ?? c['name'] ?? ''}',
                int.tryParse('${c['page'] ?? c['p'] ?? ''}') ?? 0,
                rawTracks is List
                    ? [
                        for (final t in rawTracks)
                          if (int.tryParse('$t') != null) int.parse('$t')
                      ]
                    : (int.tryParse('$rawTracks') != null
                        ? [int.parse('$rawTracks')]
                        : const []),
                '${c['bn'] ?? c['meaning'] ?? c['titleBn'] ?? c['bnTitle'] ?? ''}'
                    .trim(),
                '${c['pron'] ?? c['pronunciation'] ?? ''}'.trim(),
                '${c['pdf'] ?? c['split'] ?? c['drive'] ?? ''}'.trim(),
                '${c['audio'] ?? c['audioZip'] ?? c['chapterAudio'] ?? ''}'
                    .trim(),
                int.tryParse('${c['pdfSize'] ?? c['splitSize'] ?? ''}') ?? 0,
                int.tryParse('${c['audioSize'] ?? ''}') ?? 0,
                int.tryParse('${c['pdfOffset'] ?? ''}') ?? -1,
                int.tryParse('${c['audioOffset'] ?? ''}') ?? -1,
              ));
            }
          }
        }
        final bundle = '${e['bundle'] ?? ''}'.trim();
        final bundleSize = int.tryParse('${e['bundleSize'] ?? ''}') ?? 0;
        if (pack != null) {
          final byTrack = <int, String>{};
          final rangeByTrack = <int, List<int>>{};
          for (final c in chapters) {
            for (final t in c.tracks) {
              if (c.audio.isNotEmpty) byTrack[t] = c.audio;
              if (bundle.isNotEmpty && c.audioOffset >= 0 && c.audioSize > 0) {
                rangeByTrack[t] = [c.audioOffset, c.audioSize];
              }
            }
          }
          if (byTrack.isNotEmpty || rangeByTrack.isNotEmpty) {
            pack = BookAudioPack(
              id: pack.id,
              zipUrl: pack.zipUrl,
              size: pack.size,
              prefix: pack.prefix,
              count: pack.count,
              chapterAudioByTrack: byTrack,
              bundle: bundle,
              chapterAudioRangeByTrack: rangeByTrack,
            );
          }
        }
        return BookTrackInfo(
            '${e['key'] ?? ''}', pack, chapters, bundle, bundleSize);
      }
    }
    return null;
  }
}

// ---------- Range ডাউনলোড (bundle zip থেকে শুধু অধ্যায়ের অংশ) ----------
// সার্ভারে প্রতি বইয়ের একটা chapter bundle zip থাকে; অধ্যায়ের ফাইল
// ZIP_STORED অবস্থায় থাকায় Range অনুরোধে শুধু ওই অধ্যায়ের byte
// অংশটুকু নামে — পুরো bundle/বই নামে না। সার্ভার Range না দিলে
// (200 পুরো ফাইল) থামিয়ে দেওয়া হয়, যাতে ভুলে পুরোটা না নামে।
class RangeDownload {
  static String urlFor(String ref) {
    final r = ref.trim();
    if (r.startsWith('http') && !r.contains('drive.google')) return r;
    final a = RegExp(r'/d/([A-Za-z0-9_-]{10,})').firstMatch(r);
    final b = RegExp(r'[?&]id=([A-Za-z0-9_-]{10,})').firstMatch(r);
    final id = a?.group(1) ?? b?.group(1) ?? r;
    return 'https://drive.usercontent.google.com/download?id=$id&export=download&confirm=t';
  }

  static Future<bool> fetchToFile(
      String ref, int offset, int size, File dest,
      {void Function(double)? onProgress}) async {
    if (offset < 0 || size <= 0) return false;
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(urlFor(ref)));
      req.headers['Range'] = 'bytes=$offset-${offset + size - 1}';
      final res =
          await client.send(req).timeout(const Duration(seconds: 30));
      if (res.statusCode != 206) return false;
      await dest.parent.create(recursive: true);
      final sink = dest.openWrite();
      var got = 0;
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
        if (got > size) break;
        onProgress?.call(got / size);
      }
      await sink.close();
      if (got != size) {
        try {
          await dest.delete();
        } catch (_) {}
        return false;
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      client.close();
    }
  }
}

// ---------- অডিও প্যাক ডাউনলোড ও ফাইল ----------
class BookAudioFiles {
  static final Map<String, double> progress = {};
  static final ValueNotifier<int> changed = ValueNotifier(0);

  static Future<Directory> _dir(String packId) async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory(p.join(base.path, 'bookaudio', packId));
    await d.create(recursive: true);
    return d;
  }

  static Future<File?> trackFile(BookAudioPack pack, int track) async {
    final d = await _dir(pack.id);
    final direct = File(p.join(d.path, pack.fileName(track)));
    if (await direct.exists()) return direct;
    // পুরনো KIIP অডিও ফোল্ডারেও থাকতে পারে (আগে ডাউনলোড করা)
    final base = await getApplicationDocumentsDirectory();
    final old = File(p.join(base.path, 'kiip', pack.id, pack.fileName(track)));
    if (await old.exists()) return old;
    return null;
  }

  static Future<bool> downloaded(BookAudioPack pack) async {
    if (pack.count == 0) return false;
    return await trackFile(pack, pack.count - 1) != null ||
        await trackFile(pack, 0) != null;
  }

  static Future<bool> chapterDownloaded(
      BookAudioPack pack, List<int> tracks) async {
    if (tracks.isEmpty) return false;
    for (final t in tracks) {
      if (await trackFile(pack, t) == null) return false;
    }
    return true;
  }

  static String _zipUrl(String ref) {
    final r = ref.trim();
    if (r.startsWith('http') && !r.contains('drive.google')) return r;
    final a = RegExp(r'/d/([A-Za-z0-9_-]{10,})').firstMatch(r);
    final b = RegExp(r'[?&]id=([A-Za-z0-9_-]{10,})').firstMatch(r);
    final id = a?.group(1) ?? b?.group(1) ?? r;
    return 'https://drive.usercontent.google.com/download?id=$id&export=download&confirm=t';
  }

  /// শুধু এক অধ্যায়ের অডিও zip নামিয়ে ওই অধ্যায়ের ট্র্যাকগুলো রাখে।
  /// পুরো প্যাক নামে না।
  static Future<bool> downloadChapter(
      BookAudioPack pack, BookChapterInfo chapter) async {
    if (await chapterDownloaded(pack, chapter.tracks)) return true;
    if (pack.bundle.isNotEmpty &&
        chapter.audioOffset >= 0 &&
        chapter.audioSize > 0) {
      final key = '${pack.id}_ch${chapter.no}';
      if (progress.containsKey(key)) return false;
      progress[key] = 0;
      changed.value++;
      final d = await _dir(pack.id);
      final zip = File(p.join(d.path, 'chapter_$key.zip.part'));
      try {
        final got = await RangeDownload.fetchToFile(
            pack.bundle, chapter.audioOffset, chapter.audioSize, zip,
            onProgress: (v) {
          progress[key] = v;
          changed.value++;
        });
        if (!got) return false;
        final input = InputFileStream(zip.path);
        final archive = ZipDecoder().decodeStream(input);
        for (final entry in archive) {
          if (!entry.isFile) continue;
          final name = p.basename(entry.name);
          if (!RegExp(r'\.(mp3|m4a|wav)$', caseSensitive: false)
              .hasMatch(name)) {
            continue;
          }
          final output = OutputFileStream(p.join(d.path, name));
          entry.writeContent(output);
          await output.close();
        }
        await input.close();
        return await chapterDownloaded(pack, chapter.tracks);
      } catch (_) {
        return false;
      } finally {
        try {
          await zip.delete();
        } catch (_) {}
        progress.remove(key);
        changed.value++;
      }
    }
    if (chapter.audio.isEmpty) return false;
    final ok = await _downloadZipRef(pack, chapter.audio,
        progressKey: '${pack.id}_ch${chapter.no}',
        expectedSize: chapter.audioSize);
    return ok && await chapterDownloaded(pack, chapter.tracks);
  }

  static Future<bool> downloadChapterRef(
      BookAudioPack pack, String ref, int track) async {
    if (await trackFile(pack, track) != null) return true;
    final ok = await _downloadZipRef(pack, ref,
        progressKey: '${pack.id}_track$track');
    return ok && await trackFile(pack, track) != null;
  }

  static Future<bool> _downloadZipRef(BookAudioPack pack, String ref,
      {required String progressKey, int expectedSize = 0}) async {
    if (progress.containsKey(progressKey)) return false;
    progress[progressKey] = 0;
    changed.value++;
    final client = http.Client();
    File? zip;
    try {
      final res = await client
          .send(http.Request('GET', Uri.parse(_zipUrl(ref))))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) return false;
      final total = res.contentLength ?? expectedSize;
      final d = await _dir(pack.id);
      zip = File(p.join(d.path, 'chapter_$progressKey.zip.part'));
      final sink = zip.openWrite();
      var got = 0;
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) {
          progress[progressKey] = got / total;
          changed.value++;
        }
      }
      await sink.close();
      if (expectedSize > 0 && got != expectedSize) return false;
      final input = InputFileStream(zip.path);
      final archive = ZipDecoder().decodeStream(input);
      var count = 0;
      for (final entry in archive) {
        if (!entry.isFile) continue;
        final name = p.basename(entry.name);
        if (!RegExp(r'\.(mp3|m4a|wav)$', caseSensitive: false)
            .hasMatch(name)) {
          continue;
        }
        final dest = File(p.join(d.path, name));
        final output = OutputFileStream(dest.path);
        entry.writeContent(output);
        await output.close();
        count++;
      }
      await input.close();
      return count > 0;
    } catch (_) {
      return false;
    } finally {
      client.close();
      if (zip != null) {
        try {
          await zip.delete();
        } catch (_) {}
      }
      progress.remove(progressKey);
      changed.value++;
    }
  }

  static Future<bool> download(BookAudioPack pack) async {
    if (progress.containsKey(pack.id)) return false;
    progress[pack.id] = 0;
    changed.value++;
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(pack.zipUrl));
      final res =
          await client.send(req).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) return false;
      final total = res.contentLength ?? pack.size;
      final d = await _dir(pack.id);
      final zip = File(p.join(d.path, 'pack.zip.part'));
      final sink = zip.openWrite();
      var got = 0;
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) {
          progress[pack.id] = got / total;
          changed.value++;
        }
      }
      await sink.close();
      final input = InputFileStream(zip.path);
      final archive = ZipDecoder().decodeStream(input);
      var count = 0;
      for (final entry in archive) {
        if (!entry.isFile) continue;
        final name = p.basename(entry.name);
        if (!RegExp(r'\.(mp3|m4a|wav)$', caseSensitive: false)
            .hasMatch(name)) {
          continue;
        }
        final dest = File(p.join(d.path, name));
        final output = OutputFileStream(dest.path);
        entry.writeContent(output);
        await output.close();
        count++;
      }
      await input.close();
      try {
        await zip.delete();
      } catch (_) {}
      return count > 0;
    } catch (_) {
      return false;
    } finally {
      client.close();
      progress.remove(pack.id);
      changed.value++;
    }
  }
}


// ---------- অধ্যায়ের আলাদা PDF ডাউনলোড/সংরক্ষণ ----------
// সার্ভারে অধ্যায়ের split PDF থাকলে শুধু সেটাই নামে। না থাকলে
// (এখনকার অবস্থা) পুরো বই ফোনে থাকলে তার থেকে ওই অধ্যায়ের
// পেজ-রেঞ্জ আলাদা PDF বানিয়ে vault-এ সেভ হয় — পরে অধ্যায়
// খুললে শুধু ওই অংশই খোলে। সৎ সীমা: split না থাকলে প্রথমবার
// পুরো বইটা একবার নামাতেই হয় (Drive থেকে মাঝখানের পেজ আলাদা
// করে নামানোর উপায় নেই); তারপর অধ্যায় আলাদা ফাইল হয়ে থাকে।
class ChapterDownloads {
  static final ValueNotifier<int> changed = ValueNotifier(0);
  static final Set<String> busy = {};

  static String _id(String bookKey, int no) => '${bookKey}_$no';

  static Future<File> _indexFile() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory(p.join(base.path, 'chapterpdf'));
    await d.create(recursive: true);
    return File(p.join(d.path, 'index.json'));
  }

  static Future<Map<String, dynamic>> _index() async {
    try {
      final f = await _indexFile();
      if (await f.exists()) {
        final d = jsonDecode(await f.readAsString());
        if (d is Map) return Map<String, dynamic>.from(d);
      }
    } catch (_) {}
    return {};
  }

  static Future<void> _saveIndex(Map<String, dynamic> m) async {
    try {
      await (await _indexFile()).writeAsString(jsonEncode(m));
    } catch (_) {}
    changed.value++;
  }

  /// এই বইয়ের কোন কোন অধ্যায় আলাদা সেভ আছে: অধ্যায় নম্বর -> ফাইলের পথ
  static Future<Map<int, String>> forBook(String bookKey) async {
    final m = await _index();
    final out = <int, String>{};
    for (final e in m.entries) {
      if (!e.key.startsWith('${bookKey}_')) continue;
      final no = int.tryParse(e.key.substring(bookKey.length + 1));
      final path = '${e.value}';
      if (no != null && path.isNotEmpty && await File(path).exists()) {
        out[no] = path;
      }
    }
    return out;
  }

  static Future<String?> fileFor(String bookKey, int no) async {
    final m = await forBook(bookKey);
    return m[no];
  }

  static Future<void> remove(String bookKey, int no) async {
    final m = await _index();
    final path = m.remove(_id(bookKey, no));
    if (path != null) {
      try {
        await File('$path').delete();
      } catch (_) {}
    }
    await _saveIndex(m);
  }

  /// সার্ভারের split PDF (Drive আইডি বা সরাসরি লিংক) শুধু অধ্যায়ের জন্য নামায়।
  static Future<String?> downloadSplit(
      String bookKey, int no, String pdfRef) async {
    final id = _id(bookKey, no);
    if (busy.contains(id)) return null;
    busy.add(id);
    changed.value++;
    final client = http.Client();
    try {
      final ref = pdfRef.trim();
      final url = ref.startsWith('http') && !ref.contains('drive.google')
          ? ref
          : 'https://drive.usercontent.google.com/download?id=${_driveId(ref)}&export=download&confirm=t';
      final res = await client
          .send(http.Request('GET', Uri.parse(url)))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) return null;
      final base = await getApplicationDocumentsDirectory();
      final tmp = File(p.join(base.path, 'chapterpdf', 'tmp_$id.pdf'));
      await tmp.parent.create(recursive: true);
      final sink = tmp.openWrite();
      await for (final chunk in res.stream) {
        sink.add(chunk);
      }
      await sink.close();
      if (!await _looksPdf(tmp)) {
        try {
          await tmp.delete();
        } catch (_) {}
        return null;
      }
      final stored = await vaultStore(tmp, 'ch_$id');
      final m = await _index();
      m[id] = stored;
      await _saveIndex(m);
      return stored;
    } catch (_) {
      return null;
    } finally {
      client.close();
      busy.remove(id);
      changed.value++;
    }
  }

  /// Bundle zip থেকে Range দিয়ে শুধু এই অধ্যায়ের PDF নামায়।
  static Future<String?> downloadRange(String bookKey, int no, String bundle,
      int offset, int size) async {
    final id = _id(bookKey, no);
    if (busy.contains(id)) return null;
    busy.add(id);
    changed.value++;
    try {
      final base = await getApplicationDocumentsDirectory();
      final tmp = File(p.join(base.path, 'chapterpdf', 'tmp_$id.pdf'));
      final got =
          await RangeDownload.fetchToFile(bundle, offset, size, tmp);
      if (!got || !await _looksPdf(tmp)) {
        try {
          await tmp.delete();
        } catch (_) {}
        return null;
      }
      final stored = await vaultStore(tmp, 'ch_$id');
      final m = await _index();
      m[id] = stored;
      await _saveIndex(m);
      return stored;
    } catch (_) {
      return null;
    } finally {
      busy.remove(id);
      changed.value++;
    }
  }

  static String _driveId(String s) {
    final a = RegExp(r'/d/([A-Za-z0-9_-]{10,})').firstMatch(s);
    if (a != null) return a.group(1)!;
    final b = RegExp(r'[?&]id=([A-Za-z0-9_-]{10,})').firstMatch(s);
    if (b != null) return b.group(1)!;
    return s.trim();
  }

  static Future<bool> _looksPdf(File f) async {
    try {
      final raf = await f.open();
      final b = await raf.read(5);
      await raf.close();
      return String.fromCharCodes(b) == '%PDF-';
    } catch (_) {
      return false;
    }
  }

  /// পুরো বইয়ের ফাইল থেকে startPage..endPage (1-ভিত্তিক, endPage 0 =
  /// বইয়ের শেষ) আলাদা PDF বানিয়ে vault-এ সেভ করে।
  static Future<String?> extract(
      String bookKey, int no, String bookPath, int startPage, int endPage) async {
    final id = _id(bookKey, no);
    if (busy.contains(id) || startPage < 1) return null;
    busy.add(id);
    changed.value++;
    String? openPath;
    pdf.PdfDocument? src;
    pdf.PdfDocument? dst;
    try {
      var path = await vaultMigrate(bookPath);
      if (path == null || !await File(path).exists()) return null;
      if (isVaultPath(path)) {
        openPath = await vaultOpen(path);
        if (openPath == null) return null;
        path = openPath;
      }
      src = await pdf.PdfDocument.openFile(path);
      final total = src.pages.length;
      final from = startPage.clamp(1, total);
      final to = (endPage <= 0 ? total : endPage).clamp(from, total);
      dst = await pdf.PdfDocument.createNew(sourceName: 'chapter_$id.pdf');
      dst.pages = src.pages.sublist(from - 1, to);
      final bytes = await dst.encodePdf();
      if (bytes.length < 1024) return null;
      final base = await getApplicationDocumentsDirectory();
      final tmp = File(p.join(base.path, 'chapterpdf', 'tmp_$id.pdf'));
      await tmp.parent.create(recursive: true);
      await tmp.writeAsBytes(bytes);
      final stored = await vaultStore(tmp, 'ch_$id');
      final m = await _index();
      m[id] = stored;
      await _saveIndex(m);
      return stored;
    } catch (_) {
      return null;
    } finally {
      try {
        await dst?.dispose();
      } catch (_) {}
      try {
        await src?.dispose();
      } catch (_) {}
      if (openPath != null) {
        try {
          await File(openPath).delete();
        } catch (_) {}
      }
      busy.remove(id);
      changed.value++;
    }
  }
}

// ---------- বইয়ের ওপরে ট্র্যাক বার ----------
class BookAudioBar extends StatefulWidget {
  final BookAudioPack pack;
  final int initialTrack;
  const BookAudioBar(
      {super.key, required this.pack, this.initialTrack = 0});
  @override
  State<BookAudioBar> createState() => _BookAudioBarState();
}

class _BookAudioBarState extends State<BookAudioBar> {
  final AudioPlayer _player = AudioPlayer();
  late int track = widget.initialTrack;
  bool playing = false;
  bool busy = false;
  Duration pos = Duration.zero;
  Duration dur = Duration.zero;
  StreamSubscription? _s1, _s2, _s3;

  @override
  void initState() {
    super.initState();
    _s1 = _player.onPositionChanged.listen((d) {
      if (mounted) setState(() => pos = d);
    });
    _s2 = _player.onDurationChanged.listen((d) {
      if (mounted) setState(() => dur = d);
    });
    _s3 = _player.onPlayerComplete.listen((_) {
      if (track + 1 < widget.pack.count) {
        _play(track + 1);
      } else if (mounted) {
        setState(() => playing = false);
      }
    });
    BookAudioFiles.changed.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    BookAudioFiles.changed.removeListener(_refresh);
    _s1?.cancel();
    _s2?.cancel();
    _s3?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _play(int t) async {
    if (t < 0 || t >= widget.pack.count) return;
    setState(() {
      track = t;
      busy = true;
    });
    var f = await BookAudioFiles.trackFile(widget.pack, t);
    if (f == null) {
      final chapterRef = widget.pack.chapterAudioByTrack[t];
      final range = widget.pack.chapterAudioRangeByTrack[t];
      final ok = range != null
          ? await BookAudioFiles.downloadChapter(
              widget.pack,
              BookChapterInfo(0, '', 0, [t], '', '', '', '',
                  0, range[1], -1, range[0]))
          : chapterRef != null && chapterRef.isNotEmpty
              ? await BookAudioFiles.downloadChapterRef(
                  widget.pack, chapterRef, t)
              : await BookAudioFiles.download(widget.pack);
      if (!ok) {
        if (mounted) {
          setState(() => busy = false);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content:
                  Text('অডিও ডাউনলোড হয়নি। ইন্টারনেট দেখে আবার চেষ্টা করুন।')));
        }
        return;
      }
      f = await BookAudioFiles.trackFile(widget.pack, t);
    }
    if (f == null) {
      if (mounted) setState(() => busy = false);
      return;
    }
    try {
      await _player.play(DeviceFileSource(f.path));
      if (mounted) {
        setState(() {
          playing = true;
          busy = false;
          pos = Duration.zero;
        });
      }
    } catch (_) {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dl = BookAudioFiles.progress[widget.pack.id];
    return Material(
      color: cardBg(context),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Material(
              color: const Color(0xFFEC4A7A),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: busy
                    ? null
                    : () async {
                        if (playing) {
                          await _player.pause();
                          setState(() => playing = false);
                        } else if (dur > Duration.zero &&
                            pos > Duration.zero) {
                          await _player.resume();
                          setState(() => playing = true);
                        } else {
                          _play(track);
                        }
                      },
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: Colors.white))
                      : Icon(playing ? Icons.pause : Icons.play_arrow,
                          size: 24, color: Colors.white),
                ),
              ),
            ),
            Expanded(
              child: Slider(
                value: dur.inSeconds == 0
                    ? 0
                    : pos.inSeconds.clamp(0, dur.inSeconds).toDouble(),
                max: dur.inSeconds == 0 ? 1 : dur.inSeconds.toDouble(),
                onChanged: (v) =>
                    _player.seek(Duration(seconds: v.toInt())),
              ),
            ),
            DropdownButton<int>(
              value: track,
              underline: const SizedBox.shrink(),
              items: [
                for (var i = 0; i < widget.pack.count; i++)
                  DropdownMenuItem(
                      value: i,
                      child: Text(
                          'Track${i.toString().padLeft(2, '0')}')),
              ],
              onChanged: (v) {
                if (v != null) _play(v);
              },
            ),
          ]),
          if (dl != null)
            Row(children: [
              Expanded(child: LinearProgressIndicator(value: dl > 0 ? dl : null)),
              const SizedBox(width: 8),
              Text('অডিও ডাউনলোড ${(dl * 100).toStringAsFixed(0)}%',
                  style: const TextStyle(fontSize: 12)),
            ]),
        ]),
      ),
    );
  }
}

// ---------- অধ্যায় তালিকার পেজ (KIIP সেন্টার থেকে) ----------
class BookChapterPage extends StatefulWidget {
  final String title;
  final String bookKey;
  final Future<String?> Function() ensurePdf;
  const BookChapterPage(
      {super.key,
      required this.title,
      required this.bookKey,
      required this.ensurePdf});
  @override
  State<BookChapterPage> createState() => _BookChapterPageState();
}

class _BookChapterPageState extends State<BookChapterPage> {
  BookTrackInfo? info;
  bool loading = true;
  bool audioHave = false;
  Set<int> chapterAudioHave = {};
  Map<int, String> chapterFiles = {};
  bool bookBusy = false;

  @override
  void initState() {
    super.initState();
    BookAudioFiles.changed.addListener(_refresh);
    ChapterDownloads.changed.addListener(_refresh);
    _load();
  }

  @override
  void dispose() {
    BookAudioFiles.changed.removeListener(_refresh);
    ChapterDownloads.changed.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() async {
    final pack = info?.pack;
    if (pack != null) {
      audioHave = await BookAudioFiles.downloaded(pack);
      chapterAudioHave = {
        for (final c in info?.chapters ?? const <BookChapterInfo>[])
          if (await BookAudioFiles.chapterDownloaded(pack, c.tracks)) c.no
      };
    }
    chapterFiles = await ChapterDownloads.forBook(widget.bookKey);
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    info = await BookTracks.forBook(key: widget.bookKey);
    final pack = info?.pack;
    if (pack != null) {
      audioHave = await BookAudioFiles.downloaded(pack);
      chapterAudioHave = {
        for (final c in info?.chapters ?? const <BookChapterInfo>[])
          if (await BookAudioFiles.chapterDownloaded(pack, c.tracks)) c.no
      };
    }
    chapterFiles = await ChapterDownloads.forBook(widget.bookKey);
    if (mounted) setState(() => loading = false);
  }

  void _snack(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  // অধ্যায়ের আলাদা PDF: split থাকলে শুধু সেটা; না থাকলে পুরো বই
  // (একবার) নামিয়ে ওই অধ্যায়ের পেজ আলাদা সেভ — আগেই জানিয়ে নেওয়া হয়।
  Future<void> _downloadChapter(BookChapterInfo c) async {
    if (chapterFiles.containsKey(c.no)) {
      _snack('এই অধ্যায় আগেই ডাউনলোড করা আছে');
      return;
    }
    if ((info?.bundle.isNotEmpty ?? false) &&
        c.pdfOffset >= 0 &&
        c.pdfSize > 0) {
      final got = await ChapterDownloads.downloadRange(
          widget.bookKey, c.no, info!.bundle, c.pdfOffset, c.pdfSize);
      _refresh();
      _snack(got != null
          ? 'অধ্যায় ${c.no} ডাউনলোড হয়েছে'
          : 'ডাউনলোড হয়নি। ইন্টারনেট দেখুন।');
      return;
    }
    if (c.pdf.isNotEmpty) {
      final got =
          await ChapterDownloads.downloadSplit(widget.bookKey, c.no, c.pdf);
      _refresh();
      _snack(got != null
          ? 'অধ্যায় ${c.no} ডাউনলোড হয়েছে'
          : 'ডাউনলোড হয়নি। ইন্টারনেট দেখুন।');
      return;
    }
    if (c.page < 1) {
      _snack('এই অধ্যায়ের পৃষ্ঠা জানা নেই, আলাদা করা যাবে না। পুরো বই পড়ুন।');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('অধ্যায় ডাউনলোড'),
        content: const Text(
            'সার্ভারে অধ্যায়ের আলাদা ফাইল নেই। প্রথমবার পুরো বইটা একবার ডাউনলোড হবে, তারপর এই অধ্যায়ের পেজ আলাদা করে সেভ থাকবে। পরের অধ্যায়ে আর পুরো বই নামাতে হবে না।'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('ডাউনলোড করুন')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => bookBusy = true);
    final path = await widget.ensurePdf();
    if (!mounted) return;
    setState(() => bookBusy = false);
    if (path == null) {
      _snack('বই ডাউনলোড হয়নি। ইন্টারনেট দেখুন।');
      return;
    }
    final chapters = info?.chapters ?? const <BookChapterInfo>[];
    final idx = chapters.indexWhere((e) => e.no == c.no);
    final end = (idx >= 0 && idx + 1 < chapters.length)
        ? chapters[idx + 1].page - 1
        : 0;
    final got = await ChapterDownloads.extract(
        widget.bookKey, c.no, path, c.page, end);
    _refresh();
    _snack(got != null
        ? 'অধ্যায় ${c.no} আলাদা সেভ হয়েছে'
        : 'অধ্যায় আলাদা করা যায়নি। পুরো বই থেকে পড়ুন।');
  }

  Future<void> _downloadAudio() async {
    final pack = info?.pack;
    if (pack == null || audioHave) return;
    final ok = await BookAudioFiles.download(pack);
    if (!mounted) return;
    setState(() => audioHave = ok);
    _snack(ok ? 'পুরো বইয়ের অডিও ডাউনলোড হয়েছে' : 'অডিও ডাউনলোড হয়নি। ইন্টারনেট দেখুন।');
  }

  Future<void> _openChapter(BookChapterInfo? c) async {
    // অধ্যায় আলাদা সেভ থাকলে পুরো বই না খুলে ওই অংশই খোলে
    final saved = c == null ? null : chapterFiles[c.no];
    if (saved != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfReaderPage(
            title: '${c!.no}과 ${c.title}',
            path: saved,
            startPage: 1,
            audioPack: info?.pack,
            initialTrack: c.tracks.isNotEmpty ? c.tracks.first : 0,
          ),
        ),
      );
      return;
    }
    final path = await widget.ensurePdf();
    if (!mounted) return;
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('বই ডাউনলোড হয়নি। ইন্টারনেট দেখে আবার চেষ্টা করুন।')));
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfReaderPage(
          title: c == null ? widget.title : '${c.no}과 ${c.title}',
          path: path,
          startPage: (c?.page ?? 0) < 1 ? 1 : c!.page,
          audioPack: info?.pack,
          initialTrack:
              (c != null && c.tracks.isNotEmpty) ? c.tracks.first : 0,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chapters = info?.chapters ?? const <BookChapterInfo>[];
    final pack = info?.pack;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.menu_book),
            tooltip: 'পুরো বই পড়ুন',
            onPressed: () => _openChapter(null),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : chapters.isEmpty
              ? Center(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.menu_book),
                    label: const Text('পড়া শুরু করুন'),
                    onPressed: () => _openChapter(null),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                  itemCount: chapters.length + 1,
                  itemBuilder: (_, i) {
                    if (i == 0) {
                      final dlAudio =
                          pack == null ? null : BookAudioFiles.progress[pack.id];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(children: [
                          Expanded(
                            child: FilledButton.icon(
                              icon: bookBusy
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2))
                                  : const Icon(Icons.menu_book, size: 18),
                              label: const Text('পুরো বই',
                                  style: TextStyle(fontSize: 13)),
                              onPressed:
                                  bookBusy ? null : () => _openChapter(null),
                            ),
                          ),
                          if (pack != null) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: dlAudio != null
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2))
                                    : Icon(
                                        audioHave
                                            ? Icons.download_done
                                            : Icons.headphones,
                                        size: 18),
                                label: Text(
                                    audioHave
                                        ? 'পুরো অডিও আছে'
                                        : 'পুরো অডিও ডাউনলোড',
                                    style: const TextStyle(fontSize: 13)),
                                onPressed: audioHave || dlAudio != null
                                    ? null
                                    : _downloadAudio,
                              ),
                            ),
                          ],
                        ]),
                      );
                    }
                    final c = chapters[i - 1];
                    final dl = pack == null
                        ? null
                        : BookAudioFiles.progress['${pack.id}_ch${c.no}'];
                    final hasAudio = pack != null && c.tracks.isNotEmpty;
                    final chapterAudioSaved =
                        chapterAudioHave.contains(c.no);
                    final sub = [
                      if (c.pron.isNotEmpty) c.pron,
                      if (c.bn.isNotEmpty) c.bn,
                      if (c.page > 0) 'পৃষ্ঠা ${c.page}',
                      if (c.tracks.isNotEmpty)
                        '🎧 ${c.tracks.length}টি ট্র্যাক',
                    ].join(' • ');
                    final chSaved = chapterFiles.containsKey(c.no);
                    final chBusy = ChapterDownloads.busy
                        .contains('${widget.bookKey}_${c.no}');
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _openChapter(c),
                          child: Container(
                            decoration: cardDeco(context, 12),
                            padding:
                                const EdgeInsets.fromLTRB(12, 8, 8, 8),
                            child: Row(children: [
                              SizedBox(
                                width: 34,
                                child: Text('${c.no}.',
                                    maxLines: 1,
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold)),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(c.title,
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600)),
                                    if (sub.isNotEmpty)
                                      Text(sub,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: softText(context))),
                                  ],
                                ),
                              ),
                              // অধ্যায়ের আলাদা PDF ডাউনলোড (ছোট বাটন)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                    minWidth: 36, minHeight: 36),
                                tooltip: chSaved
                                    ? 'অধ্যায় ডাউনলোড করা আছে'
                                    : 'শুধু এই অধ্যায় ডাউনলোড',
                                icon: chBusy
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2))
                                    : Icon(
                                        chSaved
                                            ? Icons.download_done
                                            : Icons.download_for_offline_outlined,
                                        size: 21,
                                        color: chSaved
                                            ? const Color(0xFF2F9E5F)
                                            : null),
                                onPressed: chBusy
                                    ? null
                                    : () => _downloadChapter(c),
                              ),
                              if (hasAudio)
                                Material(
                                  color: chapterAudioSaved
                                      ? const Color(0xFF2F9E5F)
                                      : (isDark(context)
                                          ? Colors.white
                                          : const Color(0xFF222222)),
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: chapterAudioSaved || dl != null
                                        ? null
                                        : () async {
                                            // শুধু এই অধ্যায়ের অডিও নামবে
                                            // (bundle Range / অধ্যায় zip);
                                            // পুরো অডিও প্যাক কখনো নয়।
                                            final ok = await BookAudioFiles
                                                .downloadChapter(pack, c);
                                            _refresh();
                                            if (!mounted) return;
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(SnackBar(
                                                    content: Text(ok
                                                        ? 'এই অধ্যায়ের অডিও ডাউনলোড হয়েছে'
                                                        : 'অডিও ডাউনলোড হয়নি। ইন্টারনেট দেখুন।')));
                                          },
                                    child: SizedBox(
                                      width: 34,
                                      height: 34,
                                      child: dl != null
                                          ? Padding(
                                              padding:
                                                  const EdgeInsets.all(8),
                                              child:
                                                  CircularProgressIndicator(
                                                      strokeWidth: 2.5,
                                                      value: dl > 0
                                                          ? dl
                                                          : null,
                                                      color: isDark(context)
                                                          ? Colors.black
                                                          : Colors.white),
                                            )
                                          : Icon(
                                              chapterAudioSaved
                                                  ? Icons.download_done
                                                  : Icons.headphones,
                                              size: 18,
                                              color: chapterAudioSaved
                                                  ? Colors.white
                                                  : (isDark(context)
                                                      ? Colors.black
                                                      : Colors.white)),
                                    ),
                                  ),
                                ),
                            ]),
                          ),
                        ),
                      ),
                    );
                  },
                )
    );
  }
}
