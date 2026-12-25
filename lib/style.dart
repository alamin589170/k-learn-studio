import 'package:flutter/material.dart';

// ---------- থিম প্রিসেট (প্রতিটিতে ২টি রঙের গ্রেডিয়েন্ট) ----------
class Preset {
  final String name;
  final bool dark;
  // কার্টুন থিম: গল্প/শব্দের ছবির স্টাইলে গোল প্লেট, নরম প্যাস্টেল কার্ড
  final bool cartoon;
  // কার্টুন দৃশ্যের ধরন: 0 ক্রিম 1 আকাশি 2 সবুজ 3 গোলাপি-কমলা 4 ডার্ক
  // 5 কোরিয়ান ঐতিহ্য 6 সমুদ্র 7 শীত 8 রাতের শহর, -1 সাধারণ থিম
  final int scene;
  final Color bg1, bg2, card, primary, head1, head2, text, soft, sheet;
  const Preset(this.name, this.dark, this.bg1, this.bg2, this.card,
      this.primary, this.head1, this.head2, this.text, this.soft, this.sheet,
      {this.cartoon = false, this.scene = -1});
}

const Color _gDark = Color(0x1FFFFFFF);
const Color _gLight = Color(0xA8FFFFFF);

// সার্ভার থিম (theme_remote) এই তালিকার রঙ বদলাতে পারে
List<Preset> kPresets = [
  // রেফারেন্স স্ক্রিনশটের থিম: গাঢ় নেভি + বেগুনি/গোলাপি আভা + কাচের কার্ড
  Preset('Studio Night', true, Color(0xFF0F152B), Color(0xFF1B2047), Color(0x1AFFFFFF),
      Color(0xFF8B7BFF), Color(0xFF5B4BDB), Color(0xFFB65CFF),
      Color(0xFFEAEFFF), Color(0xFF9AA4C7), Color(0xFF171C3A)),
  Preset('Midnight Blue', true, Color(0xFF0B1226), Color(0xFF17387A), _gDark,
      Color(0xFF4DA3FF), Color(0xFF1D4ED8), Color(0xFF38BDF8),
      Color(0xFFEAF2FF), Color(0xFF9FB4D6), Color(0xFF13224A)),
  Preset('Aurora Pink-Blue', true, Color(0xFF1B2A6B), Color(0xFFB83A7A), _gDark,
      Color(0xFF7DD3FC), Color(0xFF2563EB), Color(0xFFF472B6),
      Color(0xFFFFFFFF), Color(0xFFD6E4FF), Color(0xFF1E2A5A)),
  Preset('Crimson Sky', true, Color(0xFF0B1E4B), Color(0xFF7F1D2D), _gDark,
      Color(0xFF60A5FA), Color(0xFF1D4ED8), Color(0xFFEF4444),
      Color(0xFFFFFFFF), Color(0xFFD8E2F5), Color(0xFF1A2340)),
  Preset('Glass Night', true, Color(0xFF0B0B12), Color(0xFF23233A), _gDark,
      Color(0xFFF0ABFC), Color(0xFF38BDF8), Color(0xFFF472B6),
      Color(0xFFFFFFFF), Color(0xFFC7C9E8), Color(0xFF171724)),
  Preset('Violet Dusk', true, Color(0xFF171033), Color(0xFF45349A), _gDark,
      Color(0xFFB79CFF), Color(0xFF6D3BFF), Color(0xFFC25CFF),
      Color(0xFFF1ECFF), Color(0xFFB4A9DC), Color(0xFF241A55)),
  Preset('Ocean Teal', true, Color(0xFF061E26), Color(0xFF0E5A66), _gDark,
      Color(0xFF34E0C4), Color(0xFF0EA5A5), Color(0xFF2563EB),
      Color(0xFFE6FBF8), Color(0xFF9CC9C6), Color(0xFF0B3640)),
  Preset('Rose Aurora', true, Color(0xFF230C2E), Color(0xFF702370), _gDark,
      Color(0xFFFF7EB8), Color(0xFFE0338A), Color(0xFF8B3DFF),
      Color(0xFFFFEAF5), Color(0xFFD2A6C4), Color(0xFF3A1245)),
  Preset('Sunset Ember', true, Color(0xFF24100C), Color(0xFF80321C), _gDark,
      Color(0xFFFFB066), Color(0xFFF0592A), Color(0xFFFFA32B),
      Color(0xFFFFF0E6), Color(0xFFD9B3A0), Color(0xFF3C1A12)),
  Preset('Emerald Night', true, Color(0xFF061A14), Color(0xFF14604A), _gDark,
      Color(0xFF52E8A0), Color(0xFF0F9D6B), Color(0xFF2EC4B6),
      Color(0xFFE7FFF4), Color(0xFF9FCDB9), Color(0xFF0C3326)),
  Preset('Classic Navy-Orange', true, Color(0xFF14213D), Color(0xFF5A2F2A),
      _gDark, Color(0xFFFFA94D), Color(0xFF1F3A68), Color(0xFFE07A2F),
      Color(0xFFF5EEE4), Color(0xFFC4B8A8), Color(0xFF23304D)),
  Preset('Crystal Sky (Light)', false, Color(0xFFD6E8FF), Color(0xFFF1E4FF),
      _gLight, Color(0xFF2F6BFF), Color(0xFF3B82F6), Color(0xFF8B5CF6),
      Color(0xFF14213D), Color(0xFF5C6B8A), Color(0xFFF4F7FF)),
  Preset('Peach Blossom (Light)', false, Color(0xFFFFE6D6), Color(0xFFFFD6EA),
      _gLight, Color(0xFFE2573B), Color(0xFFFF7A59), Color(0xFFE0508F),
      Color(0xFF3B1E1A), Color(0xFF8A6359), Color(0xFFFFF6F0)),
  Preset('Mint Breeze (Light)', false, Color(0xFFD3F4E8), Color(0xFFD6E6FF),
      _gLight, Color(0xFF14967F), Color(0xFF10B981), Color(0xFF3B82F6),
      Color(0xFF10302A), Color(0xFF56756D), Color(0xFFF2FCF8)),
  Preset('Warm Cream (Reading)', false, Color(0xFFF6ECDC), Color(0xFFE9D6B6),
      _gLight, Color(0xFFB4532A), Color(0xFF6B3A22), Color(0xFFB4532A),
      Color(0xFF2B2118), Color(0xFF7A6A5C), Color(0xFFFFF8EC)),
  Preset('High Contrast Dark', true, Color(0xFF000000), Color(0xFF000000),
      Color(0x24FFFFFF), Color(0xFFFFD60A), Color(0xFF1A1A1A),
      Color(0xFF3A3A3A), Color(0xFFFFFFFF), Color(0xFFD0D0D0),
      Color(0xFF111111)),
  Preset('High Contrast Light', false, Color(0xFFFFFFFF), Color(0xFFFFFFFF),
      Color(0xFFF2F2F2), Color(0xFF0B3D91), Color(0xFF0B3D91),
      Color(0xFF0B3D91), Color(0xFF000000), Color(0xFF333333),
      Color(0xFFFFFFFF)),
  // ৯ সিউল রাত: ব্যবহারকারীর দেওয়া Seoul রাতের ছবি ব্যাকগ্রাউন্ডে
  // (assets/seoul-night.jpg.b64), হালকা গাঢ় overlay-তে লেখা পড়া যায়।
  // ডিফল্ট নয় — সেটিংস থেকে বেছে নিলেই আসবে।
  Preset('Seoul Night (সিউল রাত)', true, Color(0xFF0A0E1A),
      Color(0xFF141B30), Color(0x1FFFFFFF), Color(0xFF7DD3FC),
      Color(0xFF1D4ED8), Color(0xFF38BDF8), Color(0xFFFFFFFF),
      Color(0xFFC9D4EC), Color(0xFF121A2E),
      scene: 9),
  // নমুনা ১: গাঢ় বেগুনি মহাজাগতিক ব্যাকগ্রাউন্ড + জীবন্ত iPhone আইকন
  Preset('নমুনা ১ — Cosmic iPhone', true, Color(0xFF07031F),
      Color(0xFF3B0A6E), Color(0x1FFFFFFF), Color(0xFFA855F7),
      Color(0xFF6D28D9), Color(0xFFEC4899), Color(0xFFFFFFFF),
      Color(0xFFC4B5FD), Color(0xFF160B36),
      scene: 10),
  // নমুনা ৪: হালকা প্যাস্টেল গ্লাসমরফিজম
  Preset('নমুনা ৪ — Glass Pastel', false, Color(0xFFFDE8F3),
      Color(0xFFD9F2FF), Color(0xA8FFFFFF), Color(0xFF7C6CF0),
      Color(0xFF38BDF8), Color(0xFFF472B6), Color(0xFF1E2440),
      Color(0xFF5B6478), Color(0xFFFFFFFF),
      scene: 11),
  // নমুনা ৫: ক্রিম নিওমরফিক নরম
  Preset('নমুনা ৫ — Neumorphic Cream', false, Color(0xFFF7EFE3),
      Color(0xFFEFE3D3), Color(0xFFFFF9EF), Color(0xFFE58E73),
      Color(0xFF8FA8E8), Color(0xFFF2A488), Color(0xFF3A332C),
      Color(0xFF7A6F63), Color(0xFFFFF9EF),
      scene: 12),
];

