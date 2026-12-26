import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'about.dart';
import 'devsync.dart';
import 'notices.dart';
import 'resume.dart';
import 'style.dart';
import 'theme_remote.dart';
import 'vocab.dart';

class AppSettings {
  static final ValueNotifier<int> preset = ValueNotifier(kGlassNightPreset);
  static int lastDark = kDefaultDark;
  static int lastLight = kDefaultLight;
  static final ValueNotifier<int> accent = ValueNotifier(0);
  static final ValueNotifier<double> warm = ValueNotifier(0.0);
  static final ValueNotifier<double> dim = ValueNotifier(0.0);
  static final ValueNotifier<double> textScale = ValueNotifier(1.0);
  static final ValueNotifier<double> speech = ValueNotifier(0.4);
  static final ValueNotifier<bool> animate = ValueNotifier(true);
  static final ValueNotifier<int> animSecs = ValueNotifier(14);
  // ফ্ল্যাশকার্ডের রঙ: 0 সাদা, 1 ক্রিম, 2 ডার্ক, 3 বেগুনি
  static final ValueNotifier<int> cardStyle = ValueNotifier(0);
  // ফ্ল্যাশকার্ডের স্বচ্ছতা (0.3–1.0) ও ছবির ব্লার (0–20)
  static final ValueNotifier<double> cardOpacity = ValueNotifier(1.0);
  static final ValueNotifier<double> cardBlur = ValueNotifier(0.0);
  // নিজের ডার্ক ওয়ালপেপার ছবির পথ (খালি মানে থিমের গ্রেডিয়েন্ট)
  static final ValueNotifier<String> bgImage = ValueNotifier('');
  // ভাসমান অনুবাদক বোতামের জায়গা (স্ক্রিনের অনুপাতে)
  static final ValueNotifier<double> fabX = ValueNotifier(0.86);
  static final ValueNotifier<double> fabY = ValueNotifier(0.72);

  // 0 মানে থিমের নিজস্ব রঙ
  static const List<int> accents = [
    0xFF4DA3FF,
    0xFFB79CFF,
    0xFF34E0C4,
    0xFFFF7EB8,
    0xFFFFB066,
    0xFF52E8A0,
  ];
  static const List<int> speeds = [24, 14, 7];

  static Future<void> _ensure() async {
    final db = await Db.get();
    await db.execute(
        'CREATE TABLE IF NOT EXISTS settings(k TEXT PRIMARY KEY, v TEXT NOT NULL)');
  }

  // প্রথম স্ক্রিনের আগে লোড শেষ হয়েছে কিনা (ঝলক ঠেকাতে)
  static bool loaded = false;

  static Future<void> load() async {
    await _ensure();
    final db = await Db.get();
    // বড় JSON cache row বাদ — নইলে CursorWindow সীমায় পুরো load আটকে যায়
    final rows = await db.query('settings',
        where: "k NOT IN ('storiesjson', 'storylocal')");
    final m = <String, String>{};
    for (final r in rows) {
      m[r['k'] as String] = r['v'] as String;
    }
    // নিজের যোগ করা থিম আগে তালিকায় বসে, তারপর সেভ করা থিম নম্বর ধরা হয়
    _loadCustomThemes(m['customthemes']);
    // নিজের বেছে নেওয়া থিম সেভ থাকলে সেটাই বদলাবে না; না থাকলে
    // (নতুন/ডিফল্ট) Glass Night, কোনো ওয়ালপেপার নয়।
    // কার্টুন থিম তালিকায় নেই (v2.0.11-এ সরানো, যাচাই করা)।
    // পুরনো preset3-তে কার্টুন (17–25) থাকলে Glass Night।
    final p4 = int.tryParse(m['preset4'] ?? '');
    if (p4 != null && p4 >= 0 && p4 < kPresets.length) {
      preset.value = p4;
    } else {
      final p = int.tryParse(m['preset3'] ?? '');
      preset.value = (p == null || p < 0 || p >= 17)
          ? kGlassNightPreset
          : p;
    }
    if (kPresets[preset.value].dark) {
      lastDark = preset.value;
    } else {
      lastLight = preset.value;
    }
    if (presetDeleted(preset.value)) preset.value = safeFallbackPreset();
    accent.value = int.tryParse(m['accent'] ?? '') ?? 0;
    warm.value = double.tryParse(m['warm'] ?? '') ?? 0.0;
    dim.value = double.tryParse(m['dim'] ?? '') ?? 0.0;
    textScale.value = double.tryParse(m['scale'] ?? '') ?? 1.0;
    speech.value = double.tryParse(m['speech'] ?? '') ?? 0.4;
    animate.value = (m['anim'] ?? '1') == '1';
    final s = int.tryParse(m['animsecs'] ?? '') ?? 14;
    animSecs.value = speeds.contains(s) ? s : 14;
    final cs = int.tryParse(m['cardstyle'] ?? '') ?? 0;
    cardStyle.value = (cs >= 0 && cs <= 11) ? cs : 0;
    cardOpacity.value =
        (double.tryParse(m['cardop'] ?? '') ?? 1.0).clamp(0.3, 1.0);
    cardBlur.value =
        (double.tryParse(m['cardblur'] ?? '') ?? 0.0).clamp(0.0, 24.0);
    bgImage.value = m['bgimg'] ?? '';
    fabX.value = double.tryParse(m['fabx'] ?? '') ?? 0.86;
    fabY.value = double.tryParse(m['faby'] ?? '') ?? 0.72;
    fbOldStyle.value = (m['fbold'] ?? '0') == '1';
    // ইন্টারফেস তিনটি: 0 প্রিমিয়াম, 1 ক্লাসিক, 2 স্মার্ট গ্রিড।
    // আলাদা Classic/Premium টগল বাটন নেই (মালিকের নির্দেশ 2026-12-26)।
    final ui = int.tryParse(m['uistyle'] ?? '');
    interfaceStyle.value = (ui != null && ui >= 0 && ui <= 2)
        ? ui
        : ((m['premiumui'] ?? '0') == '1' ? 0 : 1);
    premiumInterface.value = interfaceStyle.value == 0;
    premiumIcons.value = (m['premiumicons'] ?? '1') == '1';
    final istyle = int.tryParse(m['iconstyle'] ?? '');
    // শুধু প্রিমিয়াম (0) ও ক্লাসিক (4); পুরনো নমুনা স্টাইল প্রিমিয়ামে যাবে
    iconStyle.value = istyle == 4 || !premiumIcons.value ? 4 : 0;
    loaded = true;
  }

  static Future<void> save(String k, String v) async {
    await _ensure();
    final db = await Db.get();
    await db.rawInsert(
        'INSERT OR REPLACE INTO settings(k, v) VALUES(?,?)', [k, v]);
  }

