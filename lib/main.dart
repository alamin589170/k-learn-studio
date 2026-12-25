import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'vocab.dart';
import 'wordimg.dart';
import 'about.dart';
import 'catalog.dart';
import 'connected.dart';
import 'conversations.dart';
import 'flashcards.dart';
import 'grammar.dart';
import 'home.dart';
import 'hub.dart';
import 'library.dart';
import 'numbers.dart';
import 'quiz.dart';
import 'settings.dart';
import 'stats.dart';
import 'update.dart';
import 'style.dart';
import 'report.dart';
import 'sync.dart';
import 'ui.dart';
import 'vocabulary.dart';
import 'verb_transform.dart';
import 'translator.dart';
import 'theme_remote.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // প্রথম স্ক্রিন আঁকার আগেই সেভ করা থিম/আইকন/ওয়ালপেপার ও
  // ক্যাশ করা সার্ভার থিম লোড করে নাও। আগে ডিফল্ট চেহারায়
  // স্ক্রিন দেখা দিয়ে এক সেকেন্ড পর আসল থিম বসত (ঝলক)।
  // লোড আটকে গেলে ৩ সেকেন্ড পর অ্যাপ এমনিতেই খুলবে।
  try {
    await Future.wait([
      AppSettings.load(),
      ThemeRemote.loadCached(),
    ]).timeout(const Duration(seconds: 3));
  } catch (_) {}
  runApp(const KLearnApp());
}

class KLearnApp extends StatefulWidget {
  const KLearnApp({super.key});
  @override
  State<KLearnApp> createState() => _KLearnAppState();
}

final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();