// Seoul Night preset-এর index (তালিকার শেষে) — শুধু পছন্দের থিম, ডিফল্ট নয়
const int kSeoulPreset = 17;
const int kSample1Preset = 18;
const int kSample4Preset = 19;
const int kSample5Preset = 20;

// ডিফল্ট থিম: Glass Night (ওয়ালপেপার ছাড়া)
const int kGlassNightPreset = 4;

// দিন/রাত বদলের ডিফল্ট থিম
const int kDefaultDark = kGlassNightPreset;
const int kDefaultLight = 11;

// সার্ভার (data/theme.json deletedThemes) থেকে মুছে ফেলা থিমের নাম।
// ওনার সেটিংস থেকে ডিলিট করলে সবার অ্যাপ থেকে ওই থিম সরে যায়।
// index বদলায় না বলে সেভ করা পছন্দ ভাঙে না; শুধু তালিকায় দেখা যায় না।
Set<String> kDeletedThemes = <String>{};

bool presetDeleted(int i) =>
    i >= 0 && i < kPresets.length && kDeletedThemes.contains(kPresets[i].name);

// চলমান/ডিফল্ট থিম মুছে গেলে নিরাপদ থিম
int safeFallbackPreset() {
  if (!presetDeleted(kGlassNightPreset)) return kGlassNightPreset;
  for (var i = 0; i < kPresets.length; i++) {
    if (!presetDeleted(i)) return i;
  }
  return kGlassNightPreset;
}

