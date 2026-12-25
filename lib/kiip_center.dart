// KIIP Learning Center — লাইব্রেরির ভিতরের আলাদা মডিউল।
// বই/অডিওর তালিকা সার্ভারের data/kiip.json থেকে আসে; না পেলে নিচের
// অফিসিয়াল ই-বুক তালিকাই দেখা যায়। পাইরেটেড PDF এখানে দেওয়া হয় না —
// ডাউনলোড শুধু সার্ভার ক্যাটালগে বৈধ downloadUrl থাকলেই চলবে, অথবা
// ব্যবহারকারী নিজের ফোন থেকে নিজের ফাইল যোগ করতে পারবেন।
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'covers.dart';
import 'reader.dart';
import 'resume.dart';
import 'style.dart';

const String kKiipOfficialUrl =
    'https://klp.korean.go.kr/kcenter/teaching/dmstc/settler.do';
const String kKiipCatalogUrl =
    'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/kiip.json';

class KiipRes {
  final String id;
  final int level; // 0..4
  final String type; // textbook | workbook | audio
  final String titleKo;
  final String titleBn;
  final String cover;
  final String officialUrl;
  final String downloadUrl;
  final int size;
  final String format; // pdf | zip | mp3
  final String localPath;
  KiipRes({
    required this.id,
    required this.level,
    required this.type,
    required this.titleKo,
    required this.titleBn,
    this.cover = '',
    this.officialUrl = kKiipOfficialUrl,
    this.downloadUrl = '',
    this.size = 0,
    this.format = '',
    this.localPath = '',
  });
  factory KiipRes.fromJson(Map e) => KiipRes(
        id: '${e['id'] ?? ''}',
        level: int.tryParse('${e['level']}') ?? 0,
        type: '${e['type'] ?? 'textbook'}',
        titleKo: '${e['titleKo'] ?? e['title'] ?? ''}',
        titleBn: '${e['titleBn'] ?? ''}',
        cover: '${e['cover'] ?? ''}',
        officialUrl: '${e['officialUrl'] ?? kKiipOfficialUrl}',
        downloadUrl: '${e['downloadUrl'] ?? ''}',
        size: int.tryParse('${e['size']}') ?? 0,
        format: '${e['format'] ?? ''}',
      );
  String get ext => format.isNotEmpty ? format : (type == 'audio' ? 'mp3' : 'pdf');
  bool get isZip => format == 'zip';
}

const List<List<String>> _levels = [
  ['Level 0', 'বেসিক (기초)', 'হাঙ্গুল ও একদম শুরুর কোরিয়ান'],
  ['Level 1', '초급 1', 'প্রাথমিক ১'],
  ['Level 2', '초급 2', 'প্রাথমিক ২'],
  ['Level 3', '중급 1', 'মাধ্যমিক ১'],
  ['Level 4', '중급 2', 'মাধ্যমিক ২'],
];

String _cover(String id) =>
    'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/kiip-covers/$id.jpg.b64';

List<KiipRes> _builtin() => [
      KiipRes(id: 'kiip-level-0', level: 0, type: 'textbook', titleKo: '한국어와 한국문화 기초편', titleBn: 'KIIP Level 0 মূল বই', cover: _cover('kiip-level-0')),
      KiipRes(id: 'kiip-level-1', level: 1, type: 'textbook', titleKo: '한국어와 한국문화 초급 1', titleBn: 'KIIP Level 1 মূল বই', cover: _cover('kiip-level-1')),
      KiipRes(id: 'kiip-level-2', level: 2, type: 'textbook', titleKo: '한국어와 한국문화 초급 2', titleBn: 'KIIP Level 2 মূল বই', cover: _cover('kiip-level-2')),
      KiipRes(id: 'kiip-level-3', level: 3, type: 'textbook', titleKo: '한국어와 한국문화 중급 1', titleBn: 'KIIP Level 3 মূল বই', cover: _cover('kiip-level-3')),
      KiipRes(id: 'kiip-level-4', level: 4, type: 'textbook', titleKo: '한국어와 한국문화 중급 2', titleBn: 'KIIP Level 4 মূল বই', cover: _cover('kiip-level-4')),
      KiipRes(id: 'kiip-workbook-1', level: 1, type: 'workbook', titleKo: '한국어와 한국문화 초급 1 익힘책', titleBn: 'KIIP Level 1 ওয়ার্কবুক', cover: _cover('kiip-workbook-1')),
      KiipRes(id: 'kiip-workbook-2', level: 2, type: 'workbook', titleKo: '한국어와 한국문화 초급 2 익힘책', titleBn: 'KIIP Level 2 ওয়ার্কবুক', cover: _cover('kiip-workbook-2')),
      KiipRes(id: 'kiip-workbook-3', level: 3, type: 'workbook', titleKo: '한국어와 한국문화 중급 1 익힘책', titleBn: 'KIIP Level 3 ওয়ার্কবুক', cover: _cover('kiip-workbook-3')),
      KiipRes(id: 'kiip-workbook-4', level: 4, type: 'workbook', titleKo: '한국어와 한국문화 중급 2 익힘책', titleBn: 'KIIP Level 4 ওয়ার্কবুক', cover: _cover('kiip-workbook-4')),
    ];