class _KLearnAppState extends State<KLearnApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!AppSettings.loaded) AppSettings.load().catchError((_) {});
    ThemeRemote.start();
    StatsPing.start();
    Catalog.autoOnce();
    SyncService.autoOnce();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _navKey.currentContext;
      if (ctx != null) AppUpdate.check(ctx);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final ctx = _navKey.currentContext;
      if (ctx != null) AppUpdate.check(ctx);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(
          [AppSettings.preset, AppSettings.accent, AppSettings.textScale, ThemeRemote.rev]),
      builder: (context, _) => MaterialApp(
        title: 'K-Learn Studio',
        navigatorKey: _navKey,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(
            kPresets[AppSettings.preset.value], AppSettings.accent.value),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(AppSettings.textScale.value)),
          child: Stack(
            children: [
              const Positioned.fill(child: AnimatedBg()),
              Positioned.fill(child: child!),
              Positioned.fill(
                child: ListenableBuilder(
                  listenable:
                      Listenable.merge([AppSettings.warm, AppSettings.dim]),
                  builder: (c, _) => IgnorePointer(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ColoredBox(
                            color: const Color(0xFFFF9A3C)
                                .withOpacity(AppSettings.warm.value * 0.30),
                          ),
                        ),
                        Positioned.fill(
                          child: ColoredBox(
                            color: Colors.black
                                .withOpacity(AppSettings.dim.value),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        home: const Shell(),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  // ০ শব্দ, ১ গ্রামার, ২ হোম, ৩ লাইব্রেরি, ৪ সংরক্ষিত
  int tab = 2;
  final List<int> _tabHistory = [];
  final GlobalKey<ScaffoldState> key = GlobalKey<ScaffoldState>();

  static const titles = [
    'শব্দভাণ্ডার',
    'গ্রামার',
    'হোম',
    'লাইব্রেরি',
    'সংরক্ষিত শব্দ'
  ];

  void openMenu() => key.currentState?.openDrawer();

  static const _shareCh = MethodChannel('klearn/share');
  bool _shareBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(_shareObs);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkShared());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(_shareObs);
    super.dispose();
  }

  late final WidgetsBindingObserver _shareObs = _ShareObserver(() {
    if (mounted) _checkShared();
  });

  // Chrome/Pinterest থেকে শেয়ার করা ছবি বা লিংক এলে কোন শব্দে বসবে তা বাছাই
  Future<void> _checkShared() async {
    if (_shareBusy) return;
    _shareBusy = true;
    try {
      final r = await _shareCh.invokeMethod('getShared');
      if (r is! Map || !mounted) return;
      final kind = '${r['kind'] ?? ''}';
      final path = '${r['path'] ?? ''}';
      final text = '${r['text'] ?? ''}';
      if (kind != 'image' && kind != 'text') return;
      await _shareCh.invokeMethod('clearShared');
      final picked = await showDialog<Word>(
        context: context,
        builder: (ctx) => _SharedWordPicker(kind: kind),
      );
      if (picked == null || picked.id == null || !mounted) return;
      var ok = false;
      if (kind == 'image' && path.isNotEmpty) {
        await WordImg.setFromFile(picked.id!, path);
        ok = true;
      } else if (kind == 'text') {
        final m = RegExp(r'https?://\S+').firstMatch(text);
        if (m != null) ok = await WordImg.setFromUrl(picked.id!, m.group(0)!);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ok
              ? '${picked.ko} শব্দে ছবি বসানো হয়েছে'
              : 'ছবিটি বসানো যায়নি, আবার চেষ্টা করুন')));
    } catch (_) {
    } finally {
      _shareBusy = false;
    }
  }

  Widget page() {
    switch (tab) {
      case 0:
        return const VocabPage(key: ValueKey('vocab-all'));
      case 1:
        return GrammarPage(key: const ValueKey('grammar'), onMenu: openMenu);
      case 3:
        return const LibraryPage(key: ValueKey('library'));
      case 4:
        return const VocabPage(key: ValueKey('vocab-saved'), savedOnly: true);
      default:
        return HomePage(
            key: const ValueKey('home'),
            goTab: _setTab,
            onMenu: openMenu);
    }
  }

  void _setTab(int i) {
    if (i == tab) return;
    _tabHistory.add(tab);
    if (_tabHistory.length > 20) _tabHistory.removeAt(0);
    setState(() => tab = i);
  }

  void goTab(BuildContext ctx, int i) {
    _setTab(i);
    key.currentState?.closeDrawer();
  }

  void openPage(BuildContext ctx, Widget p) {
    final nav = Navigator.of(context);
    key.currentState?.closeDrawer();
    Future<void>.delayed(const Duration(milliseconds: 220), () {
      if (mounted) nav.push(MaterialPageRoute(builder: (_) => p));
    });
  }

  Widget item(IconData icon, String label, VoidCallback f,
      {bool selected = false}) {
    final pal = palOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      child: Material(
        color: selected
            ? (pal.cartoon
                ? pal.primary.withOpacity(0.20)
                : const Color(0xFF2A2140))
            : Colors.transparent,
        borderRadius: BorderRadius.circular(pal.cartoon ? 20 : 14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(children: [
              Icon(icon,
                  size: 20,
                  color: selected
                      ? (pal.cartoon
                          ? pal.primary
                          : const Color(0xFFFFB020))
                      : (pal.cartoon
                          ? pal.soft
                          : const Color(0xFFB9B3D9))),
              const SizedBox(width: 12),
              Text(label,
                  style: TextStyle(
                      fontSize: 15,
                      color: pal.cartoon
                          ? pal.text
                          : (selected
                              ? Colors.white
                              : const Color(0xFFE6E2FF)),
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget sectionTitle(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 18, 20, 6),
        child: Text(t,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.6,
                color: isCartoon(context)
                    ? palOf(context).primary
                    : const Color(0xFF8F87B8))),
      );


  Widget _pill(BuildContext ctx, IconData icon, String label,
      {required VoidCallback onTap, required VoidCallback onLongPress}) {
    return Material(
      color: Colors.white.withOpacity(0.92),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 15, color: const Color(0xFF3B2A8F)),
            const SizedBox(width: 5),
            Text(label,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF3B2A8F))),
          ]),
        ),
      ),
    );
  }


  Future<void> _shareApp(BuildContext ctx) async {
    const text =
        'K-Learn Studio — বাংলা ভাষীদের জন্য কোরিয়ান শেখার অ্যাপ\nWeb Version: https://alamin589170.github.io/k-learn-studio-web/\nAndroid অ্যাপ ডাউনলোড: https://github.com/alamin589170/k-learn-studio/releases/download/latest/K-Learn-Studio.apk';
    try {
      await const MethodChannel('klearn/share')
          .invokeMethod('shareText', {'text': text});
    } catch (_) {
      await Clipboard.setData(const ClipboardData(text: text));
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(
            const SnackBar(content: Text('শেয়ার করার লেখা কপি হয়েছে')));
      }
    }
  }

  Widget drawer() {
    final pal = palOf(context);
    return Drawer(
      backgroundColor: pal.cartoon ? pal.sheet : const Color(0xFF14101F),
      child: Builder(
        builder: (ctx) {
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(18, 48, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset('assets/logo.png',
                            width: 46, height: 46, fit: BoxFit.cover),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('K-Learn Studio',
                                style: TextStyle(
                                    color: pal.cartoon
                                        ? pal.text
                                        : Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600)),
                            Text('বাংলা থেকে কোরিয়ান শিখুন',
                                style: TextStyle(
                                    color: pal.cartoon
                                        ? pal.soft
                                        : const Color(0xFFB9B3D9),
                                    fontSize: 12)),
                          ],
                        ),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(
                        child: Material(
                          color: const Color(0xFFFFB020),
                          borderRadius: BorderRadius.circular(999),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => launchUrl(
                                Uri.parse(
                                    'https://alamin589170.github.io/k-learn-studio-web/'),
                                mode: LaunchMode.externalApplication),
                            onLongPress: () async {
                              await Clipboard.setData(const ClipboardData(
                                  text:
                                      'https://alamin589170.github.io/k-learn-studio-web/'));
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                    const SnackBar(
                                        content: Text('Web লিংক কপি হয়েছে')));
                              }
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(vertical: 9),
                              child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.language,
                                        size: 16, color: Color(0xFF241A00)),
                                    SizedBox(width: 6),
                                    Text('Web Version',
                                        style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF241A00))),
                                  ]),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: pal.cartoon
                            ? pal.primary.withOpacity(0.20)
                            : const Color(0xFF2A2140),
                        borderRadius: BorderRadius.circular(999),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => _shareApp(ctx),
                          onLongPress: () async {
                            await Clipboard.setData(const ClipboardData(
                                text:
                                    'https://github.com/alamin589170/k-learn-studio/releases/download/latest/K-Learn-Studio.apk'));
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                      content:
                                          Text('ডাউনলোড লিংক কপি হয়েছে')));
                            }
                          },
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: 14, vertical: 9),
                            child: Row(children: [
                              Icon(Icons.share, size: 16, color: Colors.white),
                              SizedBox(width: 6),
                              Text('শেয়ার',
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white)),
                            ]),
                          ),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(42, 0, 42, 8),
                child: Material(
                  color: const Color(0xFF1675D1),
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => launchUrl(
                        Uri.parse(
                            'https://muse.ai/s/k-learn-studio-xgxj6y1wxq80cxa/0UzMmdmJOWXngyxbmiTk80PxSo0qJjG76Uf9TIwAcjc'),
                        mode: LaunchMode.externalApplication),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.open_in_new,
                                size: 13, color: Colors.white),
                            const SizedBox(width: 5),
                            FutureBuilder<PackageInfo>(
                              future: PackageInfo.fromPlatform(),
                              builder: (c, snap) => Text(
                                  'K-Learn ওয়েব পেজ • v${snap.data?.version ?? ''}',
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white)),
                            ),
                          ]),
                    ),
                  ),
                ),
              ),
              sectionTitle('BROWSE'),
              item(Icons.home, 'হোম', () => goTab(ctx, 2), selected: tab == 2),
              item(Icons.translate, 'শব্দভাণ্ডার', () => goTab(ctx, 0),
                  selected: tab == 0),
              item(Icons.swap_horiz, 'Verb Conjugation',
                  () => openPage(ctx, const VerbTransformPage())),
              item(Icons.menu_book, 'গ্রামার বই',
                  () => openPage(ctx, const GrammarBooksPage())),
              item(Icons.library_books, 'লাইব্রেরি (PDF বই)',
                  () => goTab(ctx, 3),
                  selected: tab == 3),
              item(Icons.bookmark, 'সংরক্ষিত শব্দ', () => goTab(ctx, 4),
                  selected: tab == 4),
              const Divider(),
              sectionTitle('PRACTICE'),
              item(Icons.quiz, 'কুইজ ও টেস্ট',
                  () => openPage(ctx, const QuizPage())),
              item(Icons.style, '3D ফ্ল্যাশকার্ড',
                  () => openPage(ctx, const FlashcardPage())),
              item(Icons.forum, 'দৈনন্দিন কথাবার্তা',
                  () => openPage(ctx, const ConversationPage())),
              const Divider(),
              sectionTitle('LINKS'),
              item(Icons.language, 'ওয়েবসাইট হাব',
                  () => openPage(ctx, const HubPage())),
              item(Icons.pin, 'সংখ্যা, ঘড়ি ও তারিখ',
                  () => openPage(ctx, const NumbersPage())),
              item(Icons.apps, 'কানেক্টেড অ্যাপস',
                  () => openPage(ctx, const ConnectedPage())),
              const Divider(),
              sectionTitle('APP'),
              item(Icons.settings, 'সেটিংস',
                  () => openPage(ctx, const SettingsPage())),
              item(Icons.system_update_alt, 'আপডেট', () {
                key.currentState?.closeDrawer();
                Future<void>.delayed(const Duration(milliseconds: 220), () {
                  if (mounted) AppUpdate.check(context, manual: true);
                });
              }),
              item(Icons.flag_outlined, 'ভুল জানান / মতামত',
                  () {
                    key.currentState?.closeDrawer();
                    Future<void>.delayed(const Duration(milliseconds: 220), () {
                      if (mounted) showReportDialog(context, 'সাধারণ মতামত');
                    });
                  }),
              item(Icons.info_outline, 'অ্যাপ সম্পর্কে',
                  () => openPage(ctx, const AboutPage())),
              // শুধু ডেভেলপারের ফোনে (GitHub টোকেন থাকলে) দেখা যায়
              FutureBuilder<bool>(
                future: DevSync.hasToken(),
                builder: (c, s) => s.data == true
                    ? item(Icons.bar_chart, 'ব্যবহারকারীর তথ্য',
                        () => openPage(ctx, const StatsPage()))
                    : const SizedBox.shrink(),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget navItem(int i, IconData icon, String label) {
    final cs = Theme.of(context).colorScheme;
    final sel = tab == i;
    final col = sel ? cs.primary : softText(context);
    final cartoon = isCartoon(context);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _setTab(i),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: cartoon && sel
              ? BoxDecoration(
                  color: cs.primary.withOpacity(0.20),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                      color: cs.primary.withOpacity(0.55), width: 1.5),
                )
              : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: col, size: 26),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                        fontSize: 12,
                        color: col,
                        fontWeight:
                            sel ? FontWeight.bold : FontWeight.normal)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget navPushItem(IconData icon, String label, Widget page) {
    final col = softText(context);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => page)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: col, size: 26),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontSize: 12, color: col)),
            ),
          ],
        ),
      ),
    );
  }

  Widget bottomNav() {
    // v2.0.6: নিচের বার পরিষ্কার ৫ ভাগে — শব্দ, Conjugation, হোম
    // (মাঝখানে নিজের জায়গায়), গ্রামার, লাইব্রেরি। হোম বাটন আর
    // অন্য লেবেলের গায়ে চেপে বসে না, লেবেল এক লাইনে থাকে।
    final cs = Theme.of(context).colorScheme;
    final selHome = tab == 2;
    Widget homeItem() {
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _setTab(2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  borderRadius:
                      BorderRadius.circular(isCartoon(context) ? 999 : 18),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [cs.primary, head2(context)],
                  ),
                  border: Border.all(color: Colors.white.withOpacity(0.55)),
                  boxShadow: [
                    BoxShadow(
                      color: cs.primary.withOpacity(0.5),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.home_rounded,
                    color: Colors.white, size: 30),
              ),
              const SizedBox(height: 2),
              Text('হোম',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: selHome ? cs.primary : softText(context))),
            ],
          ),
        ),
      );
    }

    final row = Row(
      children: [
        navItem(0, Icons.translate, 'শব্দ'),
        navPushItem(
            Icons.swap_horiz, 'Conjugation', const VerbTransformPage()),
        homeItem(),
        navItem(1, Icons.menu_book, 'গ্রামার'),
        navItem(3, Icons.library_books, 'লাইব্রেরি'),
      ],
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
        child: SizedBox(
          height: 78,
          child: isCartoon(context)
              ? Container(
                  decoration: BoxDecoration(
                    color: palOf(context).sheet,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                        color: palOf(context).primary.withOpacity(0.45),
                        width: 1.8),
                    boxShadow: softShadow(context),
                  ),
                  child: row,
                )
              : Glass(radius: 30, blur: 20, child: row),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showBar = tab == 0 || tab == 3 || tab == 4;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (key.currentState?.isDrawerOpen ?? false) {
          key.currentState?.closeDrawer();
          return;
        }
        // ব্যাক চাপলে আগের পেজে ফিরবে, অ্যাপ বন্ধ হবে না।
        // হোমে থাকলে তবেই অ্যাপ থেকে বের হবে।
        if (_tabHistory.isNotEmpty) {
          setState(() => tab = _tabHistory.removeLast());
        } else if (tab != 2) {
          setState(() => tab = 2);
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
      key: key,
      appBar: showBar
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.menu),
                onPressed: openMenu,
              ),
              title: Text(titles[tab],
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            )
          : null,
      drawer: drawer(),
      body: SafeArea(top: false, bottom: false, child: page()),
      ),
    );
  }
}


