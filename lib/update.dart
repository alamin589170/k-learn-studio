import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'settings.dart';
import 'vocab.dart';

// অ্যাপের ভেতরেই অটোমেটিক আপডেট:
// - অ্যাপ খুললেই নতুন সংস্করণ থাকলে পপ-আপ আসে।
//   "আপডেট করুন" চাপলে ডাউনলোড হয়ে ইনস্টল শুরু হয়,
//   "পরে" চাপলে ওইবারের মতো বন্ধ থাকে, পরেরবার অ্যাপ
//   খুললে আবার পপ-আপ আসে (একবার দেখিয়ে চিরতরে লুকায় না)।
// - ডাউনলোড মাঝপথে কেটে গেলে যেখান থেকে কেটেছে সেখান
//   থেকেই আবার নামে (Range resume), শুরু থেকে নয়।
//   অ্যাপ বন্ধ করে আবার খুললেও অসম্পূর্ণ অংশ থেকে এগোয়।
// - পুরো ফাইল নেমেছে যাচাই (সঠিক সাইজ) না হলে ইনস্টল হয় না,
//   তাই অসম্পূর্ণ ফাইলে "not installed" আসে না।
// Android-এর নিয়মে ইনস্টলের সময় একবার অনুমতি চাপ দিতে হয়।
class AppUpdate {
  // প্রতিটি নতুন বিল্ডে এই ট্যাগ বদলাতে হবে, যাতে হাতে ইনস্টল করা
  // সংস্করণ নিজেকেই আবার আপডেট বলে না দেখায়।
  // ⚠️ প্রতিটি রিলিজে বদলাতে হবে। আগের মান 'b224-v2024'
  // v2.0.26 (build 226) পর্যন্ত বদলানো হয়নি — তাতে পুরনো
  // বিল্ডের ব্যবহারকারী নতুন asset পেলেও পপ-আপের হিসাব
  // এলোমেলো হতে পারে।
  static const _buildTag = 'b227-v2027';
  static DateTime? _lastAutoCheck;
  static bool _busy = false;
  // এইবার অ্যাপ খোলা অবস্থায় "পরে" চাপা বা ইনস্টল শুরু করা
  // সংস্করণের জন্য বারবার পপ-আপ নয়; পরেরবার খুললে আবার আসবে।
  static String? _snoozedId;
  static const _api =
      'https://api.github.com/repos/alamin589170/k-learn-studio/releases/tags/latest';
  static const _fallbackUrl =
      'https://github.com/alamin589170/k-learn-studio/releases/download/latest/K-Learn-Studio.apk';
  // সার্ভার-নিয়ন্ত্রণ: data/version.json-এ
  // {"version":1,"updatePopup":false,"offeredVersion":"2.0.18"}
  // থাকলে অটো পপ-আপ আসবে না, আর offeredVersion বর্তমান
  // সংস্করণের সমান/পুরনো হলে ডাউনগ্রেডের পপ-আপও আসবে না।
  // নোট: এই কোড যে বিল্ডে নেই (যেমন ইতিমধ্যে ইনস্টল করা
  // v2.0.18), সেখানে সার্ভার বদলে পপ-আপ বন্ধ করা যাবে না —
  // ওই বিল্ড শুধু release asset-এর id বদল দেখে পপ-আপ দেয়।
  static const _controlUrl =
      'https://raw.githubusercontent.com/alamin589170/k-learn-studio/main/data/version.json';

  static List<int> _verParts(String v) => v
      .split('.')
      .map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
      .toList();

  static bool _verLe(String a, String b) {
    final pa = _verParts(a), pb = _verParts(b);
    for (var i = 0; i < 3; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x < y;
    }
    return true;
  }

