import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'settings.dart';
import 'style.dart';
import 'vocab.dart';
import 'wordimg.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

// স্থির (এনিমেশনহীন) গ্রেডিয়েন্ট ব্যাকগ্রাউন্ড: হালকা ও দ্রুত
class AnimatedBg extends StatelessWidget {
  const AnimatedBg({super.key});

  @override
  Widget build(BuildContext context) {
    final cur = kPresets[AppSettings.preset.value.clamp(0, kPresets.length - 1)];
    final pr = Theme.of(context).colorScheme.primary;
    final h2 = palOf(context).head2;
    Widget glow(Color col, double size, double a) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
                colors: [col.withOpacity(a), col.withOpacity(0)]),
          ),
        );
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ValueListenableBuilder<String>(
            valueListenable: AppSettings.bgImage,
            builder: (c, bg, _) => bg.isNotEmpty && File(bg).existsSync()
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(File(bg), fit: BoxFit.cover),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withOpacity(0.35),
                              Colors.black.withOpacity(0.55),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                : DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [cur.bg1, cur.bg2],
                      ),
                    ),
                  ),
          ),
          if (AppSettings.preset.value == 0) ...[
            Align(
                alignment: const Alignment(-0.3, -1.1),
                child: glow(const Color(0xFFD946EF), 380, 0.16)),
            Align(
                alignment: const Alignment(-1.2, 0.1),
                child: glow(const Color(0xFF14B8A6), 340, 0.14)),
          ],
          Align(
              alignment: const Alignment(-1, -0.8),
              child: glow(pr, 420, cur.dark ? 0.28 : 0.20)),
          Align(
              alignment: const Alignment(1, 0.9),
              child: glow(h2, 380, cur.dark ? 0.24 : 0.16)),
          // কার্টুন থিমের দৃশ্য: সব পেজের পেছনে থিমের ছোঁয়া
          if (cur.cartoon)
            Positioned.fill(
              child: CustomPaint(painter: _SceneBgPainter(cur)),
            ),
          // কার্টুন থিমের আভা: সব পেজে নরম গোল রঙের ছোঁয়া
          if (cur.cartoon) ...[
            Align(
                alignment: const Alignment(-1.15, 0.55),
                child: glow(cur.head1, 300, cur.dark ? 0.20 : 0.14)),
            Align(
                alignment: const Alignment(1.15, -0.35),
                child: glow(cur.primary, 260, cur.dark ? 0.18 : 0.12)),
            Align(
                alignment: const Alignment(0.2, 1.15),
                child: glow(cur.head2, 320, cur.dark ? 0.16 : 0.10)),
          ],
        ],
      ),
    );
  }
}

// ওয়েবসাইট/অ্যাপের নামের সঙ্গে মেলানো নিজস্ব লোগো
class GenLogo extends StatelessWidget {
  final String name;
  final String hint;
  final double size;
  const GenLogo({super.key, required this.name, this.hint = '', this.size = 56});

  IconData? _icon(String k) {
    bool has(List<String> w) => w.any((e) => k.contains(e));
    if (has(['dict', 'অভিধান', 'শব্দ'])) return Icons.menu_book;
    if (has(['translat', 'papago', 'অনুবাদ'])) return Icons.translate;
    if (has(['youtube', 'video', 'ভিডিও'])) return Icons.play_circle_fill;
    if (has(['topik', 'exam', 'test', 'পরীক্ষা', 'eps'])) return Icons.school;
    if (has(['grammar', 'ব্যাকরণ', 'গ্রামার'])) return Icons.rule;
    if (has(['news', 'খবর'])) return Icons.newspaper;
    if (has(['music', 'song', 'গান'])) return Icons.music_note;
    if (has(['chat', 'talk', 'চ্যাট'])) return Icons.chat_bubble;
    if (has(['book', 'বই', 'pdf'])) return Icons.auto_stories;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    var h = 0;
    for (final r in name.runes) {
      h = (h * 31 + r) & 0x7fffffff;
    }
    final hue = (h % 360).toDouble();
    final c1 = HSLColor.fromAHSL(1, hue, 0.62, 0.50).toColor();
    final c2 = HSLColor.fromAHSL(1, (hue + 45) % 360, 0.70, 0.38).toColor();
    final ic = _icon('${name.toLowerCase()} ${hint.toLowerCase()}');
    final letter = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c1, c2],
        ),
        border: Border.all(color: Colors.white.withOpacity(0.35)),
        boxShadow: [
          BoxShadow(
              color: c2.withOpacity(0.35),
              blurRadius: 8,
              offset: const Offset(0, 3)),
        ],
      ),
      child: ic != null
          ? Icon(ic, color: Colors.white, size: size * 0.55)
          : Text(letter,
              style: TextStyle(
                  color: Colors.white,
                  fontSize: size * 0.5,
                  fontWeight: FontWeight.bold)),
    );
  }
}


