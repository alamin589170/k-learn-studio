import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:url_launcher/url_launcher.dart';
import 'catalog.dart';
import 'devsync.dart';
import 'covers.dart';
import 'book_audio.dart';
import 'filters.dart';
import 'reader.dart';
import 'pdfvault.dart';
import 'settings.dart';
import 'style.dart';

class BookDb {
  static Future<Database> _db() => openBookDb();

  static Future<List<Map<String, Object?>>> books({bool? cloud}) async {
    final db = await _db();
    final availOk = '(b.cid IS NULL OR COALESCE(b.avail, 1) = 1)';
    final where = cloud == null
        ? 'WHERE $availOk'
        : (cloud
            ? 'WHERE b.cid IS NOT NULL AND $availOk'
            : 'WHERE b.cid IS NULL');
    return db.rawQuery(
        'SELECT b.*, (SELECT COUNT(*) FROM book_chapters c WHERE c.book_id = b.id AND c.done = 1 AND c.no <= b.chapters) AS donec FROM pdf_books b $where ORDER BY b.cid IS NULL, COALESCE(b.ord, 9999), b.id');
  }

  static Future<void> setPath(int id, String? path) async {
    final db = await _db();
    await db.update('pdf_books', {'path': path},
        where: 'id = ?', whereArgs: [id]);
  }

  static Future<void> add(
      String title, String? path, String? url, int chapters) async {
    final db = await _db();
    await db.insert('pdf_books', {
      'title': title,
      'path': path,
      'url': url,
      'chapters': chapters,
      'ts': DateTime.now().millisecondsSinceEpoch,
    });
  }

  static Future<void> delete(Map<String, Object?> b) async {
    final db = await _db();
    final path = b['path'] as String?;
    if (path != null && path.isNotEmpty) {
      try {
        final f = File(path);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    await db.delete('book_chapters',
        where: 'book_id = ?', whereArgs: [b['id']]);
    await db.delete('pdf_books', where: 'id = ?', whereArgs: [b['id']]);
  }

  static Future<void> setCount(int id, int n) async {
    final db = await _db();
    await db.update('pdf_books', {'chapters': n},
        where: 'id = ?', whereArgs: [id]);
  }

  static Future<List<Map<String, Object?>>> chapters(int id, int n) async {
    final db = await _db();
    final batch = db.batch();
    for (var i = 1; i <= n; i++) {
      batch.insert(
          'book_chapters',
          {'book_id': id, 'no': i, 'title': 'অধ্যায় $i', 'page': 0, 'done': 0},
          conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    await batch.commit(noResult: true);
    return db.query('book_chapters',
        where: 'book_id = ? AND no <= ?',
        whereArgs: [id, n],
        orderBy: 'no ASC');
  }

  static Future<void> setDone(int id, int no, bool done) async {
    final db = await _db();
    await db.update('book_chapters', {'done': done ? 1 : 0},
        where: 'book_id = ? AND no = ?', whereArgs: [id, no]);
  }

  static Future<void> setChapter(
      int id, int no, String title, int page) async {
    final db = await _db();
    await db.update('book_chapters', {'title': title, 'page': page},
        where: 'book_id = ? AND no = ?', whereArgs: [id, no]);
  }
}

// কভার কোথা থেকে আসবে: catalog-এর cover লিংক থাকলে সেটাই (covers.dart
// নেট থেকে এনে ফোনে ক্যাশ করে — বই ডাউনলোড ছাড়াই কভার দেখা যায়)।
// cover ফাঁকা/'drive'/'drive:<আইডি>' হলে Drive PDF-এর প্রথম পেজের
// থাম্বনেইল URL বানানো হয়, যাতে catalog.dart পুরনো হলেও কভার আসে।
String resolveCoverThumb(Map<String, Object?> b) {
  final t = '${b['thumb'] ?? ''}'.trim();
  if (t.startsWith('http')) return t;
  if (t.startsWith('drive:')) {
    final id = t.substring(6).trim();
    if (id.isNotEmpty) return driveThumb(id);
  }
  if (t.isNotEmpty && t != 'drive') return t; // নিজের ফোনে বাছা কভারের পথ
  final cid = '${b['cid'] ?? ''}'.trim();
  if (cid.isNotEmpty && !cid.startsWith('ext:')) return driveThumb(cid);
  return '';
}

const List<List<Color>> _covers = [
  [Color(0xFF1B2F4A), Color(0xFF3D5A80)],
  [Color(0xFFC05A2B), Color(0xFFE8955F)],
  [Color(0xFF00897B), Color(0xFF4DB6AC)],
  [Color(0xFF6C5CE7), Color(0xFFA29BFE)],
  [Color(0xFFE84393), Color(0xFFFD79A8)],
];

Future<bool> addBookDialog(BuildContext context) async {
  final t = TextEditingController();
  final n = TextEditingController(text: '60');
  var hasCh = false;
  final u = TextEditingController();
  PickedPdf? picked;
  var busy = false;
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('নতুন PDF বই'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: t,
                decoration: const InputDecoration(
                    labelText: 'বইয়ের নাম *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('এই বইয়ে অধ্যায় সিস্টেম লাগবে'),
                subtitle: const Text('বন্ধ থাকলে সাধারণ বই হিসেবে পড়বেন'),
                value: hasCh,
                onChanged: (v) => set(() => hasCh = v),
              ),
              if (hasCh)
                TextField(
                  controller: n,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'অধ্যায় সংখ্যা',
                      border: OutlineInputBorder()),
                ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                icon: const Icon(Icons.picture_as_pdf),
                label: Text(
                  busy
                      ? 'কপি হচ্ছে...'
                      : (picked?.name ?? 'ফোন থেকে PDF বাছুন'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onPressed: busy
                    ? null
                    : () async {
                        set(() => busy = true);
                        try {
                          final r = await pickAndCopyPdf();
                          if (r != null) {
                            picked = r;
                            if (t.text.trim().isEmpty) {
                              t.text = r.name.replaceAll(
                                  RegExp(r'\.pdf$', caseSensitive: false), '');
                            }
                          }
                        } catch (_) {}
                        set(() => busy = false);
                      },
              ),
              const SizedBox(height: 10),
              const Text('অথবা PDF-এর লিংক দিন'),
              const SizedBox(height: 6),
              TextField(
                controller: u,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                    hintText: 'https://...', border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: busy ? null : () => Navigator.pop(ctx, true),
              child: const Text('সংরক্ষণ')),
        ],
      ),
    ),
  );
  if (ok != true) return false;
  final title = t.text.trim();
  var url = u.text.trim();
  if (title.isEmpty || (picked == null && url.isEmpty)) return false;
  if (url.isNotEmpty && !url.startsWith('http')) url = 'https://$url';
  final cnt = hasCh ? (parseNum(n.text) ?? 60).clamp(1, 500).toInt() : 0;
  await BookDb.add(title, picked?.path, url.isEmpty ? null : url, cnt);
  return true;
}

// বইয়ের ক্যাটাগরি: ক্রম ও বাংলা শিরোনাম
const List<String> kBookCatOrder = [
  'EPS নতুন বই',
  'EPS পুরাতন বই',
  'KIIP বই',
  'Basic book',
  'EPS সহায়িকা বই',
  'Grammar',
  'ভোকাবুলারি',
  'সমার্থক/বিপরীত শব্দ/একক/অন্যান্য',
  'মডেল টেস্ট',
  'SKILL TEST',
  'TRAINING BOOK AUDIO FILE 너도 나도',
];
const Map<String, String> kBookCatBn = {
  'EPS নতুন বই': 'EPS নতুন বই',
  'EPS পুরাতন বই': 'EPS পুরাতন বই',
  'EPS সহায়িকা বই': 'EPS সহায়িকা বই',
  'Basic book': 'বেসিক বই',
  'Grammar': 'গ্রামার বই',
  'ভোকাবুলারি': 'ভোকাবুলারি',
  'মডেল টেস্ট': 'মডেল টেস্ট',
  'SKILL TEST': 'স্কিল টেস্ট',
  'TRAINING BOOK AUDIO FILE 너도 나도': 'ট্রেনিং বুক (너도 나도)',
  'KIIP বই': 'KIIP বই',
};


class BookShelf extends StatefulWidget {
  final int? limit;
  final bool? cloud;
  final String? category;
  final String emptyText;
  // মূল ইন্টারফেসে: 3D স্লাইড/পাশাপাশি স্ক্রল নয় — বড় কভারসহ
  // একটার নিচে একটা লিস্ট, স্ক্রল উপরে-নিচে
  final bool vertical;
  const BookShelf(
      {super.key,
      this.limit,
      this.cloud,
      this.category,
      this.vertical = false,
      this.emptyText = 'এখনো কোনো বই নেই।'});
  @override
  State<BookShelf> createState() => BookShelfState();
}

class BookShelfState extends State<BookShelf> {
  List<Map<String, Object?>> books = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    Catalog.changed.addListener(reload);
    reload();
  }

  @override
  void dispose() {
    Catalog.changed.removeListener(reload);
    super.dispose();
  }

  Future<void> reload() async {
    List<Map<String, Object?>> r = [];
    try {
      r = await BookDb.books(cloud: widget.cloud);
      if (widget.category != null) {
        r = r.where((b) => '${b['cat'] ?? ''}' == widget.category).toList();
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      books = widget.limit == null ? r : r.take(widget.limit!).toList();
      loading = false;
    });
  }

  Future<void> open(Map<String, Object?> b) async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => BookPage(book: b)));
    reload();
  }

  Widget badge(IconData icon) => Container(
        padding: const EdgeInsets.all(5),
        decoration:
            const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
        child: Icon(icon, size: 16, color: Colors.white),
      );

  Widget cover(Map<String, Object?> b) {
    final id = b['id'] as int;
    final total = (b['chapters'] as int?) ?? 0;
    final done = (b['donec'] as int?) ?? 0;
    final col = _covers[id % _covers.length];
    final thumb = resolveCoverThumb(b);
    final isCloud = b['cid'] != null;
    final path = (b['path'] as String?) ?? '';
    final hasFile = path.isNotEmpty;
    return GestureDetector(
      onTap: () => open(b),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
              color: const Color(0xFFD4AF37).withOpacity(0.65), width: 1.4),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.35),
                blurRadius: 16,
                offset: const Offset(0, 8)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: col),
                      ),
                    ),
                    BookCoverImage(thumb: thumb, colors: col),
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.black87],
                            stops: [0.5, 1],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 10,
                      child: Text('${b['title']}',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: badge(hasFile
                          ? Icons.download_done
                          : (isCloud
                              ? Icons.cloud_download_outlined
                              : Icons.phone_android)),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Column(
                children: [
                  if (total > 0) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: done / total,
                        minHeight: 6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('${bnNum(done)}/${bnNum(total)} অধ্যায়',
                        style:
                            TextStyle(fontSize: 12, color: softText(context))),
                    const SizedBox(height: 6),
                  ],
                  // কভার বড়, নিচে ছোট বাটন
                  SizedBox(
                    height: 34,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 14)),
                      icon: Icon(
                          hasFile ? Icons.menu_book : Icons.download,
                          size: 16),
                      label: Text(hasFile ? 'পড়ুন' : 'ডাউনলোড',
                          style: const TextStyle(fontSize: 13)),
                      onPressed: () => open(b),
                    ),
                  ),
                ],
              ),
            ),
            ],
          ),
        ),
      ),
    );
  }


  // একটার নিচে একটা লিস্টের সারি: বামে বড় কভার, পাশে নাম,
  // অধ্যায়ের অগ্রগতি ও ছোট গোল বাটন
  Widget coverRow(Map<String, Object?> b) {
    final id = b['id'] as int;
    final total = (b['chapters'] as int?) ?? 0;
    final done = (b['donec'] as int?) ?? 0;
    final col = _covers[id % _covers.length];
    final thumb = resolveCoverThumb(b);
    final isCloud = b['cid'] != null;
    final path = (b['path'] as String?) ?? '';
    final hasFile = path.isNotEmpty;
    return GestureDetector(
      onTap: () => open(b),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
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
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: col),
                        ),
                      ),
                      BookCoverImage(thumb: thumb, colors: col),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: badge(hasFile
                            ? Icons.download_done
                            : (isCloud
                                ? Icons.cloud_download_outlined
                                : Icons.phone_android)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${b['title']}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16.5, fontWeight: FontWeight.w800)),
                  if ('${b['cat'] ?? ''}'.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(kBookCatBn['${b['cat']}'] ?? '${b['cat']}',
                        style: TextStyle(
                            fontSize: 12.5, color: softText(context))),
                  ],
                  const SizedBox(height: 8),
                  if (total > 0) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: done / total,
                        minHeight: 6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('${bnNum(done)}/${bnNum(total)} অধ্যায়',
                        style: TextStyle(
                            fontSize: 12, color: softText(context))),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    height: 36,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          shape: const StadiumBorder(),
                          padding:
                              const EdgeInsets.symmetric(horizontal: 18)),
                      icon: Icon(
                          hasFile ? Icons.menu_book : Icons.download,
                          size: 16),
                      label: Text(hasFile ? 'পড়ুন' : 'ডাউনলোড',
                          style: const TextStyle(fontSize: 13.5)),
                      onPressed: () => open(b),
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

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (books.isEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.all(20),
        decoration: cardDeco(context, 24),
        child: Text(widget.emptyText),
      );
    }
    // মূল ইন্টারফেসে বড় কভারসহ একটার নিচে একটা লিস্ট
    // (3D স্লাইড বাদ, স্ক্রল উপরে-নিচে)।
    if (widget.vertical) {
      return Column(
        children: [for (final b in books) coverRow(b)],
      );
    }
    // অন্য জায়গায় আগের পাশাপাশি কার্ডই থাকবে।
    return SizedBox(
      height: 258,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: books.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) => SizedBox(
          width: 150,
          child: cover(books[i]),
        ),
      ),
    );
  }
}

