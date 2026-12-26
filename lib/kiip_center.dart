// KIIP Learning Center — হোম মেনুর আলাদা মডিউল।
// বইয়ের তালিকা সার্ভারের data/kiip.json থেকে আসে; বই তাঁর নিজের
// Google Drive থেকে সরাসরি ডাউনলোড হয়ে অ্যাপেই খোলে। অডিও আলাদা
// সেকশনে নয় — বইয়ের অধ্যায় তালিকা ও পৃষ্ঠার ওপরে ট্র্যাক বার থাকে
// (data/booktracks.json)।
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'book_audio.dart';
import 'covers.dart';
import 'pdfvault.dart';
import 'resume.dart';
import 'style.dart';

const String kKiipCatalogUrl =
    'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/kiip.json';

class KiipRes {
  final String id;
  final int level; // 0..4
  final String type; // textbook | workbook | audio
  final String titleKo;
  final String titleBn;
  final String cover;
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

String _cover(String driveId) =>
    'https://drive.google.com/thumbnail?id=$driveId&sz=w600';
String _dl(String driveId) =>
    'https://drive.usercontent.google.com/download?id=$driveId&export=download&confirm=t';

List<KiipRes> _builtin() => [
      KiipRes(id: 'kiip-level-0', level: 0, type: 'textbook', titleKo: '한국어와 한국문화 기초편', titleBn: 'KIIP Level 0 মূল বই', cover: 'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/kiip-covers/kiip-level-0-v2.jpg.b64', downloadUrl: _dl('1jqiOvexZvfpGzpKLRNzdIhcJB693QDoS'), format: 'pdf'),
      KiipRes(id: 'kiip-level-1', level: 1, type: 'textbook', titleKo: '한국어와 한국문화 초급 1', titleBn: 'KIIP Level 1 মূল বই', cover: 'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/kiip-covers/kiip-level-1-v2.jpg.b64', downloadUrl: _dl('17sPZNzrHjU_iAXugxbw_RFX8TalMbaSm'), format: 'pdf'),
      KiipRes(id: 'kiip-level-2', level: 2, type: 'textbook', titleKo: '한국어와 한국문화 초급 2', titleBn: 'KIIP Level 2 মূল বই', cover: 'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/kiip-covers/kiip-level-2-v2.jpg.b64', downloadUrl: _dl('1KE7Jrkn9cZNZtDD4JO2rozaJWpCSeWwz'), format: 'pdf'),
      KiipRes(id: 'kiip-level-3', level: 3, type: 'textbook', titleKo: '한국어와 한국문화 중급 1', titleBn: 'KIIP Level 3 মূল বই', cover: 'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/kiip-covers/kiip-level-3-v2.jpg.b64', downloadUrl: _dl('1uP1AF6k459I4WYJJW-n3yEhfWYqMJ1Sl'), format: 'pdf'),
      KiipRes(id: 'kiip-level-4', level: 4, type: 'textbook', titleKo: '한국어와 한국문화 중급 2', titleBn: 'KIIP Level 4 মূল বই', cover: 'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/kiip-covers/kiip-level-4-v2.jpg.b64', downloadUrl: _dl('1dSZG73M_oVlaNibcJn86_VJIlTR3zcWE'), format: 'pdf'),
      KiipRes(id: 'kiip-workbook-1', level: 1, type: 'workbook', titleKo: '한국어와 한국문화 초급 1 익힘책', titleBn: 'KIIP Level 1 ওয়ার্কবুক', cover: 'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/kiip-covers/kiip-workbook-1-v2.jpg.b64', downloadUrl: _dl('1V94v7IQhu41aOzmjWtGWbdNyJMmxjSDs'), format: 'pdf'),
      KiipRes(id: 'kiip-workbook-2', level: 2, type: 'workbook', titleKo: '한국어와 한국문화 초급 2 익힘책', titleBn: 'KIIP Level 2 ওয়ার্কবুক', cover: 'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/kiip-covers/kiip-workbook-2-v2.jpg.b64', downloadUrl: _dl('1kRrY6ROSw9zKKu8v4cnK1tqOt5kKyW35'), format: 'pdf'),
      KiipRes(id: 'kiip-workbook-3', level: 3, type: 'workbook', titleKo: '한국어와 한국문화 중급 1 익힘책', titleBn: 'KIIP Level 3 ওয়ার্কবুক', cover: 'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/kiip-covers/kiip-workbook-3-v2.jpg.b64', downloadUrl: _dl('1DWcrYh05g6P-H755m7nDtRy3UaBShoNh'), format: 'pdf'),
      KiipRes(id: 'kiip-workbook-4', level: 4, type: 'workbook', titleKo: '한국어와 한국문화 중급 2 익힘책', titleBn: 'KIIP Level 4 ওয়ার্কবুক', cover: 'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/kiip-covers/kiip-workbook-4-v2.jpg.b64', downloadUrl: _dl('11TQVeQJLU9nFnESZYB6AxG9VFPhXhzzh'), format: 'pdf'),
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

  // ডাউনলোড করা PDF অ্যাপের private vault-এ (.kdat) থাকে — গ্যালারি/
  // ফাইল ম্যানেজারে সরাসরি PDF হিসেবে দেখা/খোলা যায় না, শেয়ার বাটনও নেই।
  static Future<File> vaultFileFor(KiipRes r) async {
    final base = await getApplicationDocumentsDirectory();
    final seed = 'kiip-${r.id}';
    return File(p.join(base.path, 'pdfs',
        'b${seed.hashCode.abs().toRadixString(16)}.kdat'));
  }

  // খোলার জন্য পথ: vault থাকলে সেটাই; পুরনো plain PDF থাকলে
  // vault-এ বদলে (পুরনো ডাউনলোড ভাঙবে না) নতুন পথ দেয়।
  static Future<String?> openPath(KiipRes r) async {
    if (r.localPath.isNotEmpty) return r.localPath;
    final vault = await vaultFileFor(r);
    if (await vault.exists() && await vault.length() > 1024) {
      return vault.path;
    }
    final plain = await fileFor(r);
    if (await plain.exists() && await plain.length() > 1024) {
      try {
        return await vaultStore(plain, 'kiip-${r.id}');
      } catch (_) {
        return plain.path; // vault ব্যর্থ হলেও পুরনো ফাইল খুলবে
      }
    }
    return null;
  }

  static Future<int> storedBytes(KiipRes r) async {
    var n = 0;
    for (final f in [await vaultFileFor(r), await fileFor(r)]) {
      try {
        if (await f.exists()) n += await f.length();
      } catch (_) {}
    }
    return n;
  }

  static Future<bool> downloaded(KiipRes r) async {
    if (r.localPath.isNotEmpty) return File(r.localPath).exists();
    if (r.isZip) return (await tracks(r)).isNotEmpty;
    final vault = await vaultFileFor(r);
    if (await vault.exists() && await vault.length() > 1024) return true;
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
      // PDF সরাসরি না রেখে private vault-এ রাখা হয়
      try {
        await vaultStore(dest, 'kiip-${r.id}');
      } catch (_) {}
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
      final v = await KiipFiles.vaultFileFor(r);
      if (await v.exists()) await v.delete();
    } catch (_) {}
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

// ---------- মূল পেজ: গ্রুপ গ্রুপ বইয়ের লিস্ট ----------
// Level বাটন নেই — লাইব্রেরির মতো বড় কভারসহ গ্রুপে গ্রুপে লিস্ট:
// Level 0 একটা বই, Level 1–4 মূল বই + ওয়ার্কবুক দুটো করে।
// বইয়ে চাপ দিলে সরাসরি অধ্যায় তালিকা (অডিও আগের মতোই)।
class KiipCenterPage extends StatefulWidget {
  const KiipCenterPage({super.key});
  @override
  State<KiipCenterPage> createState() => _KiipCenterPageState();
}

class _KiipCenterPageState extends State<KiipCenterPage> {
  bool loading = true;
  final Map<String, bool> _dl = {};
  final Map<String, bool> _done = {};

  @override
  void initState() {
    super.initState();
    KiipDownloadManager.changed.addListener(_refresh);
    KiipCatalog.sync().then((_) {
      if (mounted) setState(() => loading = false);
      _refresh();
    });
    _refresh();
  }

  @override
  void dispose() {
    KiipDownloadManager.changed.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    for (final r in KiipCatalog.resources) {
      _dl[r.id] = await KiipFiles.downloaded(r);
      _done[r.id] = (await Resume.getInt('kiip_done_${r.id}')) == 1;
    }
    if (mounted) setState(() {});
  }

  Future<String?> _ensurePdf(KiipRes r) async {
    final have = await KiipFiles.openPath(r);
    if (have != null) return have;
    if (r.downloadUrl.isEmpty) return null;
    final ok = await KiipDownloadManager.download(r);
    _refresh();
    return ok ? await KiipFiles.openPath(r) : null;
  }

  Future<void> _open(KiipRes r) async {
    if (!await KiipFiles.downloaded(r) && r.downloadUrl.isEmpty) {
      await _pickOwn(r);
      return;
    }
    if (!mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => BookChapterPage(
                  title: r.titleBn,
                  bookKey: r.id,
                  ensurePdf: () => _ensurePdf(r),
                )));
    _refresh();
  }

  Future<void> _pickOwn(KiipRes r) async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions:
            r.type == 'audio' ? ['mp3', 'm4a', 'wav', 'zip'] : ['pdf'],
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
            KiipRes(
                id: r.id,
                level: r.level,
                type: r.type,
                titleKo: r.titleKo,
                titleBn: r.titleBn,
                format: 'zip'),
            dest);
      }
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('ফাইল যোগ হয়েছে ✅ এখন চাপলেই খুলবে।')));
      }
    } catch (_) {}
  }

  // বড় কভারসহ বইয়ের সারি (লাইব্রেরির লিস্টের মতো)
  Widget _bookRow(KiipRes r) {
    final downloaded = _dl[r.id] == true;
    final done = _done[r.id] == true;
    return GestureDetector(
      onTap: () => _open(r),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(10),
        decoration: cardDeco(context, 22),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: const Color(0xFFD4AF37).withOpacity(0.65),
                    width: 1.3),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 6)),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: SizedBox(
                  width: 104,
                  height: 142,
                  child: r.cover.isEmpty
                      ? const ColoredBox(
                          color: Color(0xFF3D5A80),
                          child: Icon(Icons.menu_book,
                              color: Colors.white, size: 44))
                      : BookCoverImage(
                          thumb: r.cover,
                          colors: const [
                            Color(0xFF1B2F4A),
                            Color(0xFF3D5A80)
                          ]),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.titleBn,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(r.titleKo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13, color: softText(context))),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: palOf(context).primary.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                              color:
                                  palOf(context).primary.withOpacity(0.55)),
                        ),
                        child: Text(
                            r.type == 'workbook' ? 'ওয়ার্কবুক' : 'মূল বই',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w800)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: (downloaded
                                  ? const Color(0xFF0E9E4A)
                                  : const Color(0xFF0B6FE0))
                              .withOpacity(0.18),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                              color: (downloaded
                                      ? const Color(0xFF0E9E4A)
                                      : const Color(0xFF0B6FE0))
                                  .withOpacity(0.55)),
                        ),
                        child: Text(downloaded ? 'ডাউনলোড করা' : 'অধ্যায় ও অডিও',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w800)),
                      ),
                      if (done)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD4AF37).withOpacity(0.20),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                                color:
                                    const Color(0xFFD4AF37).withOpacity(0.6)),
                          ),
                          child: const Text('শেষ ✅',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          shape: const StadiumBorder(),
                          padding:
                              const EdgeInsets.symmetric(horizontal: 18)),
                      icon: Icon(
                          downloaded ? Icons.menu_book : Icons.download,
                          size: 16),
                      label: Text(downloaded ? 'পড়ুন' : 'অধ্যায় খুলুন',
                          style: const TextStyle(fontSize: 13.5)),
                      onPressed: () => _open(r),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _group(int level) {
    final books = KiipCatalog.resources
        .where((e) => e.level == level && e.type != 'audio')
        .toList()
      ..sort((a, b) => a.type.compareTo(b.type));
    if (books.isEmpty) return const SizedBox.shrink();
    final trs = KiipCatalog.translations
        .where((e) => int.tryParse('${e['level']}') == level)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 16, 2, 4),
          child: Row(children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: palOf(context).primary.withOpacity(0.20),
              child: Text('$level',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: palOf(context).primary)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${_levels[level][0]} — ${_levels[level][1]}',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w900)),
                  Text(_levels[level][2],
                      style: TextStyle(
                          fontSize: 12.5, color: softText(context))),
                ],
              ),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        for (final r in books) _bookRow(r),
        if (trs.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(2, 4, 2, 8),
            child: Text('🇧🇩 বাংলা অর্থ ও উচ্চারণ',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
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
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('KIIP Learning Center')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 32),
        children: [
          const Text('কোরিয়ান ভাষা শিখুন ধাপে ধাপে',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('KIIP (사회통합프로그램) Level 0–4 — মূল বই, ওয়ার্কবুক ও অডিও।',
              style: TextStyle(fontSize: 13.5, color: softText(context))),
          if (loading)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: LinearProgressIndicator(),
            ),
          for (var i = 0; i < 5; i++) _group(i),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: cardDeco(context, 14),
            child: const Text(
                'বইয়ে চাপ দিলে অধ্যায়ের তালিকা আসবে। অধ্যায় খুললে বইয়ের পৃষ্ঠার ওপরে অডিও ট্র্যাক বার থাকবে — ওই অধ্যায়ের ট্র্যাক বেছে শোনা যাবে।'),
          ),
        ],
      ),
    );
  }
}

// ছোট বাটন (মূল এন্ট্রি হোম মেনুতে, ওয়েবসাইট হাবের নিচে)
Widget kiipCenterCard(BuildContext context) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(14, 5, 14, 2),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const KiipCenterPage())),
        child: Container(
          decoration: cardDeco(context, 14),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(children: [
            const MenuArtIcon('kiip', size: 30),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('KIIP Learning Center',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold)),
            ),
            Text('Level 0–4',
                style: TextStyle(fontSize: 12, color: softText(context))),
            const Icon(Icons.chevron_right, size: 18),
          ]),
        ),
      ),
    ),
  );
}