// ---------- ডাউনলোড ও স্থানীয় ফাইল ----------
class KiipFiles {
  static Future<Directory> dir() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory(p.join(base.path, 'kiip'));
    await d.create(recursive: true);
    return d;
  }

  static Future<File> fileFor(KiipRes r) async =>
      File(p.join((await dir()).path, '${r.id}.${r.ext}'));

  static Future<Directory> audioDir(KiipRes r) async {
    final d = Directory(p.join((await dir()).path, r.id));
    await d.create(recursive: true);
    return d;
  }

  static Future<List<File>> tracks(KiipRes r) async {
    final d = Directory(p.join((await dir()).path, r.id));
    if (!await d.exists()) return [];
    final files = <File>[];
    await for (final e in d.list()) {
      if (e is File && RegExp(r'\.(mp3|m4a|wav)$', caseSensitive: false).hasMatch(e.path)) {
        files.add(e);
      }
    }
    files.sort((a, b) => a.path.compareTo(b.path));
    return files;
  }

  static Future<bool> extractZip(KiipRes r, File zip) async {
    try {
      final out = await audioDir(r);
      final input = InputFileStream(zip.path);
      final archive = ZipDecoder().decodeStream(input);
      var count = 0;
      for (final entry in archive) {
        if (!entry.isFile) continue;
        final name = p.basename(entry.name);
        if (!RegExp(r'\.(mp3|m4a|wav)$', caseSensitive: false).hasMatch(name)) continue;
        final dest = File(p.join(out.path, name));
        final output = OutputFileStream(dest.path);
        entry.writeContent(output);
        await output.close();
        count++;
      }
      await input.close();
      if (count > 0) {
        try { await zip.delete(); } catch (_) {}
      }
      return count > 0;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> downloaded(KiipRes r) async {
    if (r.localPath.isNotEmpty) return File(r.localPath).exists();
    if (r.isZip) return (await tracks(r)).isNotEmpty;
    final f = await fileFor(r);
    return await f.exists() && await f.length() > 1024;
  }
}

class _Dl {
  final KiipRes res;
  double progress = 0;
  bool cancelled = false;
  http.Client? client;
  _Dl(this.res);
}

class KiipDownloadManager {
  static final Map<String, _Dl> active = {};
  static final ValueNotifier<int> changed = ValueNotifier(0);

  static Future<bool> download(KiipRes r) async {
    if (r.downloadUrl.isEmpty || active.containsKey(r.id)) return false;
    final dl = _Dl(r);
    active[r.id] = dl;
    changed.value++;
    final client = http.Client();
    dl.client = client;
    try {
      final req = http.Request('GET', Uri.parse(r.downloadUrl));
      final res = await client.send(req).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final total = res.contentLength ?? r.size;
      final dest = await KiipFiles.fileFor(r);
      final part = File('${dest.path}.part');
      final sink = part.openWrite();
      var got = 0;
      await for (final chunk in res.stream) {
        if (dl.cancelled) break;
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) {
          dl.progress = got / total;
          changed.value++;
        }
      }
      await sink.close();
      if (dl.cancelled) {
        try { await part.delete(); } catch (_) {}
        return false;
      }
      if (await dest.exists()) await dest.delete();
      await part.rename(dest.path);
      if (r.isZip) return await KiipFiles.extractZip(r, dest);
      return true;
    } catch (_) {
      return false;
    } finally {
      client.close();
      active.remove(r.id);
      changed.value++;
    }
  }

  static void cancel(String id) {
    final dl = active[id];
    if (dl != null) {
      dl.cancelled = true;
      dl.client?.close();
    }
  }

  static Future<void> delete(KiipRes r) async {
    final f = await KiipFiles.fileFor(r);
    try { if (await f.exists()) await f.delete(); } catch (_) {}
    try {
      final d = Directory(p.join((await KiipFiles.dir()).path, r.id));
      if (await d.exists()) await d.delete(recursive: true);
    } catch (_) {}
    changed.value++;
  }
}

