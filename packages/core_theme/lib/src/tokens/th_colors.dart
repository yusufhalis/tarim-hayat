import 'package:flutter/material.dart';

import 'th_palette.dart';

/// Temaya duyarlı anlamsal renkler.
///
/// Kullanım: `context.c.brand`, `context.c.surface`, `context.c.textSecondary`…
/// (bkz. `ThContext` uzantısı). Bileşenler asla sabit hex yazmaz; her zaman
/// buradaki rolleri kullanır — böylece gece/gündüz geçişi kendiliğinden doğru olur.
@immutable
class ThColors extends ThemeExtension<ThColors> {
  const ThColors({
    required this.brightness,
    required this.bg,
    required this.bgAlt,
    required this.bgDeep,
    required this.onDeep,
    required this.onDeepSecondary,
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceHover,
    required this.fill,
    required this.fillHover,
    required this.border,
    required this.borderSoft,
    required this.borderStrong,
    required this.text,
    required this.textStrong,
    required this.textSecondary,
    required this.textMuted,
    required this.brand,
    required this.onBrand,
    required this.brandHover,
    required this.brandPressed,
    required this.brandText,
    required this.brandSoft,
    required this.brandSoftBorder,
    required this.brandGlow,
    required this.brandGradient,
    required this.gold,
    required this.onGold,
    required this.goldText,
    required this.goldSoft,
    required this.sky,
    required this.skySoft,
    required this.danger,
    required this.dangerSoft,
    required this.warning,
    required this.warningSoft,
    required this.success,
    required this.successSoft,
    required this.heart,
    required this.scrim,
    required this.glass,
    required this.glassBorder,
    required this.skeletonBase,
    required this.skeletonHighlight,
    required this.focusRing,
    required this.shadowSm,
    required this.shadowMd,
    required this.shadowLg,
    required this.shadowXl,
    required this.glow,
    required this.chart,
  });

  final Brightness brightness;

  // ── Zeminler ───────────────────────────────────────────────────────────
  /// Sayfa zemini.
  final Color bg;

  /// Bölümleri ayırmak için hafif farklı zemin (zebra bölümler, tablo başlığı).
  final Color bgAlt;

  /// Her iki temada da KOYU kalan derin marka zemini (hero, alt bilgi, tanıtım bantları).
  final Color bgDeep;

  /// [bgDeep] üzerindeki ana metin.
  final Color onDeep;

  /// [bgDeep] üzerindeki ikincil metin.
  final Color onDeepSecondary;

  /// Kart / panel zemini.
  final Color surface;

  /// Zeminden yükselen katmanlar (menü, açılır pencere, diyalog).
  final Color surfaceRaised;

  /// Kart üzerine gelindiğinde zemin.
  final Color surfaceHover;

  /// Girdi alanı / çip / kuyu dolgusu.
  final Color fill;

  /// [fill] üzerine gelindiğinde.
  final Color fillHover;

  // ── Çizgiler ───────────────────────────────────────────────────────────
  final Color border;
  final Color borderSoft;
  final Color borderStrong;

  // ── Metin ──────────────────────────────────────────────────────────────
  final Color text;

  /// Başlıklar için bir ton daha güçlü metin.
  final Color textStrong;
  final Color textSecondary;

  /// Yer tutucu, devre dışı, üçüncül bilgi. Uzun metinde kullanmayın.
  final Color textMuted;

  // ── Marka ──────────────────────────────────────────────────────────────
  /// Dolu marka yüzeyi (birincil buton, seçili sekme).
  final Color brand;

  /// [brand] üzerindeki metin / ikon.
  final Color onBrand;
  final Color brandHover;
  final Color brandPressed;

  /// Normal zemin üzerinde marka renginde metin / ikon (fiyat, bağlantı).
  final Color brandText;

  /// Marka tonlu yumuşak zemin (ikon kutusu, seçili satır, rozet).
  final Color brandSoft;
  final Color brandSoftBorder;

  /// Parıltı / ışıma efektleri için yarı saydam marka rengi.
  final Color brandGlow;

  /// Birincil buton ve vurgu yüzeyleri için iki duraklı degrade.
  final List<Color> brandGradient;

  // ── Vurgular ───────────────────────────────────────────────────────────
  /// Hasat altını dolgu (öne çıkan rozet, yıldız).
  final Color gold;
  final Color onGold;