class WordThumb extends StatefulWidget {
  final Word word;
  final double size;
  const WordThumb({super.key, required this.word, this.size = 64});
  @override
  State<WordThumb> createState() => _WordThumbState();
}

class _WordThumbState extends State<WordThumb> {
  File? file;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(WordThumb old) {
    super.didUpdateWidget(old);
    if (old.word.id != widget.word.id) {
      file = null;
      _load();
    }
  }

  Future<void> _load() async {
    final w = widget.word;
    final id = w.id;
    if (id == null) return;
    try {
      final f = await WordImg.fetch(w,
          alive: () => mounted && widget.word.id == id);
      if (f != null && mounted && widget.word.id == id) {
        setState(() => file = f);
      }
    } catch (_) {}
  }

  static const List<Color> _tints = [
    Color(0xFF0984E3),
    Color(0xFF00B894),
    Color(0xFF6C5CE7),
    Color(0xFFE17055),
    Color(0xFFE84393),
  ];

  Widget _fallback() {
    final id = widget.word.id ?? 0;
    final col = _tints[id % _tints.length];
    final ch = widget.word.ko.isEmpty ? '?' : widget.word.ko.characters.first;
    final emoji = _emojiFor();
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: col.withOpacity(0.15),
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: Alignment.center,
      child: Text(emoji ?? ch,
          style: TextStyle(
              fontSize: widget.size * (emoji != null ? 0.52 : 0.45),
              fontWeight: FontWeight.bold,
              color: col)),
    );
  }

  // ছবি না পেলে শব্দের অর্থ অনুযায়ী ছোট আইকন
  String? _emojiFor() {
    final t = '${widget.word.en} ${widget.word.bn}'.toLowerCase();
    const map = <String, String>{
      'food|eat|rice|meal|খাবার|ভাত': '🍜',
      'fruit|apple|banana|ফল|আপেল|কলা': '🍎',
      'drink|water|tea|coffee|পানি|চা|কফি': '🥤',
      'dog|cat|animal|কুকুর|বিড়াল|প্রাণী': '🐶',
      'bird|পাখি': '🐦',
      'fish|মাছ': '🐟',
      'car|গাড়ি': '🚗',
      'bus|বাস': '🚌',
      'train|ট্রেন': '🚆',
      'airplane|plane|বিমান': '✈️',
      'ship|boat|জাহাজ|নৌকা': '🚢',
      'house|home|বাড়ি|ঘর': '🏠',
      'school|স্কুল|বিদ্যালয়': '🏫',
      'book|বই': '📚',
      'work|job|কাজ|চাকরি': '💼',
      'money|টাকা|অর্থ': '💰',
      'family|পরিবার': '👨‍👩‍👧',
      'body|hand|মাথা|হাত|শরীর': '🖐️',
      'hospital|doctor|হাসপাতাল|ডাক্তার': '🏥',
      'medicine|ওষুধ': '💊',
      'clothes|shirt|জামা|কাপড়': '👕',
      'tree|গাছ': '🌳',
      'flower|ফুল': '🌸',
      'rain|বৃষ্টি': '🌧️',
      'snow|তুষার|বরফ': '❄️',
      'sun|সূর্য|রোদ': '☀️',
      'time|clock|সময়|ঘড়ি': '🕐',
      'phone|ফোন|মোবাইল': '📱',
      'computer|কম্পিউটার': '💻',
      'music|song|গান|সঙ্গীত': '🎵',
      'sport|ball|খেলা|বল': '⚽',
      'city|শহর': '🏙️',
      'mountain|পাহাড়': '⛰️',
      'sea|ocean|সমুদ্র|সাগর': '🌊',
      'fire|আগুন': '🔥',
      'factory|কারখানা': '🏭',
      'farm|খামার|কৃষি': '🌾',
      'tool|machine|যন্ত্র|মেশিন': '🔧',
      'safety|helmet|নিরাপত্তা|হেলমেট': '⛑️',
      'sleep|ঘুম': '😴',
      'love|ভালোবাসা|প্রেম': '❤️',
      'buy|shop|কেনা|দোকান': '🛒',
      'write|pen|লেখা|কলম': '✏️',
      'speak|talk|কথা|বলা': '💬',
    };
    for (final e in map.entries) {
      for (final k in e.key.split('|')) {
        final ascii = RegExp(r'^[a-z ]+$').hasMatch(k);
        final hit = ascii
            ? RegExp(r'\b' + RegExp.escape(k) + r'\b').hasMatch(t)
            : t.contains(k);
        if (hit) return e.value;
      }
    }
    return null;
  }

  Future<void> _reload() async {
    final id = widget.word.id;
    if (id == null) return;
    final f = await WordImg.cached(id);
    if (mounted) setState(() => file = f);
    if (f == null) _load();
  }

  @override
  Widget build(BuildContext context) {
    final f = file;
    final inner = f == null
        ? _fallback()
        : RepaintBoundary(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(
                f,
                width: widget.size,
                height: widget.size,
                cacheWidth: (widget.size * 2).round(),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (c, e, s) => _fallback(),
              ),
            ),
          );
    return GestureDetector(
      onLongPress: () =>
          showWordImageOptions(context, widget.word, onChanged: _reload),
      child: Stack(
        children: [
          inner,
          Positioned(
            right: 2,
            bottom: 2,
            child: GestureDetector(
              onTap: () =>
                  showWordImageOptions(context, widget.word, onChanged: _reload),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.45),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.edit, size: 12, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// শব্দের ছবি বদলানো: গ্যালারি, ছবির লিংক, অটো ছবি, ছবি সরানো
Future<void> showWordImageOptions(BuildContext context, Word w,
    {void Function()? onChanged}) async {
  final id = w.id;
  if (id == null) return;
  Future<void> done(String msg) async {
    onChanged?.call();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  await showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library),
            title: const Text('গ্যালারি থেকে ছবি বাছুন'),
            onTap: () async {
              Navigator.pop(ctx);
              final x = await ImagePicker()
                  .pickImage(source: ImageSource.gallery);
              if (x == null) return;
              await WordImg.setFromFile(id, x.path);
              await done('${w.ko} শব্দে ছবি বসানো হয়েছে');
            },
          ),
          ListTile(
            leading: const Icon(Icons.image_search),
            title: const Text('Google/Pinterest থেকে ছবি খুঁজুন'),
            subtitle: const Text('ছবিতে চাপ দিলেই এই শব্দে সেট হবে'),
            onTap: () async {
              Navigator.pop(ctx);
              final ok = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                    builder: (_) => ImageSearchPage(word: w)),
              );
              if (ok == true) await done('${w.ko} শব্দে ছবি বসানো হয়েছে');
            },
          ),
          ListTile(
            leading: const Icon(Icons.auto_awesome),
            title: const Text('অটো ছবি আবার খুঁজুন'),
            onTap: () async {
              Navigator.pop(ctx);
              await WordImg.reset(id, force: true);
              await done('অটো ছবি খোঁজা হবে');
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('ছবি সরিয়ে দিন'),
            onTap: () async {
              Navigator.pop(ctx);
              await WordImg.clear(id);
              await done('ছবি সরানো হয়েছে');
            },
          ),
        ],
      ),
    ),
  );
}


