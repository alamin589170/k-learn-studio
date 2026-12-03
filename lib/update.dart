import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'settings.dart';
import 'vocab.dart';

// অ্যাপের ভেতর থেকেই নতুন আপডেট পরীক্ষা: GitHub-এর latest রিলিজে
// নতুন APK এলে জানিয়ে দেয়, এক চাপে ডাউনলোড শুরু হয়।
class AppUpdate {
  static const apkUrl =
      'https://github.com/alamin589170/k-learn-studio/releases/download/latest/K-Learn-Studio.apk';
  static const _api =
      'https://api.github.com/repos/alamin589170/k-learn-studio/releases/tags/latest';

  static Future<String?> _storedId() async {
    try {
      final db = await Db.get();
      await db.execute(
          'CREATE TABLE IF NOT EXISTS settings(k TEXT PRIMARY KEY, v TEXT NOT NULL)');
      final rows =
          await db.query('settings', where: 'k = ?', whereArgs: ['relid']);
      if (rows.isEmpty) return null;
      return rows.first['v'] as String;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _latestId() async {
    try {
      final res = await http
          .get(Uri.parse(_api), headers: {'Accept': 'application/vnd.github+json'})
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final assets = (data['assets'] as List?) ?? const [];
      if (assets.isEmpty) return null;
      final a = assets.first as Map<String, dynamic>;
      return '${a['id']}-${a['updated_at']}';
    } catch (_) {
      return null;
    }
  }

  static Future<void> check(BuildContext context,
      {bool manual = false}) async {
    final latest = await _latestId();
    if (latest == null) {
      if (manual && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('আপডেট পরীক্ষা করা যায়নি, ইন্টারনেট দেখুন')));
      }
      return;
    }
    final stored = await _storedId();
    if (stored == null) {
      await AppSettings.save('relid', latest);
      if (manual && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('অ্যাপ হালনাগাদ আছে')));
      }
      return;
    }
    if (stored == latest) {
      if (manual && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('অ্যাপ হালনাগাদ আছে, নতুন আপডেট নেই')));
      }
      return;
    }
    if (!context.mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('নতুন আপডেট এসেছে'),
        content: const Text(
            'নতুন সংস্করণ তৈরি। এখন নামিয়ে ইনস্টল করলে সব নতুন সুবিধা পাবেন।'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('পরে')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('এখন নামান')),
        ],
      ),
    );
    await AppSettings.save('relid', latest);
    if (go == true) {
      try {
        await launchUrl(Uri.parse(apkUrl),
            mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
  }
}