class _ShareObserver extends WidgetsBindingObserver {
  final void Function() onResume;
  _ShareObserver(this.onResume);
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) onResume();
  }
}

// শেয়ার করা ছবি কোন শব্দে বসবে তা বাছাই করার ডায়ালগ
class _SharedWordPicker extends StatefulWidget {
  final String kind;
  const _SharedWordPicker({required this.kind});
  @override
  State<_SharedWordPicker> createState() => _SharedWordPickerState();
}

class _SharedWordPickerState extends State<_SharedWordPicker> {
  List<Word> results = [];
  String q = '';

  @override
  void initState() {
    super.initState();
    _run('');
  }

  Future<void> _run(String t) async {
    q = t;
    final r = await Db.search(t.trim());
    if (!mounted || q != t) return;
    setState(() => results = r.take(40).toList());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('কোন শব্দে ছবি বসাবেন?'),
      content: SizedBox(
        width: 340,
        height: 420,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                  hintText: 'শব্দ খুঁজুন (Korean / বাংলা / English)',
                  prefixIcon: Icon(Icons.search)),
              onChanged: _run,
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: results.length,
                itemBuilder: (c, i) {
                  final w = results[i];
                  return ListTile(
                    dense: true,
                    title: Text(w.ko,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(w.bn),
                    onTap: () => Navigator.pop(context, w),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('বাতিল')),
      ],
    );
  }
}
