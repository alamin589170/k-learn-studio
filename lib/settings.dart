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
    // প্রিমিয়াম ইন্টারফেস: ডিফল্ট OFF (Classic); ON করলেই Premium Vision Glass
    premiumInterface.value = (m['premiumui'] ?? '0') == '1';
    premiumIcons.value = (m['premiumicons'] ?? '1') == '1';
    final istyle = int.tryParse(m['iconstyle'] ?? '');
    iconStyle.value = (istyle != null && istyle >= 0 && istyle <= 4)
        ? istyle
        : (premiumIcons.value ? 0 : 4);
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

  // ফেসবুক বক্স: true হলে আগের স্ক্রলিং লেখার স্টাইল, false হলে নতুন কার্ড স্টাইল
  static final ValueNotifier<bool> fbOldStyle = ValueNotifier(false);

  // মূল ইন্টারফেসের প্রিমিয়াম আইকন বাটন (optional; off = আগের স্টাইল)
  static final ValueNotifier<bool> premiumIcons = ValueNotifier(true);

  static Future<void> setPremiumIcons(bool on) async {
    premiumIcons.value = on;
    await save('premiumicons', on ? '1' : '0');
  }

  // আইকন স্টাইল থিম থেকে আলাদা: 0 বর্তমান প্রিমিয়াম, 1 নমুনা ১,
  // 2 নমুনা ৪, 3 নমুনা ৫, 4 আগের স্টাইল। থিম বদলালেও আইকন থাকে।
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

  // ইন্টারফেস ডিজাইন: false = Classic (বিদ্যমান), true = Premium Vision Glass।
  // ডিফল্ট OFF; পছন্দ সেভ থাকে, রিস্টার্টেও থাকে।
  static final ValueNotifier<bool> premiumInterface = ValueNotifier(false);

  static Future<void> setPremiumInterface(bool on) async {
    premiumInterface.value = on;
    await save('premiumui', on ? '1' : '0');
  }

  static Future<void> setFbOldStyle(bool old) async {
    fbOldStyle.value = old;
    await save('fbold', old ? '1' : '0');
  }

  static Future<void> setPreset(int i) async {
    preset.value = i;
    if (kPresets[i].dark) {
      lastDark = i;
    } else {
      lastLight = i;
    }
    await save('preset4', '$i');
    // নমুনা থিম বেছে নিলে ওই নমুনার আইকনও আসবে; অন্য থিমে
    // বেছে নেওয়া আইকন স্টাইলই থাকবে (আলাদাভাবে বদলানো যায়)।
    if (i == kSample1Preset) await setIconStyle(1);
    if (i == kSample4Preset) await setIconStyle(2);
    if (i == kSample5Preset) await setIconStyle(3);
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

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Widget _title(String t, [String? sub]) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            if (sub != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(sub, style: const TextStyle(fontSize: 13)),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final cardW = (MediaQuery.of(context).size.width - 32 - 24) / 4; // খুব ছোট থিম বাটন, এক সারিতে ৪টা
    return Scaffold(
      appBar: AppBar(title: const Text('সেটিংস')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _title('K-Learn Studio v2.0.26', 'অ্যাপের ভার্সন 2.0.26'),
            _title('ইন্টারফেস ডিজাইন পরিবর্তন',
                'ON = Premium Vision Glass (কালো ও সোনালি প্রিমিয়াম ডিজাইন) • OFF = Classic (আগের ডিজাইন)'),
            ValueListenableBuilder<bool>(
              valueListenable: AppSettings.premiumInterface,
              builder: (c, on, _) => SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(on
                    ? 'Premium Vision Glass চালু আছে'
                    : 'Classic ডিজাইন চালু আছে'),
                subtitle: const Text(
                    'দুই ডিজাইনেই সব ফিচার, একই ডেটা ও একই নেভিগেশন থাকবে'),
                value: on,
                onChanged: (v) => AppSettings.setPremiumInterface(v),
              ),
            ),
            _title('থিম', 'থিমে চাপ দিলে প্রিভিউ দেখা যাবে — প্রয়োগ করুন চাপলে চালু হবে'),
            _ThemeSection(cardW: cardW),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.restart_alt),
              label: const Text('থিম রিমুভ করুন (ডিফল্ট থিমে ফিরুন)'),
              onPressed: () async {
                await AppSettings.removeTheme();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('থিম রিমুভ হয়েছে — ডিফল্ট থিম চালু')));
                }
              },
            ),
            _title('মেনু আইকন স্টাইল',
                'থিম থেকে আলাদা — আইকন রেখে যেকোনো থিম ব্যবহার করা যাবে'),
            ValueListenableBuilder<int>(
              valueListenable: AppSettings.iconStyle,
              builder: (c, cur, _) => Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in const [
                    (0, 'বর্তমান প্রিমিয়াম'),
                    (1, 'নমুনা ১ আইকন'),
                    (2, 'নমুনা ৪ আইকন'),
                    (3, 'নমুনা ৫ আইকন'),
                    (4, 'আগের স্টাইল'),
                  ])
                    ChoiceChip(
                      label: Text(e.$2),
                      selected: cur == e.$1,
                      onSelected: (_) => AppSettings.setIconStyle(e.$1),
                    ),
                ],
              ),
            ),
            _title('নিজের ওয়ালপেপার', 'গ্যালারি থেকে ডার্ক ওয়ালপেপার বসান'),
            ValueListenableBuilder<String>(
              valueListenable: AppSettings.bgImage,
              builder: (c, bg, _) => Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.wallpaper),
                      label: Text(bg.isEmpty ? 'ওয়ালপেপার বাছুন' : 'ওয়ালপেপার বদলান'),
                      onPressed: () async {
                        final x = await ImagePicker()
                            .pickImage(source: ImageSource.gallery);
                        if (x == null) return;
                        final dir = await getApplicationDocumentsDirectory();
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
            _title('আলাদা রঙ (অ্যাকসেন্ট)', 'থিমের মূল রঙ বদলাতে চাইলে'),
            ValueListenableBuilder<int>(
              valueListenable: AppSettings.accent,
              builder: (c, cur, _) => Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  GestureDetector(
                    onTap: () => AppSettings.setAccent(0),
                    child: CircleAvatar(
                      radius: 22,
                      backgroundColor: Colors.grey.shade600,
                      child: cur == 0
                          ? const Icon(Icons.check, color: Colors.white)
                          : const Text('Auto',
                              style: TextStyle(
                                  fontSize: 11, color: Colors.white)),
                    ),
                  ),
                  for (final col in AppSettings.accents)
                    GestureDetector(
                      onTap: () => AppSettings.setAccent(col),
                      child: CircleAvatar(
                        radius: 22,
                        backgroundColor: Color(col),
                        child: cur == col
                            ? const Icon(Icons.check, color: Colors.white)
                            : null,
                      ),
                    ),
                ],
              ),
            ),
            _title('চোখের আরাম', 'রাতে বা কম আলোতে পড়ার জন্য'),
            ValueListenableBuilder<double>(
              valueListenable: AppSettings.warm,
              builder: (c, v, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('উষ্ণ ফিল্টার (নীল আলো কমায়): ${(v * 100).round()}%'),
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
                  Text('স্ক্রিন কম উজ্জ্বল: ${(v * 200).round()}%'),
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
            _title('লেখার আকার'),
            ValueListenableBuilder<double>(
              valueListenable: AppSettings.textScale,
              builder: (c, s, _) => SegmentedButton<double>(
                segments: const [
                  ButtonSegment(value: 0.9, label: Text('ছোট')),
                  ButtonSegment(value: 1.0, label: Text('মাঝারি')),
                  ButtonSegment(value: 1.2, label: Text('বড়')),
                ],
                selected: {s},
                onSelectionChanged: (v) => AppSettings.setScale(v.first),
              ),
            ),
            _title('কোরিয়ান উচ্চারণের গতি'),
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
                      const Text('ধীর'),
                      const Spacer(),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.volume_up),
                        label: const Text('শুনুন'),
                        onPressed: () => speakKorean('안녕하세요'),
                      ),
                      const Spacer(),
                      const Text('দ্রুত'),
                    ],
                  ),
                ],
              ),
            ),
            _title('অ্যাপ'),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.info_outline),
              title: const Text('অ্যাপ ও ডেভেলপার সম্পর্কে'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AboutPage()),
              ),
            ),
            _title('ডেভেলপার (শুধু মালিকের জন্য)',
                'টোকেন দিলে আপনার যেকোনো সংশোধন (শব্দ, ছবি, গল্প, বই) নিজে থেকে সবার অ্যাপে যাবে'),
            const _DevSection(),
          ],
        ),
      ),
    );
  }
}