// বাংলা সংখ্যা
String bnNum(Object v) {
  const d = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
  return '$v'.split('').map((c) {
    final i = int.tryParse(c);
    return i == null ? c : d[i];
  }).join();
}

String bnSize(int bytes) {
  if (bytes <= 0) return '';
  if (bytes < 1024 * 1024) return '${bnNum((bytes / 1024).round())} KB';
  return '${bnNum((bytes / (1024 * 1024)).toStringAsFixed(1))} MB';
}

String bnDate(String iso) {
  final dt = DateTime.tryParse(iso);
  if (dt == null) return '';
  const m = [
    'জানু', 'ফেব্রু', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
    'জুলাই', 'আগস্ট', 'সেপ্টে', 'অক্টো', 'নভে', 'ডিসে'
  ];
  return '${bnNum(dt.day)} ${m[dt.month - 1]} ${bnNum(dt.year)}';
}

// ভিউ মোড: 0-2 আইকন (বড়/মাঝারি/ছোট), 3-5 তালিকা, 6-8 বিস্তারিত
const List<String> kBookViewNames = [
  'বড় আইকন', 'মাঝারি আইকন', 'ছোট আইকন',
  'বড় তালিকা', 'মাঝারি তালিকা', 'ছোট তালিকা',
  'বড় বিস্তারিত', 'মাঝারি বিস্তারিত', 'ছোট বিস্তারিত',
];
const List<IconData> kBookViewIcons = [
  Icons.grid_view, Icons.grid_on, Icons.apps,
  Icons.view_list, Icons.list, Icons.format_list_bulleted,
  Icons.view_agenda, Icons.view_headline, Icons.reorder,
];
// সর্ট: 0 স্বাভাবিক ক্রম, 1 নাম, 2 ধরন, 3 সাইজ, 4 তারিখ
const List<String> kBookSortNames = ['স্বাভাবিক ক্রম', 'নাম', 'ধরন', 'সাইজ', 'তারিখ'];

// টোকেন ছাড়া বই/অধ্যায় বদলালে শুধু এই ফোনেই থাকে (local override);
// ডেভেলপার টোকেন থাকলে সংশোধন সার্ভারে যায়, local কপি মুছে যায়।
Future<Map<String, dynamic>> _localMap(String key) async {
  try {
    final raw = await AppSettings.get(key);
    if (raw == null || raw.isEmpty) return {};
    final d = jsonDecode(raw);
    return d is Map ? Map<String, dynamic>.from(d) : {};
  } catch (_) {
    return {};
  }
}