  static Future<String?> get(String k) async {
    try {
      await _ensure();
      final db = await Db.get();
      final r = await db.query('settings', where: 'k = ?', whereArgs: [k]);
      return r.isEmpty ? null : '${r.first['v']}';
    } catch (_) {
      return null;
    }
  }

  // ফেসবুক বক্সের স্টাইল পতাকা (কার্ড স্টাইলই এখন দেখানো হয়)
  static final ValueNotifier<bool> fbOldStyle = ValueNotifier(false);

  // মূল ইন্টারফেসের প্রিমিয়াম আইকন বাটন (optional; off = ক্লাসিক স্টাইল)
  static final ValueNotifier<bool> premiumIcons = ValueNotifier(true);

  static Future<void> setPremiumIcons(bool on) async {
    premiumIcons.value = on;
    await save('premiumicons', on ? '1' : '0');
  }

  // আইকন স্টাইল থিম থেকে আলাদা: শুধু 0 প্রিমিয়াম ও 4 ক্লাসিক।
  // থিম বদলালেও আইকন থাকে।
  static final ValueNotifier<int> iconStyle = ValueNotifier(0);

  static Future<void> setIconStyle(int s) async {
    iconStyle.value = s;
    await save('iconstyle', '$s');
    await setPremiumIcons(s != 4);
  }

  // থিম রিমুভ: ডিফল্ট (Glass Night) থিমে ফেরা, ওয়ালপেপার/অ্যাকসেন্ট সরানো
  static Future<void> removeTheme() async {
    bgImage.value = '';
    await save('bgimg', '');
    await setAccent(0);
    await setPreset(safeFallbackPreset());
  }

  // ইন্টারফেস ডিজাইন তিনটি: 0 প্রিমিয়াম (Premium Vision Glass),
  // 1 ক্লাসিক (বিদ্যমান), 2 স্মার্ট গ্রিড (দুই কলামের গ্রিড)।
  // ডিফল্ট ক্লাসিক; পছন্দ সেভ থাকে, রিস্টার্টেও থাকে।
  static final ValueNotifier<int> interfaceStyle = ValueNotifier(1);

  // পুরনো কোডের জন্য: শুধু প্রিমিয়াম ইন্টারফেসে true
  static final ValueNotifier<bool> premiumInterface = ValueNotifier(false);

  static Future<void> setInterfaceStyle(int style) async {
    interfaceStyle.value = style.clamp(0, 2);
    premiumInterface.value = interfaceStyle.value == 0;
    await save('uistyle', '${interfaceStyle.value}');
    await save('premiumui', premiumInterface.value ? '1' : '0');
  }

  // ---------- নিজের থিম ম্যানুয়ালি যোগ করা ----------
  // যোগ করা থিম ফোনেই সেভ থাকে, তালিকার শেষে বসে; সার্ভারের থিম
  // বদলালেও এগুলো মুছে যায় না।
  static final List<Map<String, Object>> _customThemes = [];

  static Preset _customPreset(Map<String, Object> t) {
    final dark = t['dark'] == true;
    final bg1 = Color(t['bg1'] as int);
    final bg2 = Color(t['bg2'] as int);
    final primary = Color(t['primary'] as int);
    return Preset(
      '${t['name']}',
      dark,
      bg1,
      bg2,
      dark ? const Color(0x1FFFFFFF) : const Color(0xA8FFFFFF),
      primary,
      bg2,
      primary,
      dark ? Colors.white : const Color(0xFF1E2440),
      dark ? const Color(0xFFC7C9E8) : const Color(0xFF5B6478),
      dark ? bg1 : Colors.white,
    );
  }

  static void _loadCustomThemes(String? raw) {
    if (raw == null || raw.isEmpty || _customThemes.isNotEmpty) return;
    try {
      final list = jsonDecode(raw);
      if (list is! List) return;
      for (final e in list) {
        if (e is! Map) continue;
        final t = <String, Object>{
          'name': '${e['name'] ?? 'নিজের থিম'}',
          'dark': e['dark'] == true,
          'bg1': (e['bg1'] as num?)?.toInt() ?? 0xFF0B0B12,
          'bg2': (e['bg2'] as num?)?.toInt() ?? 0xFF23233A,
          'primary': (e['primary'] as num?)?.toInt() ?? 0xFFF0ABFC,
        };
        _customThemes.add(t);
        kPresets.add(_customPreset(t));
      }
    } catch (_) {}
  }

  // নতুন থিম যোগ করে সঙ্গে সঙ্গে চালু করে দেয়; থিমের নম্বর ফেরত দেয়
  static Future<int> addCustomTheme({
    required String name,
    required bool dark,
    required int bg1,
    required int bg2,
    required int primary,
  }) async {
    final t = <String, Object>{
      'name': name.trim().isEmpty ? 'নিজের থিম' : name.trim(),
      'dark': dark,
      'bg1': bg1,
      'bg2': bg2,
      'primary': primary,
    };
    _customThemes.add(t);
    kPresets.add(_customPreset(t));
    await save('customthemes', jsonEncode(_customThemes));
    ThemeRemote.rev.value++;
    final i = kPresets.length - 1;
    await setPreset(i);
    return i;
  }

  static Future<void> setFbOldStyle(bool old) async {
    fbOldStyle.value = old;
    await save('fbold', old ? '1' : '0');
  }

  static Future<void> setPreset(int i) async {
    if (i < 0 || i >= kPresets.length) return;
    preset.value = i;
    if (kPresets[i].dark) {
      lastDark = i;
    } else {
      lastLight = i;
    }
    await save('preset4', '$i');
    // আইকন স্টাইল আলাদা: প্রিমিয়াম/ক্লাসিক যেটা বেছে নেওয়া আছে থাকবে।
  }

  // সূর্য/চাঁদ বাটন: রাত হলে দিনের থিমে, দিন হলে রাতের থিমে
  static Future<void> toggleDayNight(bool nowDark) =>
      setPreset(nowDark ? lastLight : lastDark);

  static Future<void> setAccent(int c) async {
    accent.value = c;
    await save('accent', '$c');
  }

  static Future<void> setWarm(double v) async {
    warm.value = v;
    await save('warm', '$v');
  }

  static Future<void> setDim(double v) async {
    dim.value = v;
    await save('dim', '$v');
  }

  static Future<void> setScale(double s) async {
    textScale.value = s;
    await save('scale', '$s');
  }

  static Future<void> setSpeech(double v) async {
    speech.value = v;
    await save('speech', '$v');
  }

  static Future<void> setAnimate(bool v) async {
    animate.value = v;
    await save('anim', v ? '1' : '0');
  }

  static Future<void> setAnimSecs(int v) async {
    animSecs.value = v;
    await save('animsecs', '$v');
  }
}

