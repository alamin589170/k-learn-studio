import 'dart:io';
import 'package:flutter/material.dart';
import 'settings.dart';
import 'style.dart';
import 'vocab.dart';
import 'wordimg.dart';
import 'package:image_picker/image_picker.dart';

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
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [cur.bg1, cur.bg2],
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
            leading: const Icon(Icons.link),
            title: const Text('ছবির লিংক বসান'),
            subtitle: const Text('Chrome/Pinterest থেকে কপি করা ছবির লিংক'),
            onTap: () async {
              Navigator.pop(ctx);
              final c = TextEditingController();
              final url = await showDialog<String>(
                context: context,
                builder: (dctx) => AlertDialog(
                  title: const Text('ছবির লিংক বসান'),
                  content: TextField(
                    controller: c,
                    autofocus: true,
                    decoration: const InputDecoration(
                        hintText: 'https://... (ছবির লিংক)'),
                  ),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(dctx),
                        child: const Text('বাতিল')),
                    FilledButton(
                        onPressed: () =>
                            Navigator.pop(dctx, c.text.trim()),
                        child: const Text('বসান')),
                  ],
                ),
              );
              if (url == null || url.isEmpty) return;
              final ok = await WordImg.setFromUrl(id, url);
              await done(ok
                  ? '${w.ko} শব্দে ছবি বসানো হয়েছে'
                  : 'লিংক থেকে ছবি আনা যায়নি');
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
