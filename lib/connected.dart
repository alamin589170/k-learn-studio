import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:url_launcher/url_launcher.dart';
import 'catalog.dart';
import 'style.dart';
import 'ui.dart';
import 'webapp.dart';

// [নাম, ছোট বিবরণ, Play Store প্যাকেজ, ওয়েব ঠিকানা]
const List<List<String>> _starterApps = [
  ['Papago', 'Naver-এর অনুবাদ', 'com.naver.labs.translator', 'https://papago.naver.com'],
  ['Naver Dictionary', 'কোরিয়ান শব্দের অর্থ', 'com.nhn.android.naverdic', 'https://m.dict.naver.com'],
  ['Google Translate', 'বাংলা-কোরিয়ান অনুবাদ', 'com.google.android.apps.translate', 'https://translate.google.com'],
  ['Duolingo', 'গেমের মতো ভাষা শেখা', 'com.duolingo', 'https://www.duolingo.com'],
  ['LingoDeer', 'কোরিয়ান কোর্স', 'com.lingodeer', ''],
  ['Memrise', 'শব্দ মুখস্থ করা', 'com.memrise.android.memrisecompanion', 'https://app.memrise.com'],
  ['HelloTalk', 'ভাষা বিনিময় চ্যাট', 'com.hellotalk', ''],
  ['EPS Books', 'EPS-TOPIK বই', 'com.coderebornx.epsbooks', ''],
  ['YouTube', 'কোরিয়ান শেখার ভিডিও', 'com.google.android.youtube', 'https://www.youtube.com/results?search_query=learn+korean'],
  ['TOPIK অফিসিয়াল', 'পরীক্ষার তথ্য', '', 'https://www.topik.go.kr'],
  ['Talk To Me In Korean', 'কোরিয়ান পাঠ', '', 'https://talktomeinkorean.com'],
  ['TOPIK TEST', 'TOPIK পরীক্ষার অনুশীলন', 'com.Topik.topikbooktest', ''],
  ['UBT EPS-TOPIK', 'EPS-TOPIK UBT অনুশীলন', 'com.bipin.koreanvasa', ''],
  ['EPS-TOPIK Nepali Book', 'EPS-TOPIK বই', 'com.Topik.kiranchhetri.eps_topiknepalibook', ''],
];

class AppItem {
  int? id;
  bool mine;
  String name, sub, pkg, url, icon;
  AppItem(
      {this.id,
      this.mine = false,
      required this.name,
      this.sub = '',
      this.pkg = '',
      this.url = '',
      this.icon = ''});
}

class ConnectedPage extends StatefulWidget {
  const ConnectedPage({super.key});
  @override
  State<ConnectedPage> createState() => _ConnectedPageState();
}

class _ConnectedPageState extends State<ConnectedPage> {
  List<AppItem> apps = [];
  bool loading = true;

  static const List<Color> _cols = [
    Color(0xFFB4532A),
    Color(0xFF2A7F6B),
    Color(0xFF2F6DB5),
    Color(0xFF6A55C8),
    Color(0xFFD0457F),
    Color(0xFF8A6D1F),
  ];

  @override
  void initState() {
    super.initState();
    Catalog.changed.addListener(load);
    load();
  }

  @override
  void dispose() {
    Catalog.changed.removeListener(load);
    super.dispose();
  }

  Future<Database> _db() async {
    final db = await openBookDb();
    await db.execute(
        'CREATE TABLE IF NOT EXISTS my_apps(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, sub TEXT, pkg TEXT, url TEXT)');
    try {
      await db.execute('ALTER TABLE my_apps ADD COLUMN icon TEXT');
    } catch (_) {}
    return db;
  }

  Future<void> load() async {
    final out = <AppItem>[];
    try {
      final db = await _db();
      final shared = await db.query('cat_apps', orderBy: 'id ASC');
      final mine = await db.query('my_apps', orderBy: 'id ASC');
      final seen = <String>{};
      for (final m in shared) {
        final it = AppItem(
          name: '${m['name']}',
          sub: '${m['sub'] ?? ''}',
          pkg: '${m['pkg'] ?? ''}',
          url: '${m['url'] ?? ''}',
          icon: '${m['icon'] ?? ''}',
        );
        seen.add(it.name.toLowerCase());
        out.add(it);
      }
      for (final r in _starterApps) {
        if (seen.contains(r[0].toLowerCase())) continue;
        out.add(AppItem(name: r[0], sub: r[1], pkg: r[2], url: r[3]));
      }
      for (final m in mine) {
        out.add(AppItem(
          id: m['id'] as int,
          mine: true,
          name: '${m['name']}',
          sub: '${m['sub'] ?? ''}',
          pkg: '${m['pkg'] ?? ''}',
          url: '${m['url'] ?? ''}',
          icon: '${m['icon'] ?? ''}',
        ));
      }
    } catch (_) {
      for (final r in _starterApps) {
        out.add(AppItem(name: r[0], sub: r[1], pkg: r[2], url: r[3]));
      }
    }
    if (!mounted) return;
    setState(() {
      apps = out;
      loading = false;
    });
  }

