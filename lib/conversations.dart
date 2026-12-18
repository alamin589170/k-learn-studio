import 'package:flutter/material.dart';
import 'stories.dart';

// দৈনন্দিন কথাবার্তা: সকল গল্প এক জায়গায়।
// ১০০ নতুন গল্প + ৪৬ পুরনো কথোপকথন — মোট ১৪৬টি, সিরিয়াল নম্বর
// অনুযায়ী ছবিসহ একই তালিকায়। আলাদা আলাদা জায়গায় ছড়ানো নয়।
// গল্প সার্ভারের data/stories.json থেকে আসে; নতুন গল্প যোগ হলেই
// ইন্টারনেট থাকলে সব ব্যবহারকারী অটোমেটিক পেয়ে যাবেন, নতুন APK
// লাগবে না। শেষ সফল ডেটা ও ছবি ফোনে জমা থাকে, অফলাইনেও চলে।
class ConversationPage extends StatefulWidget {
  const ConversationPage({super.key});
  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage> {
  List<Map<String, dynamic>> stories = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final list = await loadStoriesList();
    list.sort((a, b) => storySerial(a).compareTo(storySerial(b)));
    if (!mounted) return;
    setState(() {
      stories = list;
      loading = false;
    });
  }

  String _bnNum(int n) => n.toString().replaceAllMapped(
      RegExp(r'[0-9]'), (m) => '০১২৩৪৫৬৭৮৯'[int.parse(m.group(0)!)]);

  Widget _storyCard(Map<String, dynamic> s) {
    final titleKo = (s['titleKo'] ?? '').toString();
    final titleBn = (s['titleBn'] ?? '').toString();
    final category = (s['category'] ?? '').toString();
    final serial = _bnNum(storySerial(s));
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
              color: Colors.brown.withOpacity(0.12),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => StoryPlayerPage(story: s))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              child: storyImageWidget(s, 120),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Row(
                children: [
                  const Text('🇰🇷', style: TextStyle(fontSize: 20)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(titleKo.isEmpty ? titleBn : titleKo,
                            style: TextStyle(
                                fontFamily:
                                    titleKo.isEmpty ? 'BalooDa2' : 'Maplestory',
                                fontSize: 18,
                                fontWeight: FontWeight.bold)),
                        Text(
                            category.isEmpty
                                ? '$serial. $titleBn'
                                : '$serial. $titleBn · $category',
                            style: const TextStyle(
                                fontFamily: 'BalooDa2',
                                fontSize: 11,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  const Icon(Icons.play_circle_fill, size: 34),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('দৈনন্দিন কথাবার্তা')),
      body: RefreshIndicator(
        onRefresh: load,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : stories.isEmpty
                ? ListView(
                    padding: const EdgeInsets.only(top: 12),
                    children: const [
                      Padding(
                        padding: EdgeInsets.fromLTRB(24, 80, 24, 24),
                        child: Text(
                          'শীঘ্রই আসছে।\nইন্টারনেট চালু থাকলে গল্প নিজে থেকেই এখানে আসবে।',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    itemCount: stories.length,
                    itemBuilder: (context, i) => _storyCard(stories[i]),
                  ),
      ),
    );
  }
}
