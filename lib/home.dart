import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'catalog.dart';
import 'connected.dart';
import 'conversations.dart';
import 'flags.dart';
import 'flashcards.dart';
import 'hub.dart';
import 'kiip_center.dart';
import 'library.dart';
import 'numbers.dart';
import 'settings.dart';
import 'quiz.dart';
import 'style.dart';
import 'notices.dart';
import 'verb_transform.dart';
import 'translator_new.dart';
import 'theme_remote.dart';
import 'topik_books.dart';
import 'eps_books.dart';

class HomePage extends StatefulWidget {
  final void Function(int tab) goTab;
  final VoidCallback onMenu;
  const HomePage({super.key, required this.goTab, required this.onMenu});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _MenuItem {
  final IconData icon;
  final Color color;
  final String title, sub;
  final String asset;
  final VoidCallback onTap;
  const _MenuItem(this.icon, this.color, this.title, this.sub, this.asset,
      this.onTap);
}

class _HomePageState extends State<HomePage> {
  int? _bookCount;

  @override
  void initState() {
    super.initState();
    Catalog.changed.addListener(_loadBookCount);
    _loadBookCount();
  }

  @override
  void dispose() {
    Catalog.changed.removeListener(_loadBookCount);
    super.dispose();
  }

  Future<void> _loadBookCount() async {
    try {
      final books = await BookDb.books(cloud: true);
      if (mounted) setState(() => _bookCount = books.length);
    } catch (_) {}
  }