// ---------- থিমের সঙ্গে বাঁধা রঙ ----------
class Pal extends ThemeExtension<Pal> {
  final Color card, head1, head2, soft, border;
  final Color primary, bg1, bg2, text, sheet;
  final bool cartoon;
  final int scene;
  const Pal(
      {required this.card,
      required this.head1,
      required this.head2,
      required this.soft,
      required this.border,
      this.primary = const Color(0xFF4DA3FF),
      this.bg1 = const Color(0xFF0B1226),
      this.bg2 = const Color(0xFF17387A),
      this.text = const Color(0xFFEAF2FF),
      this.sheet = const Color(0xFF13224A),
      this.cartoon = false,
      this.scene = -1});

  @override
  Pal copyWith(
          {Color? card,
          Color? head1,
          Color? head2,
          Color? soft,
          Color? border,
          Color? primary,
          Color? bg1,
          Color? bg2,
          Color? text,
          Color? sheet,
          bool? cartoon,
          int? scene}) =>
      Pal(
        card: card ?? this.card,
        head1: head1 ?? this.head1,
        head2: head2 ?? this.head2,
        soft: soft ?? this.soft,
        border: border ?? this.border,
        primary: primary ?? this.primary,
        bg1: bg1 ?? this.bg1,
        bg2: bg2 ?? this.bg2,
        text: text ?? this.text,
        sheet: sheet ?? this.sheet,
        cartoon: cartoon ?? this.cartoon,
        scene: scene ?? this.scene,
      );

  @override
  Pal lerp(ThemeExtension<Pal>? other, double t) {
    if (other is! Pal) return this;
    return Pal(
      card: Color.lerp(card, other.card, t)!,
      head1: Color.lerp(head1, other.head1, t)!,
      head2: Color.lerp(head2, other.head2, t)!,
      soft: Color.lerp(soft, other.soft, t)!,
      border: Color.lerp(border, other.border, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      bg1: Color.lerp(bg1, other.bg1, t)!,
      bg2: Color.lerp(bg2, other.bg2, t)!,
      text: Color.lerp(text, other.text, t)!,
      sheet: Color.lerp(sheet, other.sheet, t)!,
      cartoon: t < 0.5 ? cartoon : other.cartoon,
      scene: t < 0.5 ? scene : other.scene,
    );
  }
}

const Pal _defaultPal = Pal(
  card: Color(0x1FFFFFFF),
  head1: Color(0xFF1D4ED8),
  head2: Color(0xFF38BDF8),
  soft: Color(0xFF9FB4D6),
  border: Color(0x2EFFFFFF),
);

Pal palOf(BuildContext c) => Theme.of(c).extension<Pal>() ?? _defaultPal;

bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
bool isCartoon(BuildContext c) => palOf(c).cartoon;
int sceneOf(BuildContext c) => palOf(c).scene;
Color cardBg(BuildContext c) => palOf(c).card;
Color softText(BuildContext c) => palOf(c).soft;
Color head1(BuildContext c) => palOf(c).head1;
Color head2(BuildContext c) => palOf(c).head2;

List<BoxShadow> softShadow(BuildContext c) {
  final p = palOf(c);
  if (p.cartoon) {
    return [
      BoxShadow(
        color: p.primary.withOpacity(isDark(c) ? 0.35 : 0.20),
        blurRadius: 14,
        offset: const Offset(0, 5),
      ),
      BoxShadow(
        color: Colors.black.withOpacity(isDark(c) ? 0.25 : 0.05),
        blurRadius: 6,
        offset: const Offset(0, 2),
      ),
    ];
  }
  return [
    BoxShadow(
      color: Colors.black.withOpacity(isDark(c) ? 0.22 : 0.06),
      blurRadius: 8,
      offset: const Offset(0, 3),
    ),
  ];
}

// তালিকার সারির জন্য হালকা কার্ড (ছায়া ছাড়া, স্ক্রল দ্রুত)
BoxDecoration flatDeco(BuildContext c, [double radius = 24]) {
  final p = palOf(c);
  if (p.cartoon) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          p.card,
          Color.alphaBlend(p.head2.withOpacity(isDark(c) ? 0.22 : 0.13), p.card),
        ],
      ),
      borderRadius: BorderRadius.circular(radius + 8),
      border: Border.all(color: p.border, width: 1.8),
      boxShadow: softShadow(c),
    );
  }
  return BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [p.card, p.card.withOpacity(p.card.opacity * 0.55)],
    ),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: p.border, width: 1),
  );
}

// ক্রিস্টাল কার্ড (স্বচ্ছ গ্রেডিয়েন্ট + আলোর বর্ডার)
BoxDecoration cardDeco(BuildContext c, [double radius = 24, Color? color]) {
  final p = palOf(c);
  if (p.cartoon) {
    return BoxDecoration(
      color: color,
      gradient: color == null
          ? LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                p.card,
                Color.alphaBlend(
                    p.head1.withOpacity(isDark(c) ? 0.20 : 0.10), p.card),
              ],
            )
          : null,
      borderRadius: BorderRadius.circular(radius + 8),
      border: Border.all(color: p.border, width: 1.8),
      boxShadow: softShadow(c),
    );
  }
  return BoxDecoration(
    color: color,
    gradient: color == null
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [p.card, p.card.withOpacity(p.card.opacity * 0.55)],
          )
        : null,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: p.border, width: 1),
    boxShadow: softShadow(c),
  );
}