Future<void> _saveLocalEntry(
    String key, String id, Map<String, dynamic>? entry) async {
  final m = await _localMap(key);
  if (entry == null) {
    m.remove(id);
  } else {
    m[id] = entry;
  }
  await AppSettings.save(key, jsonEncode(m));
}

class LibraryPage extends StatefulWidget {
  final String? initialCategory;
  const LibraryPage({super.key, this.initialCategory});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  bool busy = false;
  bool loading = true;
  List<Map<String, Object?>> cloud = [];
  List<Map<String, Object?>> mine = [];
  String? filter;
  int view = 1;
  int sort = 0;
  bool sortAsc = true;
  // ডেভেলপার টোকেন থাকলে সার্ভারের সাজানো দেখা/বদলানো হয়;
  // না থাকলে নিজের ফোনের সাজানো (pers) সার্ভারের ওপরে বসে।
  bool isDev = false;
  Map<String, List<Object?>> pers = {};

  String effCat(Map<String, Object?> b) {
    final server = '${b['cat'] ?? ''}';
    if (isDev) return server;
    final p = pers['${b['cid']}'];
    return p != null ? '${p[0]}' : server;
  }

  int? persPos(Map<String, Object?> b) {
    if (isDev) return null;
    final p = pers['${b['cid']}'];
    return p != null && p.length > 1 ? int.tryParse('${p[1]}') : null;
  }

  Future<void> _loadPers() async {
    isDev = await DevSync.enabled();
    pers = {};
    try {
      final raw = await AppSettings.get('bookarrange');
      if (raw != null && raw.isNotEmpty) {
        final d = jsonDecode(raw);
        if (d is Map) {
          d.forEach((k, v) {
            if (v is List && v.isNotEmpty) pers['$k'] = List<Object?>.from(v);
          });
        }
      }
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    filter = widget.initialCategory;
    Catalog.changed.addListener(_load);
    _init();
  }

  @override
  void dispose() {
    Catalog.changed.removeListener(_load);
    super.dispose();
  }

  Future<void> _init() async {
    final v = int.tryParse(await AppSettings.get('bookview') ?? '');
    final s = int.tryParse(await AppSettings.get('booksort') ?? '');
    final a = await AppSettings.get('booksortasc');
    await _loadPers();
    if (!mounted) return;
    setState(() {
      if (v != null && v >= 0 && v < 9) view = v;
      if (s != null && s >= 0 && s < 5) sort = s;
      sortAsc = a != '0';
    });
    await _load();
    // পাতা খুললেই সার্ভার থেকে নতুন তালিকা আনা হয় (নতুন বই নিজে থেকে আসবে)
    Catalog.sync();
  }

  Future<void> _load() async {
    try {
      final all = await BookDb.books();
      // নিজের ফোনের বই-সংশোধন সার্ভারের তথ্যের ওপরে বসে
      final bookLocal = await _localMap('booklocal');
      final rows = <Map<String, Object?>>[
        for (final b in all)
          if (b['cid'] != null && bookLocal['${b['cid']}'] is Map)
            {
              ...b,
              for (final e
                  in (bookLocal['${b['cid']}'] as Map).entries)
                '${e.key}': e.value,
            }
          else
            b
      ];
      if (!mounted) return;
      setState(() {
        cloud = rows.where((b) => b['cid'] != null).toList();
        mine = rows.where((b) => b['cid'] == null).toList();
        loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> add() async {
    final done = await addBookDialog(context);
    if (done) _load();
  }

  Future<void> refresh() async {
    if (busy) return;
    setState(() => busy = true);
    final ok = await Catalog.sync();
    if (!mounted) return;
    setState(() => busy = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('নতুন বইয়ের তালিকা আনা যায়নি। ইন্টারনেট দেখুন।')));
    }
  }

  Future<void> open(Map<String, Object?> b) async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => BookPage(book: b)));
    _load();
  }