// Google/Pinterest-এর মতো ছবি খুঁজে চাপ দিলেই শব্দে বসানো
class ImageSearchPage extends StatefulWidget {
  final Word word;
  const ImageSearchPage({super.key, required this.word});

  @override
  State<ImageSearchPage> createState() => _ImageSearchPageState();
}

class _ImageSearchPageState extends State<ImageSearchPage> {
  List<String> urls = [];
  bool loading = true;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _query {
    final en = widget.word.en.trim();
    return en.isNotEmpty ? en : widget.word.ko;
  }

  Future<void> _load() async {
    final out = <String>[];
    final seen = <String>{};
    void add(String u) {
      if (u.startsWith('http') && seen.add(u)) out.add(u);
    }

    const headers = {'User-Agent': 'KLearnStudio/1.0 (Android)'};
    final queries = <String>{
      _query,
      widget.word.ko,
      widget.word.en.split(' ').first,
    }.where((q) => q.trim().isNotEmpty).toList();
    const pixabayKey = String.fromEnvironment('PIXABAY_KEY');
    for (final q in queries) {
      if (out.length >= 24) break;
      if (pixabayKey.isNotEmpty) {
        try {
          final r = await http.get(
              Uri.parse(
                  'https://pixabay.com/api/?key=$pixabayKey&q=${Uri.encodeQueryComponent(q)}&image_type=photo&per_page=24&safesearch=true'),
              headers: headers);
          if (r.statusCode == 200) {
            final d = jsonDecode(r.body) as Map<String, dynamic>;
            for (final e in (d['hits'] as List? ?? [])) {
              add('${(e as Map)['webformatURL'] ?? ''}');
            }
          }
        } catch (_) {}
      }
      try {
        final r = await http.get(
            Uri.parse(
                'https://api.openverse.org/v1/images/?q=${Uri.encodeQueryComponent(q)}&page_size=24'),
            headers: headers);
        if (r.statusCode == 200) {
          final d = jsonDecode(r.body) as Map<String, dynamic>;
          for (final e in (d['results'] as List? ?? [])) {
            add('${(e as Map)['url'] ?? ''}');
          }
        }
      } catch (_) {}
      try {
        final r = await http.get(
            Uri.parse(
                'https://commons.wikimedia.org/w/api.php?action=query&generator=search&gsrsearch=${Uri.encodeQueryComponent(q)}%20filetype:bitmap&gsrlimit=24&prop=imageinfo&iiprop=url&iiurlwidth=400&format=json'),
            headers: headers);
        if (r.statusCode == 200) {
          final d = jsonDecode(r.body) as Map<String, dynamic>;
          final pages = (d['query']?['pages'] as Map?) ?? {};
          for (final pg in pages.values) {
            final info = ((pg as Map)['imageinfo'] as List?)?.firstOrNull;
            add('${(info as Map?)?['thumburl'] ?? (info as Map?)?['url'] ?? ''}');
          }
        }
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        urls = out;
        loading = false;
      });
    }
  }

  Future<void> _pick(String url) async {
    final id = widget.word.id;
    if (id == null || busy) return;
    setState(() => busy = true);
    final ok = await WordImg.setFromUrl(id, url);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('এই ছবিটা আনা যায়নি, আরেকটা বাছুন')));
    }
  }

  Future<void> _openExternal(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _openWebPicker(String title, String url) async {
    final picked = await Navigator.push<String>(
        context,
        MaterialPageRoute(
            builder: (_) => ImageWebPickerPage(title: title, url: url)));
    if (picked != null && picked.isNotEmpty) await _pick(picked);
  }

  @override
  Widget build(BuildContext context) {
    final q = Uri.encodeQueryComponent(_query);
    return Scaffold(
      appBar: AppBar(title: Text('${widget.word.ko} — ছবি বাছুন')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.search),
                    label: const Text('Google Images'),
                    onPressed: () => _openWebPicker(
                        'Google Images',
                        'https://www.google.com/search?tbm=isch&q=$q'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.push_pin_outlined),
                    label: const Text('Pinterest'),
                    onPressed: () => _openWebPicker('Pinterest',
                        'https://www.pinterest.com/search/pins/?q=$q'),
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 2, 12, 8),
            child: Text(
                'ছবিতে চাপ দিলেই এই শব্দে সেট হবে। Google/Pinterest বাটনে গিয়েও পছন্দের ছবিতে চাপ দিন।',
                style: TextStyle(fontSize: 13)),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : urls.isEmpty
                    ? const Center(child: Text('ছবি পাওয়া যায়নি'))
                    : GridView.builder(
                        padding: const EdgeInsets.all(8),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 6,
                                mainAxisSpacing: 6),
                        itemCount: urls.length,
                        itemBuilder: (c, i) => InkWell(
                          onTap: () => _pick(urls[i]),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(urls[i],
                                fit: BoxFit.cover,
                                errorBuilder: (c, e, s) =>
                                    const ColoredBox(color: Colors.black12)),
                          ),
                        ),
                      ),
          ),
          if (busy) const LinearProgressIndicator(),
        ],
      ),
    );
  }
}


