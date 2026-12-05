import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'settings.dart';
import 'style.dart';

// বেনামী ব্যবহার-গণনা: কোনো অ্যাকাউন্ট, ডিভাইস আইডি বা ব্যক্তিগত তথ্য যায় না।
// শুধু দুটি সংখ্যা বাড়ে: মোট ইনস্টল ও প্রতিদিনের সক্রিয় ব্যবহারকারী।
class StatsPing {
  static const String _ns = 'k-learn-studio-alamin589170';
  static const String _base = 'https://abacus.jasoncameron.dev';

  static String _today() {
    final d = DateTime.now();
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  static Future<void> _hit(String key) async {
    try {
      await http
          .get(Uri.parse('$_base/hit/$_ns/$key'))
          .timeout(const Duration(seconds: 8));
    } catch (_) {}
  }

  // অ্যাপ চালুর সময় নীরবে ডাকা হয়; ব্যর্থ হলে কিছুই হয় না
  static Future<void> start() async {
    try {
      if (await AppSettings.get('stat_install') == null) {
        await _hit('installs');
        await AppSettings.save('stat_install', '1');
      }
      final today = _today();
      if (await AppSettings.get('stat_day') != today) {
        await _hit('active-$today');
        await AppSettings.save('stat_day', today);
      }
    } catch (_) {}
  }

  static Future<int?> _get(String key) async {
    try {
      final r = await http
          .get(Uri.parse('$_base/get/$_ns/$key'))
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return null;
      final m = jsonDecode(r.body) as Map;
      return int.tryParse('${m['value']}');
    } catch (_) {
      return null;
    }
  }

  static Future<int?> _releaseDownloads() async {
    try {
      final r = await http.get(
          Uri.parse(
              'https://api.github.com/repos/alamin589170/k-learn-studio/releases/tags/latest'),
          headers: {'Accept': 'application/vnd.github+json'}).timeout(
          const Duration(seconds: 12));
      if (r.statusCode != 200) return null;
      final m = jsonDecode(r.body) as Map;
      final assets = m['assets'];
      if (assets is! List) return null;
      var sum = 0;
      for (final a in assets) {
        if (a is Map) sum += int.tryParse('${a['download_count']}') ?? 0;
      }
      return sum;
    } catch (_) {
      return null;
    }
  }
}

// শুধু ডেভেলপারের জন্য (সাইড মেনুতে টোকেন থাকলেই দেখা যায়)
class StatsPage extends StatefulWidget {
  const StatsPage({super.key});
  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  bool loading = true;
  int? installs;
  int? todayActive;
  int? downloads;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final i = await StatsPing._get('installs');
    final a = await StatsPing._get('active-${StatsPing._today()}');
    final d = await StatsPing._releaseDownloads();
    if (!mounted) return;
    setState(() {
      installs = i;
      todayActive = a;
      downloads = d;
      loading = false;
    });
  }

  Widget row(String label, int? v, String sub) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Glass(
          radius: 24,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(v == null ? '—' : '$v',
                    style: const TextStyle(
                        fontSize: 30, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(sub,
                    style:
                        TextStyle(fontSize: 13, color: softText(context))),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final offline = !loading && installs == null && downloads == null;
    return Scaffold(
      appBar: AppBar(title: const Text('ব্যবহারকারীর তথ্য')),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => loading = true);
          await _load();
        },
        child: ListView(
          padding: const EdgeInsets.only(top: 16, bottom: 40),
          children: [
            if (loading) const LinearProgressIndicator(),
            if (offline)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Text(
                    'তথ্য আনা যায়নি। ইন্টারনেট চালু করে নিচে টেনে রিফ্রেশ করুন।'),
              ),
            row('মোট ইনস্টল', installs,
                'অ্যাপটি মোট কতবার নতুন করে চালু হয়েছে (বেনামী গণনা)'),
            row('আজকের সক্রিয় ব্যবহারকারী', todayActive,
                'আজ কতজন অ্যাপটি খুলেছেন (বেনামী গণনা)'),
            row('সর্বশেষ বিল্ডের APK ডাউনলোড', downloads,
                'GitHub থেকে বর্তমান বিল্ডের ডাউনলোড সংখ্যা; নতুন বিল্ড এলে এই সংখ্যা আবার শূন্য থেকে শুরু হয়'),
          ],
        ),
      ),
    );
  }
}