  /// Normal zemin üzerinde okunabilir altın metin.
  final Color goldText;
  final Color goldSoft;
  final Color sky;
  final Color skySoft;
  final Color danger;
  final Color dangerSoft;
  final Color warning;
  final Color warningSoft;
  final Color success;
  final Color successSoft;

  /// Favori kalbi.
  final Color heart;

  // ── Efektler ───────────────────────────────────────────────────────────
  /// Diyalog / çekmece arkası karartma.
  final Color scrim;

  /// Buzlu cam panel dolgusu (BackdropFilter ile).
  final Color glass;
  final Color glassBorder;
  final Color skeletonBase;
  final Color skeletonHighlight;
  final Color focusRing;

  // ── Gölgeler ───────────────────────────────────────────────────────────
  final List<BoxShadow> shadowSm;
  final List<BoxShadow> shadowMd;
  final List<BoxShadow> shadowLg;
  final List<BoxShadow> shadowXl;

  /// Marka renginde ışıma (üzerine gelinen öne çıkan kart, birincil buton).
  final List<BoxShadow> glow;

  /// Grafik serileri için sıralı palet (8 renk).
  final List<Color> chart;

  bool get isDark => brightness == Brightness.dark;

  // ════════════════════════════════════════════════════════════════════════
  //  AYDINLIK
  // ════════════════════════════════════════════════════════════════════════
  static const ThColors light = ThColors(
    brightness: Brightness.light,
    bg: ThPalette.paper,
    bgAlt: ThPalette.paperAlt,
    bgDeep: ThPalette.forest800,
    onDeep: Color(0xFFF1F7F3),
    onDeepSecondary: Color(0xFFA9BDB1),
    surface: ThPalette.white,
    surfaceRaised: ThPalette.white,
    surfaceHover: Color(0xFFF4F8F5),
    fill: ThPalette.mist200,
    fillHover: Color(0xFFE7ECE8),
    border: ThPalette.mist300,
    borderSoft: Color(0xFFECF0ED),
    borderStrong: ThPalette.mist400,
    text: ThPalette.ink800,
    textStrong: ThPalette.ink900,
    textSecondary: ThPalette.ink500,
    textMuted: ThPalette.ink400,
    brand: ThPalette.forest600,
    onBrand: ThPalette.white,
    brandHover: ThPalette.forest700,
    brandPressed: Color(0xFF0B3A22),
    brandText: ThPalette.forest600,
    brandSoft: ThPalette.mint50,
    brandSoftBorder: ThPalette.mint100,
    brandGlow: Color(0x33145E38),
    brandGradient: [ThPalette.forest500, ThPalette.forest700],
    gold: ThPalette.gold400,
    onGold: Color(0xFF3A2A06),
    goldText: ThPalette.gold700,
    goldSoft: ThPalette.gold100,
    sky: ThPalette.sky700,
    skySoft: ThPalette.sky50,
    danger: ThPalette.red600,
    dangerSoft: ThPalette.red50,
    warning: ThPalette.amber600,
    warningSoft: ThPalette.amber50,
    success: Color(0xFF15803D),
    successSoft: ThPalette.mint50,
    heart: ThPalette.heart,
    scrim: Color(0x73081410),
    glass: Color(0xB8FFFFFF),
    glassBorder: Color(0x99FFFFFF),
    skeletonBase: Color(0xFFE9EEEA),
    skeletonHighlight: Color(0xFFF6F9F6),
    focusRing: Color(0x8C1B7A49),
    shadowSm: [
      BoxShadow(color: Color(0x0F102016), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(color: Color(0x0A102016), blurRadius: 1, offset: Offset(0, 1)),
    ],
    shadowMd: [
      BoxShadow(
        color: Color(0x1A102016),
        blurRadius: 18,
        spreadRadius: -4,
        offset: Offset(0, 8),
      ),
      BoxShadow(color: Color(0x0D102016), blurRadius: 4, offset: Offset(0, 2)),
    ],
    shadowLg: [
      BoxShadow(
        color: Color(0x2E102016),
        blurRadius: 44,
        spreadRadius: -12,
        offset: Offset(0, 20),
      ),
      BoxShadow(color: Color(0x0F102016), blurRadius: 10, offset: Offset(0, 4)),
    ],
    shadowXl: [
      BoxShadow(
        color: Color(0x47102016),
        blurRadius: 72,
        spreadRadius: -20,
        offset: Offset(0, 36),
      ),
    ],
    glow: [
      BoxShadow(
        color: Color(0x40145E38),
        blurRadius: 28,
        spreadRadius: -6,
        offset: Offset(0, 10),
      ),
    ],
    chart: [
      ThPalette.forest600,
      ThPalette.gold500,
      ThPalette.sky700,
      Color(0xFFB4532A),
      Color(0xFF6D5BD0),
      Color(0xFF0F8B8D),
      Color(0xFF9D4EDD),
      ThPalette.ink500,
    ],
  );

  // ════════════════════════════════════════════════════════════════════════
  //  KARANLIK — Orman & Obsidyen
  // ════════════════════════════════════════════════════════════════════════
  static const ThColors dark = ThColors(
    brightness: Brightness.dark,
    bg: ThPalette.obsidian900,
    bgAlt: ThPalette.obsidian850,
    bgDeep: ThPalette.obsidian950,
    onDeep: ThPalette.sage100,
    onDeepSecondary: ThPalette.sage300,
    surface: ThPalette.obsidian800,
    surfaceRaised: ThPalette.obsidian750,
    surfaceHover: Color(0xFF1A2820),
    fill: ThPalette.obsidian700,
    fillHover: Color(0xFF223229),
    border: ThPalette.obsidian600,
    borderSoft: Color(0xFF1D2B23),
    borderStrong: ThPalette.obsidian500,
    text: ThPalette.sage100,
    textStrong: Color(0xFFF8FCF9),
    textSecondary: ThPalette.sage300,
    textMuted: ThPalette.sage400,
    brand: ThPalette.emerald400,
    onBrand: ThPalette.forest950,
    brandHover: ThPalette.emerald300,
    brandPressed: ThPalette.emerald500,
    brandText: ThPalette.emerald300,
    brandSoft: Color(0xFF153123),
    brandSoftBorder: Color(0xFF1F4A33),
    brandGlow: Color(0x6122A861),
    brandGradient: [ThPalette.emerald300, ThPalette.emerald500],
    gold: ThPalette.gold400,
    onGold: Color(0xFF2B1F04),
    goldText: ThPalette.gold400,
    goldSoft: ThPalette.gold950,
    sky: ThPalette.sky400,
    skySoft: ThPalette.sky950,
    danger: ThPalette.red400,
    dangerSoft: ThPalette.red950,
    warning: ThPalette.amber400,
    warningSoft: ThPalette.amber950,
    success: ThPalette.emerald300,
    successSoft: Color(0xFF153123),
    heart: Color(0xFFFF6369),
    scrim: Color(0xA6020403),
    glass: Color(0xA8141E18),
    glassBorder: Color(0x14FFFFFF),
    skeletonBase: Color(0xFF1A261F),
    skeletonHighlight: Color(0xFF26362C),
    focusRing: Color(0x994ADE80),
    shadowSm: [
      BoxShadow(color: Color(0x66000000), blurRadius: 2, offset: Offset(0, 1)),
    ],
    shadowMd: [
      BoxShadow(
        color: Color(0x8C000000),
        blurRadius: 22,
        spreadRadius: -6,
        offset: Offset(0, 10),
      ),
    ],
    shadowLg: [
      BoxShadow(
        color: Color(0xA6000000),
        blurRadius: 48,
        spreadRadius: -12,
        offset: Offset(0, 22),
      ),
    ],
    shadowXl: [
      BoxShadow(
        color: Color(0xBF000000),
        blurRadius: 80,
        spreadRadius: -20,
        offset: Offset(0, 40),
      ),
    ],
    glow: [
      BoxShadow(
        color: Color(0x5222A861),
        blurRadius: 36,
        spreadRadius: -8,
        offset: Offset(0, 10),
      ),
    ],
    chart: [
      ThPalette.emerald300,
      ThPalette.gold400,
      ThPalette.sky400,
      Color(0xFFF0895C),
      Color(0xFFA79BF5),
      Color(0xFF3DD6D0),
      Color(0xFFE879F9),
      ThPalette.sage300,
    ],
  );

  @override
  ThColors copyWith({Color? brand, Color? surface, Color? bg}) {
    return ThColors(
      brightness: brightness,
      bg: bg ?? this.bg,
      bgAlt: bgAlt,
      bgDeep: bgDeep,
      onDeep: onDeep,
      onDeepSecondary: onDeepSecondary,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised,
      surfaceHover: surfaceHover,
      fill: fill,
      fillHover: fillHover,
      border: border,
      borderSoft: borderSoft,
      borderStrong: borderStrong,
      text: text,
      textStrong: textStrong,
      textSecondary: textSecondary,
      textMuted: textMuted,
      brand: brand ?? this.brand,
      onBrand: onBrand,
      brandHover: brandHover,
      brandPressed: brandPressed,
      brandText: brandText,
      brandSoft: brandSoft,
      brandSoftBorder: brandSoftBorder,
      brandGlow: brandGlow,
      brandGradient: brandGradient,
      gold: gold,
      onGold: onGold,
      goldText: goldText,
      goldSoft: goldSoft,
      sky: sky,
      skySoft: skySoft,
      danger: danger,
      dangerSoft: dangerSoft,
      warning: warning,
      warningSoft: warningSoft,
      success: success,
      successSoft: successSoft,
      heart: heart,
      scrim: scrim,
      glass: glass,
      glassBorder: glassBorder,
      skeletonBase: skeletonBase,
      skeletonHighlight: skeletonHighlight,
      focusRing: focusRing,
      shadowSm: shadowSm,
      shadowMd: shadowMd,
      shadowLg: shadowLg,
      shadowXl: shadowXl,
      glow: glow,
      chart: chart,
    );
  }

  @override
  ThColors lerp(covariant ThColors? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    final discrete = t < 0.5 ? this : other;
    return ThColors(
      brightness: discrete.brightness,
      bg: c(bg, other.bg),
      bgAlt: c(bgAlt, other.bgAlt),
      bgDeep: c(bgDeep, other.bgDeep),
      onDeep: c(onDeep, other.onDeep),
      onDeepSecondary: c(onDeepSecondary, other.onDeepSecondary),
      surface: c(surface, other.surface),
      surfaceRaised: c(surfaceRaised, other.surfaceRaised),
      surfaceHover: c(surfaceHover, other.surfaceHover),
      fill: c(fill, other.fill),
      fillHover: c(fillHover, other.fillHover),
      border: c(border, other.border),
      borderSoft: c(borderSoft, other.borderSoft),
      borderStrong: c(borderStrong, other.borderStrong),
      text: c(text, other.text),
      textStrong: c(textStrong, other.textStrong),
      textSecondary: c(textSecondary, other.textSecondary),
      textMuted: c(textMuted, other.textMuted),
      brand: c(brand, other.brand),
      onBrand: c(onBrand, other.onBrand),
      brandHover: c(brandHover, other.brandHover),
      brandPressed: c(brandPressed, other.brandPressed),
      brandText: c(brandText, other.brandText),
      brandSoft: c(brandSoft, other.brandSoft),
      brandSoftBorder: c(brandSoftBorder, other.brandSoftBorder),
      brandGlow: c(brandGlow, other.brandGlow),
      brandGradient: [
        c(brandGradient.first, other.brandGradient.first),
        c(brandGradient.last, other.brandGradient.last),
      ],
      gold: c(gold, other.gold),
      onGold: c(onGold, other.onGold),
      goldText: c(goldText, other.goldText),
      goldSoft: c(goldSoft, other.goldSoft),
      sky: c(sky, other.sky),
      skySoft: c(skySoft, other.skySoft),
      danger: c(danger, other.danger),
      dangerSoft: c(dangerSoft, other.dangerSoft),
      warning: c(warning, other.warning),
      warningSoft: c(warningSoft, other.warningSoft),
      success: c(success, other.success),
      successSoft: c(successSoft, other.successSoft),
      heart: c(heart, other.heart),
      scrim: c(scrim, other.scrim),
      glass: c(glass, other.glass),
      glassBorder: c(glassBorder, other.glassBorder),
      skeletonBase: c(skeletonBase, other.skeletonBase),
      skeletonHighlight: c(skeletonHighlight, other.skeletonHighlight),
      focusRing: c(focusRing, other.focusRing),
      shadowSm: discrete.shadowSm,
      shadowMd: discrete.shadowMd,
      shadowLg: discrete.shadowLg,
      shadowXl: discrete.shadowXl,
      glow: discrete.glow,
      chart: discrete.chart,
    );
  }
}
