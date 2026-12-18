import 'package:flutter/material.dart';
import 'connected.dart';
import 'conversations.dart';
import 'flags.dart';
import 'flashcards.dart';
import 'hub.dart';
import 'library.dart';
import 'quiz.dart';
import 'style.dart';
import 'notices.dart';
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
        gradient: p.cartoon
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(p.head1.withOpacity(0.28), p.card),
                  Color.alphaBlend(p.head2.withOpacity(0.30), p.card),
                  Color.alphaBlend(p.primary.withOpacity(0.18), p.card),
                ],
              )
            : LinearGradient(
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
                  Text('K-Learn Studio v2.0.0',
                      style: TextStyle(
                          color: on,
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                          shadows: p.cartoon
                              ? [
                                  Shadow(
                                      color: p.primary.withOpacity(0.40),
                                      offset: const Offset(0, 2),
                                      blurRadius: 4)
                                ]
                              : null)),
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
    final cartoon = isCartoon(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Glass(
        radius: 22,
        blur: 14,
        // কার্টুন থিমে মেনু প্লেট নরম প্যাস্টেল রঙের
        gradient: cartoon
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(
                      color.withOpacity(isDark(context) ? 0.42 : 0.26),
                      palOf(context).card),
                  Color.alphaBlend(
                      palOf(context).head2.withOpacity(0.14),
                      palOf(context).card),
                ],
              )
            : null,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  IconCircle(icon: icon, color: color, size: cartoon ? 48 : 42),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: TextStyle(
                                fontSize: cartoon ? 17.5 : 16.5,
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface,
                                shadows: cartoon
                                    ? [
                                        Shadow(
                                            color: color.withOpacity(0.35),
                                            offset: const Offset(0, 1.5),
                                            blurRadius: 3)
                                      ]
                                    : null)),
                        const SizedBox(height: 2),
                        Text(sub,
                            style: TextStyle(
                                fontSize: 12.5, color: softText(context))),
                      ],
                    ),
                  ),
                  if (cartoon)
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color.withOpacity(0.20),
                        border: Border.all(
                            color: color.withOpacity(0.45), width: 1.5),
                      ),
                      child: Icon(Icons.chevron_right,
                          size: 18, color: color),
                    )
                  else
                    const Icon(Icons.chevron_right, size: 20),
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
          tile(Icons.forum, const Color(0xFF2E7D6B), 'দৈনন্দিন কথাবার্তা',
              'কর্মক্ষেত্র, বাজার, হাসপাতালের কথা', () => push(const ConversationPage())),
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
                Expanded(
                  child: Text('বইয়ের সংগ্রহ:',
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: cs.onSurface,
                          shadows: isCartoon(context)
                              ? [
                                  Shadow(
                                      color: cs.primary.withOpacity(0.35),
                                      offset: const Offset(0, 2),
                                      blurRadius: 4)
                                ]
                              : null)),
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
