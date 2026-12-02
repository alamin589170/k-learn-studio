import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'images.dart';
import 'style.dart';
import 'vocab.dart';
import 'examples.dart';
import 'wordimg.dart';
import 'settings.dart';
import 'package:url_launcher/url_launcher.dart';
class FlipCard extends StatefulWidget {
  final Word word;
  const FlipCard({super.key, required this.word});
  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 320));
  String? path;
  bool busy = true;

  @override
  void initState() {
    super.initState();
    loadImage();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Future<void> loadImage() async {
    final w = widget.word;
    File? f;
    try {
      f = await WordImg.fetch(w, alive: () => mounted);
    } catch (_) {}
    String? p = f?.path;
    if (p == null) {
      try {
        p = await Images.get(w.id!);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      path = p;
      busy = false;
    });
  }

  Future<void> changeImage() async {
    final id = widget.word.id!;
    final act = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.travel_explore),
              title: const Text('ইন্টারনেট থেকে অন্য ছবি'),
              onTap: () => Navigator.pop(ctx, 'net'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('গ্যালারি থেকে'),
              onTap: () => Navigator.pop(ctx, 'gal'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('ক্যামেরা দিয়ে তুলুন'),
              onTap: () => Navigator.pop(ctx, 'cam'),
            ),
            ListTile(
                  leading: const Icon(Icons.search),
                  title: const Text('Google-এ ছবি খুঁজুন'),
                  onTap: () => Navigator.pop(ctx, 'google'),
                ),
                ListTile(
                  leading: const Icon(Icons.push_pin),
                  title: const Text('Pinterest-এ ছবি খুঁজুন'),
                  onTap: () => Navigator.pop(ctx, 'pinterest'),
                ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('ছবি সরান'),
              onTap: () => Navigator.pop(ctx, 'del'),
            ),
          ],
        ),
      ),
    );
    if (act == null) return;    
    if (act == 'google' || act == 'pinterest') {
      final q = Uri.encodeQueryComponent(
          widget.word.en.isNotEmpty ? widget.word.en : widget.word.ko);
      final url = act == 'google'
          ? 'https://www.google.com/search?tbm=isch&q=$q'
          : 'https://www.pinterest.com/search/pins/?q=$q';
      try {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      } catch (_) {}
      return;
    }
    setState(() => busy = true);
    String? p;
    if (act == 'net') {
      p = await Images.nextOnline(id, Images.query(widget.word.en));
    } else if (act == 'gal') {
      p = await Images.pick(id, ImageSource.gallery);
    } else if (act == 'cam') {
      p = await Images.pick(id, ImageSource.camera);
    } else if (act == 'del') {
      await Images.remove(id);
    }
    if (act == 'del') {
      await WordImg.clear(id);
    } else if (p != null) {
      await WordImg.setFromFile(id, p);
      p = (await WordImg.fileOf(id)).path;
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      if (act == 'del') {
        path = null;
      } else if (p != null) {
        path = p;
      }
    });
    if (act == 'net' && p == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('ইন্টারনেট থেকে ছবি পাওয়া যায়নি')));
    }
  }

  void flip() {
    if (c.status == AnimationStatus.completed ||
        c.status == AnimationStatus.forward) {
      c.reverse();
    } else {
      c.forward();
    }
  }

  // কার্ডের রঙের ধরন অনুযায়ী রঙ
  ({Color bg, Color ink, Color sub, Color line}) _pal(int st) {
    switch (st) {
      case 1:
        return (
          bg: const Color(0xFFFFF6E8),
          ink: const Color(0xFF2A2118),
          sub: const Color(0xFF8A7A63),
          line: const Color(0xFFE8DCC8)
        );
      case 2:
        return (
          bg: const Color(0xFF1E1B2E),
          ink: Colors.white,
          sub: const Color(0xFFB9B3D9),
          line: const Color(0xFF3A3358)
        );
      case 3:
        return (
          bg: const Color(0xFF4A2FBF),
          ink: Colors.white,
          sub: const Color(0xFFD9D2FF),
          line: const Color(0xFF6B54D6)
        );
      default:
        return (
          bg: Colors.white,
          ink: const Color(0xFF1A1A2E),
          sub: const Color(0xFF6B7280),
          line: const Color(0xFFE5E7EB)
        );
    }
  }

  BoxDecoration deco(int st) {
    final pal = _pal(st);
    return BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      color: pal.bg,
      border: Border.all(color: pal.line, width: 1),
      boxShadow: [
        BoxShadow(
            color: Colors.black.withOpacity(0.38),
            blurRadius: 32,
            offset: const Offset(0, 18)),
        BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 8,
            offset: const Offset(0, 4)),
      ],
    );
  }

  Widget _styleDots(int st) {
    const cols = [
      Color(0xFFFFFFFF),
      Color(0xFFFFF6E8),
      Color(0xFF1E1B2E),
      Color(0xFF4A2FBF),
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < cols.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () {
                AppSettings.cardStyle.value = i;
                AppSettings.save('cardstyle', '$i');
              },
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: cols[i],
                  border: Border.all(
                      color: st == i
                          ? const Color(0xFFFFB020)
                          : Colors.black26,
                      width: st == i ? 2.4 : 1),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget frontFace(int st) {
    final w = widget.word;
    final pal = _pal(st);
    final photoButton = Positioned(
      top: 8,
      right: 8,
      child: IconButton.filled(
        icon: const Icon(Icons.add_photo_alternate),
        onPressed: changeImage,
      ),
    );
    final hasImg = path != null;
    return Container(
      width: double.infinity,
      height: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: deco(st),
      child: Stack(
        children: [
          Column(
            children: [
              // ছবি: কার্ডের উপরের অংশে, স্যাম্পলের মতো
              Expanded(
                flex: 5,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
                  child: hasImg
                      ? Image.file(
                          File(path!),
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                          errorBuilder: (ctx, e, s) => const SizedBox(),
                        )
                      : busy
                          ? const Center(child: CircularProgressIndicator())
                          : Center(
                              child: Text(
                                  w.ko.isEmpty ? '?' : w.ko.characters.first,
                                  style: TextStyle(
                                      fontSize: 110,
                                      fontWeight: FontWeight.bold,
                                      color: pal.ink.withOpacity(0.12))),
                            ),
                ),
              ),
              Container(height: 1, color: pal.line),
              // লেখা: কোরিয়ান শব্দ, উচ্চারণ, অর্থ
              Expanded(
                flex: 4,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        w.ko,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: pal.ink,
                            fontSize: 44,
                            fontWeight: FontWeight.bold),
                      ),
                      if (w.pron.isNotEmpty)
                        Text(w.pron,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: pal.sub,
                                fontSize: 17,
                                fontStyle: FontStyle.italic)),
                      const SizedBox(height: 4),
                      Text(w.bn,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: pal.ink,
                              fontSize: 21,
                              fontWeight: FontWeight.w600)),
                      if (w.en.isNotEmpty)
                        Text(w.en,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: pal.sub, fontSize: 15)),
                      const SizedBox(height: 8),
                      _styleDots(st),
                      const SizedBox(height: 4),
                      Text('উল্টাতে চাপুন',
                          style: TextStyle(color: pal.sub, fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          photoButton,
        ],
      ),
    );
  }

  Widget backFace(int st) {
    final w = widget.word;
    final pal = _pal(st);
    final items = <Widget>[];
    items.add(Text(
      w.bn,
      textAlign: TextAlign.center,
      style: TextStyle(
          color: pal.ink, fontSize: 34, fontWeight: FontWeight.bold),
    ));
    if (w.pron.isNotEmpty) {
      items.add(const SizedBox(height: 8));
      items.add(Text(
        w.pron,
        textAlign: TextAlign.center,
        style: TextStyle(
            color: pal.sub, fontSize: 20, fontStyle: FontStyle.italic),
      ));
    }
    if (w.en.isNotEmpty) {
      items.add(const SizedBox(height: 8));
      items.add(Text(
        w.en,
        textAlign: TextAlign.center,
        style: TextStyle(color: pal.ink, fontSize: 20),
      ));
    }
    if (w.ex.isNotEmpty) {
      items.add(const SizedBox(height: 20));
      items.add(Text(
        w.ex,
        textAlign: TextAlign.center,
        style: TextStyle(color: pal.sub, fontSize: 17),
      ));
    }
    final exs = examplesFor(w);
    if (exs.isNotEmpty) {
      items.add(const SizedBox(height: 20));
      items.add(Text('উদাহরণ বাক্য',
          textAlign: TextAlign.center,
          style: TextStyle(
              color: pal.ink, fontSize: 16, fontWeight: FontWeight.bold)));
      for (final ex in exs) {
        items.add(const SizedBox(height: 10));
        items.add(Text(ex.ko,
            textAlign: TextAlign.center,
            style: TextStyle(color: pal.ink, fontSize: 16)));
        items.add(Text(ex.pron,
            textAlign: TextAlign.center,
            style: TextStyle(
                color: pal.sub,
                fontSize: 13,
                fontStyle: FontStyle.italic)));
        items.add(Text(ex.bn,
            textAlign: TextAlign.center,
            style: TextStyle(color: pal.ink, fontSize: 14)));
      }
    }
    return Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: deco(st),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: items,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: flip,
      child: RepaintBoundary(
          child: ValueListenableBuilder<int>(
        valueListenable: AppSettings.cardStyle,
        builder: (context, st, _) => AnimatedBuilder(
        animation: c,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(c.value);
          final angle = t * math.pi;
          final Widget face;
          if (angle > math.pi / 2) {
            face = Transform(
              alignment: Alignment.center,
              transform: Matrix4.rotationY(math.pi),
              child: backFace(AppSettings.cardStyle.value),
            );
          } else {
            face = frontFace(AppSettings.cardStyle.value);
          }
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(angle),
            child: face,
          );
        },
        ),
      )),
    );
  }
}
