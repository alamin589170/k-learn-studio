import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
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

  // কার্ডের গ্রেডিয়েন্ট রঙের ধরন অনুযায়ী রঙ
  ({List<Color> grad, Color ink, Color sub, Color line}) _pal(int st) {
    switch (st) {
      case 1: // Midnight Blue
        return (
          grad: const [Color(0xFF02060E), Color(0xFF0356C5)],
          ink: Colors.white,
          sub: const Color(0xFFBFD9FF),
          line: const Color(0xFF2E6BD8)
        );
      case 2: // Pink-Blue Aurora
        return (
          grad: const [Color(0xFF38BDF8), Color(0xFFF472B6), Color(0xFF2563EB)],
          ink: Colors.white,
          sub: const Color(0xFFE0F2FE),
          line: const Color(0xFFF9A8D4)
        );
      case 3: // Crimson Sky
        return (
          grad: const [Color(0xFF1D4ED8), Color(0xFFDC2626), Color(0xFF111827)],
          ink: Colors.white,
          sub: const Color(0xFFFECDD3),
          line: const Color(0xFF7F1D2D)
        );
      case 4: // Glass Night
        return (
          grad: const [Color(0xFF111827), Color(0xFF3B2F4A)],
          ink: Colors.white,
          sub: const Color(0xFFD8D3F5),
          line: const Color(0xFF5B5170)
        );
      case 5: // Violet
        return (
          grad: const [Color(0xFF4A2FBF), Color(0xFF8B3DFF)],
          ink: Colors.white,
          sub: const Color(0xFFD9D2FF),
          line: const Color(0xFF6B54D6)
        );
      case 6: // Emerald Night
        return (
          grad: const [Color(0xFF022C22), Color(0xFF059669)],
          ink: Colors.white,
          sub: const Color(0xFFA7F3D0),
          line: const Color(0xFF047857)
        );
      case 7: // Sunset
        return (
          grad: const [Color(0xFF7C2D12), Color(0xFFF97316), Color(0xFFFACC15)],
          ink: Colors.white,
          sub: const Color(0xFFFFEDD5),
          line: const Color(0xFFEA580C)
        );
      case 8: // Ocean Teal
        return (
          grad: const [Color(0xFF082F49), Color(0xFF0EA5E9), Color(0xFF2DD4BF)],
          ink: Colors.white,
          sub: const Color(0xFFCFFAFE),
          line: const Color(0xFF0891B2)
        );
      case 9: // Rose
        return (
          grad: const [Color(0xFF4C0519), Color(0xFFE11D48), Color(0xFFF9A8D4)],
          ink: Colors.white,
          sub: const Color(0xFFFFE4E6),
          line: const Color(0xFFBE123C)
        );
      default: // স্যাম্পল সাদা
        return (
          grad: const [Colors.white, Color(0xFFFFF7ED)],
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
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: pal.grad.map((c) => c.withOpacity(AppSettings.cardOpacity.value)).toList()),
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
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        for (var i = 0; i < 10; i++)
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
                  gradient: LinearGradient(colors: _pal(i).grad),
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

  void _customize() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('কার্ডের রঙ ও থিম',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < 10; i++)
                      InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          AppSettings.cardStyle.value = i;
                          AppSettings.save('cardstyle', '$i');
                          setSheet(() {});
                        },
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(colors: _pal(i).grad),
                            border: Border.all(
                                color: AppSettings.cardStyle.value == i
                                    ? const Color(0xFFFFB020)
                                    : Colors.black26,
                                width:
                                    AppSettings.cardStyle.value == i ? 3 : 1),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                    'স্বচ্ছতা: ${(AppSettings.cardOpacity.value * 100).round()}%'),
                Slider(
                  value: AppSettings.cardOpacity.value,
                  min: 0.3,
                  max: 1.0,
                  onChanged: (v) {
                    AppSettings.cardOpacity.value = v;
                    setSheet(() {});
                  },
                  onChangeEnd: (v) => AppSettings.save('cardop', '$v'),
                ),
                Text('ছবির ব্লার: ${AppSettings.cardBlur.value.round()}'),
                Slider(
                  value: AppSettings.cardBlur.value,
                  min: 0,
                  max: 20,
                  divisions: 20,
                  onChanged: (v) {
                    AppSettings.cardBlur.value = v;
                    setSheet(() {});
                  },
                  onChangeEnd: (v) => AppSettings.save('cardblur', '$v'),
                ),
              ],
            ),
          ),
        ),
      ),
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
              // ছবি: কার্ডের তিনভাগের দুইভাগ পুরোপুরি ঢেকে, স্যাম্পলের মতো
              Expanded(
                flex: 2,
                child: hasImg
                    ? SizedBox.expand(
                        child: AppSettings.cardBlur.value > 0
                            ? ImageFiltered(
                                imageFilter: ui.ImageFilter.blur(
                                    sigmaX: AppSettings.cardBlur.value,
                                    sigmaY: AppSettings.cardBlur.value),
                                child: Image.file(
                                  File(path!),
                                  fit: BoxFit.cover,
                                  filterQuality: FilterQuality.high,
                                  errorBuilder: (ctx, e, s) =>
                                      const SizedBox(),
                                ),
                              )
                            : Image.file(
                                File(path!),
                                fit: BoxFit.cover,
                                filterQuality: FilterQuality.high,
                                errorBuilder: (ctx, e, s) =>
                                    const SizedBox(),
                              ),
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
              // লেখা: কোরিয়ান শব্দ, উচ্চারণ, অর্থ
              Expanded(
                flex: 1,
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
          Positioned(
            top: 8,
            left: 8,
            child: IconButton.filled(
              icon: const Icon(Icons.palette_outlined),
              onPressed: _customize,
            ),
          ),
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
          child: AnimatedBuilder(
        animation: Listenable.merge([
          AppSettings.cardStyle,
          AppSettings.cardOpacity,
          AppSettings.cardBlur,
        ]),
        builder: (context, _) => AnimatedBuilder(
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
