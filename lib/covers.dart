import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

// PDF বইয়ের কভার: ডেভেলপারের দেওয়া ছবি (ফোনে জমা থাকে), না থাকলে সুন্দর নিজস্ব নকশা
class BookCoverImage extends StatefulWidget {
  final String thumb;
  final List<Color> colors;
  const BookCoverImage({super.key, required this.thumb, required this.colors});
  @override
  State<BookCoverImage> createState() => _BookCoverImageState();
}

class _BookCoverImageState extends State<BookCoverImage> {
  File? file;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(BookCoverImage old) {
    super.didUpdateWidget(old);
    if (old.thumb != widget.thumb) {
      file = null;
      _load();
    }
  }

  Future<void> _load() async {
    final t = widget.thumb.trim();
    // নিজের ফোনে বাছা কভার (local ফাইলের পথ)
    if (!t.startsWith('http')) {
      if (t.isNotEmpty && await File(t).exists() && mounted) {
        setState(() => file = File(t));
      }
      return;
    }
    try {
      final base = await getApplicationDocumentsDirectory();
      final d = Directory('${base.path}/covers');
      if (!await d.exists()) await d.create(recursive: true);
      // স্থির ক্যাশ নাম (hashCode প্রতি রানে বদলাতে পারে, তাই FNV-1a)
      var h = 0x811c9dc5;
      for (final c in t.codeUnits) {
        h = ((h ^ c) * 0x01000193) & 0xffffffff;
      }
      final f = File('${d.path}/v2_$h.img');
      if (await f.exists()) {
        if (mounted && widget.thumb == t) setState(() => file = f);
        return;
      }
      List<int>? bytes;
      for (var attempt = 0; attempt < 2 && bytes == null; attempt++) {
        try {
          final r =
              await http.get(Uri.parse(t)).timeout(const Duration(seconds: 20));
          if (r.statusCode != 200 || r.bodyBytes.length < 800) continue;
          // ডেভেলপারের সংশোধিত কভার .b64 লেখা হিসেবে থাকে
          final b = t.endsWith('.b64')
              ? base64Decode(
                  utf8.decode(r.bodyBytes).replaceAll(RegExp(r'\s'), ''))
              : r.bodyBytes;
          // আসল ছবি কিনা যাচাই (JPG/PNG/WebP/GIF)
          final isImg = b.length > 800 &&
              ((b[0] == 0xFF && b[1] == 0xD8) ||
                  (b[0] == 0x89 && b[1] == 0x50) ||
                  (b[0] == 0x47 && b[1] == 0x49) ||
                  (b.length > 12 &&
                      b[0] == 0x52 &&
                      b[8] == 0x57 &&
                      b[9] == 0x45));
          if (isImg) bytes = b;
        } catch (_) {}
      }
      if (bytes == null) return;
      await f.writeAsBytes(bytes);
      if (mounted && widget.thumb == t) setState(() => file = f);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final f = file;
    if (f != null) {
      return SizedBox.expand(
        child: Image.file(
          f,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          cacheWidth: 600,
          filterQuality: FilterQuality.medium,
          errorBuilder: (c, e, s) => _generated(),
        ),
      );
    }
    return _generated();
  }

  Widget _generated() {
    final c = widget.colors;
    return SizedBox.expand(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: c,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -30,
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.10),
                ),
              ),
            ),
            Positioned(
              left: -20,
              bottom: 30,
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.08),
                ),
              ),
            ),
            Align(
              alignment: const Alignment(0, -0.25),
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: Colors.white.withOpacity(0.18),
                  border: Border.all(color: Colors.white.withOpacity(0.45)),
                ),
                child: const Icon(Icons.menu_book_rounded,
                    color: Colors.white, size: 36),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