  void toast(String m) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> go(String url) async {
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && mounted) toast('খোলা যায়নি');
  }

  String playUrl(String pkg) =>
      'https://play.google.com/store/apps/details?id=$pkg';

  void runInside(AppItem a) {
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => WebAppPage(title: a.name, url: a.url)),
    );
  }

  void openApp(AppItem a) {
    if (a.pkg.isEmpty && a.url.isNotEmpty) {
      runInside(a);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  icon(a, 0, 52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.name,
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.bold)),
                        if (a.sub.isNotEmpty)
                          Text(a.sub,
                              style: TextStyle(color: softText(context))),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (a.url.isNotEmpty)
                FilledButton.icon(
                  icon: const Icon(Icons.play_circle_fill),
                  label: const Text('এই অ্যাপের ভেতরেই চালান (ইনস্টল লাগবে না)'),
                  onPressed: () {
                    Navigator.pop(c);
                    runInside(a);
                  },
                ),
              if (a.pkg.isNotEmpty) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.shop),
                  label: const Text('Play Store থেকে ইনস্টল / খুলুন'),
                  onPressed: () {
                    Navigator.pop(c);
                    go(playUrl(a.pkg));
                  },
                ),
              ],
              if (a.mine) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.edit),
                      label: const Text('সম্পাদনা'),
                      onPressed: () {
                        Navigator.pop(c);
                        edit(a);
                      },
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('মুছুন'),
                      onPressed: () {
                        Navigator.pop(c);
                        remove(a);
                      },
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> remove(AppItem a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('তালিকা থেকে সরাবেন?'),
        content: Text(a.name),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('না')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('সরান')),
        ],
      ),
    );
    if (ok != true) return;
    final db = await _db();
    await db.delete('my_apps', where: 'id = ?', whereArgs: [a.id]);
    load();
  }

  Future<void> edit([AppItem? a]) async {
    final name = TextEditingController(text: a?.name ?? '');
    final sub = TextEditingController(text: a?.sub ?? '');
    final link = TextEditingController(
        text: a == null ? '' : (a.pkg.isEmpty ? '' : playUrl(a.pkg)));
    final web = TextEditingController(text: a?.url ?? '');
    var logo = a?.icon ?? '';
    final oldLogo = logo;
    Widget f(TextEditingController c, String label, {String? hint}) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: TextField(
            controller: c,
            decoration: InputDecoration(
                labelText: label,
                hintText: hint,
                border: const OutlineInputBorder()),
          ),
        );
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, setSt) => AlertDialog(
        title: Text(a == null ? 'নতুন অ্যাপ' : 'অ্যাপ সম্পাদনা'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  icon(AppItem(name: name.text.isEmpty ? '?' : name.text, icon: logo), 0, 56),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      children: [
                        ActionChip(
                          avatar: const Icon(Icons.photo_library, size: 18),
                          label: Text(logo.isEmpty ? 'লোগো বাছুন' : 'লোগো বদলান'),
                          onPressed: () async {
                            final p = await _pickLogo();
                            if (p != null) setSt(() => logo = p);
                          },
                        ),
                        if (logo.isNotEmpty)
                          ActionChip(
                            avatar: const Icon(Icons.delete_outline, size: 18),
                            label: const Text('সরান'),
                            onPressed: () => setSt(() => logo = ''),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              f(name, 'অ্যাপের নাম *'),
              f(link, 'Play Store লিংক বা প্যাকেজ',
                  hint: 'https://play.google.com/store/apps/details?id=...'),
              f(web, 'ওয়েব ঠিকানা (থাকলে)'),
              f(sub, 'ছোট বিবরণ'),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('সংরক্ষণ')),
        ],
      )),
    );
    if (ok != true) {
      if (logo != oldLogo && logo.startsWith('/')) _delFile(logo);
      return;
    }
    if (oldLogo != logo && oldLogo.startsWith('/')) _delFile(oldLogo);
    final n = name.text.trim();
    var pkg = link.text.trim();
    final m = RegExp(r'[?&]id=([A-Za-z0-9._]+)').firstMatch(pkg);
    if (m != null) pkg = m.group(1)!;
    var w = web.text.trim();
    if (w.isNotEmpty && !w.startsWith('http')) w = 'https://$w';
    if (n.isEmpty || (pkg.isEmpty && w.isEmpty)) {
      toast('নাম এবং Play Store লিংক বা ওয়েব ঠিকানা দিতে হবে');
      return;
    }
    final db = await _db();
    final vals = {
      'name': n,
      'sub': sub.text.trim(),
      'pkg': pkg,
      'url': w,
      'icon': logo,
    };
    if (a == null) {
      await db.insert('my_apps', vals);
    } else {
      await db.update('my_apps', vals, where: 'id = ?', whereArgs: [a.id]);
    }
    load();
  }

  Future<String?> _pickLogo() async {
    try {
      final x = await ImagePicker()
          .pickImage(source: ImageSource.gallery, maxWidth: 400, imageQuality: 90);
      if (x == null) return null;
      final base = await getApplicationDocumentsDirectory();
      final d = Directory('${base.path}/logos');
      if (!await d.exists()) await d.create(recursive: true);
      final f = File('${d.path}/${DateTime.now().millisecondsSinceEpoch}.jpg');
      await File(x.path).copy(f.path);
      return f.path;
    } catch (_) {
      return null;
    }
  }

  void _delFile(String p) {
    try {
      final f = File(p);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  // ব্যবহারকারীর দেওয়া আসল লোগো (assets-এ .b64)
  static const _bundledLogos = {
    'com.Topik.topikbooktest': 'assets/topik-test.jpg.b64',
    'com.bipin.koreanvasa': 'assets/ubt-eps-topik.jpg.b64',
    'com.Topik.kiranchhetri.eps_topiknepalibook':
        'assets/eps-topik-nepali-book.jpg.b64',
  };

  Widget icon(AppItem a, int i, [double size = 60]) {
    final fallback = GenLogo(name: a.name, hint: a.sub, size: size);
    final bundled = _bundledLogos[a.pkg];
    if (bundled != null && !a.icon.startsWith('/')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.3),
        child: FutureBuilder<String>(
          future: rootBundle.loadString(bundled),
          builder: (c, s) => s.hasData
              ? Image.memory(
                  base64Decode(s.data!.replaceAll(RegExp(r'\s'), '')),
                  width: size,
                  height: size,
                  cacheWidth: (size * 3).round(),
                  fit: BoxFit.cover,
                  errorBuilder: (c2, e, st) => fallback)
              : fallback,
        ),
      );
    }
    if (a.icon.startsWith('/')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.3),
        child: Image.file(File(a.icon),
            width: size,
            height: size,
            cacheWidth: (size * 3).round(),
            fit: BoxFit.cover,
            errorBuilder: (c, e, s) => fallback),
      );
    }
    if (a.icon.isEmpty) {
      if (a.mine && a.url.startsWith('http')) {
        final host = Uri.tryParse(a.url)?.host ?? '';
        if (host.isNotEmpty) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(size * 0.3),
            child: Image.network(
                'https://t3.gstatic.com/faviconV2?client=SOCIAL&type=FAVICON&url=https://$host&size=128',
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (c, e, s) => fallback),
          );
        }
      }
      return fallback;
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.3),
      child: Image.network(a.icon,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (c, e, s) => fallback),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('কানেক্টেড অ্যাপস')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => edit(),
        child: const Icon(Icons.add),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 90),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Text(
                      'কোরিয়ান শেখার সহায়ক অ্যাপ। যেগুলোর ওয়েব সংস্করণ আছে সেগুলো এই অ্যাপের ভেতরেই চলে, ইনস্টল লাগে না। অন্যগুলো Play Store থেকে ইনস্টল করা যাবে।',
                      style: TextStyle(fontSize: 13, color: softText(context))),
                ),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  crossAxisCount: 3,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.85,
                  children: [
                    for (var i = 0; i < apps.length; i++)
                      GestureDetector(
                        onTap: () => openApp(apps[i]),
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: cardDeco(context, 26),
                              child: icon(apps[i], i, 62),
                            ),
                            const SizedBox(height: 6),
                            Text(apps[i].name,
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}