// সেটিংস পেজ: প্রেসক্রিপশন অ্যাপের ৫ সেকেন্ড বাটনের সেটিংসের মতো
// ওপরে গোল আইকন মেনু (৪ কলাম), চাপ দিলে ওই অংশ নিচে খোলে।
// ব্যাকগ্রাউন্ড ও রঙ এই অ্যাপের চলমান থিমেরই — শুধু ডিজাইন ওইরকম।
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  // কোন অংশ খোলা: 0 আইকন ও ওয়ালপেপার (সবার ওপরে), 1 ইন্টারফেস,
  // 2 থিম, 3 রঙ ও আরাম, 4 পড়া ও উচ্চারণ, 5 অ্যাপ, 6 ডেভেলপার
  int _open = 0;
  final GlobalKey _sectionKey = GlobalKey();

  void _openSection(int i) {
    setState(() => _open = _open == i ? -1 : i);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _sectionKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,
            alignment: 0.02);
      }
    });
  }

  // গোল আইকন মেনুর একেকটি বাটন: গোল গ্রেডিয়েন্ট ব্যাজ + নিচে নাম
  Widget _tile(int i, IconData icon, String label, Color color) {
    final p = palOf(context);
    final sel = _open == i;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _openSection(i),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(Colors.white.withOpacity(0.28), color),
                    Color.alphaBlend(Colors.black.withOpacity(0.30), color),
                  ],
                ),
                border: Border.all(
                    color: sel ? p.primary : Colors.white.withOpacity(0.35),
                    width: sel ? 3 : 1.2),
                boxShadow: [
                  BoxShadow(
                      color: color.withOpacity(sel ? 0.60 : 0.35),
                      blurRadius: sel ? 12 : 7,
                      offset: const Offset(0, 4)),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 26),
            ),
            const SizedBox(height: 5),
            Text(label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11.5,
                    height: 1.15,
                    fontWeight: sel ? FontWeight.w800 : FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _tileGrid() {
    const tiles = <(IconData, String, Color)>[
      (Icons.grid_view_rounded, 'আইকন ও ওয়ালপেপার', Color(0xFF0B6FE0)),
      (Icons.dashboard_customize_rounded, 'ইন্টারফেস', Color(0xFF7B2FF7)),
      (Icons.palette_rounded, 'থিম', Color(0xFFD6336C)),
      (Icons.remove_red_eye_rounded, 'রঙ ও আরাম', Color(0xFF0E9E4A)),
      (Icons.record_voice_over_rounded, 'পড়া ও উচ্চারণ', Color(0xFFE86A00)),
      (Icons.info_rounded, 'অ্যাপ', Color(0xFF0796B8)),
      (Icons.developer_mode_rounded, 'ডেভেলপার', Color(0xFF5B3DF0)),
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      decoration: cardDeco(context, 22),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: tiles.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          crossAxisSpacing: 4,
          mainAxisSpacing: 2,
          mainAxisExtent: 96,
        ),
        itemBuilder: (c, i) => _tile(i, tiles[i].$1, tiles[i].$2, tiles[i].$3),
      ),
    );
  }


  static final ButtonStyle _btn = OutlinedButton.styleFrom(
    shape: const StadiumBorder(),
    minimumSize: const Size(0, 36),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
  );

  // আধুনিক সেটিংস: প্রতিটি অংশ গুছানো কার্ডে, মাথায় ছোট গোল
  // গ্রেডিয়েন্ট আইকন (Snapseed-ধাঁচের পরিষ্কার তালিকা)।
  Widget _section(BuildContext context, IconData icon, String title,
      String? sub, List<Widget> children) {
    final p = palOf(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: cardDeco(context, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [p.head1, p.head2],
                ),
                boxShadow: [
                  BoxShadow(
                      color: p.primary.withOpacity(0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 3)),
                ],
              ),
              child: Icon(icon, size: 20, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 15.5, fontWeight: FontWeight.w800)),
                  if (sub != null)
                    Text(sub,
                        style: TextStyle(
                            fontSize: 12, color: softText(context))),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 6),
        child: Text(t,
            style:
                const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    final cardW = (MediaQuery.of(context).size.width - 24 - 24 - 24) / 4;
    return Scaffold(
      appBar: AppBar(title: const Text('সেটিংস')),
      body: SafeArea(
        child: SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
            children: [
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: cardDeco(context, 18),
                child: Row(children: [
                  MenuArtIcon('vocab', size: 38),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('K-Learn Studio',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w800)),
                        Text('ভার্সন 2.0.27',
                            style: TextStyle(fontSize: 12.5)),
                      ],
                    ),
                  ),
                ]),
              ),
              _tileGrid(),
              SizedBox(key: _sectionKey, height: 0),
              if (_open == 0)
              _section(context, Icons.grid_view_rounded, 'মেনু আইকন ও ওয়ালপেপার',
                  'আইকন থিম থেকে আলাদা — যেকোনো থিমের সঙ্গে চলবে', [
                ValueListenableBuilder<int>(
                  valueListenable: AppSettings.iconStyle,
                  builder: (c, cur, _) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final e in const [
                        (0, 'প্রিমিয়াম', Icons.auto_awesome),
                        (4, 'ক্লাসিক', Icons.grid_view_rounded),
                      ]) ...[
                        GestureDetector(
                          onTap: () => AppSettings.setIconStyle(e.$1),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: cur == e.$1
                                        ? [
                                            palOf(context).head1,
                                            palOf(context).head2
                                          ]
                                        : [
                                            Colors.grey.shade700,
                                            Colors.grey.shade800
                                          ],
                                  ),
                                  border: Border.all(
                                      color: cur == e.$1
                                          ? palOf(context).primary
                                          : Colors.white24,
                                      width: cur == e.$1 ? 3 : 1.2),
                                ),
                                child: Icon(e.$3,
                                    color: Colors.white, size: 26),
                              ),
                              const SizedBox(height: 5),
                              Text(e.$2,
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: cur == e.$1
                                          ? FontWeight.w800
                                          : FontWeight.w600)),
                            ],
                          ),
                        ),
                        if (e.$1 == 0) const SizedBox(width: 36),
                      ],
                    ],
                  ),
                ),
                _label('নিজের ওয়ালপেপার'),
                ValueListenableBuilder<String>(
                  valueListenable: AppSettings.bgImage,
                  builder: (c, bg, _) => Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: _btn,
                          icon: const Icon(Icons.wallpaper, size: 17),
                          label: Text(bg.isEmpty
                              ? 'ওয়ালপেপার বাছুন'
                              : 'ওয়ালপেপার বদলান'),
                          onPressed: () async {
                            final x = await ImagePicker()
                                .pickImage(source: ImageSource.gallery);
                            if (x == null) return;
                            final dir =
                                await getApplicationDocumentsDirectory();
                            final f = File('${dir.path}/wallpaper.jpg');
                            await File(x.path).copy(f.path);
                            AppSettings.bgImage.value = f.path;
                            await AppSettings.save('bgimg', f.path);
                          },
                        ),
                      ),
                      if (bg.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        OutlinedButton(
                          style: _btn,
                          onPressed: () async {
                            AppSettings.bgImage.value = '';
                            await AppSettings.save('bgimg', '');
                          },
                          child: const Text('সরান'),
                        ),
                      ],
                    ],
                  ),
                ),
              ]),
              if (_open == 1)
                _section(context, Icons.dashboard_customize_outlined,
                    'ইন্টারফেস ডিজাইন',
                    'যেটায় চাপ দেবেন, সঙ্গে সঙ্গে নিচে আসল অ্যাপের প্রিভিউ দেখা যাবে',
                    const [_InterfaceSection()]),
              if (_open == 2)
              _section(context, Icons.palette_outlined, 'থিম বাছাই',
                  'গোল থিমে চাপ দিলে প্রিভিউ দেখা যাবে', [
                _ThemeSection(cardW: cardW, showPreview: true),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: _btn,
                  icon: const Icon(Icons.restart_alt, size: 17),
                  label: const Text('থিম রিমুভ করুন (ডিফল্ট থিমে ফিরুন)'),
                  onPressed: () async {
                    await AppSettings.removeTheme();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text(
                                  'থিম রিমুভ হয়েছে — ডিফল্ট থিম চালু')));
                    }
                  },
                ),
              ]),
              if (_open == 3)
              _section(context, Icons.remove_red_eye_outlined,
                  'রঙ ও চোখের আরাম', 'রাতে বা কম আলোতে পড়ার জন্য', [
                _label('আলাদা রঙ (অ্যাকসেন্ট)'),
                ValueListenableBuilder<int>(
                  valueListenable: AppSettings.accent,
                  builder: (c, cur, _) => Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      GestureDetector(
                        onTap: () => AppSettings.setAccent(0),
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: Colors.grey.shade600,
                          child: cur == 0
                              ? const Icon(Icons.check,
                                  color: Colors.white, size: 18)
                              : const Text('Auto',
                                  style: TextStyle(
                                      fontSize: 10, color: Colors.white)),
                        ),
                      ),
                      for (final col in AppSettings.accents)
                        GestureDetector(
                          onTap: () => AppSettings.setAccent(col),
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: Color(col),
                            child: cur == col
                                ? const Icon(Icons.check,
                                    color: Colors.white, size: 18)
                                : null,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                ValueListenableBuilder<double>(
                  valueListenable: AppSettings.warm,
                  builder: (c, v, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('উষ্ণ ফিল্টার (নীল আলো কমায়): ${(v * 100).round()}%',
                          style: const TextStyle(fontSize: 13)),
                      Slider(
                        value: v,
                        min: 0,
                        max: 1,
                        onChanged: (x) => AppSettings.warm.value = x,
                        onChangeEnd: (x) => AppSettings.setWarm(x),
                      ),
                    ],
                  ),
                ),
                ValueListenableBuilder<double>(
                  valueListenable: AppSettings.dim,
                  builder: (c, v, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('স্ক্রিন কম উজ্জ্বল: ${(v * 200).round()}%',
                          style: const TextStyle(fontSize: 13)),
                      Slider(
                        value: v,
                        min: 0,
                        max: 0.5,
                        onChanged: (x) => AppSettings.dim.value = x,
                        onChangeEnd: (x) => AppSettings.setDim(x),
                      ),
                    ],
                  ),
                ),
              ]),
              if (_open == 4)
              _section(context, Icons.record_voice_over_outlined,
                  'পড়া ও উচ্চারণ', null, [
                _label('লেখার আকার'),
                ValueListenableBuilder<double>(
                  valueListenable: AppSettings.textScale,
                  builder: (c, s, _) => SegmentedButton<double>(
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(fontSize: 13),
                    ),
                    segments: const [
                      ButtonSegment(value: 0.9, label: Text('ছোট')),
                      ButtonSegment(value: 1.0, label: Text('মাঝারি')),
                      ButtonSegment(value: 1.2, label: Text('বড়')),
                    ],
                    selected: {s},
                    onSelectionChanged: (v) => AppSettings.setScale(v.first),
                  ),
                ),
                _label('কোরিয়ান উচ্চারণের গতি'),
                ValueListenableBuilder<double>(
                  valueListenable: AppSettings.speech,
                  builder: (c, v, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Slider(
                        value: v,
                        min: 0.2,
                        max: 0.8,
                        divisions: 6,
                        label: v.toStringAsFixed(1),
                        onChanged: (x) => AppSettings.speech.value = x,
                        onChangeEnd: (x) => AppSettings.setSpeech(x),
                      ),
                      Row(
                        children: [
                          const Text('ধীর', style: TextStyle(fontSize: 12.5)),
                          const Spacer(),
                          OutlinedButton.icon(
                            style: _btn,
                            icon: const Icon(Icons.volume_up, size: 17),
                            label: const Text('শুনুন'),
                            onPressed: () => speakKorean('안녕하세요'),
                          ),
                          const Spacer(),
                          const Text('দ্রুত', style: TextStyle(fontSize: 12.5)),
                        ],
                      ),
                    ],
                  ),
                ),
              ]),
              if (_open == 5)
              _section(context, Icons.info_outline, 'অ্যাপ', null, [
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.info_outline, size: 20),
                  title: const Text('অ্যাপ ও ডেভেলপার সম্পর্কে',
                      style: TextStyle(fontSize: 14)),
                  trailing: const Icon(Icons.chevron_right, size: 20),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AboutPage()),
                  ),
                ),
              ]),
              if (_open == 6)
              _section(context, Icons.developer_mode_outlined,
                  'ডেভেলপার (শুধু মালিকের জন্য)',
                  'টোকেন দিলে আপনার যেকোনো সংশোধন নিজে থেকে সবার অ্যাপে যাবে',
                  const [_DevSection()]),
            ],
          ),
        ),
      ),
    );
  }
}