  Future<void> openOrganizer() async {
    final done = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => BookOrganizerPage(
                  books: cloud,
                  isDev: isDev,
                  pers: pers,
                )));
    if (done == true) {
      await _loadPers();
      if (mounted) setState(() {});
      _load();
    }
  }

  int bookSize(Map<String, Object?> b) {
    final s = (b['size'] as int?) ?? 0;
    if (s > 0) return s;
    final path = (b['path'] as String?) ?? '';
    if (path.isNotEmpty) {
      try {
        return File(path).lengthSync();
      } catch (_) {}
    }
    return 0;
  }

  String bookDate(Map<String, Object?> b) {
    final m = '${b['modified'] ?? ''}';
    if (m.isNotEmpty) return m;
    final ts = (b['ts'] as int?) ?? 0;
    return ts > 0
        ? DateTime.fromMillisecondsSinceEpoch(ts).toIso8601String()
        : '';
  }

  List<Map<String, Object?>> sorted(List<Map<String, Object?>> src) {
    final r = [...src];
    int cmp(Map<String, Object?> a, Map<String, Object?> b) {
      switch (sort) {
        case 1:
          return '${a['title']}'.toLowerCase().compareTo('${b['title']}'.toLowerCase());
        case 2:
          final ca = kBookCatOrder.indexOf(effCat(a));
          final cb = kBookCatOrder.indexOf(effCat(b));
          if (ca != cb) return ca.compareTo(cb);
          return ((a['ord'] as int?) ?? 9999).compareTo((b['ord'] as int?) ?? 9999);
        case 3:
          return bookSize(a).compareTo(bookSize(b));
        case 4:
          return bookDate(a).compareTo(bookDate(b));
        default:
          // স্বাভাবিক ক্রম: নিজের সাজানো থাকলে সেটাই আগে, নতুন বই পরে
          final pa = persPos(a);
          final pb = persPos(b);
          if (pa != null && pb != null) return pa.compareTo(pb);
          if (pa != null) return -1;
          if (pb != null) return 1;
          return ((a['ord'] as int?) ?? 9999).compareTo((b['ord'] as int?) ?? 9999);
      }
    }

    r.sort((a, b) => sortAsc ? cmp(a, b) : cmp(b, a));
    return r;
  }

  List<String> get cats {
    final s = <String>{for (final b in cloud) effCat(b)}..remove('');
    final out = [for (final c in kBookCatOrder) if (s.contains(c)) c];
    for (final c in s) {
      if (!out.contains(c)) out.add(c);
    }
    return out;
  }

  int catCount(String c) => cloud.where((b) => effCat(b) == c).length;

  Widget thumb(Map<String, Object?> b, double w, double h) {
    final id = (b['id'] as int?) ?? 0;
    final col = _covers[id % _covers.length];
    final path = (b['path'] as String?) ?? '';
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: const Color(0xFFD4AF37).withOpacity(0.55), width: 1.1),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.28),
              blurRadius: 8,
              offset: const Offset(0, 4)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: SizedBox(
          width: w,
          height: h,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: col),
              ),
            ),
            BookCoverImage(thumb: resolveCoverThumb(b), colors: col),
            Positioned(
              top: 4,
              right: 4,
              child: Icon(
                path.isNotEmpty
                    ? Icons.download_done
                    : (b['cid'] != null
                        ? Icons.cloud_download_outlined
                        : Icons.phone_android),
                size: 14,
                color: Colors.white70,
              ),
            ),
            ],
          ),
        ),
      ),
    );
  }

  String metaLine(Map<String, Object?> b, {bool withCat = false}) {
    final parts = <String>[];
    final sz = bnSize(bookSize(b));
    if (sz.isNotEmpty) parts.add(sz);
    final dt = bnDate(bookDate(b));
    if (dt.isNotEmpty) parts.add(dt);
    if (withCat) {
      final c = kBookCatBn[effCat(b)];
      if (c != null) parts.add(c);
    }
    return parts.join(' • ');
  }

  Widget gridItem(Map<String, Object?> b) {
    final fs = view == 0 ? 14.0 : (view == 1 ? 12.5 : 11.0);
    final hasFile = '${b['path'] ?? ''}'.isNotEmpty;
    final sz = bnSize(bookSize(b));
    return GestureDetector(
      onTap: () => open(b),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // আসল কভার বড় করে
          Expanded(child: thumb(b, double.infinity, double.infinity)),
          const SizedBox(height: 6),
          Text('${b['title']}',
              maxLines: view == 2 ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: fs, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          // নিচে ছোট বাটন + সাইজ
          Row(
            children: [
              SizedBox(
                height: 28,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: Icon(hasFile ? Icons.menu_book : Icons.download,
                      size: 14),
                  label: Text(hasFile ? 'পড়ুন' : 'ডাউনলোড',
                      style: const TextStyle(fontSize: 11.5)),
                  onPressed: () => open(b),
                ),
              ),
              if (sz.isNotEmpty && view != 2) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: Text(sz,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontSize: 11, color: softText(context))),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget rowItem(Map<String, Object?> b) {
    final detail = view >= 6;
    final lvl = view % 3; // 0 বড়, 1 মাঝারি, 2 ছোট
    final tw = lvl == 0 ? 112.0 : (lvl == 1 ? 86.0 : 64.0);
    final th = tw * 1.35;
    final fs = lvl == 0 ? 16.0 : (lvl == 1 ? 14.0 : 12.5);
    final meta = metaLine(b, withCat: detail && lvl == 0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => open(b),
          child: Container(
            decoration: cardDeco(context, 16),
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                thumb(b, tw, th),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${b['title']}',
                          maxLines: detail ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: fs, fontWeight: FontWeight.w600)),
                      if (detail && meta.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(meta,
                            style: TextStyle(
                                fontSize: fs - 2.5, color: softText(context))),
                      ],
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          height: 30,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: Icon(
                                '${b['path'] ?? ''}'.isNotEmpty
                                    ? Icons.menu_book
                                    : Icons.download,
                                size: 15),
                            label: Text(
                                '${b['path'] ?? ''}'.isNotEmpty
                                    ? 'পড়ুন'
                                    : 'ডাউনলোড',
                                style: const TextStyle(fontSize: 12)),
                            onPressed: () => open(b),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget sectionBooks(List<Map<String, Object?>> books) {
    final list = sorted(books);
    if (view <= 2) {
      final cols = view == 0 ? 2 : (view == 1 ? 3 : 4);
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          crossAxisSpacing: 10,
          mainAxisSpacing: 12,
          childAspectRatio: view == 0 ? 0.46 : 0.44,
        ),
        itemCount: list.length,
        itemBuilder: (_, i) => gridItem(list[i]),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(children: [for (final b in list) rowItem(b)]),
    );
  }

  Widget catHead(String title, int n) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text('$title (${bnNum(n)}টি)',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      );

  void viewSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ভিউ বাছুন',
                    style:
                        TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: 1.15,
                  ),
                  itemCount: 9,
                  itemBuilder: (_, i) {
                    final sel = view == i;
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        setState(() => view = i);
                        set(() {});
                        AppSettings.save('bookview', '$i');
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: sel
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).dividerColor,
                            width: sel ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(kBookViewIcons[i], size: 26),
                            const SizedBox(height: 5),
                            Text(kBookViewNames[i],
                                style: const TextStyle(fontSize: 12.5)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                const Text('সাজান (সর্ট)',
                    style:
                        TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (var i = 0; i < kBookSortNames.length; i++)
                      ChoiceChip(
                        label: Text(kBookSortNames[i]),
                        selected: sort == i,
                        onSelected: (_) {
                          setState(() => sort = i);
                          set(() {});
                          AppSettings.save('booksort', '$i');
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('ছোট থেকে বড় ↑'),
                      selected: sortAsc,
                      onSelected: (_) {
                        setState(() => sortAsc = true);
                        set(() {});
                        AppSettings.save('booksortasc', '1');
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('বড় থেকে ছোট ↓'),
                      selected: !sortAsc,
                      onSelected: (_) {
                        setState(() => sortAsc = false);
                        set(() {});
                        AppSettings.save('booksortasc', '0');
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleCats =
        filter == null ? cats : cats.where((c) => c == filter).toList();
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        padding: const EdgeInsets.only(top: 4, bottom: 40),
        children: [
          if (busy) const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          widget.initialCategory == null
                              ? 'বইয়ের সংগ্রহ'
                              : (kBookCatBn[widget.initialCategory] ??
                                  'বইয়ের সংগ্রহ'),
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold)),
                      Text(
                          'ক্যাটাগরি অনুযায়ী সাজানো। চাপলে প্রথমবার ডাউনলোড হয়ে ফোনে সেভ হবে।',
                          style: TextStyle(
                              fontSize: 13, color: softText(context))),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.reorder),
                  tooltip: 'বই সাজান',
                  onPressed: openOrganizer,
                ),
                IconButton(
                  icon: const Icon(Icons.grid_view),
                  tooltip: 'ভিউ ও সর্ট',
                  onPressed: viewSheet,
                ),
                IconButton(
                  icon: const Icon(Icons.sync),
                  tooltip: 'নতুন বই আনুন',
                  onPressed: refresh,
                ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text('সব বই (${bnNum(cloud.length)}টি)'),
                    selected: filter == null,
                    onSelected: (_) => setState(() => filter = null),
                  ),
                ),
                for (final c in cats)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                          '${kBookCatBn[c] ?? c} (${bnNum(catCount(c))}টি)'),
                      selected: filter == c,
                      onSelected: (_) => setState(() => filter = c),
                    ),
                  ),
              ],
            ),
          ),
          if (loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (cloud.isEmpty)
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(20),
              decoration: cardDeco(context, 24),
              child: const Text(
                  'এখনো কোনো বই আসেনি। ইন্টারনেট চালু করে এই পাতা নিচে টেনে রিফ্রেশ করুন।'),
            )
          else
            for (final c in visibleCats) ...[
              catHead(kBookCatBn[c] ?? c, catCount(c)),
              sectionBooks(cloud.where((b) => effCat(b) == c).toList()),
            ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text('আমার নিজের বই',
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                ),
                FilledButton.icon(
                  onPressed: add,
                  icon: const Icon(Icons.add),
                  label: const Text('বই যোগ'),
                ),
              ],
            ),
          ),
          if (mine.isEmpty)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(20),
              decoration: cardDeco(context, 24),
              child: const Text('এখনো নিজের কোনো বই যোগ করেননি।'),
            )
          else
            sectionBooks(mine),
        ],
      ),
    );
  }
}

// বই সাজানোর পাতা: ক্যাটাগরি বদল ও ওপরে-নিচে ক্রম।
// ডেভেলপার টোকেন থাকলে সেভ সার্ভারে যায় (সবার জন্য); না থাকলে
// সাজানো শুধু এই ফোনে থাকে।
class BookOrganizerPage extends StatefulWidget {
  final List<Map<String, Object?>> books;
  final bool isDev;
  final Map<String, List<Object?>> pers;
  const BookOrganizerPage(
      {super.key, required this.books, required this.isDev, required this.pers});
  @override
  State<BookOrganizerPage> createState() => _BookOrganizerPageState();
}

class _BookOrganizerPageState extends State<BookOrganizerPage> {
  // ক্যাটাগরি -> বইয়ের তালিকা (ক্রমে)
  final Map<String, List<Map<String, Object?>>> byCat = {};
  bool saving = false;

  List<String> get catOrder {
    final out = [for (final c in kBookCatOrder) if (byCat.containsKey(c)) c];
    for (final c in byCat.keys) {
      if (!out.contains(c)) out.add(c);
    }
    return out;
  }

  String catOf(Map<String, Object?> b) {
    final server = '${b['cat'] ?? ''}';
    if (widget.isDev) return server;
    final p = widget.pers['${b['cid']}'];
    return p != null ? '${p[0]}' : server;
  }

  int posOf(Map<String, Object?> b) {
    if (!widget.isDev) {
      final p = widget.pers['${b['cid']}'];
      if (p != null && p.length > 1) {
        final v = int.tryParse('${p[1]}');
        if (v != null) return v;
      }
      return 100000 + ((b['ord'] as int?) ?? 9999);
    }
    return (b['ord'] as int?) ?? 9999;
  }

  @override
  void initState() {
    super.initState();
    for (final b in widget.books) {
      byCat.putIfAbsent(catOf(b), () => []).add(b);
    }
    for (final l in byCat.values) {
      l.sort((a, b) => posOf(a).compareTo(posOf(b)));
    }
  }

  void move(String cat, int i, int dir) {
    final l = byCat[cat]!;
    final j = i + dir;
    if (j < 0 || j >= l.length) return;
    setState(() {
      final t = l[i];
      l[i] = l[j];
      l[j] = t;
    });
  }

