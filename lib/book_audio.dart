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
  const BookChapterInfo(this.no, this.title, this.page, this.tracks,
      [this.bn = '']);
}

class BookAudioPack {
  final String id;
  final String zipUrl;
  final int size;
  final String prefix; // ট্র্যাক ফাইলের নামের শুরু, যেমন track / basic_
  final int count; // মোট ট্র্যাক (0 থেকে count-1)
  const BookAudioPack(
      {required this.id,
      required this.zipUrl,
      this.size = 0,
      this.prefix = 'track',
      this.count = 0});
  String fileName(int track) =>
      '$prefix${track.toString().padLeft(2, '0')}.mp3';
}

class BookTrackInfo {
  final String key;
  final BookAudioPack? pack;
  final List<BookChapterInfo> chapters;
  const BookTrackInfo(this.key, this.pack, this.chapters);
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
                  if (bn.isEmpty) bn = '$v'.trim();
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
              ));
            }
          }
        }
        return BookTrackInfo('${e['key'] ?? ''}', pack, chapters);
      }
    }
    return null;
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
      final ok = await BookAudioFiles.download(widget.pack);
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

  @override
  void initState() {
    super.initState();
    BookAudioFiles.changed.addListener(_refresh);
    _load();
  }

  @override
  void dispose() {
    BookAudioFiles.changed.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() async {
    final pack = info?.pack;
    if (pack != null) audioHave = await BookAudioFiles.downloaded(pack);
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    info = await BookTracks.forBook(key: widget.bookKey);
    final pack = info?.pack;
    if (pack != null) audioHave = await BookAudioFiles.downloaded(pack);
    if (mounted) setState(() => loading = false);
  }

  Future<void> _openChapter(BookChapterInfo? c) async {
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
                  itemCount: chapters.length,
                  itemBuilder: (_, i) {
                    final c = chapters[i];
                    final dl = pack == null
                        ? null
                        : BookAudioFiles.progress[pack.id];
                    final hasAudio = pack != null && c.tracks.isNotEmpty;
                    final sub = [
                      if (c.bn.isNotEmpty) c.bn,
                      if (c.page > 0) 'পৃষ্ঠা ${c.page}',
                      if (c.tracks.isNotEmpty)
                        '🎧 ${c.tracks.length}টি ট্র্যাক',
                    ].join(' • ');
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
                                          maxLines: 1,
                                          softWrap: false,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: softText(context))),
                                  ],
                                ),
                              ),
                              if (hasAudio)
                                Material(
                                  color: audioHave
                                      ? const Color(0xFF2F9E5F)
                                      : (isDark(context)
                                          ? Colors.white
                                          : const Color(0xFF222222)),
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: audioHave || dl != null
                                        ? null
                                        : () async {
                                            final ok =
                                                await BookAudioFiles.download(
                                                    pack);
                                            if (!mounted) return;
                                            setState(() => audioHave = ok);
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(SnackBar(
                                                    content: Text(ok
                                                        ? 'অডিও ডাউনলোড হয়েছে'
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
                                              audioHave
                                                  ? Icons.download_done
                                                  : Icons.download,
                                              size: 18,
                                              color: audioHave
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