// ক্রিস্টাল কাচের বাক্স (ব্লার ছাড়া, তাই ল্যাগ হয় না)
class Glass extends StatelessWidget {
  final Widget child;
  final double radius;
  final double blur;
  final EdgeInsetsGeometry? padding;
  final Gradient? gradient;
  const Glass(
      {super.key,
      required this.child,
      this.radius = 24,
      this.blur = 0,
      this.padding,
      this.gradient});

  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    final r = BorderRadius.circular(p.cartoon ? radius + 6 : radius);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: r,
        border: Border.all(color: p.border, width: p.cartoon ? 1.5 : 1),
        gradient: gradient ??
            (p.cartoon
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      p.card,
                      Color.alphaBlend(
                          p.head2.withOpacity(
                              Theme.of(context).brightness == Brightness.dark
                                  ? 0.20
                                  : 0.12),
                          p.card),
                    ],
                  )
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      p.card,
                      p.card.withOpacity(p.card.opacity * 0.55)
                    ],
                  )),
        boxShadow: softShadow(context),
      ),
      child: child,
    );
  }
}

// পেজ বদলের নরম ফেড-স্লাইড
class GlassTransitions extends PageTransitionsBuilder {
  const GlassTransitions();
  @override
  Widget buildTransitions<T>(
      PageRoute<T> route,
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero)
            .animate(curved),
        child: child,
      ),
    );
  }
}

LinearGradient headGradient(BuildContext c) => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [palOf(c).head1, palOf(c).head2],
    );

