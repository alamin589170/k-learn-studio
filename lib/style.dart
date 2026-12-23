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
  // ---- কার্টুন থিম (গল্প ও শব্দের ছবির স্টাইলের সঙ্গে মানানসই) ----
  // ক্রিম: গল্পের পেজের মতো ক্রিম পটভূমি, বাদামি লেখা, টিল+বেগুনি
  Preset('কার্টুন ক্রিম', false, Color(0xFFFFF6E5), Color(0xFFFFE8C7),
      Color(0xFFFFFCF4), Color(0xFF0E9594), Color(0xFF0E9594),
      Color(0xFF7C4DBE), Color(0xFF5B3A29), Color(0xFF7D5F4C),
      Color(0xFFFFFBF2), cartoon: true, scene: 0),
  // ১ আকাশি
  Preset('কার্টুন আকাশি', false, Color(0xFFE3F2FD), Color(0xFFBBDEFB),
      Color(0xFFF7FCFF), Color(0xFF1E88E5), Color(0xFF42A5F5),
      Color(0xFF26C6DA), Color(0xFF173A5E), Color(0xFF47637F),
      Color(0xFFF2F9FF), cartoon: true, scene: 1),
  // ২ সবুজ প্রকৃতি
  Preset('কার্টুন সবুজ', false, Color(0xFFE8F5E9), Color(0xFFC8E6C9),
      Color(0xFFFBFFF7), Color(0xFF2E9E5B), Color(0xFF43A047),
      Color(0xFF8BC34A), Color(0xFF23402A), Color(0xFF4C6B52),
      Color(0xFFF4FBF0), cartoon: true, scene: 2),
  // ৩ গোলাপি-কমলা উষ্ণ
  Preset('কার্টুন গোলাপি-কমলা', false, Color(0xFFFFF0F3), Color(0xFFFFE0CC),
      Color(0xFFFFFBF7), Color(0xFFF06292), Color(0xFFFF8A65),
      Color(0xFFF06292), Color(0xFF5E2B35), Color(0xFF7E525B),
      Color(0xFFFFF7F2), cartoon: true, scene: 3),
  // ৪ ডার্ক কার্টুন
  Preset('কার্টুন ডার্ক', true, Color(0xFF232946), Color(0xFF3A2E5C),
      Color(0xFF2E3357), Color(0xFFFFC94D), Color(0xFF7C6BD9),
      Color(0xFFFF8FA3), Color(0xFFFFF6E5), Color(0xFFB8BCE0),
      Color(0xFF262B4A), cartoon: true, scene: 4),
  // ৫ কোরিয়ান ঐতিহ্য
  Preset('কোরিয়ান ঐতিহ্য', false, Color(0xFFFFF8EC), Color(0xFFFBE3D3),
      Color(0xFFFFFDF7), Color(0xFFC0392B), Color(0xFF2E5E8C),
      Color(0xFFC0392B), Color(0xFF4A2E2A), Color(0xFF6F554C),
      Color(0xFFFFFAF0), cartoon: true, scene: 5),
  // ৬ সমুদ্র
  Preset('কার্টুন সমুদ্র', false, Color(0xFFE0F7FA), Color(0xFFB2EBF2),
      Color(0xFFF7FEFF), Color(0xFF0097A7), Color(0xFF26C6DA),
      Color(0xFF42A5F5), Color(0xFF14424E), Color(0xFF3F626D),
      Color(0xFFF0FCFD), cartoon: true, scene: 6),
  // ৭ শীত/তুষার
  Preset('কার্টুন শীত', false, Color(0xFFF4F9FF), Color(0xFFDCEEFF),
      Color(0xFFFFFFFF), Color(0xFF5B8DEF), Color(0xFF7FB2F0),
      Color(0xFFB39DDB), Color(0xFF2C3E5A), Color(0xFF526A8C),
      Color(0xFFF7FBFF), cartoon: true, scene: 7),
  // ৮ রাতের শহর/নিয়ন
  Preset('রাতের শহর', true, Color(0xFF101736), Color(0xFF2A1B4E),
      Color(0xFF1E2650), Color(0xFF4DD8FF), Color(0xFF6C4BD8),
      Color(0xFFFF5DA2), Color(0xFFF2F4FF), Color(0xFFA9B4E8),
      Color(0xFF181F42), cartoon: true, scene: 8),
  // ৯ সিউল রাত: ব্যবহারকারীর দেওয়া Seoul রাতের ছবি ব্যাকগ্রাউন্ডে
  // (assets/seoul-night.jpg.b64), হালকা গাঢ় overlay-তে লেখা পড়া যায়।
  // নতুন/ডিফল্ট ব্যবহারকারীর থিম এটাই (v2.0.10)।
  Preset('Seoul Night (সিউল রাত)', true, Color(0xFF0A0E1A),
      Color(0xFF141B30), Color(0x1FFFFFFF), Color(0xFF7DD3FC),
      Color(0xFF1D4ED8), Color(0xFF38BDF8), Color(0xFFFFFFFF),
      Color(0xFFC9D4EC), Color(0xFF121A2E),
      cartoon: true, scene: 9),
];

// Seoul Night preset-এর index (তালিকার শেষে)
const int kSeoulPreset = 26;

// দিন/রাত বদলের ডিফল্ট থিম
const int kDefaultDark = kSeoulPreset;
const int kDefaultLight = 11;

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