  // true = পপ-আপ দেখানো যাবে। সার্ভার পড়া না গেলে আগের
  // আচরণই থাকবে (পপ-আপ চলবে), যাতে ভুলে আপডেট আটকে না যায়।
  static Future<bool> _popupAllowed() async {
    try {
      final res = await http
          .get(Uri.parse(_controlUrl))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return true;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['updatePopup'] == false) return false;
      final offered = '${data['offeredVersion'] ?? ''}'.trim();
      if (offered.isNotEmpty) {
        final info = await PackageInfo.fromPlatform();
        if (_verLe(offered, info.version)) return false;
      }
      return true;
    } catch (_) {
      return true;
    }
  }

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

  // (পরিচয়, ডাউনলোড লিংক, সঠিক সাইজ বাইটে)
  static Future<(String, String, int)?> _latest() async {
    try {
      final res = await http
          .get(Uri.parse(_api),
              headers: {'Accept': 'application/vnd.github+json'})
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
      final size = (a['size'] as num?)?.toInt() ?? 0;
      return ('${a['id']}-${a['updated_at']}', url, size);
    } catch (_) {
      return null;
    }
  }

  static Future<void> check(BuildContext context,
      {bool manual = false}) async {
    if (_busy) return;
    if (!manual) {
      final now = DateTime.now();
      if (_lastAutoCheck != null &&
          now.difference(_lastAutoCheck!) < const Duration(minutes: 10)) {
        return;
      }
    }
    _busy = true;
    try {
      if (!manual && !await _popupAllowed()) {
        _lastAutoCheck = DateTime.now();
        return;
      }
      final found = await _latest();
      if (found == null) {
        // ইন্টারনেট না থাকলে সময়টা ধরে রাখা হয় না,
        // অ্যাপে ফিরলেই আবার পরীক্ষা হবে।
        if (manual && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('আপডেট পরীক্ষা করা যায়নি, ইন্টারনেট দেখুন')));
        }
        return;
      }
      _lastAutoCheck = DateTime.now();
      final latest = found.$1;
      final tag = await _stored('buildtag');
      if (tag != _buildTag) {
        // নতুন সংস্করণ ইনস্টল হয়ে গেছে: বর্তমানটাই সর্বশেষ ধরে নাও।
        await AppSettings.save('buildtag', _buildTag);
        await AppSettings.save('relid', latest);
        if (manual && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('অ্যাপ হালনাগাদ আছে')));
        }
        return;
      }
      final stored = await _stored('relid');
      if (stored == null || stored == latest) {
        if (stored == null) await AppSettings.save('relid', latest);
        if (manual && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('অ্যাপ হালনাগাদ আছে, নতুন আপডেট নেই')));
        }
        return;
      }
      // নতুন আপডেট আছে। এইবার "পরে" চেপে থাকলে এখন আর নয়,
      // কিন্তু পরেরবার অ্যাপ খুললে পপ-আপ আবার আসবে।
      if (!manual && _snoozedId == latest) return;
      if (!context.mounted) return;
      final sizeMb =
          found.$3 > 0 ? (found.$3 / 1048576).toStringAsFixed(0) : '';
      final go = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('🎉 নতুন আপডেট এসেছে!'),
          content: Text(
              'K-Learn Studio-র নতুন সংস্করণ তৈরি${sizeMb.isEmpty ? '' : ' (প্রায় $sizeMb MB)'}। "আপডেট করুন" চাপলেই ডাউনলোড হয়ে ইনস্টল হবে। এখন না চাইলে "পরে" চাপুন, পরেরবার অ্যাপ খুললে আবার জানানো হবে।'),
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
      if (go != true) {
        _snoozedId = latest;
        return;
      }
      if (context.mounted) {
        await _downloadAndInstall(context, found.$2, latest, found.$3);
      }
    } finally {
      _busy = false;
    }
  }

  static Future<void> _downloadAndInstall(BuildContext context, String url,
      String latestId, int expectedSize) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/klearn-update.apk');
    final part = File('${file.path}.part');

    // আগের ডাউনলোড সম্পূর্ণ ও সঠিক সাইজের থাকলে সরাসরি ইনস্টল।
    final prevRel = await _stored('dlrelid') ?? '';
    if (prevRel == latestId &&
        await file.exists() &&
        (expectedSize <= 0
            ? await file.length() > 1024 * 1024
            : await file.length() == expectedSize)) {
      if (context.mounted) await _install(context, file, latestId);
      return;
    }

    final progress = ValueNotifier<double?>(null);
    final status = ValueNotifier<String>('শুরু হচ্ছে…');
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
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('আপডেট ডাউনলোড হচ্ছে'),
                        const SizedBox(height: 8),
                        ValueListenableBuilder<double?>(
                          valueListenable: progress,
                          builder: (_, v, __) =>
                              LinearProgressIndicator(value: v),
                        ),
                        const SizedBox(height: 6),
                        ValueListenableBuilder<String>(
                          valueListenable: status,
                          builder: (_, v, __) => Text(v),
                        ),
                      ],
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
      // অন্য সংস্করণের অসম্পূর্ণ অংশ থাকলে মুছে ফেলো।
      final partRel = await _stored('dlpartrel') ?? '';
      if (partRel != latestId && await part.exists()) {
        await part.delete();
      }
      await AppSettings.save('dlpartrel', latestId);

      var total = expectedSize;
      // কেটে গেলে যেখান থেকে কেটেছে সেখান থেকে আবার, মোট ১০ বার।
      for (var attempt = 0; attempt < 10 && !cancelled; attempt++) {
        var have = await part.exists() ? await part.length() : 0;
        if (total > 0 && have > total) {
          await part.delete();
          have = 0;
        }
        if (total > 0 && have == total) break;
        final client = http.Client();
        try {
          final req = http.Request('GET', Uri.parse(url));
          if (have > 0) req.headers['Range'] = 'bytes=$have-';
          final res =
              await client.send(req).timeout(const Duration(seconds: 30));
          if (res.statusCode == 416) {
            // অংশটা আর মিলছে না, শুরু থেকে নামাও।
            if (await part.exists()) await part.delete();
            continue;
          }
          if (res.statusCode != 200 && res.statusCode != 206) {
            throw Exception('download ${res.statusCode}');
          }
          final resumed = have > 0 && res.statusCode == 206;
          if (!resumed) have = 0;
          // মোট সাইজ: Content-Range বা Content-Length থেকে।
          final range = res.headers['content-range'];
          if (range != null && range.contains('/')) {
            total = int.tryParse(range.split('/').last.trim()) ?? total;
          } else if (res.contentLength != null) {
            total = have + res.contentLength!;
          }
          final sink =
              part.openWrite(mode: resumed ? FileMode.append : FileMode.write);
          var received = have;
          try {
            await for (final chunk
                in res.stream.timeout(const Duration(seconds: 60))) {
              if (cancelled) break;
              sink.add(chunk);
              received += chunk.length;
              if (total > 0) {
                progress.value = received / total;
                status.value =
                    '${(received / total * 100).round()}% • ${(received / 1048576).toStringAsFixed(1)} / ${(total / 1048576).toStringAsFixed(1)} MB';
              } else {
                status.value =
                    '${(received / 1048576).toStringAsFixed(1)} MB ডাউনলোড হয়েছে';
              }
            }
          } finally {
            await sink.close();
          }
          if (cancelled) break;
          if (total > 0 && received < total) {
            throw Exception('incomplete $received/$total');
          }
          break;
        } catch (_) {
          if (attempt == 9 || cancelled) rethrow;
          status.value = 'সংযোগ কেটে গেছে, আবার চেষ্টা হচ্ছে…';
          await Future.delayed(Duration(seconds: 2 + attempt * 2));
        } finally {
          client.close();
        }
      }
      removeEntry();
      if (cancelled) {
        // অসম্পূর্ণ অংশ রাখা থাকে, পরে আবার চাপলেই সেখান থেকে নামবে।
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text(
                  'ডাউনলোড বাতিল হয়েছে। আবার "আপডেট" চাপলে যেখান থেকে কেটেছে সেখান থেকে নামবে')));
        }
        return;
      }
      final len = await part.exists() ? await part.length() : 0;
      if (len < 1024 * 1024 || (expectedSize > 0 && len != expectedSize)) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text(
                  'ডাউনলোড সম্পূর্ণ হয়নি। আবার "আপডেট" চাপুন, বাকিটুকু নামবে')));
        }
        return;
      }
      if (await file.exists()) await file.delete();
      await part.rename(file.path);
      await AppSettings.save('dlrelid', latestId);
      await AppSettings.save('dlsize', '$len');
      if (context.mounted) await _install(context, file, latestId);
    } catch (_) {
      removeEntry();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'ডাউনলোড হয়নি, ইন্টারনেট দেখে আবার "আপডেট" চাপুন। নামা অংশটুকু থেকে আবার শুরু হবে')));
      }
    }
  }

  static Future<void> _install(
      BuildContext context, File file, String latestId) async {
    String? r;
    try {
      r = await const MethodChannel('klearn/share')
          .invokeMethod<String>('installApk', {'path': file.path});
    } catch (_) {
      r = 'error';
    }
    if (r == 'ok') {
      // ইনস্টলার খুলেছে। relid এখনই বদলানো হয় না: ইনস্টল বাতিল
      // করলে পরেরবার অ্যাপ খুললে পপ-আপ আবার আসবে। ইনস্টল হয়ে
      // গেলে নতুন বিল্ডের ট্যাগ দেখে নিজে থেকেই ঠিক হয়ে যাবে।
      _snoozedId = latestId;
      return;
    }
    if (r == 'needPermission') {
      if (!context.mounted) return;
      final open = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('একবারের অনুমতি দরকার'),
          content: const Text(
              'Android-এর নিয়মে অ্যাপ ইনস্টলের অনুমতি একবার দিতে হয়। অনুমতি দিয়ে ফিরে এলেই আপডেটের পপ-আপ আবার আসবে, "আপডেট করুন" চাপলেই ইনস্টল হবে (ডাউনলোড আবার লাগবে না)।'),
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
      } else {
        _snoozedId = latestId;
      }
      return;
    }
    // ইনস্টল শুরুই হয়নি: ফাইলটা নষ্ট ধরে মুছে দাও,
    // পরেরবার পুরোটা নতুন করে নামবে।
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
    await AppSettings.save('dlrelid', '');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'ইনস্টল শুরু হয়নি। সাইড মেনু থেকে আবার "আপডেট" চাপুন')));
    }
  }
}