// প্রিসেট থেকে ThemeData
ThemeData buildTheme(Preset p, int accent) {
  final primary = accent == 0 ? p.primary : Color(accent);
  final base = ColorScheme.fromSeed(
    seedColor: primary,
    brightness: p.dark ? Brightness.dark : Brightness.light,
  );
  final cs = base.copyWith(
    primary: primary,
    surface: p.sheet,
    onSurface: p.text,
    onSurfaceVariant: p.soft,
    surfaceContainerLowest: p.sheet,
    surfaceContainerLow: p.sheet,
    surfaceContainer: p.sheet,
    surfaceContainerHigh: p.sheet,
    surfaceContainerHighest: p.sheet,
  );
  const tr = FadeUpwardsPageTransitionsBuilder();
  final t = ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: p.sheet,
    iconTheme: IconThemeData(color: p.text),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: tr,
      TargetPlatform.iOS: tr,
      TargetPlatform.linux: tr,
      TargetPlatform.macOS: tr,
      TargetPlatform.windows: tr,
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: p.cartoon ? p.sheet : Colors.transparent,
      foregroundColor: p.text,
      scrolledUnderElevation: 0,
      elevation: p.cartoon ? 2 : 0,
      shadowColor: p.cartoon ? primary.withOpacity(0.30) : null,
      centerTitle: true,
      shape: p.cartoon
          ? const RoundedRectangleBorder(
              borderRadius:
                  BorderRadius.vertical(bottom: Radius.circular(24)))
          : null,
      titleTextStyle: TextStyle(
        color: p.text,
        fontSize: 20,
        fontWeight: FontWeight.bold,
        shadows: p.cartoon
            ? [Shadow(color: primary.withOpacity(0.35), offset: const Offset(0, 1.5), blurRadius: 3)]
            : null,
      ),
      iconTheme: IconThemeData(color: p.cartoon ? primary : p.text),
    ),
  );
  final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(p.cartoon ? 20 : 14));
  final cartoonText = p.cartoon
      ? t.textTheme.apply(bodyColor: p.text, displayColor: p.text).copyWith(
          headlineLarge: t.textTheme.headlineLarge?.copyWith(
              color: p.text, fontWeight: FontWeight.bold,
              shadows: [Shadow(color: primary.withOpacity(0.35), offset: const Offset(0, 2), blurRadius: 4)]),
          headlineMedium: t.textTheme.headlineMedium?.copyWith(
              color: p.text, fontWeight: FontWeight.bold,
              shadows: [Shadow(color: primary.withOpacity(0.30), offset: const Offset(0, 1.5), blurRadius: 3)]),
          titleLarge: t.textTheme.titleLarge?.copyWith(
              color: p.text, fontWeight: FontWeight.bold,
              shadows: [Shadow(color: p.head2.withOpacity(0.30), offset: const Offset(0, 1.5), blurRadius: 3)]),
          titleMedium: t.textTheme.titleMedium
              ?.copyWith(color: p.text, fontWeight: FontWeight.w700),
          titleSmall: t.textTheme.titleSmall
              ?.copyWith(color: p.text, fontWeight: FontWeight.w700),
          bodyLarge: t.textTheme.bodyLarge?.copyWith(color: p.text),
          bodyMedium: t.textTheme.bodyMedium?.copyWith(color: p.text),
          bodySmall: t.textTheme.bodySmall?.copyWith(color: p.soft),
          labelLarge: t.textTheme.labelLarge
              ?.copyWith(color: p.text, fontWeight: FontWeight.w700),
        )
      : t.textTheme.apply(bodyColor: p.text, displayColor: p.text);
  return t.copyWith(
    textTheme: cartoonText,
    listTileTheme: p.cartoon
        ? ListTileThemeData(
            tileColor: p.card,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: p.soft.withOpacity(0.30), width: 1.5)),
            iconColor: primary,
            textColor: p.text,
            titleTextStyle: TextStyle(
                color: p.text, fontSize: 16, fontWeight: FontWeight.w700),
            subtitleTextStyle: TextStyle(color: p.soft, fontSize: 13),
          )
        : null,
    tabBarTheme: p.cartoon
        ? TabBarThemeData(
            labelColor: primary,
            unselectedLabelColor: p.soft,
            indicator: BoxDecoration(
              color: primary.withOpacity(0.18),
              borderRadius: BorderRadius.circular(16),
            ),
            labelStyle: const TextStyle(fontWeight: FontWeight.bold),
          )
        : null,
    switchTheme: p.cartoon
        ? SwitchThemeData(
            thumbColor: WidgetStatePropertyAll(primary),
            trackColor: WidgetStatePropertyAll(primary.withOpacity(0.30)),
          )
        : null,
    sliderTheme: p.cartoon
        ? SliderThemeData(
            activeTrackColor: primary,
            thumbColor: primary,
            inactiveTrackColor: primary.withOpacity(0.25),
          )
        : null,
    progressIndicatorTheme: p.cartoon
        ? ProgressIndicatorThemeData(color: primary)
        : null,
    dividerTheme: p.cartoon
        ? DividerThemeData(color: p.soft.withOpacity(0.30), thickness: 1.2)
        : null,
    drawerTheme: p.cartoon
        ? DrawerThemeData(
            backgroundColor: p.sheet,
            shape: const RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.horizontal(right: Radius.circular(28))),
          )
        : null,
    popupMenuTheme: p.cartoon
        ? PopupMenuThemeData(
            color: p.sheet,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
            textStyle: TextStyle(color: p.text),
          )
        : null,
    snackBarTheme: p.cartoon
        ? SnackBarThemeData(
            backgroundColor: primary,
            contentTextStyle: const TextStyle(color: Colors.white),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18)),
            behavior: SnackBarBehavior.floating,
          )
        : null,
    // কার্টুন থিমে সব পেজের বাটন/কার্ড/চিপ/ইনপুট গোল প্লেট ধরনের
    cardTheme: p.cartoon
        ? CardThemeData(
            color: p.card,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(
                  color: p.dark
                      ? Colors.white.withOpacity(0.16)
                      : p.soft.withOpacity(0.35),
                  width: 1.5),
            ),
          )
        : null,
    chipTheme: p.cartoon
        ? ChipThemeData(
            backgroundColor: p.card,
            side: BorderSide(color: p.soft.withOpacity(0.35)),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            labelStyle: TextStyle(color: p.text),
          )
        : null,
    inputDecorationTheme: p.cartoon
        ? InputDecorationTheme(
            filled: true,
            fillColor: p.card,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: p.soft.withOpacity(0.35)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: p.soft.withOpacity(0.35)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: primary, width: 1.8),
            ),
          )
        : null,
    elevatedButtonTheme: p.cartoon
        ? ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: shape))
        : null,
    filledButtonTheme: p.cartoon
        ? FilledButtonThemeData(
            style: FilledButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                shape: shape))
        : null,
    outlinedButtonTheme: p.cartoon
        ? OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
                foregroundColor: p.text,
                backgroundColor: p.card,
                side: BorderSide(color: p.soft.withOpacity(0.4)),
                shape: shape))
        : null,
    textButtonTheme: p.cartoon
        ? TextButtonThemeData(
            style: TextButton.styleFrom(
                foregroundColor: primary,
                textStyle: const TextStyle(fontWeight: FontWeight.bold),
                shape: shape))
        : null,
    iconButtonTheme: p.cartoon
        ? IconButtonThemeData(
            style: IconButton.styleFrom(foregroundColor: p.text))
        : null,
    navigationBarTheme: p.cartoon
        ? NavigationBarThemeData(
            backgroundColor: p.sheet,
            elevation: 8,
            shadowColor: primary.withOpacity(0.35),
            indicatorColor: primary.withOpacity(0.28),
            labelTextStyle: WidgetStatePropertyAll(
                TextStyle(color: p.text, fontSize: 12)),
            iconTheme:
                WidgetStatePropertyAll(IconThemeData(color: p.text)),
          )
        : null,
    bottomNavigationBarTheme: p.cartoon
        ? BottomNavigationBarThemeData(
            backgroundColor: p.sheet,
            selectedItemColor: primary,
            unselectedItemColor: p.soft,
          )
        : null,
    floatingActionButtonTheme: p.cartoon
        ? FloatingActionButtonThemeData(
            backgroundColor: primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
          )
        : null,
    dialogTheme: p.cartoon
        ? DialogThemeData(
            backgroundColor: p.sheet,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26)),
          )
        : null,
    bottomSheetTheme: p.cartoon
        ? BottomSheetThemeData(
            backgroundColor: p.sheet,
            shape: const RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.vertical(top: Radius.circular(26))),
          )
        : null,
    extensions: [
      Pal(
        card: p.card,
        head1: p.head1,
        head2: accent == 0 ? p.head2 : Color(accent),
        soft: p.soft,
        primary: primary,
        bg1: p.bg1,
        bg2: p.bg2,
        text: p.text,
        sheet: p.sheet,
        cartoon: p.cartoon,
        scene: p.scene,
        border: p.cartoon
            ? (p.dark
                ? primary.withOpacity(0.55)
                : p.soft.withOpacity(0.38))
            : (p.dark
                ? Colors.white.withOpacity(0.18)
                : Colors.white.withOpacity(0.85)),
      ),
    ],
  );
}

// বাংলা বা ইংরেজি সংখ্যা থেকে পূর্ণসংখ্যা
int? parseNum(String s) {
  const bn = '০১২৩৪৫৬৭৮৯';
  final b = StringBuffer();
  for (final ch in s.trim().split('')) {
    final i = bn.indexOf(ch);
    b.write(i >= 0 ? '$i' : ch);
  }
  return int.tryParse(b.toString());
}

class IconCircle extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconCircle(
      {super.key, required this.icon, required this.color, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final cartoon = isCartoon(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, color.withOpacity(0.72)],
        ),
        border: cartoon
            ? Border.all(color: Colors.white.withOpacity(0.85), width: 2.5)
            : null,
        boxShadow: cartoon
            ? [
                BoxShadow(
                    color: color.withOpacity(0.45),
                    blurRadius: 10,
                    offset: const Offset(0, 4))
              ]
            : null,
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.5),
    );
  }
}