// ---------- ক্যাটালগ ----------
class KiipCatalog {
  static List<KiipRes> resources = _builtin();
  static List<Map> translations = [];

  static Future<void> sync() async {
    try {
      final r = await http
          .get(Uri.parse('$kKiipCatalogUrl?t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return;
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      if (d is! Map) return;
      final list = d['resources'];
      if (list is List && list.isNotEmpty) {
        final parsed = [
          for (final e in list)
            if (e is Map && '${e['id'] ?? ''}'.isNotEmpty) KiipRes.fromJson(e)
        ];
        if (parsed.isNotEmpty) resources = parsed;
      }
      final tr = d['translations'];
      if (tr is List) translations = [for (final e in tr) if (e is Map) e];
    } catch (_) {}
  }

  static List<KiipRes> of(int level, String type) =>
      resources.where((r) => r.level == level && r.type == type).toList();
}

// ---------- মূল পেজ: লেভেল তালিকা ----------
class KiipCenterPage extends StatefulWidget {
  const KiipCenterPage({super.key});
  @override
  State<KiipCenterPage> createState() => _KiipCenterPageState();
}

class _KiipCenterPageState extends State<KiipCenterPage> {
  bool loading = true;
  @override
  void initState() {
    super.initState();
    KiipCatalog.sync().then((_) {
      if (mounted) setState(() => loading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('KIIP Learning Center')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
        children: [
          const Text('কোরিয়ান ভাষা শিখুন ধাপে ধাপে',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('KIIP (사회통합프로그램) Level 0–4 — মূল বই, ওয়ার্কবুক ও অডিও।',
              style: TextStyle(fontSize: 13.5, color: softText(context))),
          if (loading) const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < 5; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => KiipLevelPage(level: i))),
                  child: Container(
                    decoration: cardDeco(context, 18),
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      CircleAvatar(
                        radius: 24,
                        child: Text('$i',
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${_levels[i][0]} — ${_levels[i][1]}',
                                style: const TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.w700)),
                            Text(_levels[i][2],
                                style: TextStyle(
                                    fontSize: 13, color: softText(context))),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ]),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: cardDeco(context, 18),
            child: const Text(
                'বইগুলো কোরিয়ার সরকারি অফিসিয়াল ই-বুক পেজে আছে — পড়তে ফ্রি অ্যাকাউন্টে সাইন-ইন লাগতে পারে। নিজের কাছে বই/অডিওর ফাইল থাকলে লেভেলের ভিতরে “নিজের ফাইল যোগ” দিয়ে অ্যাপেই পড়া/শোনা যাবে।'),
          ),
        ],
      ),
    );
  }
}

// ---------- লেভেল ড্যাশবোর্ড ----------
class KiipLevelPage extends StatefulWidget {
  final int level;
  const KiipLevelPage({super.key, required this.level});
  @override
  State<KiipLevelPage> createState() => _KiipLevelPageState();
}

class _KiipLevelPageState extends State<KiipLevelPage> {
  final Map<String, bool> _dl = {};
  final Map<String, bool> _done = {};
  final Set<String> _failed = {};
  int _storageBytes = 0;

  @override
  void initState() {
    super.initState();
    KiipDownloadManager.changed.addListener(_refresh);
    _refresh();
  }