class ImageWebPickerPage extends StatefulWidget {
  final String title;
  final String url;
  const ImageWebPickerPage({super.key, required this.title, required this.url});
  @override
  State<ImageWebPickerPage> createState() => _ImageWebPickerPageState();
}

class _ImageWebPickerPageState extends State<ImageWebPickerPage> {
  late final WebViewController _c;
  static const _js = r"""
(function(){if(window.__kpick)return;window.__kpick=1;document.addEventListener('click',function(e){var t=e.target;var img=t&&t.closest?t.closest('img'):null;if(!img&&t&&t.tagName==='IMG')img=t;if(img){var u=img.currentSrc||img.src||img.getAttribute('data-src')||'';if(u&&u.indexOf('http')===0){e.preventDefault();e.stopPropagation();ImgPick.postMessage(u);}}},true);})();
""";
  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('ImgPick', onMessageReceived: (m) {
        if (mounted) Navigator.pop(context, m.message);
      })
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) async {
          try {
            await _c.runJavaScript(_js);
          } catch (_) {}
        },
        onPageStarted: (_) async {
          try {
            await _c.runJavaScript(_js);
          } catch (_) {}
        },
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.title} — ছবিতে চাপ দিন')),
      body: WebViewWidget(controller: _c),
    );
  }
}


