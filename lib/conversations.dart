import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'settings.dart';
import 'style.dart';
import 'vocab.dart';
import 'stories.dart';

// দৈনন্দিন কথাবার্তা: বিষয় ও বাক্য সার্ভারের data/conversations.json থেকে আসে।
// নতুন টেক্সট সেখানে যোগ হলেই ইন্টারনেট থাকলে সব ব্যবহারকারী পেয়ে যাবেন,
// নতুন APK লাগবে না। শেষ সফল ডেটা ফোনে জমা থাকে, অফলাইনেও দেখা যায়।
class ConversationPage extends StatefulWidget {
  const ConversationPage({super.key});
  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage> {
  static const _url =
      'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/conversations.json';
  List<Map<String, dynamic>> topics = [];
  Map<String, Map<String, dynamic>> storyById = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  List<Map<String, dynamic>> _parse(String body) {
    try {
      final d = jsonDecode(body);
      if (d is Map && d['topics'] is List) {
        return [
          for (final t in d['topics'] as List)
            if (t is Map) Map<String, dynamic>.from(t),
        ];
      }
    } catch (_) {}
    return [];
  }

  Future<String?> _cached() async {
    try {
      final db = await Db.get();
      await db.execute(
          'CREATE TABLE IF NOT EXISTS settings(k TEXT PRIMARY KEY, v TEXT NOT NULL)');
      final rows =
          await db.query('settings', where: 'k = ?', whereArgs: ['convjson']);
      if (rows.isEmpty) return null;
      return rows.first['v'] as String;
    } catch (_) {
      return null;
    }
  }

  Future<void> load() async {
    loadStoriesList().then((stories) {
      if (!mounted) return;
      setState(() {
        storyById = {
          for (final st in stories) (st['id'] ?? '').toString(): st
        };
      });
    });
    final cached = await _cached();
    if (cached != null && mounted) {
      setState(() {
        topics = _parse(cached);
        loading = false;
      });
    }
    try {
      final r = await http
          .get(Uri.parse('$_url?t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 12));
      if (r.statusCode == 200) {
        final body = utf8.decode(r.bodyBytes);
        await AppSettings.save('convjson', body);
        if (mounted) {
          setState(() {
            topics = _parse(body);
            loading = false;
          });
        }
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Widget _line(Map<String, dynamic> l) {
    final ko = (l['ko'] ?? '').toString();
    final bn = (l['bn'] ?? '').toString();
    var pron = (l['pron'] ?? '').toString();
    if (pron.isEmpty && ko.isNotEmpty) pron = pronBnKo(ko);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withOpacity(0.45),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (ko.isNotEmpty)
                  Text(ko,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold)),
                if (pron.isNotEmpty)
                  Text(pron,
                      style: const TextStyle(
                          fontSize: 14, fontStyle: FontStyle.italic)),
                if (bn.isNotEmpty)
                  Text(bn, style: const TextStyle(fontSize: 15)),
              ],
            ),
          ),
          if (ko.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.volume_up),
              onPressed: () => speakKorean(ko),
            ),
        ],
      ),
    );
  }

  Widget _topic(Map<String, dynamic> t, int index) {
    // সিরিয়াল: ১০০ গল্পের পর পুরনো কথোপকথন ১০১–১৪৬
    final serial = (100 + index + 1)
        .toString()
        .replaceAllMapped(
            RegExp(r'[0-9]'), (m) => '০১২৩৪৫৬৭৮৯'[int.parse(m.group(0)!)]);
    final rawTitle = (t['title'] ?? '').toString();
    final title = '$serial. ${rawTitle.replaceFirst(RegExp(r'^[০-৯0-9]+[.।)]\s*'), '')}';
    final sub = (t['sub'] ?? '').toString();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      decoration: flatDeco(context, 24),
      child: ListTile(
        leading: () {
          final st =
              storyById['conv-${(index + 1).toString().padLeft(2, '0')}'];
          if (st == null) return const Icon(Icons.forum);
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
                width: 56, height: 56, child: storyImageWidget(st, 56)),
          );
        }(),
        title: Text(title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        subtitle: sub.isEmpty ? null : Text(sub),
        trailing: const Icon(Icons.play_circle_fill, size: 32),
        onTap: () async {
          // পুরনো কথোপকথনও এখন সচিত্র গল্প পড়া সিস্টেমে খুলবে
          final id = 'conv-${(index + 1).toString().padLeft(2, '0')}';
          final stories = await loadStoriesList();
          if (!mounted) return;
          for (final s in stories) {
            if ((s['id'] ?? '').toString() == id) {
              Navigator.push(context,
                  MaterialPageRoute(builder: (_) => StoryPlayerPage(story: s)));
              return;
            }
          }
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('ইন্টারনেট চালু করে আবার চেষ্টা করুন')));
        },
      ),
    );
  }

  Widget _storyCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFF8A4B2A), Color(0xFFC0392B)]),
        borderRadius: BorderRadius.circular(24),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        leading: const Icon(Icons.auto_stories, color: Colors.white, size: 36),
        title: const Text('গল্প পড়া',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white)),
        subtitle: const Text('ছোট গল্পে কোরিয়ান শুনুন ও পড়ুন',
            style: TextStyle(color: Colors.white70)),
        trailing: const Icon(Icons.play_circle_fill,
            color: Colors.white, size: 36),
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const StoryListPage())),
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
            : topics.isEmpty
                ? ListView(
                    padding: const EdgeInsets.only(top: 12),
                    children: [
                      _storyCard(),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(24, 80, 24, 24),
                        child: Text(
                          'শীঘ্রই আসছে।\nইন্টারনেট চালু থাকলে নতুন কথাবার্তা নিজে থেকেই এখানে আসবে।',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.only(top: 12, bottom: 24),
                    children: [
                      _storyCard(),
                      for (var i = 0; i < topics.length; i++)
                        _topic(topics[i], i),
                    ],
                  ),
      ),
    );
  }
}