// ইন্টারফেস তিনটি অপশন: প্রিমিয়াম, ক্লাসিক, স্মার্ট গ্রিড।
// যেটায় চাপ, সঙ্গে সঙ্গে ওখানেই আসল অ্যাপের প্রিভিউ (রিয়েল
// ইন্টারফেসের ছোট রূপ — হেডার, নোটিশ, মেনু, বইয়ের সংগ্রহ)।
class _InterfaceSection extends StatelessWidget {
  const _InterfaceSection();

  static const _options = <(int, String, IconData, Color)>[
    (0, 'প্রিমিয়াম', Icons.workspace_premium_rounded, Color(0xFFD4AF37)),
    (1, 'ক্লাসিক', Icons.view_list_rounded, Color(0xFF0B6FE0)),
    (2, 'স্মার্ট গ্রিড', Icons.grid_view_rounded, Color(0xFF7B2FF7)),
  ];

  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return ValueListenableBuilder<int>(
      valueListenable: AppSettings.interfaceStyle,
      builder: (c, cur, _) => Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final e in _options) ...[
                GestureDetector(
                  onTap: () => AppSettings.setInterfaceStyle(e.$1),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 62,
                            height: 62,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: cur == e.$1
                                    ? [
                                        Color.alphaBlend(
                                            Colors.white.withOpacity(0.30),
                                            e.$4),
                                        Color.alphaBlend(
                                            Colors.black.withOpacity(0.32),
                                            e.$4),
                                      ]
                                    : [
                                        Colors.grey.shade700,
                                        Colors.grey.shade900
                                      ],
                              ),
                              border: Border.all(
                                  color: cur == e.$1
                                      ? p.primary
                                      : Colors.white24,
                                  width: cur == e.$1 ? 3.5 : 1.2),
                              boxShadow: [
                                BoxShadow(
                                    color: e.$4
                                        .withOpacity(cur == e.$1 ? 0.60 : 0.25),
                                    blurRadius: cur == e.$1 ? 14 : 6,
                                    offset: const Offset(0, 4)),
                              ],
                            ),
                            child: Icon(e.$3, color: Colors.white, size: 29),
                          ),
                          if (cur == e.$1)
                            Positioned(
                              right: -3,
                              bottom: -3,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                    color: p.primary,
                                    shape: BoxShape.circle),
                                child: const Icon(Icons.check,
                                    color: Colors.white, size: 13),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(e.$2,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: cur == e.$1
                                  ? FontWeight.w800
                                  : FontWeight.w600)),
                    ],
                  ),
                ),
                if (e.$1 != 2) const SizedBox(width: 30),
              ],
            ],
          ),
          const SizedBox(height: 14),
          _InterfacePreview(style: cur),
          const SizedBox(height: 8),
          Text(
              cur == 0
                  ? 'প্রিমিয়াম ইন্টারফেস চালু হয়েছে'
                  : cur == 1
                      ? 'ক্লাসিক ইন্টারফেস চালু হয়েছে'
                      : 'স্মার্ট গ্রিড ইন্টারফেস চালু হয়েছে',
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

// আসল হোম ইন্টারফেসের ছোট রূপ, বেছে নেওয়া স্টাইলে ও চলমান থিমের রঙে
class _InterfacePreview extends StatelessWidget {
  final int style; // 0 প্রিমিয়াম, 1 ক্লাসিক, 2 স্মার্ট গ্রিড
  const _InterfacePreview({required this.style});

  static const _menu = <(String, String, String, Color)>[
    ('vocab', 'শব্দভাণ্ডার', 'শব্দ শিখুন', Color(0xFF7B2FF7)),
    ('flash', '3D ফ্ল্যাশকার্ড', 'মনে রাখুন সহজে', Color(0xFF0B6FE0)),
    ('verb', 'Verb Conjugation', 'ক্রিয়ার সব রূপ', Color(0xFFD98A00)),
    ('voice', 'ভয়েস অনুবাদক', 'মুখে বললেই অনুবাদ', Color(0xFFD6336C)),
    ('daily', 'দৈনন্দিন কথাবার্তা', 'শুনুন ও শিখুন', Color(0xFF0E9E4A)),
    ('grammar', 'গ্রামার', 'ব্যাকরণ শিখুন', Color(0xFF0796B8)),
    ('quiz', 'কুইজ ও টেস্ট', 'নিজেকে যাচাই করুন', Color(0xFF8B3DFF)),
    ('saved', 'সংরক্ষিত শব্দ', 'আপনার বুকমার্ক', Color(0xFF0E9E4A)),
    ('numbers', 'সংখ্যা, ঘড়ি ও তারিখ', 'দেখুন ও শিখুন', Color(0xFFE86A00)),
    ('connected', 'কানেক্টেড অ্যাপস', 'সহায়ক অ্যাপস', Color(0xFF0B6FE0)),
    ('web', 'ওয়েবসাইট হাব', 'প্রয়োজনীয় লিংক', Color(0xFF5B3DF0)),
    ('kiip', 'KIIP Learning Center', 'Level 0–4 বই ও অডিও', Color(0xFF7C4DBD)),
  ];

  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    final premium = style == 0;
    final bg = premium
        ? const [Color(0xFF05050A), Color(0xFF1B1826)]
        : [p.bg1, p.bg2];
    final textCol = premium ? Colors.white : p.text;
    final softCol = premium ? const Color(0xFFCFC7E8) : p.soft;
    return Container(
      width: 292,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: bg),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
            color: premium ? const Color(0xFFD4AF37) : p.primary, width: 2),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.35),
              blurRadius: 14,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.menu, size: 16, color: textCol),
            const SizedBox(width: 6),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(7)),
              child: const Center(child: MenuArtIcon('vocab', size: 20)),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('K-Learn Studio',
                      maxLines: 1,
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: textCol,
                          height: 1.1)),
                  Text('বাংলা থেকে কোরিয়ান শিখুন',
                      maxLines: 1,
                      style: TextStyle(fontSize: 8, color: softCol)),
                ],
              ),
            ),
            Icon(Icons.search, size: 16, color: textCol),
            const SizedBox(width: 6),
            Icon(Icons.translate,
                size: 16,
                color: premium ? const Color(0xFFF6D365) : p.primary),
          ]),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            decoration: BoxDecoration(
              color: premium ? const Color(0xFF1C1C28) : p.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: (premium ? const Color(0xFFD4AF37) : p.primary)
                      .withOpacity(0.6)),
            ),
            child: Row(children: [
              Container(
                width: 20,
                height: 20,
                decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                        colors: [Color(0xFFE53935), Color(0xFF8E1414)])),
                child: const Icon(Icons.campaign_rounded,
                    color: Colors.white, size: 13),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text('নোটিশ বোর্ড — সর্বশেষ নোটিশ এখানে',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: textCol)),
              ),
              Text('সব দেখুন ›',
                  style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                      color: premium ? const Color(0xFFF6D365) : p.primary)),
            ]),
          ),
          const SizedBox(height: 8),
          if (premium) _premiumGrid() else if (style == 2) _smartGrid(context) else _classicMenu(context),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [
                Color(0xFF8A5A00),
                Color(0xFFC9930A),
                Color(0xFF5E3D00)
              ]),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withOpacity(0.4)),
            ),
            child: Row(children: [
              const MenuArtIcon('library', size: 32),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('বইয়ের সংগ্রহ',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            height: 1.1)),
                    Text('বড় কভারসহ একটার নিচে একটা',
                        style:
                            TextStyle(color: Colors.white70, fontSize: 8.5)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white, size: 16),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _premiumGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 9,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
        mainAxisExtent: 62,
      ),
      itemBuilder: (c, j) {
        final m = _menu[j];
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(Colors.white.withOpacity(0.20), m.$4),
                Color.alphaBlend(Colors.black.withOpacity(0.38), m.$4),
              ],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(0.42)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              MenuArtIcon(m.$1, size: 30),
              const SizedBox(height: 2),
              Text(m.$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      height: 1.1)),
            ],
          ),
        );
      },
    );
  }

  // স্মার্ট গ্রিড: দুই কলামের চওড়া কার্ড, বামে আইকন, পাশে নাম ও বিবরণ
  Widget _smartGrid(BuildContext context) {
    final p = palOf(context);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 8,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
        mainAxisExtent: 52,
      ),
      itemBuilder: (c, j) {
        final m = _menu[j];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
          decoration: BoxDecoration(
            color: Color.alphaBlend(m.$4.withOpacity(0.22), p.sheet),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: m.$4.withOpacity(0.55)),
          ),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(Colors.white.withOpacity(0.22), m.$4),
                    Color.alphaBlend(Colors.black.withOpacity(0.30), m.$4),
                  ],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(child: MenuArtIcon(m.$1, size: 28)),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: p.text,
                          height: 1.15)),
                  Text(m.$3,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 7.5, color: p.soft)),
                ],
              ),
            ),
          ]),
        );
      },
    );
  }

  // ক্লাসিক: আইকন স্টাইল অনুযায়ী — প্রিমিয়াম আইকনে ৪ কলামের গ্রিড,
  // ক্লাসিক আইকনে তালিকা-প্লেট (আসল হোমের মতোই)
  Widget _classicMenu(BuildContext context) {
    final p = palOf(context);
    return ValueListenableBuilder<int>(
      valueListenable: AppSettings.iconStyle,
      builder: (c, iconStyle, _) {
        if (iconStyle == 4) {
          return Column(
            children: [
              for (final m in _menu.take(5))
                Container(
                  margin: const EdgeInsets.only(bottom: 5),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(children: [
                    MenuArtIcon(m.$1, size: 28),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: p.text,
                                  height: 1.15)),
                          Text(m.$3,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 8, color: p.soft)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 14, color: p.soft),
                  ]),
                ),
            ],
          );
        }
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 8,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            crossAxisSpacing: 5,
            mainAxisSpacing: 6,
            mainAxisExtent: 58,
          ),
          itemBuilder: (c, j) {
            final m = _menu[j];
            return Column(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.alphaBlend(
                            Colors.white.withOpacity(0.22), m.$4),
                        Color.alphaBlend(
                            Colors.black.withOpacity(0.30), m.$4),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(11),
                    border:
                        Border.all(color: Colors.white.withOpacity(0.45)),
                  ),
                  child: Center(child: MenuArtIcon(m.$1, size: 30)),
                ),
                const SizedBox(height: 3),
                Text(m.$2,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 7.5,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: p.text)),
              ],
            );
          },
        );
      },
    );
  }
}