// কার্টুন থিমের ব্যাকগ্রাউন্ড দৃশ্য: পাহাড়/ঢেউ/তুষার/তারা/পাপড়ি
class _SceneBgPainter extends CustomPainter {
  final Preset cur;
  const _SceneBgPainter(this.cur);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    var seed = 11 + cur.scene * 17;
    double rnd() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    }

    final dot = Paint()
      ..color = cur.primary.withOpacity(cur.dark ? 0.35 : 0.18);
    final dot2 = Paint()
      ..color = cur.head2.withOpacity(cur.dark ? 0.30 : 0.16);
    for (var i = 0; i < 34; i++) {
      canvas.drawCircle(Offset(rnd() * w, rnd() * h * 0.85),
          rnd() * 3 + 1.2, i.isEven ? dot : dot2);
    }
    // নিচে নরম পাহাড়/ঢেউ
    final ground = Paint()
      ..color = cur.head1.withOpacity(cur.dark ? 0.22 : 0.16);
    if (cur.scene == 6) {
      final path = Path()..moveTo(0, h * 0.93);
      for (var x = 0.0; x <= w; x += 36) {
        path.quadraticBezierTo(x + 18, h * 0.93 - 16, x + 36, h * 0.93);
      }
      path
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(path, ground);
    } else {
      canvas.drawOval(Rect.fromLTWH(-w * 0.35, h * 0.86, w * 1.0, h * 0.35),
          ground);
      canvas.drawOval(
          Rect.fromLTWH(w * 0.45, h * 0.90, w * 1.0, h * 0.35),
          Paint()..color = cur.head2.withOpacity(cur.dark ? 0.18 : 0.13));
    }
  }

  @override
  bool shouldRepaint(_SceneBgPainter old) => old.cur != cur;
}