  @override
  void dispose() {
    KiipDownloadManager.changed.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    var bytes = 0;
    for (final r in KiipCatalog.resources.where((e) => e.level == widget.level)) {
      _dl[r.id] = await KiipFiles.downloaded(r);
      _done[r.id] = (await Resume.getInt('kiip_done_${r.id}')) == 1;
      if (_dl[r.id] == true) {
        try { bytes += await (await KiipFiles.fileFor(r)).length(); } catch (_) {}
      }
    }
    _storageBytes = bytes;
    if (mounted) setState(() {});
  }

  Future<void> _open(KiipRes r) async {
    final f = await KiipFiles.fileFor(r);
    if (await KiipFiles.downloaded(r)) {
      if (r.type == 'audio') {
        if (!mounted) return;
        await Navigator.push(context,
            MaterialPageRoute(builder: (_) => KiipAudioPage(level: widget.level)));
      } else {
        if (!mounted) return;
        await Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => PdfReaderPage(title: r.titleBn, path: f.path)));
      }
      _refresh();
      return;
    }
    // ডাউনলোড করা নেই: অফিসিয়াল পেজ / নিজের ফাইল যোগের সুযোগ
    if (!mounted) return;
    final act = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(r.titleBn),
        content: const Text(
            'এই বইটি অফিসিয়াল ই-বুক পেজে পড়া যাবে (সাইন-ইন লাগতে পারে)। নিজের কাছে PDF/অডিও ফাইল থাকলে অ্যাপে যোগ করে অফলাইনে পড়া/শোনা যাবে।'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('বন্ধ')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'own'),
              child: const Text('নিজের ফাইল যোগ')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, 'official'),
              child: const Text('অফিসিয়াল পেজ')),
        ],
      ),
    );
    if (act == 'official') {
      try {
        await launchUrl(Uri.parse(r.officialUrl),
            mode: LaunchMode.externalApplication);
      } catch (_) {}
    } else if (act == 'own') {
      await _pickOwn(r);
    }
  }

  Future<void> _pickOwn(KiipRes r) async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: r.type == 'audio' ? ['mp3', 'm4a', 'wav', 'zip'] : ['pdf'],
      );
      if (files.isEmpty) return;
      final pickedName = files.first.name.toLowerCase();
      final dest = pickedName.endsWith('.zip')
          ? File(p.join((await KiipFiles.dir()).path, '${r.id}.zip'))
          : await KiipFiles.fileFor(r);
      final sink = dest.openWrite();
      await sink.addStream(files.first.readAsByteStream());
      await sink.close();
      if (pickedName.endsWith('.zip')) {
        await KiipFiles.extractZip(
            KiipRes(id: r.id, level: r.level, type: r.type, titleKo: r.titleKo, titleBn: r.titleBn, format: 'zip'),
            dest);
      }
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('ফাইল যোগ হয়েছে ✅ এখন চাপলেই খুলবে।')));
      }
    } catch (_) {}
  }

  Widget _card(KiipRes r) {
    final dl = KiipDownloadManager.active[r.id];
    final have = _dl[r.id] == true;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: cardDeco(context, 18),
        padding: const EdgeInsets.all(12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 64,
              height: 86,
              child: r.cover.isEmpty
                  ? const ColoredBox(
                      color: Color(0xFF3D5A80),
                      child: Icon(Icons.menu_book, color: Colors.white))
                  : BookCoverImage(
                      thumb: r.cover,
                      colors: const [Color(0xFF1B2F4A), Color(0xFF3D5A80)]),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.titleBn,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text(r.titleKo,
                  style: TextStyle(fontSize: 13.5, color: softText(context))),
              const SizedBox(height: 4),
              Text(
                  have
                      ? '✅ ফোনে আছে — অফলাইনে চলবে'
                      : (r.downloadUrl.isNotEmpty
                          ? 'ডাউনলোড করা যাবে'
                          : 'অফিসিয়াল ই-বুক (সাইন-ইন লাগতে পারে)'),
                  style: const TextStyle(fontSize: 12.5)),
              Text('Level ${r.level}${r.size > 0 ? ' • ${(r.size / 1048576).toStringAsFixed(1)} MB' : ''}',
                  style: TextStyle(fontSize: 12, color: softText(context))),
              if (dl != null) ...[
                const SizedBox(height: 6),
                LinearProgressIndicator(value: dl.progress > 0 ? dl.progress : null),
                Text('ডাউনলোড হচ্ছে ${(dl.progress * 100).toStringAsFixed(0)}%'),
              ],
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                FilledButton.icon(
                  onPressed: () => _open(r),
                  icon: Icon(r.type == 'audio' ? Icons.play_arrow : Icons.menu_book, size: 18),
                  label: Text(r.type == 'audio' ? 'শুনুন' : 'পড়ুন'),
                ),
                if (!have && r.downloadUrl.isNotEmpty && dl == null)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await KiipDownloadManager.download(r);
                      if (ok) { _failed.remove(r.id); } else { _failed.add(r.id); }
                      if (mounted && !ok) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                            content: Text('ডাউনলোড হয়নি। ইন্টারনেট দেখে আবার চেষ্টা করুন।')));
                      }
                      _refresh();
                    },
                    icon: const Icon(Icons.download, size: 18),
                    label: Text(_failed.contains(r.id) ? 'আবার চেষ্টা' : 'ডাউনলোড'),
                  ),
                if (dl != null)
                  OutlinedButton(
                    onPressed: () => KiipDownloadManager.cancel(r.id),
                    child: const Text('বাতিল'),
                  ),
                if (have)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final yes = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('ফাইল মুছবেন?'),
                          content: Text('${r.titleBn} ফোন থেকে মুছে যাবে।'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('না')),
                            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('মুছুন')),
                          ],
                        ),
                      );
                      if (yes == true) {
                        await KiipDownloadManager.delete(r);
                        _refresh();
                      }
                    },
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('মুছুন'),
                  ),
                FilterChip(
                  label: const Text('শেষ করেছি'),
                  selected: _done[r.id] == true,
                  onSelected: (v) async {
                    await Resume.setInt('kiip_done_${r.id}', v ? 1 : 0);
                    _refresh();
                  },
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _section(String title, String type) {
    final items = KiipCatalog.of(widget.level, type);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
        child: Text(title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      ),
      if (items.isEmpty)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: cardDeco(context, 18),
          child: Text(type == 'audio'
              ? 'এই লেভেলের অডিও এখনো যোগ হয়নি। যোগ হলেই এখানে আসবে।'
              : 'এই লেভেলে এই ধরনের বই নেই।'),
        )
      else
        for (final r in items) _card(r),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final lv = _levels[widget.level];
    final trs = KiipCatalog.translations
        .where((e) => int.tryParse('${e['level']}') == widget.level)
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text('${lv[0]} — ${lv[1]}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Builder(builder: (context) {
            final all = KiipCatalog.resources.where((e) => e.level == widget.level).toList();
            final doneCount = all.where((e) => _done[e.id] == true).length;
            final downloadable = all.where((e) => e.downloadUrl.isNotEmpty && _dl[e.id] != true).toList();
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: cardDeco(context, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('প্রোগ্রেস: $doneCount/${all.length} শেষ${all.isEmpty ? '' : ' (${(doneCount * 100 / all.length).toStringAsFixed(0)}%)'}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('ফোনে জায়গা নিয়েছে: ${(_storageBytes / 1048576).toStringAsFixed(1)} MB',
                    style: TextStyle(fontSize: 13, color: softText(context))),
                if (downloadable.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      for (final r in downloadable) {
                        await KiipDownloadManager.download(r);
                      }
                      _refresh();
                    },
                    icon: const Icon(Icons.download, size: 18),
                    label: Text('এই লেভেলের সব ডাউনলোড (${downloadable.length})'),
                  ),
                ],
              ]),
            );
          }),
          _section('📖 মূল বই (Textbook)', 'textbook'),
          _section('✏️ ওয়ার্কবুক (Workbook)', 'workbook'),
          _section('🎧 অডিও লেসন (Audio)', 'audio'),
          if (KiipCatalog.of(widget.level, 'audio').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: FilledButton.icon(
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(
                        builder: (_) => KiipAudioPage(level: widget.level))),
                icon: const Icon(Icons.headphones),
                label: const Text('অডিও প্লেয়ার খুলুন'),
              ),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(0, 20, 0, 8),
            child: Text('🇧🇩 বাংলা অর্থ ও উচ্চারণ',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          ),
          if (trs.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: cardDeco(context, 18),
              child: const Text(
                  'এই লেভেলের বাংলা অর্থ/উচ্চারণ অধ্যায় ধরে ধরে যোগ করা হবে। যোগ হলেই সার্ভার থেকে নিজে থেকে আসবে।'),
            )
          else
            for (final e in trs)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: cardDeco(context, 16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${e['ko'] ?? ''}',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600)),
                      if ('${e['bn'] ?? ''}'.isNotEmpty)
                        Text('বাংলা অর্থ: ${e['bn']}'),
                      if ('${e['pron'] ?? ''}'.isNotEmpty)
                        Text('উচ্চারণ: ${e['pron']}'),
                    ]),
              ),
        ],
      ),
    );
  }
}