// থিম বাছাই: চাপ দিলে প্রিভিউ, "প্রয়োগ করুন" চাপলে চালু।
// ওনার টোকেন থাকলে কার্ডে ডিলিট বাটন — সার্ভার থেকেও মুছে যায়।
class _ThemeSection extends StatefulWidget {
  final double cardW;
  final bool showPreview;
  const _ThemeSection({required this.cardW, this.showPreview = true});
  @override
  State<_ThemeSection> createState() => _ThemeSectionState();
}

class _ThemeSectionState extends State<_ThemeSection> {
  int? preview;
  bool owner = false;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    DevSync.enabled().then((v) {
      if (mounted) setState(() => owner = v);
    });
  }


  // ম্যানুয়ালি নিজের থিম যোগ: নাম, ডার্ক/লাইট, তিনটি রঙ বেছে নিলেই
  // থিম তালিকায় যোগ হয়ে সঙ্গে সঙ্গে চালু হয় (ফোনে সেভ থাকে)।
  Future<void> _addThemeDialog() async {
    const palette = <int>[
      0xFF0B0B12, 0xFF23233A, 0xFF0B1226, 0xFF17387A, 0xFF171033,
      0xFF45349A, 0xFF061E26, 0xFF0E5A66, 0xFF230C2E, 0xFF702370,
      0xFF24100C, 0xFF80321C, 0xFF061A14, 0xFF14604A, 0xFF14213D,
      0xFF5A2F2A, 0xFFD6E8FF, 0xFFF1E4FF, 0xFFFFE6D6, 0xFFFFD6EA,
      0xFFD3F4E8, 0xFFF6ECDC, 0xFFF0ABFC, 0xFF4DA3FF, 0xFFB79CFF,
      0xFF34E0C4, 0xFFFF7EB8, 0xFFFFB066, 0xFF52E8A0, 0xFFD4AF37,
    ];
    final nameCtrl = TextEditingController();
    var dark = true;
    var bg1 = 0xFF0B0B12;
    var bg2 = 0xFF23233A;
    var primary = 0xFFF0ABFC;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setSt) {
          Widget swatches(String label, int cur, void Function(int) pick) =>
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final col in palette)
                        GestureDetector(
                          onTap: () => setSt(() => pick(col)),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(col),
                              border: Border.all(
                                  color: cur == col
                                      ? palOf(c).primary
                                      : Colors.white24,
                                  width: cur == col ? 3 : 1),
                            ),
                            child: cur == col
                                ? const Icon(Icons.check,
                                    color: Colors.white, size: 16)
                                : null,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
              );
          return AlertDialog(
            title: const Text('নিজের থিম যোগ করুন'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                        labelText: 'থিমের নাম',
                        hintText: 'যেমন: আমার থিম',
                        border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    const Text('ধরন: ',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: const Text('ডার্ক'),
                      selected: dark,
                      onSelected: (_) => setSt(() => dark = true),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('লাইট'),
                      selected: !dark,
                      onSelected: (_) => setSt(() => dark = false),
                    ),
                    const Spacer(),
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(bg1), Color(bg2)]),
                        border: Border.all(color: Color(primary), width: 3),
                      ),
                      child: Center(
                          child: CircleAvatar(
                              radius: 7, backgroundColor: Color(primary))),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  swatches('ব্যাকগ্রাউন্ড রঙ ১', bg1, (v) => bg1 = v),
                  swatches('ব্যাকগ্রাউন্ড রঙ ২', bg2, (v) => bg2 = v),
                  swatches('মূল রঙ (বাটন/অ্যাকসেন্ট)', primary,
                      (v) => primary = v),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('বাতিল')),
              FilledButton.icon(
                style: FilledButton.styleFrom(shape: const StadiumBorder()),
                icon: const Icon(Icons.add_circle_rounded, size: 18),
                label: const Text('থিম যোগ করুন'),
                onPressed: () => Navigator.pop(c, true),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true || !mounted) return;
    final i = await AppSettings.addCustomTheme(
      name: nameCtrl.text,
      dark: dark,
      bg1: bg1,
      bg2: bg2,
      primary: primary,
    );
    if (!mounted) return;
    setState(() => preview = i);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('"${kPresets[i].name}" থিম যোগ হয়ে চালু হয়েছে')));
  }

  Future<void> _delete(int i) async {
    final p = kPresets[i];
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('থিম মুছে ফেলবেন?'),
        content: Text(
            '"${p.name}" থিম সার্ভার থেকে মুছে যাবে — সব ব্যবহারকারীর অ্যাপ থেকেই সরে যাবে।'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('না')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('মুছে ফেলুন')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => busy = true);
    final msg = await DevSync.deleteTheme(p.name);
    if (!mounted) return;
    setState(() => busy = false);
    if (msg.contains('✔')) {
      kDeletedThemes.add(p.name);
      ThemeRemote.rev.value++;
      if (preview == i) preview = null;
      if (AppSettings.preset.value == i) {
        await AppSettings.setPreset(safeFallbackPreset());
      }
      setState(() {});
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(msg.isEmpty ? 'টোকেন নেই — ডিলিট হয়নি' : msg)));
    }
  }

  // থিম ছোট ছোট গোল: গোল গ্রেডিয়েন্ট বল, নিচে ছোট নাম।
  // বেছে নেওয়া/প্রিভিউ থিমে রঙিন রিং ও টিক চিহ্ন।
  Widget _card(int i, bool sel, bool prev) {
    final p = kPresets[i];
    final ring = sel || prev;
    return GestureDetector(
      onTap: () => setState(() => preview = i),
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [p.bg1, p.bg2]),
                    border: Border.all(
                        color: ring ? p.primary : Colors.white24,
                        width: ring ? 3.5 : 1.2),
                    boxShadow: [
                      BoxShadow(
                          color: p.primary.withOpacity(ring ? 0.55 : 0.25),
                          blurRadius: ring ? 10 : 5,
                          offset: const Offset(0, 3)),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 9,
                        top: 6,
                        child: Container(
                          width: 20,
                          height: 12,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.38),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      Center(
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.card,
                        border: Border.all(
                            color: p.primary.withOpacity(0.7), width: 1.4),
                      ),
                      child: Center(
                        child: CircleAvatar(
                            radius: 6, backgroundColor: p.primary),
                      ),
                    ),
                      ),
                    ],
                  ),
                ),
                if (sel)
                  Positioned(
                    right: -3,
                    bottom: -3,
                    child: Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                          color: p.primary, shape: BoxShape.circle),
                      child: const Icon(Icons.check,
                          color: Colors.white, size: 12),
                    ),
                  ),
                if (owner)
                  Positioned(
                    top: -5,
                    right: -5,
                    child: GestureDetector(
                      onTap: busy ? null : () => _delete(i),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                            color: Colors.red, shape: BoxShape.circle),
                        child: const Icon(Icons.delete,
                            color: Colors.white, size: 11),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(p.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 9.5,
                    height: 1.15,
                    fontWeight: ring ? FontWeight.w800 : FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  // আসল হোম ইন্টারফেসের ছোট রূপ: হেডার, নোটিশ বোর্ড, মেনু গ্রিড
  // (নমুনা আইকনসহ), বইয়ের সংগ্রহ ও নিচের বার — ওই থিমের রঙে।
  Widget _preview(int i) {
    final p = kPresets[i];
    const menu = <(String, String, Color)>[
      ('vocab', 'শব্দভাণ্ডার', Color(0xFF7B2FF7)),
      ('flash', '3D ফ্ল্যাশকার্ড', Color(0xFF0B6FE0)),
      ('verb', 'Verb', Color(0xFFD98A00)),
      ('daily', 'দৈনন্দিন', Color(0xFF0E9E4A)),
      ('grammar', 'গ্রামার', Color(0xFF0796B8)),
      ('quiz', 'কুইজ ও টেস্ট', Color(0xFF8B3DFF)),
      ('saved', 'সংরক্ষিত', Color(0xFF0E9E4A)),
      ('numbers', 'সংখ্যা ও তারিখ', Color(0xFFE86A00)),
      ('connected', 'কানেক্টেড', Color(0xFF0B6FE0)),
      ('web', 'ওয়েবসাইট হাব', Color(0xFF5B3DF0)),
      ('kiip', 'KIIP Center', Color(0xFF7C4DBD)),
      ('voice', 'ভয়েস অনুবাদক', Color(0xFFD6336C)),
    ];
    Widget tile((String, String, Color) m) => Container(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(Colors.white.withOpacity(0.20), m.$3),
                Color.alphaBlend(Colors.black.withOpacity(0.32), m.$3),
              ],
            ),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: Colors.white.withOpacity(0.40)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              MenuArtIcon(m.$1, size: 30),
              const SizedBox(height: 2),
              Text(m.$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      height: 1.1)),
            ],
          ),
        );
    Widget navItem(IconData ic, String t, bool sel) => Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(ic, size: 15, color: sel ? p.primary : p.soft),
              Text(t,
                  style: TextStyle(
                      fontSize: 7.5,
                      color: sel ? p.primary : p.soft,
                      fontWeight: sel ? FontWeight.w800 : FontWeight.w500)),
            ],
          ),
        );
    return Column(
      children: [
        Container(
          width: 272,
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.bg1, p.bg2]),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: p.primary, width: 2),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 6)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // হেডার
              Row(children: [
                Icon(Icons.menu, size: 16, color: p.text),
                const SizedBox(width: 6),
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(7)),
                  child: const Center(child: MenuArtIcon('vocab', size: 20)),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('K-Learn Studio',
                          maxLines: 1,
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: p.text,
                              height: 1.1)),
                      Text('বাংলা থেকে কোরিয়ান শিখুন',
                          maxLines: 1,
                          style: TextStyle(fontSize: 8, color: p.soft)),
                    ],
                  ),
                ),
                Icon(Icons.search, size: 16, color: p.text),
                const SizedBox(width: 6),
                Icon(Icons.translate, size: 16, color: p.primary),
              ]),
              const SizedBox(height: 8),
              // নোটিশ বোর্ড
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(9, 7, 9, 8),
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.primary.withOpacity(0.55)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(colors: [
                              Color(0xFFE53935),
                              Color(0xFF8E1414)
                            ])),
                        child: const Icon(Icons.campaign_rounded,
                            color: Colors.white, size: 13),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                            color: const Color(0xFFC62828),
                            borderRadius: BorderRadius.circular(999)),
                        child: const Text('নোটিশ বোর্ড  New',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800)),
                      ),
                      const Spacer(),
                      Text('সব দেখুন ›',
                          style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              color: p.primary)),
                    ]),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                          color: p.sheet,
                          borderRadius: BorderRadius.circular(10)),
                      child: Row(children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                              gradient: LinearGradient(
                                  colors: [p.head1, p.head2]),
                              borderRadius: BorderRadius.circular(7)),
                          child: const Icon(Icons.facebook,
                              color: Colors.white, size: 17),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('BOESL ফেসবুক পেজ',
                                  style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: p.text)),
                              Text('সর্বশেষ নোটিশ এখানে দেখা যাবে',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      TextStyle(fontSize: 8, color: p.soft)),
                            ],
                          ),
                        ),
                      ]),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // মেনু গ্রিড (আসল হোমের মতো ৩ কলাম)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: menu.length,
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 6,
                  mainAxisSpacing: 6,
                  mainAxisExtent: 58,
                ),
                itemBuilder: (c, j) => tile(menu[j]),
              ),
              const SizedBox(height: 7),
              // বইয়ের সংগ্রহ (চওড়া প্লেট)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [
                    Color(0xFF8A5A00),
                    Color(0xFFC9930A),
                    Color(0xFF5E3D00)
                  ]),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withOpacity(0.4)),
                ),
                child: Row(children: [
                  const MenuArtIcon('library', size: 34),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('বইয়ের সংগ্রহ',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                height: 1.1)),
                        Text('কোরিয়ান বই',
                            style: TextStyle(
                                color: Colors.white70, fontSize: 8.5)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right,
                      color: Colors.white, size: 16),
                ]),
              ),
              const SizedBox(height: 8),
              // নিচের বার
              Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: p.sheet,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.soft.withOpacity(0.35)),
                ),
                child: Row(children: [
                  navItem(Icons.home_rounded, 'হোম', true),
                  navItem(Icons.menu_book_rounded, 'শব্দ', false),
                  navItem(Icons.school_rounded, 'গ্রামার', false),
                  navItem(Icons.library_books_rounded, 'বই', false),
                  navItem(Icons.settings_rounded, 'সেটিংস', false),
                ]),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text('প্রিভিউ: ${p.name}',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [p.head1, p.head2],
            ),
            border: Border.all(color: Colors.white.withOpacity(0.45)),
            boxShadow: [
              BoxShadow(
                  color: p.primary.withOpacity(0.55),
                  blurRadius: 14,
                  offset: const Offset(0, 5)),
            ],
          ),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              shape: const StadiumBorder(),
              minimumSize: const Size(0, 44),
              padding:
                  const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            icon: const Icon(Icons.check_circle_rounded, size: 20),
            label: const Text('প্রয়োগ করুন'),
            onPressed: () async {
              // থিমের ব্যাকগ্রাউন্ডই দেখা যাবে — নিজের ওয়ালপেপার সরিয়ে
              if (AppSettings.bgImage.value.isNotEmpty) {
                AppSettings.bgImage.value = '';
                await AppSettings.save('bgimg', '');
              }
              await AppSettings.setPreset(i);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('${p.name} থিম চালু হয়েছে')));
              }
            },
          ),
        ),
      ],
    );
  }


  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: ThemeRemote.rev,
      builder: (c, _, __) => ValueListenableBuilder<int>(
        valueListenable: AppSettings.preset,
        builder: (c, cur, __) {
          final visible = [
            for (var i = 0; i < kPresets.length; i++)
              if (!presetDeleted(i)) i
          ];
          final prev = (preview != null && !presetDeleted(preview!))
              ? preview!
              : cur;
          return Column(
            children: [
              if (widget.showPreview) ...[
                _preview(prev),
                const SizedBox(height: 14),
              ],
              Wrap(
                spacing: 10,
                runSpacing: 14,
                alignment: WrapAlignment.center,
                children: [
                  for (final i in visible) _card(i, cur == i, prev == i),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [palOf(context).head1, palOf(context).head2],
                  ),
                  border: Border.all(color: Colors.white.withOpacity(0.45)),
                  boxShadow: [
                    BoxShadow(
                        color: palOf(context).primary.withOpacity(0.45),
                        blurRadius: 12,
                        offset: const Offset(0, 5)),
                  ],
                ),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: const StadiumBorder(),
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 22, vertical: 9),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  icon: const Icon(Icons.add_circle_rounded, size: 20),
                  label: const Text('নিজের থিম যোগ করুন'),
                  onPressed: _addThemeDialog,
                ),
              ),
              if (owner)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                      'ওনার মোড: লাল ডিলিট বাটনে থিম সার্ভার থেকেও মুছে যাবে',
                      style: TextStyle(fontSize: 12)),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DevSection extends StatefulWidget {
  const _DevSection();
  @override
  State<_DevSection> createState() => _DevSectionState();
}