// থিম বাছাই: চাপ দিলে প্রিভিউ, "প্রয়োগ করুন" চাপলে চালু।
// ওনার টোকেন থাকলে কার্ডে ডিলিট বাটন — সার্ভার থেকেও মুছে যায়।
class _ThemeSection extends StatefulWidget {
  final double cardW;
  const _ThemeSection({required this.cardW});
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

  Widget _card(int i, bool sel, bool prev) {
    final p = kPresets[i];
    return GestureDetector(
      onTap: () => setState(() => preview = i),
      child: Stack(
        children: [
          Container(
            width: widget.cardW,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [p.bg1, p.bg2]),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: (sel || prev) ? p.primary : Colors.white24,
                  width: (sel || prev) ? 3 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 16,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(radius: 5, backgroundColor: p.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                            height: 6,
                            decoration: BoxDecoration(
                                color: p.soft.withOpacity(0.5),
                                borderRadius: BorderRadius.circular(3))),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(p.name,
                          maxLines: 2,
                          style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: p.text)),
                    ),
                    if (sel)
                      Icon(Icons.check_circle, color: p.primary, size: 13),
                  ],
                ),
              ],
            ),
          ),
          if (owner)
            Positioned(
              top: 2,
              right: 2,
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
    );
  }

  // ছোট ফোন-আকৃতির প্রিভিউ: ওই থিমে হোম ইন্টারফেস কেমন দেখাবে
  Widget _preview(int i) {
    final p = kPresets[i];
    Widget miniCard(String t, IconData ic) => Expanded(
          child: Container(
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
                color: p.card, borderRadius: BorderRadius.circular(14)),
            child: Column(
              children: [
                Icon(ic, color: p.primary, size: 22),
                const SizedBox(height: 4),
                Text(t, style: TextStyle(fontSize: 11, color: p.text)),
              ],
            ),
          ),
        );
    return Column(
      children: [
        Container(
          width: 230,
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.bg1, p.bg2]),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: p.primary, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('K-Learn Studio',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: p.text)),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [p.head1, p.head2]),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('আজও মজা করে কোরিয়ান শিখি!',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('গল্প • শব্দ • বই',
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.85),
                            fontSize: 11)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(children: [
                miniCard('শব্দ', Icons.menu_book),
                miniCard('গল্প', Icons.auto_stories),
                miniCard('বই', Icons.library_books),
              ]),
              Row(children: [
                miniCard('গ্রামার', Icons.rule),
                miniCard('অনুবাদক', Icons.translate),
                miniCard('নোটিশ', Icons.campaign),
              ]),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                    color: p.primary,
                    borderRadius: BorderRadius.circular(14)),
                child: const Text('শুরু করি ›',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 6),
              Text('সাধারণ লেখা এমন দেখাবে',
                  style: TextStyle(fontSize: 11, color: p.soft)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text('প্রিভিউ: ${p.name}',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        FilledButton.icon(
          icon: const Icon(Icons.check),
          label: const Text('প্রয়োগ করুন'),
          onPressed: () async {
            await AppSettings.setPreset(i);
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${p.name} থিম চালু হয়েছে')));
            }
          },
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
              _preview(prev),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final i in visible) _card(i, cur == i, prev == i),
                ],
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
