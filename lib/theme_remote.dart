import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'style.dart';
import 'vocab.dart';

// সার্ভার-চালিত থিম: data/theme.json বদলালেই অ্যাপ নিজে থেকে নতুন
// থিম/রঙ/হিরো লেখা/নামের সাইজ পেয়ে যাবে — নতুন ইনস্টল লাগবে না।
// (build.yml-তে data/** paths-ignore, তাই থিম বদলে APK বিল্ডও হয় না।)
class ThemeRemote {
  static const _url =
      'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/theme.json';

  // থিম বদলালে UI আবার আঁকার সংকেত
  static final ValueNotifier<int> rev = ValueNotifier(0);

  static String appName = 'K-Learn Studio v2.0.26';
  static double appNameSize = 14;
  static String heroLine1 = 'আজও মজা করে';
  static String heroLine2 = 'কোরিয়ান শিখি!';
  static String heroSub = 'গল্প • শব্দ • বই';
  static String heroButton = 'শুরু করি ›';
  static double plateRadius = 26;

  static bool _started = false;
  static String? _cachedBody;

  // প্রথম স্ক্রিন আঁকার আগেই ক্যাশ করা থিম বসাও, যাতে ডিফল্ট
  // চেহারা এক সেকেন্ড দেখা দিয়ে বদলে না যায় (ঝলক)।
  static Future<void> loadCached() async {
    try {
      final cached = await _readCache();
      if (cached != null && cached.isNotEmpty) {
        _cachedBody = cached;
        apply(cached);
      }
    } catch (_) {}
  }

  static Future<void> start() async {
    if (_started) return;
    _started = true;
    if (_cachedBody == null) await loadCached();
    // তারপর সার্ভার থেকে নতুনটা; ক্যাশের সঙ্গে হুবহু এক হলে
    // আবার বসানো হয় না, তাই স্ক্রিন অকারণে বদলায় না।
    try {
      final res = await http
          .get(Uri.parse('$_url?t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200 &&
          res.body.isNotEmpty &&
          res.body != _cachedBody) {
        if (apply(res.body)) {
          _cachedBody = res.body;
          await _saveCache(res.body);
        }
      }
    } catch (_) {}
  }

  static Future<String?> _readCache() async {
    final db = await Db.get();
    await db.execute(
        'CREATE TABLE IF NOT EXISTS settings(k TEXT PRIMARY KEY, v TEXT NOT NULL)');
    final rows =
        await db.query('settings', where: 'k = ?', whereArgs: ['themejson']);
    return rows.isEmpty ? null : rows.first['v'] as String;
  }

  static Future<void> _saveCache(String body) async {
    try {
      final db = await Db.get();
      await db.rawInsert(
          'INSERT OR REPLACE INTO settings(k, v) VALUES(?,?)',
          ['themejson', body]);
    } catch (_) {}
  }

  static Color? _color(Object? v) {
    if (v is! String) return null;
    var s = v.trim().replaceFirst('#', '');
    if (s.length == 6) s = 'FF$s';
    if (s.length != 8) return null;
    final n = int.tryParse(s, radix: 16);
    return n == null ? null : Color(n);
  }

  // JSON প্রয়োগ: সফল হলে true। ভুল JSON হলে আগের থিমই থাকে।
  static bool apply(String body) {
    try {
      final d = jsonDecode(body);
      if (d is! Map) return false;
      if (d['appName'] is String && (d['appName'] as String).isNotEmpty) {
        // সার্ভারের পুরনো theme.json-এ আগের ভার্সন থাকলেও হোমে এই
        // অ্যাপের আসল ভার্সনই দেখাবে (থিম/রঙ আগের মতোই সার্ভার থেকে)
        appName = (d['appName'] as String)
            .replaceAll(RegExp(r'v\d+\.\d+\.\d+'), 'v2.0.26');
      }
      final size = (d['appNameSize'] as num?)?.toDouble();
      if (size != null) appNameSize = size.clamp(11, 16);
      final hero = d['hero'];
      if (hero is Map) {
        if (hero['line1'] is String) heroLine1 = hero['line1'] as String;
        if (hero['line2'] is String) heroLine2 = hero['line2'] as String;
        if (hero['sub'] is String) heroSub = hero['sub'] as String;
        if (hero['button'] is String) heroButton = hero['button'] as String;
      }
      final radius = (d['plateRadius'] as num?)?.toDouble();
      if (radius != null) plateRadius = radius.clamp(8, 36);

      final deleted = d['deletedThemes'];
      if (deleted is List) {
        kDeletedThemes = deleted.map((e) => '$e').toSet();
      }
      final themes = d['themes'];
      if (themes is List) {
        for (final t in themes) {
          if (t is! Map) continue;
          // scene দিয়ে কার্টুন থিম, index দিয়ে যেকোনো থিম
          var idx = (t['index'] as num?)?.toInt();
          final scene = (t['scene'] as num?)?.toInt();
          if (idx == null && scene != null) {
            idx = kPresets.indexWhere((p) => p.scene == scene);
          }
          if (idx == null || idx < 0 || idx >= kPresets.length) continue;
          final old = kPresets[idx];
          kPresets[idx] = Preset(
            (t['name'] as String?) ?? old.name,
            (t['dark'] as bool?) ?? old.dark,
            _color(t['bg1']) ?? old.bg1,
            _color(t['bg2']) ?? old.bg2,
            _color(t['card']) ?? old.card,
            _color(t['primary']) ?? old.primary,
            _color(t['head1']) ?? old.head1,
            _color(t['head2']) ?? old.head2,
            _color(t['text']) ?? old.text,
            _color(t['soft']) ?? old.soft,
            _color(t['sheet']) ?? old.sheet,
            cartoon: (t['cartoon'] as bool?) ?? old.cartoon,
            scene: old.scene,
          );
        }
      }
      rev.value++;
      return true;
    } catch (_) {
      return false;
    }
  }
}
