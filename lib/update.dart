import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'settings.dart';
import 'vocab.dart';

// অ্যাপের ভেতরেই আপডেট: নতুন APK অ্যাপের ভেতরে ডাউনলোড হয়
// (অগ্রগতি দেখায়), তারপর ইনস্টল শুরু হয়। ব্রাউজার পেজে যায় না।
// Android-এর নিয়মে ইনস্টলের সময় একবার অনুমতি চাপ দিতে হয়।
class AppUpdate {
  static const _api =
      'https://api.github.com/repos/alamin589170/k-learn-studio/releases/tags/latest';
  static const _fallbackUrl =
      'https://github.com/alamin589170/k-learn-studio/releases/download/latest/K-Learn-Studio.apk';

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

  // ফোনের ধরন অনুযায়ী ছোট APK বাছাই
  static Future<String> _apkName() async {
    try {
      final abi = await const MethodChannel('klearn/share')
          .invokeMethod<String>('getAbi');
      if (abi != null && abi.contains('armeabi')) {
        return 'K-Learn-Studio-arm32.apk';
      }
      if (abi != null && abi.contains('x86')) {
        return 'K-Learn-Studio-x64.apk';
      }
    } catch (_) {}
    return 'K-Learn-Studio.apk';
  }

  static Future<(String, String)?> _latest() async {
    try {
      final res = await http
          .get(Uri.parse(_api), headers: {'Accept': 'application/vnd.github+json'})
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final assets = (data['assets'] as List?) ?? const [];
      if (assets.isEmpty) return null;
      final name = await _apkName();
      Map<String, dynamic>? a;
      for (final e in assets) {
        final m = e as Map<String, dynamic>;
        if (m['name'] == name) {
          a = m;
          break;
        }
      }
      a ??= assets.first as Map<String, dynamic>;
      final url = (a['browser_download_url'] as String?) ?? _fallbackUrl;
      return ('${a['id']}-${a['updated_at']}', url);
    } catch (_) {
      return null;
    }
  }

  static Future<void> check(BuildContext context,
      {bool manual = false}) async {
    final found = await _latest();
    final latest = found?.$1;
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
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('অ্যাপ হালনাগাদ আছে')));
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
            'আপডেট অ্যাপের ভেতরেই ডাউনলোড হবে। ডাউনলোড শেষ হলে ইনস্টল শুরু হবে।'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('পরে')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('আপডেট করুন')),
        ],
      ),
    );
    if (go == true && context.mounted) {
      await _downloadAndInstall(context, found!.$2, latest);
    }
  }

  static Future<void> _downloadAndInstall(
      BuildContext context, String url, String latestId) async {
    final progress = ValueNotifier<double?>(null);
    var cancelled = false;
    if (!context.mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('আপডেট ডাউনলোড হচ্ছে'),
        content: ValueListenableBuilder<double?>(
          valueListenable: progress,
          builder: (_, v, __) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(value: v),
              const SizedBox(height: 10),
              Text(v == null
                  ? 'শুরু হচ্ছে…'
                  : '${(v * 100).round()}% ডাউনলোড হয়েছে'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              cancelled = true;
              Navigator.pop(ctx);
            },
            child: const Text('বাতিল'),
          ),
        ],
      ),
    );
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/klearn-update.apk');
      final client = http.Client();
      final req = http.Request('GET', Uri.parse(url));
      final res = await client.send(req);
      if (res.statusCode != 200) throw Exception('download failed');
      final total = res.contentLength ?? 0;
      var received = 0;
      final sink = file.openWrite();
      await for (final chunk in res.stream) {
        if (cancelled) break;
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) progress.value = received / total;
      }
      await sink.close();
      client.close();
      if (cancelled) return;
      if (!context.mounted) return;
      Navigator.pop(context);
      if (await file.length() < 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('ডাউনলোড সম্পূর্ণ হয়নি, আবার চেষ্টা করুন')));
        return;
      }
      final r = await const MethodChannel('klearn/share')
          .invokeMethod<String>('installApk', {'path': file.path});
      if (r == 'ok') {
        await AppSettings.save('relid', latestId);
      } else if (r == 'needPermission' && context.mounted) {
        final open = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('একবারের অনুমতি দরকার'),
            content: const Text(
                'Android-এর নিয়মে অ্যাপ ইনস্টলের অনুমতি একবার দিতে হয়। অনুমতি দিলে আবার "আপডেট" চাপলেই ইনস্টল হবে।'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('পরে')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('অনুমতি দিন')),
            ],
          ),
        );
        if (open == true) {
          try {
            await const MethodChannel('klearn/share')
                .invokeMethod('openInstallSettings');
          } catch (_) {}
        }
      }
    } catch (_) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('ডাউনলোড হয়নি, ইন্টারনেট দেখে আবার চেষ্টা করুন')));
      }
    }
  }
}
