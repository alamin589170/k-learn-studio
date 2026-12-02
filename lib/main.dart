import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'vocab.dart';
import 'wordimg.dart';
import 'about.dart';
import 'catalog.dart';
import 'connected.dart';
import 'flashcards.dart';
import 'grammar.dart';
import 'home.dart';
import 'hub.dart';
import 'library.dart';
import 'quiz.dart';
import 'settings.dart';
import 'style.dart';
import 'report.dart';
import 'sync.dart';
import 'ui.dart';
import 'vocabulary.dart';
import 'verb_transform.dart';
import 'translator.dart';

void main() => runApp(const KLearnApp());

class KLearnApp extends StatefulWidget {
  const KLearnApp({super.key});
  @override
  State<KLearnApp> createState() => _KLearnAppState();
}

final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();

class _KLearnAppState extends State<KLearnApp> {
  @override
  void initState() {
    super.initState();
    AppSettings.load().catchError((_) {});
    Catalog.autoOnce();
    SyncService.autoOnce();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(
          [AppSettings.preset, AppSettings.accent, AppSettings.textScale]),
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
              const _FloatingTranslator(),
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
            goTab: (i) => setState(() => tab = i),
            onMenu: openMenu);
    }
  }

  void goTab(BuildContext ctx, int i) {
    setState(() => tab = i);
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      child: Material(
        color: selected ? const Color(0xFF2A2140) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(children: [
              Icon(icon,
                  size: 20,
                  color: selected
                      ? const Color(0xFFFFB020)
                      : const Color(0xFFB9B3D9)),
              const SizedBox(width: 12),
              Text(label,
                  style: TextStyle(
                      fontSize: 15,
                      color: selected ? Colors.white : const Color(0xFFE6E2FF),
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
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.6,
                color: Color(0xFF8F87B8))),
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
    return Drawer(
      backgroundColor: const Color(0xFF14101F),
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
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('K-Learn Studio',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold)),
                            Text('MD Alamin Shagor',
                                style: TextStyle(
                                    color: Color(0xFFB9B3D9), fontSize: 13)),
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
                        color: const Color(0xFF2A2140),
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
              sectionTitle('BROWSE'),
              item(Icons.home, 'হোম', () => goTab(ctx, 2), selected: tab == 2),
              item(Icons.translate, 'শব্দভাণ্ডার', () => goTab(ctx, 0),
                  selected: tab == 0),
              item(Icons.swap_horiz, 'Verb Conjugation',
                  () => openPage(ctx, const VerbTransformPage())),
              item(Icons.menu_book, 'গ্রামার', () => goTab(ctx, 1),
                  selected: tab == 1),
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
              const Divider(),
              sectionTitle('LINKS'),
              item(Icons.language, 'ওয়েবসাইট হাব',
                  () => openPage(ctx, const HubPage())),
              item(Icons.apps, 'কানেক্টেড অ্যাপস',
                  () => openPage(ctx, const ConnectedPage())),
              const Divider(),
              sectionTitle('APP'),
              item(Icons.settings, 'সেটিংস',
                  () => openPage(ctx, const SettingsPage())),
              item(Icons.flag_outlined, 'ভুল জানান / মতামত',
                  () {
                    key.currentState?.closeDrawer();
                    Future<void>.delayed(const Duration(milliseconds: 220), () {
                      if (mounted) showReportDialog(context, 'সাধারণ মতামত');
                    });
                  }),
              item(Icons.info_outline, 'অ্যাপ ও ডেভেলপার',
                  () => openPage(ctx, const AboutPage())),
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
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => tab = i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: col, size: 26),
            const SizedBox(height: 3),
            Text(label,
                style: TextStyle(
                    fontSize: 12,
                    color: col,
                    fontWeight: sel ? FontWeight.bold : FontWeight.normal)),
          ],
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
            Text(label, style: TextStyle(fontSize: 12, color: col)),
          ],
        ),
      ),
    );
  }

  Widget bottomNav() {
    final cs = Theme.of(context).colorScheme;
    final selHome = tab == 2;
    return SafeArea(
      top: false,
      child: SizedBox(
        height: 108,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
              height: 70,
              child: Glass(
                radius: 30,
                blur: 20,
                child: Row(
                  children: [
                    navItem(0, Icons.translate, 'শব্দ'),
                    navPushItem(Icons.swap_horiz, 'Conjugation',
                        const VerbTransformPage()),
                    navItem(1, Icons.menu_book, 'গ্রামার'),
                    const Expanded(child: SizedBox()),
                    navItem(3, Icons.library_books, 'লাইব্রেরি'),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 18,
              left: 0,
              right: 0,
              child: Align(
                // রূপান্তর বাটন যোগ হওয়ায় খালি জায়গাটা মাঝখান থেকে একটু ডানে,
                // হোম বাটনটা সেই খালি জায়গার ওপরেই থাকে
                alignment: const Alignment(0.0, 1.0),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => tab = 2),
                  child: SizedBox(
                    width: 74,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 62,
                          height: 62,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [cs.primary, head2(context)],
                            ),
                            border: Border.all(
                                color: Colors.white.withOpacity(0.55)),
                            boxShadow: [
                              BoxShadow(
                                color: cs.primary.withOpacity(0.5),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: const Icon(Icons.home_rounded,
                              color: Colors.white, size: 34),
                        ),
                        const SizedBox(height: 3),
                        Text('হোম',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color:
                                    selHome ? cs.primary : softText(context))),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showBar = tab == 0 || tab == 3 || tab == 4;
    return Scaffold(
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

// আইফোনের AssistiveTouch-এর মতো ভাসমান অনুবাদক বোতাম:
// টেনে যেকোনো জায়গায় রাখা যায়, চাপলেই অনুবাদক খোলে। শুধু এই অ্যাপের ভিতরে থাকে।
class _FloatingTranslator extends StatefulWidget {
  const _FloatingTranslator();
  @override
  State<_FloatingTranslator> createState() => _FloatingTranslatorState();
}

class _FloatingTranslatorState extends State<_FloatingTranslator> {
  static const double _size = 56;

  void _open() {
    _navKey.currentState?.push(
      MaterialPageRoute(builder: (_) => const TranslatorPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final w = mq.size.width;
    final h = mq.size.height;
    return ValueListenableBuilder<double>(
      valueListenable: AppSettings.fabX,
      builder: (c, fx, _) => ValueListenableBuilder<double>(
        valueListenable: AppSettings.fabY,
        builder: (c, fy, _) {
          final left = (fx * w).clamp(4.0, w - _size - 4);
          final top = (fy * h).clamp(40.0, h - _size - 40);
          return Positioned(
            left: left,
            top: top,
            child: GestureDetector(
              onTap: _open,
              onPanUpdate: (d) {
                AppSettings.fabX.value =
                    ((left + d.delta.dx) / w).clamp(0.0, 1.0);
                AppSettings.fabY.value =
                    ((top + d.delta.dy) / h).clamp(0.0, 1.0);
              },
              onPanEnd: (_) {
                // কাছের ধারে সরে যাবে, জায়গা মনে থাকবে
                AppSettings.fabX.value = AppSettings.fabX.value < 0.5
                    ? 4 / w
                    : (w - _size - 4) / w;
                AppSettings.save('fabx', '${AppSettings.fabX.value}');
                AppSettings.save('faby', '${AppSettings.fabY.value}');
              },
              child: Container(
                width: _size,
                height: _size,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF38BDF8), Color(0xFFD6336C)],
                  ),
                  border: Border.all(color: Colors.white54, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 6)),
                  ],
                ),
                child: const Icon(Icons.record_voice_over,
                    color: Colors.white, size: 28),
              ),
            ),
          );
        },
      ),
    );
  }
}