// ---------- অডিও প্লেয়ার ----------
class KiipAudioPage extends StatefulWidget {
  final int level;
  const KiipAudioPage({super.key, required this.level});
  @override
  State<KiipAudioPage> createState() => _KiipAudioPageState();
}

class _KiipAudioPageState extends State<KiipAudioPage> {
  final AudioPlayer _player = AudioPlayer();
  List<KiipRes> tracks = [];
  int index = 0;
  bool playing = false;
  double speed = 1.0;
  int repeat = 0; // 0 বন্ধ, 1 একটা, 2 সব
  Duration pos = Duration.zero;
  Duration dur = Duration.zero;
  StreamSubscription? _s1, _s2, _s3;
  final Set<String> _audioDone = {};

  @override
  void initState() {
    super.initState();
    tracks = KiipCatalog.of(widget.level, 'audio');
    () async {
      await _expandTracks();
      final last = await Resume.getInt('kiip_audio_last_${widget.level}');
      for (final t in tracks) {
        if ((await Resume.getInt('kiip_audio_done_${t.id}')) == 1) {
          _audioDone.add(t.id);
        }
      }
      if (mounted && last != null && last >= 0 && last < tracks.length) {
        setState(() => index = last);
      } else if (mounted) {
        setState(() {});
      }
    }();
    _s1 = _player.onPositionChanged.listen((d) {
      if (mounted) setState(() => pos = d);
      if (tracks.isNotEmpty) {
        Resume.setInt('kiip_audio_pos_${tracks[index].id}', d.inSeconds);
      }
    });
    _s2 = _player.onDurationChanged.listen((d) {
      if (mounted) setState(() => dur = d);
    });
    _s3 = _player.onPlayerComplete.listen((_) async {
      if (tracks.isEmpty) return;
      await Resume.setInt('kiip_audio_done_${tracks[index].id}', 1);
      if (repeat == 1) {
        _play(index);
      } else if (index + 1 < tracks.length) {
        _play(index + 1);
      } else if (repeat == 2) {
        _play(0);
      } else if (mounted) {
        setState(() => playing = false);
      }
    });
  }