  void toCat(String from, int i, String to) {
    if (from == to) return;
    setState(() {
      final b = byCat[from]!.removeAt(i);
      byCat.putIfAbsent(to, () => []).add(b);
    });
  }

  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    String msg;
    if (widget.isDev) {
      final entries = <List<String>>[
        for (final c in catOrder)
          for (final b in byCat[c]!) ['${b['cid']}', c],
      ];
      msg = await DevSync.pushArrangement(entries);
      if (msg.contains('✔')) await Catalog.sync();
    } else {
      final out = <String, List<Object?>>{};
      for (final c in catOrder) {
        final l = byCat[c]!;
        for (var i = 0; i < l.length; i++) {
          out['${l[i]['cid']}'] = [c, i];
        }
      }
      await AppSettings.save('bookarrange', jsonEncode(out));
      msg = 'আপনার সাজানো এই ফোনে সেভ হয়েছে ✔';
    }
    if (!mounted) return;
    setState(() => saving = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
    if (msg.contains('✔')) Navigator.pop(context, true);
  }

  Future<void> resetMine() async {
    await AppSettings.save('bookarrange', '');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সার্ভারের সাজানো ফিরিয়ে আনা হয়েছে')));
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('বই সাজান'),
        actions: [
          if (!widget.isDev)
            IconButton(
              icon: const Icon(Icons.restart_alt),
              tooltip: 'সার্ভারের সাজানো ফিরিয়ে আনুন',
              onPressed: saving ? null : resetMine,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 90),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              widget.isDev
                  ? 'ডেভেলপার মোড: সেভ করলে সবার অ্যাপে এই সাজানোই যাবে।'
                  : 'আমার সাজানো: এই সাজানো শুধু আপনার ফোনেই থাকবে।',
              style: TextStyle(fontSize: 13, color: softText(context)),
            ),
          ),
          for (final c in catOrder) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
              child: Text(
                  '${c.isEmpty ? 'অন্যান্য বই' : (kBookCatBn[c] ?? c)} (${bnNum(byCat[c]!.length)}টি)',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            for (var i = 0; i < byCat[c]!.length; i++)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Container(
                  decoration: cardDeco(context, 16),
                  padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('${byCat[c]![i]['title']}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w600)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.arrow_upward, size: 20),
                        tooltip: 'ওপরে',
                        onPressed: i == 0 ? null : () => move(c, i, -1),
                      ),
                      IconButton(
                        icon: const Icon(Icons.arrow_downward, size: 20),
                        tooltip: 'নিচে',
                        onPressed: i == byCat[c]!.length - 1
                            ? null
                            : () => move(c, i, 1),
                      ),
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.drive_file_move_outline,
                            size: 20),
                        tooltip: 'ক্যাটাগরি বদলান',
                        onSelected: (to) => toCat(c, i, to),
                        itemBuilder: (_) => [
                          for (final t in catOrder)
                            if (t != c)
                              PopupMenuItem(
                                value: t,
                                child: Text(
                                    t.isEmpty ? 'অন্যান্য বই' : (kBookCatBn[t] ?? t)),
                              ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: saving ? null : save,
            icon: saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save),
            label: Text(widget.isDev ? 'সার্ভারে সেভ করুন' : 'আমার সাজানো সেভ করুন'),
          ),
        ),
      ),
    );
  }
}

// সাইড মেনুর "গ্রামার বই" থেকে: একই পাতা, গ্রামার ক্যাটাগরি আগে বাছাই করা
class GrammarBooksPage extends StatelessWidget {
  const GrammarBooksPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('গ্রামার বই')),
      body: const LibraryPage(initialCategory: 'Grammar'),
    );
  }
}