  void push(Widget p) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => p));
  }

  List<_MenuItem> menuItems(ColorScheme cs) => [
        _MenuItem(Icons.translate, const Color(0xFF7B2FF7), 'শব্দভাণ্ডার',
            'শব্দ শিখুন', 'assets/menu-vocab.jpg.b64', () => widget.goTab(0)),
        _MenuItem(Icons.style, const Color(0xFF0B6FE0), '3D ফ্ল্যাশকার্ড',
            'মনে রাখুন সহজে', 'assets/menu-flash.jpg.b64', () => push(const FlashcardPage())),
        _MenuItem(Icons.swap_horiz, const Color(0xFFD98A00),
            'Verb Conjugation', 'ক্রিয়ার সব রূপ', 'assets/menu-verb.jpg.b64',
            () => push(const VerbTransformPage())),
        _MenuItem(Icons.record_voice_over, const Color(0xFFD6336C),
            'ভয়েস অনুবাদক', 'মুখে বললেই অনুবাদ', 'assets/menu-voice.jpg.b64',
            () => push(const TranslatorPage())),
        _MenuItem(Icons.forum, const Color(0xFF0E9E4A), 'দৈনন্দিন কথাবার্তা',
            'শুনুন ও শিখুন', 'assets/menu-chat.jpg.b64',
            () => push(const ConversationPage())),
        _MenuItem(Icons.menu_book, const Color(0xFF0796B8), 'গ্রামার',
            'ব্যাকরণ শিখুন', 'assets/menu-grammar.jpg.b64', () => widget.goTab(1)),
        _MenuItem(Icons.quiz, const Color(0xFF8B3DFF), 'কুইজ ও টেস্ট',
            'নিজেকে যাচাই করুন', 'assets/menu-quiz.jpg.b64', () => push(const QuizPage())),
        _MenuItem(Icons.bookmark, const Color(0xFF0E9E4A), 'সংরক্ষিত শব্দ',
            'আপনার বুকমার্ক', 'assets/menu-saved.jpg.b64', () => widget.goTab(4)),
        _MenuItem(Icons.pin, const Color(0xFFE86A00), 'সংখ্যা, ঘড়ি ও তারিখ',
            'দেখুন ও শিখুন', 'assets/menu-numbers.jpg.b64', () => push(const NumbersPage())),
        _MenuItem(Icons.apps, const Color(0xFF0B6FE0), 'কানেক্টেড অ্যাপস',
            'সহায়ক অ্যাপস', 'assets/menu-apps.jpg.b64', () => push(const ConnectedPage())),
        _MenuItem(Icons.language, const Color(0xFF5B3DF0), 'ওয়েবসাইট হাব',
            'প্রয়োজনীয় লিংক', 'assets/menu-web.jpg.b64', () => push(const HubPage())),
        _MenuItem(Icons.school, const Color(0xFF7C4DBD),
            'KIIP Learning Center', 'Level 0–4 বই, ওয়ার্কবুক ও অডিও',
            'assets/menu-kiip.jpg.b64',
            () => push(const KiipCenterPage())),
      ];

  // অ্যাপের নাম: সাধারণ লেখার সাইজে ছোট (সব থিমে)
  Widget appNameRow(Color on) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: isCartoon(context)
                ? Border.all(
                    color: palOf(context).primary.withOpacity(0.45),
                    width: 1.5)
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/logo.png',
                height: 30, width: 30, fit: BoxFit.contain),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(ThemeRemote.appName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: on,
                      fontSize: ThemeRemote.appNameSize,
                      fontWeight: FontWeight.w600)),
              Text('বাংলা থেকে কোরিয়ান, সহজে শিখুন',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      TextStyle(color: softText(context), fontSize: 12)),
            ],
          ),
        ),
      ],
    );
  }

  Widget notices() {
    return Column(
      children: [
        NewsBox(
            source: BoeslNotices.sources[1],
            accent: const Color(0xFFFB7185),
            combined: true),
        const SizedBox(height: 8),
        NewsBox(
            source: BoeslNotices.facebookSource,
            accent: const Color(0xFF1877F2)),
      ],
    );
  }

  // কার্টুন থিমের হিরো প্লেট: চরিত্র, বাড়ি, গাছসহ দৃশ্য (নমুনার মতো)
  Widget hero() {
    final p = palOf(context);
    final darkScene = p.scene == 4 || p.scene == 8;
    final titleCol = darkScene ? Colors.white : p.text;
    final accentCol = p.scene == 8
        ? const Color(0xFFFF5DA2)
        : p.scene == 4
            ? const Color(0xFFB79CFF)
            : p.head2;
    return Container(
      height: 172,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
            color: darkScene
                ? p.primary.withOpacity(0.75)
                : Colors.white.withOpacity(0.9),
            width: darkScene ? 2 : 3),
        boxShadow: softShadow(context),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _HeroPainter(p.scene, p.primary)),
            Padding(
              padding: const EdgeInsets.fromLTRB(104, 16, 96, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(ThemeRemote.heroLine1,
                      maxLines: 1,
                      style: TextStyle(
                          color: titleCol,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          shadows: darkScene
                              ? [
                                  Shadow(
                                      color: p.primary.withOpacity(0.7),
                                      blurRadius: 8)
                                ]
                              : null)),
                  Text(ThemeRemote.heroLine2,
                      maxLines: 1,
                      style: TextStyle(
                          color: accentCol,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          shadows: [
                            Shadow(
                                color: accentCol.withOpacity(0.35),
                                offset: const Offset(0, 2),
                                blurRadius: 4)
                          ])),
                  const SizedBox(height: 2),
                  Text(ThemeRemote.heroSub,
                      style: TextStyle(
                          color: darkScene
                              ? const Color(0xFFBFEFFF)
                              : p.primary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Material(
                    color: p.scene == 5
                        ? const Color(0xFFC0392B)
                        : const Color(0xFFFFB020),
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => widget.goTab(0),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        child: Text(ThemeRemote.heroButton,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w800)),
                      ),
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

  Widget header() {
    final top = MediaQuery.of(context).padding.top;
    final p = palOf(context);
    final on = Theme.of(context).colorScheme.onSurface;
    if (p.cartoon) {
      return Padding(
        padding: EdgeInsets.fromLTRB(14, top + 8, 14, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  icon: Icon(Icons.menu, color: on),
                  onPressed: widget.onMenu,
                ),
                Expanded(child: appNameRow(on)),
                IconButton(
                  icon: Icon(Icons.search, color: on),
                  tooltip: 'শব্দ খুঁজুন',
                  onPressed: () => widget.goTab(0),
                ),
                LangBadge(onTap: () => push(const TranslatorPage())),
              ],
            ),
            const SizedBox(height: 8),
            hero(),
            const SizedBox(height: 12),
            notices(),
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(12, top + 8, 12, 0),
      child: Glass(
        radius: 30,
        padding: const EdgeInsets.fromLTRB(8, 6, 14, 16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withOpacity(0.10),
            p.head1.withOpacity(0.16),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  icon: Icon(Icons.menu, color: on),
                  onPressed: widget.onMenu,
                ),
                Expanded(child: appNameRow(on)),
                IconButton(
                  icon: Icon(Icons.search, color: on),
                  tooltip: 'শব্দ খুঁজুন',
                  onPressed: () => widget.goTab(0),
                ),
                LangBadge(onTap: () => push(const TranslatorPage())),
              ],
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: notices(),
            ),
          ],
        ),
      ),
    );
  }

  // সাধারণ থিমের আগের তালিকা-প্লেট (অক্ষত)
  Widget tile(_MenuItem m) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Glass(
        radius: 22,
        blur: 14,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: m.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  MenuArtIcon(menuArtKind(m.title, m.asset), size: 44),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.title,
                            style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface)),
                        const SizedBox(height: 2),
                        Text(m.sub,
                            style: TextStyle(
                                fontSize: 12.5, color: softText(context))),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // প্রিমিয়াম আইকন বাটন: একই প্যাটার্নে কালারফুল 3D আইকন + লেবেল
  // গ্রিড (প্রতিটি আইকনে আলাদা রঙ, গ্রেডিয়েন্ট ও গভীর ছায়া)।
  // ক্লাসিক স্টাইলে তালিকা-আকারে দেখায় (হোমে বাটন নেই)।
  Widget premiumGrid(List<_MenuItem> items, int iconStyle) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          crossAxisSpacing: 6,
          mainAxisSpacing: 8,
          mainAxisExtent: 92,
        ),
        itemBuilder: (c, i) {
          final m = items[i];
          return InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: m.onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.alphaBlend(Colors.white.withOpacity(0.22), m.color),
                        Color.alphaBlend(Colors.black.withOpacity(0.30), m.color),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: Colors.white.withOpacity(0.45), width: 1),
                    boxShadow: [
                      BoxShadow(
                          color: m.color.withOpacity(0.50),
                          offset: const Offset(0, 5),
                          blurRadius: 9),
                    ],
                  ),
                  child: Center(
                      child: MenuArtIcon(menuArtKind(m.title, m.asset),
                          size: 46)),
                ),
                const SizedBox(height: 5),
                Text(m.title,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11.5,
                        height: 1.12,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface)),
              ],
            ),
          );
        },
      ),
    );
  }

  // ---------- প্রিমিয়াম ইন্টারফেস (মালিকের স্ক্রিনশট 2026-12-26) ----------
  // গ্লাস হেডার প্যানেল + ৪ কলামের রঙিন আইকন গ্রিড + EPS কার্ড।
  // আগের বড় ৩-কলাম টাইলস ইন্টারফেস মালিকের নির্দেশে ডিলিট।
  Widget premiumHome(List<_MenuItem> items) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.only(bottom: 30),
      children: [
        header(),
        const SizedBox(height: 14),
        premiumGrid(items, 0),
        const EpsBooksCard(),
        const TopikPlaylistSection(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: Text('বইয়ের সংগ্রহ:',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: cs.onSurface)),
              ),
              TextButton(
                onPressed: () => widget.goTab(3),
                child: const Text('সব দেখুন'),
              ),
            ],
          ),
        ),
        const BookShelf(
          vertical: true,
          emptyText:
              'বই আসছে... ইন্টারনেট চালু রাখুন, লাইব্রেরি ট্যাবে বই দেখা যাবে।',
        ),
      ],
    );
  }

  // ---------- স্মার্ট গ্রিড (ইন্টারফেস অপশন ২) ----------
  // দুই কলামের গ্রিড: প্রতিটি চওড়া কার্ডে বামে আইকন, পাশে নাম
  // ও ছোট বিবরণ। থিমের ব্যাকগ্রাউন্ড/রঙই থাকে।
  Widget _smartCard(_MenuItem m) {
    final p = palOf(context);
    final dark = isDark(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: m.onTap,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(
                    m.color.withOpacity(dark ? 0.30 : 0.18), p.sheet),
                Color.alphaBlend(
                    p.head2.withOpacity(dark ? 0.16 : 0.10), p.sheet),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: m.color.withOpacity(dark ? 0.55 : 0.45), width: 1.3),
            boxShadow: [
              BoxShadow(
                  color: m.color.withOpacity(dark ? 0.30 : 0.18),
                  blurRadius: 10,
                  offset: const Offset(0, 4)),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.alphaBlend(
                            Colors.white.withOpacity(0.22), m.color),
                        Color.alphaBlend(
                            Colors.black.withOpacity(0.30), m.color),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: Colors.white.withOpacity(0.45), width: 1),
                    boxShadow: [
                      BoxShadow(
                          color: m.color.withOpacity(0.45),
                          blurRadius: 8,
                          offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Center(
                      child: MenuArtIcon(menuArtKind(m.title, m.asset),
                          size: 40)),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 15,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              color: p.text)),
                      const SizedBox(height: 2),
                      Text(m.sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 11.5, color: softText(context))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget smartGridHome(List<_MenuItem> items) {
    final cs = Theme.of(context).colorScheme;
    final width = MediaQuery.of(context).size.width;
    return ListView(
      padding: const EdgeInsets.only(bottom: 30),
      children: [
        header(),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: width > 620 ? 3 : 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              mainAxisExtent: 78,
            ),
            itemBuilder: (c, i) => _smartCard(items[i]),
          ),
        ),
        const EpsBooksCard(),
        const TopikPlaylistSection(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: Text('বইয়ের সংগ্রহ:',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: cs.onSurface)),
              ),
              TextButton(
                onPressed: () => widget.goTab(3),
                child: const Text('সব দেখুন'),
              ),
            ],
          ),
        ),
        const BookShelf(
          vertical: true,
          emptyText:
              'বই আসছে... ইন্টারনেট চালু রাখুন, লাইব্রেরি ট্যাবে বই দেখা যাবে।',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = menuItems(cs);
    final width = MediaQuery.of(context).size.width;
    return RefreshIndicator(
      onRefresh: () => BoeslNotices.ensure(force: true),
      child: ValueListenableBuilder<int>(
        valueListenable: AppSettings.interfaceStyle,
        builder: (c, style, _) => style == 0
            ? premiumHome(items)
            : style == 2
                ? smartGridHome(items)
                : ListView(
        padding: const EdgeInsets.only(bottom: 30),
        children: [
          header(),
          const SizedBox(height: 6),
          // ক্লাসিক ইন্টারফেস: একটার নিচে একটা লিস্ট (মালিকের স্ক্রিনশট)
          for (final m in items) tile(m),
          const EpsBooksCard(),
          const TopikPlaylistSection(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text('বইয়ের সংগ্রহ:',
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: cs.onSurface,
                          shadows: null)),
                ),
                TextButton(
                  onPressed: () => widget.goTab(3),
                  child: const Text('সব দেখুন'),
                ),
              ],
            ),
          ),
          const BookShelf(
            vertical: true,
            emptyText: 'বই আসছে... ইন্টারনেট চালু রাখুন, লাইব্রেরি ট্যাবে বই দেখা যাবে।',
          ),
            ],
          ),
      ),
    );
  }
}

