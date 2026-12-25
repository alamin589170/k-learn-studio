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
  // প্রতিটি নতুন বিল্ডে এই ট্যাগ বদলাতে হবে, যাতে হাতে ইনস্টল করা
  // সংস্করণ নিজেকেই আবার আপডেট বলে না দেখায়।
  static const _buildTag = 'b222-v2022';
  static DateTime? _lastAutoCheck;
  static const _api =
      'https://api.github.com/repos/alamin589170/k-learn-studio/releases/tags/latest';
  static const _fallbackUrl =
      'https://github.com/alamin589170/k-learn-studio/releases/download/latest/K-Learn-Studio.apk';

  static Future<String?> _storedId() => _stored('relid');

  static Future<String?> _stored(String k) async {
    try {
      final db = await Db.get();
      await db.execute(
          'CREATE TABLE IF NOT EXISTS settings(k TEXT PRIMARY KEY, v TEXT NOT NULL)');
      final rows =
          await db.query('settings', where: 'k = ?', whereArgs: [k]);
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
    if (!manual) {
      final now = DateTime.now();
      if (_lastAutoCheck != null &&
          now.difference(_lastAutoCheck!) < const Duration(minutes: 30)) {
        return;
      }
      _lastAutoCheck = now;
    }
    final found = await _latest();
    final latest = found?.$1;
    if (latest == null) {
      if (manual && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('আপডেট পরীক্ষা করা যায়নি, ইন্টারনেট দেখুন')));
      }
      return;
    }
    final tag = await _stored('buildtag');
    if (tag != _buildTag) {
      await AppSettings.save('buildtag', _buildTag);
      await AppSettings.save('relid', latest);
      if (manual && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('অ্যাপ হালনাগাদ আছে')));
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
    if (!manual) {
      final notified = await _stored('relnotified');
      if (notified == latest) return;
    }
    if (!context.mounted) return;
    await AppSettings.save('relnotified', latest);
    if (context.mounted) {
      var canInstall = true;
      try {
        canInstall = await const MethodChannel('klearn/share')
                .invokeMethod<bool>('canInstall') ??
            true;
      } catch (_) {}
      if (!canInstall && context.mounted) {
        final open = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('ইনস্টলের অনুমতি দিন'),
            content: const Text(
                'আপডেট ইনস্টল করতে Android-এর অনুমতি লাগবে। পরের পেজে K-Learn Studio-র জন্য অনুমতি চালু করে ফিরে আসুন, তারপর আবার "আপডেট" চাপুন।'),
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
        return;
      }
      if (context.mounted) {
        // আপডেট পপ-আপ: নতুন ফিচারের কথা লিখে, আপডেট চাপলেই ডাউনলোড
        final go = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('🎉 নতুন আপডেট এসেছে!'),
            content: const Text(
                'K-Learn Studio-র নতুন সংস্করণ তৈরি। আপডেট করলেই নতুন ফিচারগুলো পেয়ে যাবেন — সংখ্যা, ঘড়ি ও তারিখ, গল্পের লাইন বাই লাইন শব্দার্থ, বইয়ের সুরক্ষা আর নতুন কানেক্টেড অ্যাপস।'),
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
          await _downloadInBackground(context, found!.$2, latest);
        }
      }
    }
  }

  static Future<void> _downloadInBackground(
      BuildContext context, String url, String latestId) async {
    final progress = ValueNotifier<double?>(null);
    var cancelled = false;
    OverlayEntry? entry;
    void removeEntry() {
      entry?.remove();
      entry = null;
    }

    if (context.mounted) {
      entry = OverlayEntry(
        builder: (_) => Positioned(
          left: 16,
          right: 16,
          bottom: 24,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Row(
                children: [
                  Expanded(
                    child: ValueListenableBuilder<double?>(
                      valueListenable: progress,
                      builder: (_, v, __) => Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('আপডেট ডাউনলোড হচ্ছে'),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(value: v),
                          const SizedBox(height: 6),
                          Text(v == null
                              ? 'শুরু হচ্ছে…'
                              : '${(v * 100).round()}% ডাউনলোড হয়েছে'),
                        ],
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      cancelled = true;
                      removeEntry();
                    },
                    child: const Text('বাতিল'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      Overlay.of(context).insert(entry!);
    }
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/klearn-update.apk');
      // আগের ডাউনলোড সম্পূর্ণ থাকলে আবার নামাবেন না, সরাসরি ইনস্টল করুন
      final prevRel = await _stored('dlrelid') ?? '';
      final prevSize = int.tryParse(await _stored('dlsize') ?? '') ?? 0;
      if (prevRel == latestId &&
          prevSize > 1024 * 1024 &&
          await file.exists() &&
          await file.length() == prevSize) {
        removeEntry();
        if (!context.mounted) return;
        final r = await const MethodChannel('klearn/share')
            .invokeMethod<String>('installApk', {'path': file.path});
        if (r == 'ok') {
          await AppSettings.save('relid', latestId);
        } else if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text(
                  'ইনস্টল শুরু হয়নি। সাইড মেনু থেকে আবার "আপডেট" চাপুন')));
        }
        return;
      }
      // ডাউনলোড মাঝপথে কেটে গেলে নিজে থেকে ৩ বার পর্যন্ত আবার চেষ্টা
      var received = 0;
      var total = 0;
      for (var attempt = 0; attempt < 3 && !cancelled; attempt++) {
        final client = http.Client();
        try {
          final req = http.Request('GET', Uri.parse(url));
          final res = await client.send(req).timeout(const Duration(seconds: 30));
          if (res.statusCode != 200) throw Exception('download failed');
          total = res.contentLength ?? 0;
          received = 0;
          progress.value = 0;
          final part = File('${file.path}.part');
          final sink = part.openWrite();
          await for (final chunk in res.stream.timeout(const Duration(seconds: 60))) {
            if (cancelled) break;
            sink.add(chunk);
            received += chunk.length;
            if (total > 0) progress.value = received / total;
          }
          await sink.close();
          if (cancelled) break;
          if (total > 0 && received != total) {
            throw Exception('incomplete $received/$total');
          }
          if (await file.exists()) await file.delete();
          await part.rename(file.path);
          break;
        } catch (e) {
          if (attempt == 2 || cancelled) rethrow;
          await Future.delayed(const Duration(seconds: 3));
        } finally {
          client.close();
        }
      }
      removeEntry();
      if (cancelled) return;
      if (!context.mounted) return;
      final len = await file.length();
      if (len < 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('ডাউনলোড সম্পূর্ণ হয়নি, আবার চেষ্টা করুন')));
        return;
      }
      await AppSettings.save('dlrelid', latestId);
      await AppSettings.save('dlsize', '$len');
      final r = await const MethodChannel('klearn/share')
          .invokeMethod<String>('installApk', {'path': file.path});
      if (r == 'ok') {
        await AppSettings.save('relid', latestId);
      } else if (r != null && r.startsWith('error') && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'ইনস্টল শুরু হয়নি। সাইড মেনু থেকে আবার "আপডেট" চাপুন')));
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
      removeEntry();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('ডাউনলোড হয়নি, ইন্টারনেট দেখে আবার চেষ্টা করুন')));
      }
    }
  }
}