class BookPage extends StatefulWidget {
  final Map<String, Object?> book;
  const BookPage({super.key, required this.book});
  @override
  State<BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<BookPage> {
  List<Map<String, Object?>> list = [];
  late int count = (widget.book['chapters'] as int?) ?? 0;
  bool loading = true;
  BookTrackInfo? trackInfo;
  bool audioHave = false;
  Set<int> chapterAudioHave = {};
  Map<int, String> chapterFiles = {};
  bool wholeBusy = false;
  late String? localPath = widget.book['path'] as String?;

  String get bookKey =>
      (widget.book['cid'] as String?) ?? 'localbook_$id';
  bool get hasWhole =>
      localPath != null &&
      localPath!.isNotEmpty &&
      File(localPath!).existsSync();

  bool get isCloud => widget.book['cid'] != null;
  int get id => widget.book['id'] as int;
  late String _title = '${widget.book['title']}';
  late String _thumb = resolveCoverThumb(widget.book);
  String get title => _title;

  @override
  void initState() {
    super.initState();
    BookAudioFiles.changed.addListener(_audioRefresh);
    ChapterDownloads.changed.addListener(_audioRefresh);
    load();
  }

  @override
  void dispose() {
    BookAudioFiles.changed.removeListener(_audioRefresh);
    ChapterDownloads.changed.removeListener(_audioRefresh);
    super.dispose();
  }

  void _audioRefresh() async {
    final pack = trackInfo?.pack;
    if (pack != null) {
      audioHave = await BookAudioFiles.downloaded(pack);
      chapterAudioHave = {
        for (final c in trackInfo?.chapters ?? const <BookChapterInfo>[])
          if (await BookAudioFiles.chapterDownloaded(pack, c.tracks)) c.no
      };
    }
    chapterFiles = await ChapterDownloads.forBook(bookKey);
    if (mounted) setState(() {});
  }

  void _snack(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> load() async {
    // সার্ভার থেকে অধ্যায়/ট্র্যাক মিল (থাকলে অধ্যায় তালিকা ও অডিও বার)
    trackInfo ??= await BookTracks.forBook(
        cid: widget.book['cid'] as String?, title: title);
    final pack = trackInfo?.pack;
    if (pack != null) {
      audioHave = await BookAudioFiles.downloaded(pack);
      chapterAudioHave = {
        for (final c in trackInfo?.chapters ?? const <BookChapterInfo>[])
          if (await BookAudioFiles.chapterDownloaded(pack, c.tracks)) c.no
      };
    }
    if ((trackInfo?.chapters.length ?? 0) > count) {
      count = trackInfo!.chapters.length;
    }
    if (count <= 0) {
      if (!mounted) return;
      setState(() {
        list = [];
        loading = false;
      });
      return;
    }
    final r = await BookDb.chapters(id, count);
    final cid = widget.book['cid'] as String?;
    var rows = <Map<String, Object?>>[...r];
    if (cid != null) {
      final local = await _localMap('chapterlocal');
      rows = <Map<String, Object?>>[
        for (final c in r)
          if (local['${cid}_${c['no']}'] is Map)
            {
              ...c,
              'title': '${(local['${cid}_${c['no']}'] as Map)['title']}',
              'page': (local['${cid}_${c['no']}'] as Map)['page'],
            }
          else
            c
      ];
    }
    final serverCh = trackInfo?.chapters ?? const <BookChapterInfo>[];
    if (serverCh.isNotEmpty) {
      rows = [
        for (final c in rows)
          if (serverCh.any((e) => e.no == c['no']))
            {
              ...c,
              'title': serverCh.firstWhere((e) => e.no == c['no']).title,
              'page': serverCh.firstWhere((e) => e.no == c['no']).page,
              'tracks': serverCh.firstWhere((e) => e.no == c['no']).tracks,
              'bn': serverCh.firstWhere((e) => e.no == c['no']).bn,
              'pron': serverCh.firstWhere((e) => e.no == c['no']).pron,
              'pdf': serverCh.firstWhere((e) => e.no == c['no']).pdf,
              'audio': serverCh.firstWhere((e) => e.no == c['no']).audio,
              'pdfSize': serverCh.firstWhere((e) => e.no == c['no']).pdfSize,
              'audioSize':
                  serverCh.firstWhere((e) => e.no == c['no']).audioSize,
              'pdfOffset':
                  serverCh.firstWhere((e) => e.no == c['no']).pdfOffset,
              'audioOffset':
                  serverCh.firstWhere((e) => e.no == c['no']).audioOffset,
            }
          else
            c
      ];
    }
    chapterFiles = await ChapterDownloads.forBook(bookKey);
    if (!mounted) return;
    setState(() {
      list = rows;
      loading = false;
    });
  }

  // সম্পূর্ণ বই একবারে ডাউনলোড (শুধু চাপলেই; অটো নয়)
  Future<void> downloadWhole() async {
    final cid = widget.book['cid'] as String?;
    if (cid == null || wholeBusy) return;
    if (hasWhole) {
      openReader(1, '');
      return;
    }
    setState(() => wholeBusy = true);
    final got = await downloadDrivePdf(context, cid, title);
    if (!mounted) return;
    setState(() => wholeBusy = false);
    if (got == null) {
      _snack('ডাউনলোড হয়নি। ইন্টারনেট দেখুন।');
      return;
    }
    localPath = got;
    await BookDb.setPath(id, got);
    if (mounted) setState(() {});
    _snack('পুরো বই ডাউনলোড হয়েছে');
  }

  Future<void> deleteWhole() async {
    final path = localPath;
    if (path != null && path.isNotEmpty) {
      try {
        await File(path).delete();
      } catch (_) {}
    }
    localPath = null;
    await BookDb.setPath(id, null);
    if (mounted) setState(() {});
    _snack('বইয়ের ডাউনলোড মুছে ফেলা হয়েছে (অধ্যায়ের সেভ থাকল)');
  }

  Future<void> downloadAudioPack() async {
    final pack = trackInfo?.pack;
    if (pack == null || audioHave) return;
    final ok = await BookAudioFiles.download(pack);
    if (!mounted) return;
    setState(() => audioHave = ok);
    _snack(ok
        ? 'পুরো বইয়ের অডিও ডাউনলোড হয়েছে'
        : 'অডিও ডাউনলোড হয়নি। ইন্টারনেট দেখুন।');
  }

  // শুধু এই অধ্যায়ের PDF: split থাকলে সেটাই নামে; না থাকলে পুরো বই
  // একবার নামিয়ে অধ্যায়ের পেজ আলাদা সেভ হয় (আগে জানিয়ে নেওয়া হয়)।
  Future<void> downloadChapter(Map<String, Object?> c) async {
    final no = c['no'] as int;
    if (chapterFiles.containsKey(no)) {
      _snack('এই অধ্যায় আগেই ডাউনলোড করা আছে');
      return;
    }
    final split = '${c['pdf'] ?? ''}'.trim();
    final pdfOffset = (c['pdfOffset'] as int?) ?? -1;
    final pdfSize = (c['pdfSize'] as int?) ?? 0;
    if ((trackInfo?.bundle.isNotEmpty ?? false) &&
        pdfOffset >= 0 &&
        pdfSize > 0) {
      final got = await ChapterDownloads.downloadRange(
          bookKey, no, trackInfo!.bundle, pdfOffset, pdfSize);
      _audioRefresh();
      _snack(got != null
          ? 'অধ্যায় ${bnNum(no)} ডাউনলোড হয়েছে'
          : 'ডাউনলোড হয়নি। ইন্টারনেট দেখুন।');
      return;
    }
    if (split.isNotEmpty) {
      final got = await ChapterDownloads.downloadSplit(bookKey, no, split);
      _audioRefresh();
      _snack(got != null
          ? 'অধ্যায় ${bnNum(no)} ডাউনলোড হয়েছে'
          : 'ডাউনলোড হয়নি। ইন্টারনেট দেখুন।');
      return;
    }
    final page = (c['page'] as int?) ?? 0;
    if (page < 1) {
      _snack('এই অধ্যায়ের পৃষ্ঠা জানা নেই, আলাদা করা যাবে না। পুরো বই পড়ুন।');
      return;
    }
    if (!hasWhole) {
      final sz = bnSize((widget.book['size'] as int?) ?? 0);
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('অধ্যায় ডাউনলোড'),
          content: Text(
              'সার্ভারে অধ্যায়ের আলাদা ফাইল নেই। প্রথমবার পুরো বইটা একবার ডাউনলোড হবে${sz.isEmpty ? '' : ' ($sz)'}, তারপর এই অধ্যায়ের পেজ আলাদা করে সেভ থাকবে। পরের অধ্যায়ে আর পুরো বই নামাতে হবে না।'),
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
      await downloadWhole();
      if (!hasWhole) return;
    }
    final idx = list.indexWhere((e) => e['no'] == no);
    final end = (idx >= 0 && idx + 1 < list.length)
        ? (((list[idx + 1]['page'] as int?) ?? 0) - 1)
        : 0;
    final got =
        await ChapterDownloads.extract(bookKey, no, localPath!, page, end);
    _audioRefresh();
    _snack(got != null
        ? 'অধ্যায় ${bnNum(no)} আলাদা সেভ হয়েছে'
        : 'অধ্যায় আলাদা করা যায়নি। পুরো বই থেকে পড়ুন।');
  }

  Future<void> openReader(int page, String sub, {int track = 0}) async {
    var path = await vaultMigrate(localPath);
    if (path != localPath && path != null) {
      localPath = path;
      await BookDb.setPath(id, path);
    }
    final cid = widget.book['cid'] as String?;
    final missing = path == null || path.isEmpty || !File(path).existsSync();
    if (missing && cid != null) {
      final got = await downloadDrivePdf(context, cid, title);
      if (!mounted) return;
      if (got == null) {
        if (await Catalog.wasRemoved(cid)) {
          if (mounted) Navigator.pop(context);
          return;
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'ডাউনলোড হয়নি। ইন্টারনেট দেখুন। ফাইলটি Google Drive-এ "Anyone with the link" করা আছে কিনা দেখুন।')));
        return;
      }
      path = got;
      localPath = got;
      await BookDb.setPath(id, got);
    }
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfReaderPage(
          title: sub.isEmpty ? title : '$title – $sub',
          path: path,
          url: widget.book['url'] as String?,
          startPage: page < 1 ? 1 : page,
          audioPack: trackInfo?.pack,
          initialTrack: track,
        ),
      ),
    );
  }

  Future<void> openChapter(Map<String, Object?> c) async {
    // অধ্যায়ে চাপ = ওই অধ্যায়ের PDF। আলাদা সেভ থাকলে শুধু ওই অংশ,
    // না থাকলে পুরো বইয়ের ওই পৃষ্ঠা (প্রথমবার চাপলেই পুরো বই নামবে)।
    // ওপরে অডিও বার ওই অধ্যায়ের প্রথম ট্র্যাক থেকে (লিসেনিং অধ্যায় অনুযায়ী)।
    final tracks = (c['tracks'] as List<int>?) ?? const <int>[];
    final saved = chapterFiles[c['no']];
    if (saved != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfReaderPage(
            title: '$title – ${c['title']}',
            path: saved,
            startPage: 1,
            audioPack: trackInfo?.pack,
            initialTrack: tracks.isNotEmpty ? tracks.first : 0,
          ),
        ),
      );
      return;
    }
    final split = '${c['pdf'] ?? ''}'.trim();
    final pdfOffset = (c['pdfOffset'] as int?) ?? -1;
    final pdfSize = (c['pdfSize'] as int?) ?? 0;
    final hasRange = (trackInfo?.bundle.isNotEmpty ?? false) &&
        pdfOffset >= 0 &&
        pdfSize > 0;
    if (hasRange || split.isNotEmpty) {
      final splitPath = hasRange
          ? await ChapterDownloads.downloadRange(
              bookKey, c['no'] as int, trackInfo!.bundle, pdfOffset, pdfSize)
          : await ChapterDownloads.downloadSplit(
              bookKey, c['no'] as int, split);
      _audioRefresh();
      if (!mounted) return;
      if (splitPath == null) {
        _snack('অধ্যায় ডাউনলোড হয়নি। ইন্টারনেট দেখুন।');
        return;
      }
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfReaderPage(
            title: '$title – ${c['title']}',
            path: splitPath,
            startPage: 1,
            audioPack: trackInfo?.pack,
            initialTrack: tracks.isNotEmpty ? tracks.first : 0,
          ),
        ),
      );
      return;
    }
    final page = (c['page'] as int?) ?? 0;
    openReader(page, '${c['title']}',
        track: tracks.isNotEmpty ? tracks.first : 0);
  }

  Future<void> toggleDone(Map<String, Object?> c) async {
    final now = (c['done'] as int?) == 1;
    await BookDb.setDone(id, c['no'] as int, !now);
    load();
  }

  Future<void> editChapter(Map<String, Object?> c) async {
    final t = TextEditingController(text: '${c['title']}');
    final pg = TextEditingController(
        text: ((c['page'] as int?) ?? 0) > 0 ? '${c['page']}' : '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('অধ্যায় ${c['no']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: t,
              decoration: const InputDecoration(
                  labelText: 'অধ্যায়ের নাম', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: pg,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'PDF-এর কত নম্বর পৃষ্ঠা থেকে শুরু',
                  border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('সংরক্ষণ')),
        ],
      ),
    );
    if (ok != true) return;
    final name = t.text.trim().isEmpty ? 'অধ্যায় ${c['no']}' : t.text.trim();
    final page = parseNum(pg.text) ?? 0;
    await BookDb.setChapter(id, c['no'] as int, name, page);
    load();
    final cid = widget.book['cid'] as String?;
    if (cid != null) {
      // টোকেন থাকলে সার্ভারে (সবাই পাবেন), না থাকলে শুধু এই ফোনে
      final msg = await DevSync.pushChapter(
          cid: cid, no: c['no'] as int, title: name, page: page, count: count);
      if (msg.contains('✔')) {
        await _saveLocalEntry('chapterlocal', '${cid}_${c['no']}', null);
      } else {
        await _saveLocalEntry('chapterlocal', '${cid}_${c['no']}',
            {'title': name, 'page': page});
      }
      if (msg.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Future<void> bulk() async {
    final t = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('সব অধ্যায় একসঙ্গে বসান'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                  'প্রতি লাইনে একটি অধ্যায়। আগে পৃষ্ঠা নম্বর, তারপর | চিহ্ন, তারপর নাম। উদাহরণ:\n5|한글 익히기 I\n12|한글 익히기 II\n20|교실 한국어',
                  style: TextStyle(fontSize: 13)),
              const SizedBox(height: 10),
              TextField(
                controller: t,
                minLines: 6,
                maxLines: 12,
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('প্রয়োগ')),
        ],
      ),
    );
    if (ok != true) return;
    final lines = t.text
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final rows = <List<Object>>[];
    for (var i = 0; i < lines.length && i < count; i++) {
      final parts = lines[i].split('|');
      var page = 0;
      var name = lines[i];
      if (parts.length >= 2) {
        page = parseNum(parts.first) ?? 0;
        name = parts.sublist(1).join('|').trim();
      }
      if (name.isEmpty) name = 'অধ্যায় ${i + 1}';
      await BookDb.setChapter(id, i + 1, name, page);
      rows.add([name, page]);
    }
    load();
    final cid = widget.book['cid'] as String?;
    if (cid != null && rows.isNotEmpty) {
      final msg = await DevSync.pushChapterList(cid, rows, count);
      if (!msg.contains('✔')) {
        for (var i = 0; i < rows.length; i++) {
          await _saveLocalEntry('chapterlocal', '${cid}_${i + 1}',
              {'title': rows[i][0], 'page': rows[i][1]});
        }
      }
      if (msg.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Future<void> changeCount() async {
    final c = TextEditingController(text: '${count > 0 ? count : 60}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('অধ্যায় সংখ্যা'),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('সংরক্ষণ')),
        ],
      ),
    );
    if (ok != true) return;
    final n = (parseNum(c.text) ?? 60).clamp(1, 500).toInt();
    await BookDb.setCount(id, n);
    count = n;
    load();
    final cid = widget.book['cid'] as String?;
    if (cid != null) {
      final msg = await DevSync.pushBookChapters(cid, n);
      if (msg.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Future<void> chaptersOff() async {
    await BookDb.setCount(id, 0);
    count = 0;
    load();
    final cid = widget.book['cid'] as String?;
    if (cid != null) {
      final msg = await DevSync.pushBookChapters(cid, 0);
      if (msg.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Future<void> gotoPage() async {
    final n = await askNumber(context, 9999, title: 'কত নম্বর পৃষ্ঠায় যাবেন?');
    if (n == null) return;
    openReader(n, '');
  }

  Widget simpleBody() {
    final thumb = _thumb;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 220,
              height: 300,
              decoration: cardDeco(context, 26),
              clipBehavior: Clip.antiAlias,
              child: BookCoverImage(
                  thumb: thumb,
                  colors: const [Color(0xFF5B4BDB), Color(0xFFB65CFF)]),
            ),
            const SizedBox(height: 18),
            Text(title,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                SizedBox(
                  height: 38,
                  child: FilledButton.icon(
                    icon: Icon(hasWhole ? Icons.menu_book : Icons.download,
                        size: 17),
                    label: Text(hasWhole ? 'পড়া শুরু করুন' : 'পুরো বই ডাউনলোড',
                        style: const TextStyle(fontSize: 13.5)),
                    onPressed: wholeBusy
                        ? null
                        : () =>
                            hasWhole ? openReader(1, '') : downloadWhole(),
                  ),
                ),
                SizedBox(
                  height: 38,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.pin_outlined, size: 17),
                    label: const Text('পৃষ্ঠা নম্বরে যান',
                        style: TextStyle(fontSize: 13.5)),
                    onPressed: gotoPage,
                  ),
                ),
                if (trackInfo?.pack != null)
                  SizedBox(
                    height: 38,
                    child: OutlinedButton.icon(
                      icon: Icon(
                          audioHave
                              ? Icons.download_done
                              : Icons.headphones,
                          size: 17),
                      label: Text(audioHave ? 'পুরো অডিও আছে' : 'পুরো অডিও ডাউনলোড',
                          style: const TextStyle(fontSize: 13.5)),
                      onPressed: audioHave ? null : downloadAudioPack,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // বই সংশোধন: টোকেন থাকলে সার্ভারে (সবাই পাবেন), না থাকলে
  // শুধু এই ফোনে (local override, সার্ভার সিঙ্কে মুছবে না)
  Future<void> editBook() async {
    final cid = widget.book['cid'] as String?;
    if (cid == null) return;
    final t = TextEditingController(text: _title);
    final cat = TextEditingController(text: '${widget.book['cat'] ?? ''}');
    final cov = TextEditingController(text: _thumb);
    String? picked;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('বই সংশোধন'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (picked != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(File(picked!),
                        height: 160, fit: BoxFit.cover),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ActionChip(
                    avatar: const Icon(Icons.photo_library, size: 18),
                    label: const Text('গ্যালারি থেকে কভার'),
                    onPressed: () async {
                      try {
                        final x = await ImagePicker().pickImage(
                            source: ImageSource.gallery,
                            maxWidth: 900,
                            imageQuality: 90);
                        if (x != null) setD(() => picked = x.path);
                      } catch (_) {}
                    },
                  ),
                ),
                TextField(
                  controller: t,
                  decoration: const InputDecoration(
                      labelText: 'বইয়ের নাম', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: cat,
                  decoration: const InputDecoration(
                      labelText: 'ক্যাটাগরি', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: cov,
                  decoration: const InputDecoration(
                      labelText: 'কভারের লিংক', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('বাতিল')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('সংরক্ষণ')),
          ],
        ),
      ),
    );
    if (ok != true || t.text.trim().isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    var cover = cov.text.trim();
    String msg;
    if (await DevSync.enabled()) {
      if (picked != null) {
        final url = await DevSync.uploadImageB64(
            'data/book-cover-corr/$cid.jpg.b64', picked!);
        if (url == null) {
          messenger.showSnackBar(
              const SnackBar(content: Text('কভার সার্ভারে পাঠানো যায়নি')));
          return;
        }
        cover = url;
      }
      msg = await DevSync.pushBook(
          cid: cid,
          title: t.text.trim(),
          category: cat.text.trim(),
          cover: cover);
      if (msg.contains('✔')) {
        await _saveLocalEntry('booklocal', cid, null);
      } else {
        await _saveLocalEntry('booklocal', cid,
            {'title': t.text.trim(), 'cat': cat.text.trim(), 'thumb': cover});
        msg = '$msg — সংশোধন এই ফোনে সেভ আছে';
      }
    } else {
      if (picked != null) {
        try {
          final dir = await getApplicationDocumentsDirectory();
          final dest = '${dir.path}/book_cover_local_$cid.jpg';
          await File(picked!).copy(dest);
          cover = dest;
        } catch (_) {}
      }
      await _saveLocalEntry('booklocal', cid,
          {'title': t.text.trim(), 'cat': cat.text.trim(), 'thumb': cover});
      msg = 'শুধু এই ফোনে সেভ হয়েছে (সার্ভারে যায়নি)';
    }
    if (!mounted) return;
    setState(() {
      _title = t.text.trim();
      _thumb = cover;
    });
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  }

  // বইয়ের হেডার: বড় কভার, পাশে নাম/তথ্য, নিচে ছোট বাটন —
  // পুরো বই ডাউনলোড ও পুরো অডিও ডাউনলোড (দুটোই শুধু চাপলে)।
  Widget headerCard() {
    final pack = trackInfo?.pack;
    final dlAudio = pack == null ? null : BookAudioFiles.progress[pack.id];
    final sz = bnSize((widget.book['size'] as int?) ?? 0);
    final done = list.where((c) => (c['done'] as int?) == 1).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Container(
        decoration: cardDeco(context, 18),
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 104,
              height: 142,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: const Color(0xFFD4AF37).withOpacity(0.55),
                    width: 1.1),
              ),
              clipBehavior: Clip.antiAlias,
              child: BookCoverImage(
                  thumb: _thumb, colors: _covers[id % _covers.length]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16.5, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (sz.isNotEmpty) sz,
                      '${bnNum(count)} অধ্যায়',
                      if (done > 0) '${bnNum(done)}টি শেষ',
                      if (chapterFiles.isNotEmpty)
                        '${bnNum(chapterFiles.length)} অধ্যায় সেভ',
                    ].join(' • '),
                    style:
                        TextStyle(fontSize: 12.5, color: softText(context)),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        height: 34,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12)),
                          icon: wholeBusy
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2))
                              : Icon(
                                  hasWhole
                                      ? Icons.menu_book
                                      : Icons.download,
                                  size: 16),
                          label: Text(
                              hasWhole ? 'পুরো বই পড়ুন' : 'পুরো বই ডাউনলোড',
                              style: const TextStyle(fontSize: 12.5)),
                          onPressed: wholeBusy
                              ? null
                              : () => hasWhole
                                  ? openReader(1, '')
                                  : downloadWhole(),
                        ),
                      ),
                      if (pack != null)
                        SizedBox(
                          height: 34,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12)),
                            icon: dlAudio != null
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2))
                                : Icon(
                                    audioHave
                                        ? Icons.download_done
                                        : Icons.headphones,
                                    size: 16),
                            label: Text(
                                audioHave ? 'অডিও আছে' : 'অডিও ডাউনলোড',
                                style: const TextStyle(fontSize: 12.5)),
                            onPressed: audioHave || dlAudio != null
                                ? null
                                : downloadAudioPack,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // কমপ্যাক্ট অধ্যায় সারি: নম্বর + কোরিয়ান শিরোনাম এক লাইনে,
  // নিচে ছোট বাংলা অর্থ • পৃষ্ঠা, ডানে ছোট গোল অডিও ডাউনলোড বাটন।
  Widget tile(Map<String, Object?> c) {
    final done = (c['done'] as int?) == 1;
    final dark = isDark(context);
    final bg = done
        ? (dark ? const Color(0xFF2F6B45) : const Color(0xFFD8EBCB))
        : cardBg(context);
    final tracks = (c['tracks'] as List<int>?) ?? const <int>[];
    final pack = trackInfo?.pack;
    final hasAudio = pack != null && tracks.isNotEmpty;
    final dl = pack == null
        ? null
        : BookAudioFiles.progress['${pack.id}_ch${c['no']}'];
    final chapterAudioSaved = chapterAudioHave.contains(c['no']);
    final bn = '${c['bn'] ?? ''}'.trim();
    final pron = '${c['pron'] ?? ''}'.trim();
    final page = (c['page'] as int?) ?? 0;
    // শিরোনামের নিচে ছোট ফন্টে উচ্চারণ ও বাংলা অর্থ
    final sub = [
      if (pron.isNotEmpty) pron,
      if (bn.isNotEmpty) bn,
      if (page > 0) 'পৃষ্ঠা ${bnNum(page)}',
      if (tracks.isNotEmpty) '🎧 ${bnNum(tracks.length)}টি ট্র্যাক',
    ].join(' • ');
    final chSaved = chapterFiles.containsKey(c['no']);
    final chBusy =
        ChapterDownloads.busy.contains('${bookKey}_${c['no']}');
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: Container(
        decoration: cardDeco(context, 12, bg),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => openChapter(c),
            onLongPress: () => editChapter(c),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 34,
                    child: Text('${c['no']}.',
                        maxLines: 1,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${c['title']}',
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
                                  fontSize: 12, color: softText(context))),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 36, minHeight: 36),
                    tooltip: chSaved
                        ? 'অধ্যায় ডাউনলোড করা আছে'
                        : 'শুধু এই অধ্যায় ডাউনলোড',
                    icon: chBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child:
                                CircularProgressIndicator(strokeWidth: 2))
                        : Icon(
                            chSaved
                                ? Icons.download_done
                                : Icons.download_for_offline_outlined,
                            size: 21,
                            color:
                                chSaved ? const Color(0xFF2F9E5F) : null),
                    onPressed: chBusy ? null : () => downloadChapter(c),
                  ),
                  if (hasAudio)
                    Material(
                      color: chapterAudioSaved
                          ? const Color(0xFF2F9E5F)
                          : (dark ? Colors.white : const Color(0xFF222222)),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: chapterAudioSaved || dl != null
                            ? null
                            : () async {
                                BookChapterInfo? chapter;
                                for (final e
                                    in trackInfo?.chapters ??
                                        const <BookChapterInfo>[]) {
                                  if (e.no == c['no']) chapter = e;
                                }
                                // শুধু এই অধ্যায়ের অডিও নামবে
                                // (bundle Range / অধ্যায় zip);
                                // পুরো অডিও প্যাক কখনো নয়।
                                final ok = chapter == null
                                    ? false
                                    : await BookAudioFiles.downloadChapter(
                                        pack, chapter);
                                _audioRefresh();
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                        content: Text(ok
                                            ? 'এই অধ্যায়ের অডিও ডাউনলোড হয়েছে'
                                            : 'অডিও ডাউনলোড হয়নি। ইন্টারনেট দেখুন।')));
                              },
                        child: SizedBox(
                          width: 34,
                          height: 34,
                          child: dl != null
                              ? Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      value: dl > 0 ? dl : null,
                                      color: dark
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
                                      : (dark
                                          ? Colors.black
                                          : Colors.white)),
                        ),
                      ),
                    ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 36, minHeight: 36),
                    icon: Icon(
                      done ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: done ? const Color(0xFF00B000) : Colors.grey,
                      size: 22,
                    ),
                    onPressed: () => toggleDone(c),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.menu_book),
            tooltip: 'PDF পড়ুন',
            onPressed: () => openReader(1, ''),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'delwhole') deleteWhole();
              if (v == 'edit') editBook();
              if (v == 'bulk') bulk();
              if (v == 'count' || v == 'on') changeCount();
              if (v == 'off') chaptersOff();
            },
            itemBuilder: (c) => [
              if (hasWhole)
                const PopupMenuItem(
                    value: 'delwhole',
                    child: Text('বইয়ের ডাউনলোড মুছুন')),
              if (isCloud)
                const PopupMenuItem(
                    value: 'edit', child: Text('বই সংশোধন (নাম/কভার)')),
              if (count > 0)
                const PopupMenuItem(
                    value: 'bulk', child: Text('অধ্যায়ের নাম একসঙ্গে বসান')),
              if (count > 0)
                const PopupMenuItem(
                    value: 'count', child: Text('অধ্যায় সংখ্যা বদলান')),
              if (count > 0)
                const PopupMenuItem(
                    value: 'off', child: Text('অধ্যায় সিস্টেম বন্ধ করুন')),
              if (count == 0)
                const PopupMenuItem(
                    value: 'on', child: Text('অধ্যায় সিস্টেম চালু করুন')),
            ],
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : count == 0
              ? simpleBody()
              : ListView.builder(
                  padding: const EdgeInsets.only(top: 8, bottom: 30),
                  itemCount: list.length + 1,
                  itemBuilder: (c, i) =>
                      i == 0 ? headerCard() : tile(list[i - 1]),
                ),
    );
  }
}