class _DevSectionState extends State<_DevSection> {
  final TextEditingController tc = TextEditingController();
  String status = '';
  bool busy = false;

  @override
  void initState() {
    super.initState();
    DevSync.token().then((t) {
      if (mounted) setState(() => tc.text = t);
    });
  }

  @override
  void dispose() {
    tc.dispose();
    super.dispose();
  }

  Future<void> save() async {
    setState(() {
      busy = true;
      status = 'যাচাই হচ্ছে...';
    });
    await Resume.setStr('devtoken', tc.text.trim());
    // এক টোকেনেই সব সংশোধন-পথ (শব্দ/ছবি/গল্প/বই/রিপোর্ট) চলবে
    await AppSettings.save('ghtoken', tc.text.trim());
    final s = await DevSync.check();
    if (mounted) {
      setState(() {
        busy = false;
        status = s;
      });
    }
  }

  Future<void> diag() async {
    setState(() {
      busy = true;
      status = 'নোটিশ পরীক্ষা হচ্ছে...';
    });
    final r = await BoeslNotices.diagnose();
    if (!mounted) return;
    setState(() {
      busy = false;
      status = '';
    });
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('নোটিশ পরীক্ষা'),
        content: SingleChildScrollView(child: SelectableText(r)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('বন্ধ')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: tc,
          obscureText: true,
          decoration: const InputDecoration(
              labelText: 'GitHub টোকেন (শুধু এই ফোনে থাকে)',
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            FilledButton(
                onPressed: busy ? null : save, child: const Text('সংরক্ষণ ও যাচাই')),
            OutlinedButton(
                onPressed: busy ? null : diag, child: const Text('নোটিশ পরীক্ষা')),
          ],
        ),
        if (status.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(status)),
        const SizedBox(height: 24),
      ],
    );
  }
}
