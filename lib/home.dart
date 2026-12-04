import 'package:flutter/material.dart';
import 'connected.dart';
import 'flags.dart';
import 'flashcards.dart';
import 'hub.dart';
import 'library.dart';
import 'quiz.dart';
import 'style.dart';
import 'notices.dart';
import 'settings.dart';
import 'verb_transform.dart';
import 'translator.dart';

class HomePage extends StatefulWidget {
  final void Function(int tab) goTab;
  final VoidCallback onMenu;
  const HomePage({super.key, required this.goTab, required this.onMenu});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  void push(Widget p) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => p));
  }

  Widget header() {
    final top = MediaQuery.of(context).padding.top;
    final p = palOf(context);
    final on = Theme.of(context).colorScheme.onSurface;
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
                const Spacer(),
                IconButton(
                  icon: Icon(Icons.search, color: on),
                  tooltip: 'শব্দ খুঁজুন',
                  onPressed: () => widget.goTab(0),
                ),
                LangBadge(onTap: () => push(const TranslatorPage())),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 10, top: 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset('assets/logo.png',
                          height: 44, fit: BoxFit.contain),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text('K-Learn Studio',
                      style: TextStyle(
                          color: on,
                          fontSize: 30,
                          fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 10, top: 4, bottom: 14),
              child: Text('বাংলা থেকে কোরিয়ান, সহজে শিখুন',
                  style: TextStyle(color: softText(context), fontSize: 16)),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Column(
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
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget tile(IconData icon, Color color, String title, String sub,
      VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Glass(
        radius: 26,
        blur: 14,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(26),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  IconCircle(icon: icon, color: color, size: 56),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(
                                fontSize: 19, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Text(sub,
                            style: TextStyle(
                                fontSize: 14, color: softText(context))),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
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
    return ValueListenableBuilder<bool>(
      valueListenable: AppSettings.newDesign,
      builder: (context, nd, _) => nd ? previewHome(context) : classicHome(context),
    );
  }

  Widget previewHome(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    Widget card({required Color bg, required IconData icon, required String title, required String sub, required VoidCallback onTap, Color fg = const Color(0xFF263238)}) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(28),
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                CircleAvatar(radius: 28, backgroundColor: Colors.white.withOpacity(0.85), child: Icon(icon, color: fg, size: 28)),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: fg)),
                  const SizedBox(height: 3),
                  Text(sub, style: TextStyle(fontSize: 14, color: fg.withOpacity(0.75))),
                ])),
                Icon(Icons.chevron_right, color: fg),
              ]),
            ),
          ),
        ),
      );
    }
    return Container(
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF4F7FF), Color(0xFFE8F6F3)])),
      child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
        Padding(
          padding: EdgeInsets.fromLTRB(12, top + 10, 12, 6),
          child: Row(children: [
            IconButton(icon: const Icon(Icons.menu, color: Color(0xFF263238)), onPressed: widget.onMenu),
            ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.asset('assets/logo.png', height: 42, fit: BoxFit.contain)),
            const SizedBox(width: 8),
            const Expanded(child: Text('K-Learn Studio', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF263238)))),
            LangBadge(onTap: () => push(const TranslatorPage())),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: Text('নতুন ডিজাইন প্রিভিউ', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF263238))),
        ),
        card(bg: const Color(0xFFE3F2FD), icon: Icons.dashboard, title: 'Dashboard', sub: 'শব্দভাণ্ডার ও সংরক্ষিত শব্দ', onTap: () => widget.goTab(0)),
        card(bg: const Color(0xFFE0F2F1), icon: Icons.record_voice_over, title: 'Translator', sub: 'বাংলা ও কোরিয়ান মুখে বললেই অনুবাদ', onTap: () => push(const TranslatorPage())),
        card(bg: const Color(0xFF7C4DFF), icon: Icons.style, title: 'Flashcards', sub: 'সোয়াইপ করে শব্দ শিখুন', onTap: () => push(const FlashcardPage()), fg: Colors.white),
        card(bg: const Color(0xFFFFF3E0), icon: Icons.menu_book, title: 'Learning', sub: 'ব্যাকরণ, ক্রিয়া রূপ ও বই', onTap: () => widget.goTab(1)),
        card(bg: const Color(0xFFFCE4EC), icon: Icons.library_books, title: 'বইয়ের সংগ্রহ', sub: 'EPS বই ও PDF পড়ুন', onTap: () => widget.goTab(3)),
        card(bg: const Color(0xFFF1F8E9), icon: Icons.quiz, title: 'কুইজ ও টেস্ট', sub: 'নিজেকে যাচাই করুন', onTap: () => push(const QuizPage())),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: OutlinedButton.icon(
            onPressed: () => AppSettings.setNewDesign(false),
            icon: const Icon(Icons.undo),
            label: const Text('আগের ডিজাইনে ফিরুন'),
          ),
        ),
      ]),
    );
  }

  Widget classicHome(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: () => BoeslNotices.ensure(force: true),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 30),
        children: [
          header(),
          const SizedBox(height: 12),
          tile(Icons.translate, cs.primary, 'শব্দভাণ্ডার',
              'ছবি, উচ্চারণ ও অর্থসহ শব্দ', () => widget.goTab(0)),
          tile(Icons.style, const Color(0xFF2A7F6B), '3D ফ্ল্যাশকার্ড',
              'সোয়াইপ করে শিখুন', () => push(const FlashcardPage())),
          tile(Icons.swap_horiz, const Color(0xFF0E9594), 'Verb Conjugation',
              '가다 বা যাওয়া লিখলেই সব রূপ', () => push(const VerbTransformPage())),
          tile(Icons.record_voice_over, const Color(0xFFD6336C), 'ভয়েস অনুবাদক',
              'বাংলা ও কোরিয়ান মুখে বললেই অনুবাদ', () => push(const TranslatorPage())),
          tile(Icons.menu_book, const Color(0xFF2F6DB5), 'গ্রামার',
              'ব্যাকরণ, পাঠ ও PDF', () => widget.goTab(1)),
          tile(Icons.quiz, const Color(0xFF6A55C8), 'কুইজ ও টেস্ট',
              'নিজেকে যাচাই করুন', () => push(const QuizPage())),
          tile(Icons.bookmark, const Color(0xFFB8860B), 'সংরক্ষিত শব্দ',
              'আপনার বুকমার্ক করা শব্দ', () => widget.goTab(4)),
          tile(Icons.apps, const Color(0xFFD0457F), 'কানেক্টেড অ্যাপস',
              'শেখার সহায়ক অ্যাপ', () => push(const ConnectedPage())),
          tile(Icons.language, const Color(0xFF3F8F4F), 'ওয়েবসাইট হাব',
              'দরকারি লিংক', () => push(const HubPage())),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
            child: Row(
              children: [
                const Expanded(
                  child: Text('বইয়ের সংগ্রহ:',
                      style: TextStyle(
                          fontSize: 24, fontWeight: FontWeight.bold)),
                ),
                TextButton(
                  onPressed: () => widget.goTab(3),
                  child: const Text('সব দেখুন'),
                ),
              ],
            ),
          ),
          const BookShelf(
            emptyText: 'বই আসছে... ইন্টারনেট চালু রাখুন, লাইব্রেরি ট্যাবে বই দেখা যাবে।',
          ),
        ],
      ),
    );
  }
}