// হিরো দৃশ্য: থিম অনুযায়ী আকাশ, সূর্য/চাঁদ, পাহাড়/সমুদ্র/শহর, বাড়ি, গাছ, চরিত্র
class _HeroPainter extends CustomPainter {
  final int scene;
  final Color primary;
  const _HeroPainter(this.scene, this.primary);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final dark = scene == 4 || scene == 8;
    final sky = switch (scene) {
      1 => const [Color(0xFF7EC8F7), Color(0xFFDFF4FF)],
      2 => const [Color(0xFFCDEFD2), Color(0xFFF2FBEA)],
      3 => const [Color(0xFFFFD9E8), Color(0xFFFFF0DC)],
      4 => const [Color(0xFF232946), Color(0xFF4A3A75)],
      5 => const [Color(0xFFBFE3F2), Color(0xFFFFF3E0)],
      6 => const [Color(0xFF8FE3F0), Color(0xFFE0FAFF)],
      7 => const [Color(0xFFDCEEFF), Color(0xFFFFFFFF)],
      8 => const [Color(0xFF0B1030), Color(0xFF2A1B4E)],
      _ => const [Color(0xFFBFE3F2), Color(0xFFE8F7E9)],
    };
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: sky)
              .createShader(Offset.zero & size));

    final rnd = math.Random(7 + scene);
    if (dark) {
      final star = Paint()..color = Colors.white.withOpacity(0.85);
      for (var i = 0; i < 42; i++) {
        canvas.drawCircle(
            Offset(rnd.nextDouble() * w, rnd.nextDouble() * h * 0.62),
            rnd.nextDouble() * 1.5 + 0.6, star);
      }
      final moon = Offset(w - 42, 34);
      canvas.drawCircle(moon, 17, Paint()..color = const Color(0xFFFFE9A8));
      canvas.drawCircle(Offset(moon.dx + 8, moon.dy - 5), 14,
          Paint()..color = sky[0]);
    } else {
      canvas.drawCircle(Offset(w - 44, 36), 26,
          Paint()..color = const Color(0xFFFFD54F).withOpacity(0.45));
      canvas.drawCircle(Offset(w - 44, 36), 18,
          Paint()..color = const Color(0xFFFFCA28));
      final cloud = Paint()..color = Colors.white.withOpacity(0.92);
      for (final c in [Offset(w * 0.30, 26), Offset(w * 0.62, 18)]) {
        canvas.drawCircle(c, 13, cloud);
        canvas.drawCircle(Offset(c.dx + 16, c.dy + 3), 10, cloud);
        canvas.drawCircle(Offset(c.dx - 16, c.dy + 4), 9, cloud);
      }
    }
    if (scene == 7) {
      final snow = Paint()..color = Colors.white;
      for (var i = 0; i < 46; i++) {
        canvas.drawCircle(
            Offset(rnd.nextDouble() * w, rnd.nextDouble() * h),
            rnd.nextDouble() * 2 + 1, snow);
      }
    }
    if (scene == 5) {
      final petal = Paint()..color = const Color(0xFFF8BBD0);
      for (var i = 0; i < 26; i++) {
        canvas.drawCircle(
            Offset(rnd.nextDouble() * w, rnd.nextDouble() * h * 0.8),
            rnd.nextDouble() * 2.4 + 1.2, petal);
      }
    }

    if (scene == 8) {
      final bld = Paint()..color = const Color(0xFF141B45);
      final win = Paint()..color = const Color(0xFFFFD54F);
      var x = w * 0.52;
      while (x < w) {
        final bw = 22 + rnd.nextDouble() * 20;
        final bh = 52 + rnd.nextDouble() * 58;
        canvas.drawRect(Rect.fromLTWH(x, h - bh, bw, bh), bld);
        for (var i = 0; i < 7; i++) {
          canvas.drawRect(
              Rect.fromLTWH(x + 4 + rnd.nextDouble() * (bw - 9),
                  h - bh + 6 + rnd.nextDouble() * (bh - 14), 3.4, 4.4),
              win);
        }
        x += bw + 5;
      }
      final tx = w - 78;
      canvas.drawRect(
          Rect.fromLTWH(tx, 34, 5, h - 34), Paint()..color = const Color(0xFFFF5DA2));
      canvas.drawCircle(Offset(tx + 2.5, 30), 6,
          Paint()..color = const Color(0xFF4DD8FF));
    } else if (scene == 6) {
      final wave = Paint()..color = const Color(0xFF26C6DA).withOpacity(0.75);
      final path = Path()..moveTo(0, h * 0.72);
      for (var x = 0.0; x <= w; x += 24) {
        path.quadraticBezierTo(
            x + 12, h * 0.72 - 12, x + 24, h * 0.72);
      }
      path
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(path, wave);
      final bx = w - 66, by = h * 0.70;
      final boat = Path()
        ..moveTo(bx - 24, by)
        ..lineTo(bx + 24, by)
        ..lineTo(bx + 14, by + 13)
        ..lineTo(bx - 14, by + 13)
        ..close();
      canvas.drawPath(boat, Paint()..color = const Color(0xFF8A5A33));
      canvas.drawRect(Rect.fromLTWH(bx - 1.5, by - 30, 3, 30),
          Paint()..color = const Color(0xFF6D4C2F));
      final sail = Path()
        ..moveTo(bx + 3, by - 30)
        ..lineTo(bx + 3, by - 3)
        ..lineTo(bx + 22, by - 3)
        ..close();
      canvas.drawPath(sail, Paint()..color = Colors.white);
    } else {
      final hillCol = switch (scene) {
        2 => const Color(0xFF58B368),
        3 => const Color(0xFFFFB3C7),
        4 => const Color(0xFF2E5E4E),
        7 => Colors.white,
        _ => const Color(0xFF8ED081),
      };
      final hill = Paint()..color = hillCol;
      canvas.drawOval(
          Rect.fromLTWH(-w * 0.25, h * 0.52, w * 0.85, h * 0.85), hill);
      canvas.drawOval(
          Rect.fromLTWH(w * 0.42, h * 0.58, w * 0.85, h * 0.85),
          Paint()..color = hillCol.withOpacity(0.82));
    }

    final treeX = w - 104;
    canvas.drawRect(Rect.fromLTWH(treeX - 3, h - 58, 7, 34),
        Paint()..color = const Color(0xFF6D4C2F));
    final leaf = Paint()
      ..color = scene == 5
          ? const Color(0xFFF48FB1)
          : scene == 7
              ? const Color(0xFF4E7A5A)
              : const Color(0xFF43A047);
    canvas.drawCircle(Offset(treeX, h - 74), 21, leaf);
    canvas.drawCircle(Offset(treeX - 15, h - 60), 14, leaf);
    canvas.drawCircle(Offset(treeX + 15, h - 60), 14, leaf);
    if (scene == 7) {
      canvas.drawCircle(Offset(treeX, h - 88), 10,
          Paint()..color = Colors.white);
    }

    if (scene != 6) {
      final hx = w - 82, hy = h - 78;
      final wall = Paint()
        ..color = dark ? const Color(0xFFFFF3D6) : const Color(0xFFFFF8EC);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(hx, hy + 22, 62, 56), const Radius.circular(6)),
          wall);
      final roofCol = switch (scene) {
        1 => const Color(0xFF2F6DB5),
        2 => const Color(0xFF8A5A33),
        3 => const Color(0xFFF06292),
        4 => const Color(0xFFFF8A65),
        5 => const Color(0xFF334155),
        7 => const Color(0xFF5B8DEF),
        8 => const Color(0xFFFF5DA2),
        _ => const Color(0xFFE4572E),
      };
      final roof = Path();
      if (scene == 5) {
        roof
          ..moveTo(hx - 12, hy + 26)
          ..quadraticBezierTo(hx + 31, hy - 16, hx + 74, hy + 26)
          ..quadraticBezierTo(hx + 31, hy + 12, hx - 12, hy + 26)
          ..close();
      } else {
        roof
          ..moveTo(hx - 8, hy + 26)
          ..lineTo(hx + 31, hy - 8)
          ..lineTo(hx + 70, hy + 26)
          ..close();
      }
      canvas.drawPath(roof, Paint()..color = roofCol);
      if (scene == 7) {
        canvas.drawOval(Rect.fromLTWH(hx + 12, hy - 12, 38, 12),
            Paint()..color = Colors.white);
      }
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(hx + 23, hy + 44, 17, 34),
              const Radius.circular(8)),
          Paint()..color = const Color(0xFF8A5A33));
      canvas.drawCircle(Offset(hx + 35, hy + 62), 2.2,
          Paint()..color = const Color(0xFFFFD54F));
      final winPaint = Paint()
        ..color = dark ? const Color(0xFFFFE082) : const Color(0xFFB3E5FC);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(hx + 6, hy + 36, 13, 13),
              const Radius.circular(3)),
          winPaint);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(hx + 44, hy + 36, 13, 13),
              const Radius.circular(3)),
          winPaint);
    }

    final cx = 52.0, cy = h - 86;
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(cx - 24, cy + 34, 48, 52),
            const Radius.circular(16)),
        Paint()..color = scene == 5 ? Colors.white : primary);
    if (scene == 5) {
      canvas.drawRect(Rect.fromLTWH(cx - 24, cy + 52, 48, 7),
          Paint()..color = const Color(0xFF2E5E8C));
    }
    canvas.drawCircle(
        Offset(cx, cy + 12), 27, Paint()..color = const Color(0xFFFFDFC4));
    final hair = Path()
      ..moveTo(cx - 27, cy + 8)
      ..quadraticBezierTo(cx, cy - 30, cx + 27, cy + 8)
      ..quadraticBezierTo(cx, cy - 6, cx - 27, cy + 8)
      ..close();
    canvas.drawPath(hair, Paint()..color = const Color(0xFF5B3A29));
    final eye = Paint()..color = const Color(0xFF333333);
    canvas.drawCircle(Offset(cx - 10, cy + 14), 2.8, eye);
    canvas.drawCircle(Offset(cx + 10, cy + 14), 2.8, eye);
    canvas.drawArc(Rect.fromLTWH(cx - 9, cy + 16, 18, 13), 0.25,
        math.pi - 0.5, false,
        Paint()
          ..color = const Color(0xFFB5524A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round);
    final cheek = Paint()..color = const Color(0xFFFFAB91).withOpacity(0.75);
    canvas.drawCircle(Offset(cx - 17, cy + 22), 5, cheek);
    canvas.drawCircle(Offset(cx + 17, cy + 22), 5, cheek);
    final book = Path()
      ..moveTo(cx - 24, cy + 58)
      ..quadraticBezierTo(cx - 12, cy + 52, cx, cy + 58)
      ..quadraticBezierTo(cx + 12, cy + 52, cx + 24, cy + 58)
      ..lineTo(cx + 24, cy + 82)
      ..quadraticBezierTo(cx + 12, cy + 76, cx, cy + 82)
      ..quadraticBezierTo(cx - 12, cy + 76, cx - 24, cy + 82)
      ..close();
    canvas.drawPath(book, Paint()..color = Colors.white);
    canvas.drawPath(
        book,
        Paint()
          ..color = const Color(0xFFB0A090)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6);
    canvas.drawLine(Offset(cx, cy + 58), Offset(cx, cy + 82),
        Paint()
          ..color = const Color(0xFFB0A090)
          ..strokeWidth = 1.6);
  }

  @override
  bool shouldRepaint(_HeroPainter old) =>
      old.scene != scene || old.primary != primary;
}