// ---------- নমুনা-ধাঁচের মেনু আইকন (কোডে আঁকা, asset লাগে না) ----------
// kind: vocab flash verb voice daily grammar quiz saved numbers
//       connected web library kiip
class MenuArtIcon extends StatelessWidget {
  final String kind;
  final double size;
  const MenuArtIcon(this.kind, {super.key, this.size = 52});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _MenuArtPainter(kind)),
      );
}

String menuArtKind(String title, String asset) {
  if (asset.contains('vocab')) return 'vocab';
  if (asset.contains('flash')) return 'flash';
  if (asset.contains('verb')) return 'verb';
  if (asset.contains('voice')) return 'voice';
  if (asset.contains('chat')) return 'daily';
  if (asset.contains('quiz')) return 'quiz';
  if (asset.contains('saved')) return 'saved';
  if (asset.contains('numbers')) return 'numbers';
  if (asset.contains('apps')) return 'connected';
  if (asset.contains('web')) return 'web';
  if (title.contains('KIIP')) return 'kiip';
  if (title.contains('বইয়ের')) return 'library';
  return 'grammar';
}

class _MenuArtPainter extends CustomPainter {
  final String kind;
  const _MenuArtPainter(this.kind);

  Paint _f(Color c) => Paint()..color = c;
  Paint _s(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round;

  void _rr(Canvas cv, Rect r, double rad, Color c) =>
      cv.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(rad)), _f(c));
  void _poly(Canvas cv, List<Offset> pts, Color c) {
    final p = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final o in pts.skip(1)) {
      p.lineTo(o.dx, o.dy);
    }
    p.close();
    cv.drawPath(p, _f(c));
  }

  void _text(Canvas cv, String t, Offset at, double fs, Color c,
      {FontWeight w = FontWeight.w900}) {
    final tp = TextPainter(
      text: TextSpan(
          text: t,
          style: TextStyle(fontSize: fs, fontWeight: w, color: c, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(cv, at - Offset(tp.width / 2, tp.height / 2));
  }

  void _book(Canvas cv, Rect r, Color cover) {
    _rr(cv, r.translate(0, 3), 4, cover);
    _rr(cv, Rect.fromLTRB(r.left + 4, r.top + 3, r.right - 2, r.bottom - 2),
        3, Colors.white);
    cv.drawLine(Offset(r.left + 8, r.center.dy),
        Offset(r.right - 8, r.center.dy), _s(const Color(0xFFB9C4D6), 2));
  }

  void _globe(Canvas cv, Offset c, double r, {bool www = false}) {
    cv.drawCircle(c, r, _f(const Color(0xFF1D7FE0)));
    cv.drawCircle(
        c, r, _s(const Color(0xFFBFE3FF), 2.5));
    // মহাদেশের ছোপ
    cv.drawCircle(c + Offset(-r * .38, -r * .30), r * .30,
        _f(const Color(0xFF43C465)));
    cv.drawCircle(c + Offset(r * .30, -r * .05), r * .34,
        _f(const Color(0xFF7ED957)));
    cv.drawCircle(c + Offset(-r * .05, r * .48), r * .26,
        _f(const Color(0xFF43C465)));
    cv.drawOval(Rect.fromCenter(center: c, width: r * .9, height: r * 2),
        _s(Colors.white.withOpacity(.75), 1.8));
    cv.drawLine(c + Offset(-r, 0), c + Offset(r, 0),
        _s(Colors.white.withOpacity(.75), 1.8));
    if (www) {
      _rr(cv, Rect.fromCenter(center: c, width: r * 1.9, height: r * .62), 4,
          const Color(0xFF0B4FA8));
      _text(cv, 'WWW', c, r * .52, Colors.white);
    }
  }

  @override
  void paint(Canvas cv, Size size) {
    cv.save();
    cv.scale(size.width / 100, size.height / 100);
    // নরম মাটির ছায়া (3D ভাব)
    cv.drawOval(const Rect.fromLTRB(14, 84, 86, 96),
        _f(Colors.black.withOpacity(.28)));
    switch (kind) {
      case 'vocab': // খোলা বই + 가
        _poly(cv, const [Offset(50, 30), Offset(14, 20), Offset(14, 76),
          Offset(50, 86)], const Color(0xFFD92B3A));
        _poly(cv, const [Offset(50, 30), Offset(86, 20), Offset(86, 76),
          Offset(50, 86)], const Color(0xFFB81F30));
        _poly(cv, const [Offset(50, 27), Offset(18, 18), Offset(18, 70),
          Offset(50, 80)], Colors.white);
        _poly(cv, const [Offset(50, 27), Offset(82, 18), Offset(82, 70),
          Offset(50, 80)], const Color(0xFFF2F6FF));
        cv.drawLine(const Offset(50, 27), const Offset(50, 80),
            _s(const Color(0xFFC9D4E8), 2));
        for (var i = 0; i < 3; i++) {
          cv.drawLine(Offset(25, 34.0 + i * 11), Offset(43, 38.0 + i * 11),
              _s(const Color(0xFF9FB2CC), 2.4));
        }
        _text(cv, '가', const Offset(66, 46), 30, const Color(0xFF155EEF));
        break;
      case 'flash': // স্তূপ ছবির কার্ড, পাহাড়+সূর্য
        cv.save();
        cv.translate(50, 52);
        cv.rotate(-.16);
        _rr(cv, const Rect.fromLTRB(-34, -30, 30, 32), 8,
            const Color(0xFF9FD8FF));
        cv.restore();
        _rr(cv, const Rect.fromLTRB(24, 14, 84, 82), 9, Colors.white);
        _rr(cv, const Rect.fromLTRB(30, 20, 78, 76), 6,
            const Color(0xFFBFE6FF));
        cv.drawCircle(const Offset(66, 34), 8, _f(const Color(0xFFFFC531)));
        _poly(cv, const [Offset(30, 76), Offset(48, 44), Offset(60, 62),
          Offset(68, 50), Offset(78, 76)], const Color(0xFF2E9E63));
        _text(cv, '3D', const Offset(30, 88), 17, Colors.white);
        break;
      case 'verb': // স্ক্রল + সোনালি পালক
        _rr(cv, const Rect.fromLTRB(16, 18, 68, 82), 7,
            const Color(0xFFF6E3B8));
        _rr(cv, const Rect.fromLTRB(12, 12, 72, 26), 7,
            const Color(0xFFE8C98A));
        _rr(cv, const Rect.fromLTRB(12, 74, 72, 88), 7,
            const Color(0xFFE8C98A));
        for (var i = 0; i < 4; i++) {
          cv.drawLine(Offset(25, 36.0 + i * 10), Offset(59, 36.0 + i * 10),
              _s(const Color(0xFFB08A4F), 2.6));
        }
        final feather = Path()
          ..moveTo(58, 86)
          ..quadraticBezierTo(62, 40, 92, 12)
          ..quadraticBezierTo(94, 52, 66, 82)
          ..close();
        cv.drawPath(feather, _f(const Color(0xFFFFB81C)));
        cv.drawLine(const Offset(58, 88), const Offset(90, 16),
            _s(const Color(0xFFB96A00), 2.6));
        break;
      case 'voice': // মাইক + শব্দতরঙ্গ
        _rr(cv, const Rect.fromLTRB(38, 12, 62, 58), 12,
            const Color(0xFF26324D));
        _rr(cv, const Rect.fromLTRB(44, 18, 56, 40), 6,
            const Color(0xFFFF5C8A));
        cv.drawArc(const Rect.fromLTRB(28, 34, 72, 78), 0, 3.14159, false,
            _s(const Color(0xFF26324D), 5));
        cv.drawLine(const Offset(50, 78), const Offset(50, 88),
            _s(const Color(0xFF26324D), 5));
        cv.drawLine(const Offset(36, 90), const Offset(64, 90),
            _s(const Color(0xFF26324D), 5));
        for (var i = 0; i < 2; i++) {
          cv.drawArc(Rect.fromLTRB(64.0 + i * 9, 26.0 - i * 7,
                  92.0 + i * 4, 58.0 + i * 7),
              -.9, 1.8, false, _s(const Color(0xFF19C2B8), 4));
        }
        break;
      case 'daily': // হেডফোন পরা মেয়ে + শব্দতরঙ্গ
        _poly(cv, const [Offset(28, 92), Offset(26, 34), Offset(42, 14),
          Offset(62, 20), Offset(66, 92)], const Color(0xFF2B211C));
        cv.drawCircle(const Offset(47, 44), 19, _f(const Color(0xFFFFD9BE)));
        _poly(cv, const [Offset(28, 42), Offset(32, 20), Offset(52, 16),
          Offset(64, 30), Offset(60, 44), Offset(52, 28), Offset(38, 30)],
            const Color(0xFF2B211C));
        cv.drawCircle(const Offset(41, 45), 2.4, _f(Colors.black87));
        cv.drawCircle(const Offset(54, 45), 2.4, _f(Colors.black87));
        cv.drawArc(const Rect.fromLTRB(42, 50, 54, 60), .3, 2.4, false,
            _s(const Color(0xFFD6455B), 2.6));
        cv.drawArc(const Rect.fromLTRB(24, 22, 72, 66), 3.35, 2.7, false,
            _s(const Color(0xFF2E6BFF), 6));
        _rr(cv, const Rect.fromLTRB(20, 40, 32, 62), 6,
            const Color(0xFF57A8FF));
        _rr(cv, const Rect.fromLTRB(62, 40, 74, 62), 6,
            const Color(0xFF57A8FF));
        _poly(cv, const [Offset(26, 92), Offset(34, 70), Offset(62, 70),
          Offset(70, 92)], const Color(0xFFF4F7F2));
        for (var i = 0; i < 2; i++) {
          cv.drawArc(Rect.fromLTRB(70.0 + i * 8, 30.0 - i * 6,
                  94.0 + i * 3, 56.0 + i * 6),
              -.9, 1.8, false, _s(const Color(0xFF19E3C2), 4));
        }
        break;
      case 'grammar': // গ্র্যাজুয়েশন টুপি + বইয়ের স্তূপ
        _book(cv, const Rect.fromLTRB(22, 68, 78, 84),
            const Color(0xFF14919B));
        _book(cv, const Rect.fromLTRB(26, 54, 74, 70),
            const Color(0xFFF2A81D));
        _poly(cv, const [Offset(50, 14), Offset(90, 34), Offset(50, 54),
          Offset(10, 34)], const Color(0xFF17202E));
        _poly(cv, const [Offset(32, 44), Offset(68, 44), Offset(68, 60),
          Offset(50, 68), Offset(32, 60)], const Color(0xFF26324D));
        cv.drawLine(const Offset(86, 36), const Offset(86, 58),
            _s(const Color(0xFFFFC531), 3.4));
        cv.drawCircle(const Offset(86, 62), 5, _f(const Color(0xFFFFC531)));
        break;
      case 'quiz': // ক্লিপবোর্ড + টিক + পেন্সিল
        _rr(cv, const Rect.fromLTRB(22, 16, 72, 88), 7,
            const Color(0xFF26324D));
        _rr(cv, const Rect.fromLTRB(27, 24, 67, 84), 5, Colors.white);
        _rr(cv, const Rect.fromLTRB(40, 10, 54, 26), 5,
            const Color(0xFFF2A81D));
        cv.drawCircle(const Offset(47, 16), 3.4, _f(Colors.white));
        for (var i = 0; i < 3; i++) {
          final y = 40.0 + i * 15;
          cv.drawLine(Offset(33, y), Offset(38, y + 5),
              _s(const Color(0xFF19A974), 3.4));
          cv.drawLine(Offset(38, y + 5), Offset(45, y - 5),
              _s(const Color(0xFF19A974), 3.4));
          cv.drawLine(Offset(49, y), Offset(62, y),
              _s(const Color(0xFF9FB2CC), 3));
        }
        cv.save();
        cv.translate(72, 62);
        cv.rotate(.7);
        _rr(cv, const Rect.fromLTRB(-6, -34, 6, 22), 3,
            const Color(0xFFFFB81C));
        _poly(cv, const [Offset(-6, 22), Offset(6, 22), Offset(0, 36)],
            const Color(0xFFFFD9BE));
        cv.restore();
        break;
      case 'saved': // সোনালি বুকমার্ক + তারা
        _poly(cv, const [Offset(28, 12), Offset(72, 12), Offset(72, 90),
          Offset(50, 72), Offset(28, 90)], const Color(0xFFFFB81C));
        _poly(cv, const [Offset(34, 18), Offset(66, 18), Offset(66, 80),
          Offset(50, 66), Offset(34, 80)], const Color(0xFFFFC94D));
        final star = Path();
        for (var i = 0; i < 10; i++) {
          final r = i.isEven ? 15.0 : 6.5;
          final a = -1.5708 + i * .6283;
          final o = Offset(50 + r * _cos(a), 42 + r * _sin(a));
          if (i == 0) {
            star.moveTo(o.dx, o.dy);
          } else {
            star.lineTo(o.dx, o.dy);
          }
        }
        star.close();
        cv.drawPath(star, _f(Colors.white));
        break;
      case 'numbers': // ক্যালেন্ডার 31
        _rr(cv, const Rect.fromLTRB(18, 20, 82, 88), 9, Colors.white);
        _rr(cv, const Rect.fromLTRB(18, 20, 82, 42), 9,
            const Color(0xFFE53935));
        cv.drawRect(const Rect.fromLTRB(18, 34, 82, 42),
            _f(const Color(0xFFE53935)));
        for (final x in [34.0, 66.0]) {
          cv.drawCircle(Offset(x, 18), 6, _f(const Color(0xFF26324D)));
          cv.drawCircle(Offset(x, 18), 2.6, _f(Colors.white));
        }
        _text(cv, '31', const Offset(50, 66), 38, const Color(0xFF123A7A));
        break;
      case 'connected': // গ্লোব + ম্যাগনিফাইং গ্লাস
        _globe(cv, const Offset(44, 48), 34);
        cv.drawCircle(const Offset(68, 64), 17,
            _f(Colors.white.withOpacity(.28)));
        cv.drawCircle(const Offset(68, 64), 17, _s(Colors.white, 5));
        cv.drawLine(const Offset(80, 77), const Offset(93, 90),
            _s(const Color(0xFF26324D), 8));
        break;
      case 'web': // WWW গ্লোব
        _globe(cv, const Offset(50, 50), 38, www: true);
        break;
      case 'library': // বইয়ের স্তূপ
        _book(cv, const Rect.fromLTRB(18, 70, 84, 86),
            const Color(0xFF2E6BFF));
        _book(cv, const Rect.fromLTRB(23, 52, 80, 68),
            const Color(0xFF14919B));
        _book(cv, const Rect.fromLTRB(27, 34, 78, 50),
            const Color(0xFFD92B3A));
        _rr(cv, const Rect.fromLTRB(58, 28, 72, 38), 3,
            const Color(0xFFFFC531));
        break;
      default: // kiip: টুপি + খোলা বই
        _poly(cv, const [Offset(50, 52), Offset(16, 42), Offset(16, 82),
          Offset(50, 90)], Colors.white);
        _poly(cv, const [Offset(50, 52), Offset(84, 42), Offset(84, 82),
          Offset(50, 90)], const Color(0xFFF2F6FF));
        _poly(cv, const [Offset(50, 12), Offset(90, 30), Offset(50, 48),
          Offset(10, 30)], const Color(0xFF17202E));
        cv.drawLine(const Offset(86, 32), const Offset(86, 54),
            _s(const Color(0xFFFFC531), 3.4));
        cv.drawCircle(const Offset(86, 58), 5, _f(const Color(0xFFFFC531)));
    }
    cv.restore();
  }

  double _cos(double a) {
    var x = a % 6.283185307;
    if (x > 3.14159265) x -= 6.283185307;
    var r = 1.0, t = 1.0;
    for (var i = 1; i <= 6; i++) {
      t *= -x * x / ((2 * i - 1) * (2 * i));
      r += t;
    }
    return r;
  }

  double _sin(double a) {
    var x = a % 6.283185307;
    if (x > 3.14159265) x -= 6.283185307;
    var r = x, t = x;
    for (var i = 1; i <= 6; i++) {
      t *= -x * x / ((2 * i) * (2 * i + 1));
      r += t;
    }
    return r;
  }

  @override
  bool shouldRepaint(_MenuArtPainter old) => old.kind != kind;
}