  Future<void> _expandTracks() async {
    final expanded = <KiipRes>[];
    for (final r in KiipCatalog.of(widget.level, 'audio')) {
      final files = await KiipFiles.tracks(r);
      if (files.isEmpty) {
        expanded.add(r);
      } else {
        for (final f in files) {
          expanded.add(KiipRes(
            id: '${r.id}_${p.basename(f.path)}',
            level: r.level,
            type: 'audio',
            titleKo: r.titleBn,
            titleBn: p.basenameWithoutExtension(f.path),
            localPath: f.path,
          ));
        }
      }
    }
    if (mounted) setState(() => tracks = expanded);
  }

  @override
  void dispose() {
    _s1?.cancel();
    _s2?.cancel();
    _s3?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _play(int i) async {
    if (i < 0 || i >= tracks.length) return;
    final r = tracks[i];
    setState(() {
      index = i;
      playing = true;
    });
    await Resume.setInt('kiip_audio_last_${widget.level}', i);
    final f = await KiipFiles.fileFor(r);
    try {
      if (r.localPath.isNotEmpty) {
        await _player.play(DeviceFileSource(r.localPath));
      } else if (r.isZip && !(await KiipFiles.downloaded(r)) && r.downloadUrl.isNotEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('অডিও ডাউনলোড হচ্ছে, একটু অপেক্ষা করুন…')));
        }
        final ok = await KiipDownloadManager.download(r);
        if (!ok) {
          if (mounted) setState(() => playing = false);
          return;
        }
        await _expandTracks();
        final first = tracks.indexWhere((t) => t.id.startsWith('${r.id}_'));
        if (first >= 0) {
          await _play(first);
          return;
        }
        if (mounted) setState(() => playing = false);
        return;
      } else if (await KiipFiles.downloaded(r)) {
        await _player.play(DeviceFileSource(f.path));
      } else if (r.downloadUrl.isNotEmpty) {
        await _player.play(UrlSource(r.downloadUrl));
      } else {
        if (mounted) {
          setState(() => playing = false);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('এই অডিও এখনো যোগ হয়নি।')));
        }
        return;
      }
      await _player.setPlaybackRate(speed);
      final last = await Resume.getInt('kiip_audio_pos_${r.id}');
      if (last != null && last > 3) {
        await _player.seek(Duration(seconds: last));
      }
    } catch (_) {
      if (mounted) setState(() => playing = false);
    }
  }

  String _fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('অডিও — ${_levels[widget.level][0]}')),
      body: tracks.isEmpty
          ? const Center(child: Text('এই লেভেলের অডিও এখনো যোগ হয়নি।'))
          : Column(children: [
              Expanded(
                child: ListView.builder(
                  itemCount: tracks.length,
                  itemBuilder: (_, i) => ListTile(
                    leading: Icon(i == index && playing
                        ? Icons.equalizer
                        : (_audioDone.contains(tracks[i].id)
                            ? Icons.check_circle
                            : Icons.audiotrack)),
                    title: Text(tracks[i].titleBn.isEmpty
                        ? tracks[i].titleKo
                        : tracks[i].titleBn),
                    subtitle: Text(tracks[i].titleKo),
                    selected: i == index,
                    onTap: () => _play(i),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Column(children: [
                  Slider(
                    value: dur.inSeconds == 0
                        ? 0
                        : pos.inSeconds.clamp(0, dur.inSeconds).toDouble(),
                    max: dur.inSeconds == 0 ? 1 : dur.inSeconds.toDouble(),
                    onChanged: (v) =>
                        _player.seek(Duration(seconds: v.toInt())),
                  ),
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [Text(_fmt(pos)), Text(_fmt(dur))]),
                  Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                            icon: const Icon(Icons.skip_previous, size: 32),
                            onPressed: () => _play(index - 1)),
                        IconButton(
                          icon: Icon(
                              playing ? Icons.pause_circle : Icons.play_circle,
                              size: 56),
                          onPressed: () async {
                            if (playing) {
                              await _player.pause();
                              setState(() => playing = false);
                            } else {
                              await _player.resume();
                              setState(() => playing = true);
                            }
                          },
                        ),
                        IconButton(
                            icon: const Icon(Icons.skip_next, size: 32),
                            onPressed: () => _play(index + 1)),
                      ]),
                  Wrap(spacing: 8, children: [
                    for (final s in [0.75, 1.0, 1.25, 1.5])
                      ChoiceChip(
                        label: Text('${s}x'),
                        selected: speed == s,
                        onSelected: (_) async {
                          setState(() => speed = s);
                          await _player.setPlaybackRate(s);
                        },
                      ),
                    ChoiceChip(
                      label: Text(repeat == 0
                          ? 'রিপিট বন্ধ'
                          : (repeat == 1 ? 'রিপিট একটা' : 'রিপিট সব')),
                      selected: repeat != 0,
                      onSelected: (_) =>
                          setState(() => repeat = (repeat + 1) % 3),
                    ),
                  ]),
                ]),
              ),
            ]),
    );
  }
}

// লাইব্রেরির ওপরে দেখানোর কার্ড
Widget kiipCenterCard(BuildContext context) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const KiipCenterPage())),
        child: Container(
          decoration: cardDeco(context, 20),
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            const CircleAvatar(
                radius: 26, child: Icon(Icons.school, size: 28)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('KIIP Learning Center',
                        style: TextStyle(
                            fontSize: 19, fontWeight: FontWeight.bold)),
                    Text('কোরিয়ান ভাষা শিখুন ধাপে ধাপে — Level 0–4 বই, ওয়ার্কবুক ও অডিও',
                        style:
                            TextStyle(fontSize: 13, color: softText(context))),
                  ]),
            ),
            const Icon(Icons.chevron_right),
          ]),
        ),
      ),
    ),
  );
}
