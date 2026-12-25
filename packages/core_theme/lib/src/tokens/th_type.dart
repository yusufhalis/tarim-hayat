import 'package:flutter/material.dart';

import 'th_colors.dart';

/// Tüm arayüzde tek yazı ailesi: Plus Jakarta Sans (SIL OFL 1.1).
/// Türkçe karakterleri (ğ, ş, ı, İ, ö, ü, ç) tam destekler.
const String kThFontFamily = 'PlusJakartaSans';
const String kThFontPackage = 'core_theme';

/// Tipografi ölçeği.
///
/// Kullanım: `context.tt.h2`, `context.tt.body.copyWith(color: context.c.textSecondary)`.
/// Stiller temaya göre renklendirilmiş gelir (başlıklar `textStrong`,
/// gövde `text`, açıklamalar `textSecondary`, fiyat `brandText`).
@immutable
class ThType extends ThemeExtension<ThType> {
  const ThType({
    required this.display,
    required this.displaySm,
    required this.h1,
    required this.h2,
    required this.h3,
    required this.title,
    required this.subtitle,
    required this.bodyLg,
    required this.body,
    required this.bodySm,
    required this.label,
    required this.labelSm,
    required this.caption,
    required this.overline,
    required this.price,
    required this.priceLg,
    required this.numeric,
  });

  /// 64 px — tanıtım sayfası ana başlığı (masaüstü).
  final TextStyle display;

  /// 46 px — bölüm açılış başlıkları, tablet hero.
  final TextStyle displaySm;

  /// 34 px — sayfa başlığı.
  final TextStyle h1;

  /// 26 px — bölüm başlığı.
  final TextStyle h2;

  /// 21 px — kart grubu / panel başlığı.
  final TextStyle h3;

  /// 17.5 px — kart başlığı.
  final TextStyle title;

  /// 15.5 px yarı kalın — liste öğesi başlığı.
  final TextStyle subtitle;

  /// 17 px — tanıtım paragrafı.
  final TextStyle bodyLg;

  /// 15 px — varsayılan gövde.
  final TextStyle body;

  /// 13.5 px — ikincil gövde, tablo hücresi.
  final TextStyle bodySm;

  /// 14 px kalın — buton, sekme, form etiketi.
  final TextStyle label;

  /// 12.5 px kalın — çip, rozet.
  final TextStyle labelSm;

  /// 12.5 px — açıklama, meta bilgi (ikincil renk).
  final TextStyle caption;

  /// 11.5 px, aralıklı — bölüm üst etiketi. Metni BÜYÜK HARF olarak siz yazın
  /// (Dart'ın `toUpperCase()` metodu Türkçe i/İ dönüşümünü yanlış yapar).
  final TextStyle overline;

  /// 19 px ekstra kalın, marka renginde — ilan kartı fiyatı.
  final TextStyle price;

  /// 32 px ekstra kalın — ilan detay fiyatı, büyük istatistik.
  final TextStyle priceLg;

  /// 15 px, sabit genişlikli rakamlar — tablo ve sayaçlar.
  final TextStyle numeric;

  factory ThType.fromColors(ThColors c) {
    TextStyle s(
      double size,
      FontWeight weight, {
      required double height,
      double spacing = 0,
      Color? color,
      bool tabular = false,
    }) {
      return TextStyle(
        fontFamily: kThFontFamily,
        package: kThFontPackage,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: spacing,
        color: color ?? c.text,
        leadingDistribution: TextLeadingDistribution.even,
        fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
      );
    }

    return ThType(
      display: s(64, FontWeight.w800,
          height: 1.05, spacing: -1.6, color: c.textStrong),
      displaySm: s(46, FontWeight.w800,
          height: 1.09, spacing: -1.0, color: c.textStrong),
      h1: s(34, FontWeight.w800,
          height: 1.15, spacing: -0.6, color: c.textStrong),
      h2: s(26, FontWeight.w700,
          height: 1.22, spacing: -0.35, color: c.textStrong),
      h3: s(21, FontWeight.w700,
          height: 1.28, spacing: -0.2, color: c.textStrong),
      title: s(17.5, FontWeight.w700,
          height: 1.32, spacing: -0.1, color: c.textStrong),
      subtitle: s(15.5, FontWeight.w600, height: 1.35, spacing: -0.1),
      bodyLg: s(17, FontWeight.w400,
          height: 1.62, spacing: -0.05, color: c.textSecondary),
      body: s(15, FontWeight.w400, height: 1.56),
      bodySm: s(13.5, FontWeight.w400, height: 1.5),
      label: s(14, FontWeight.w700, height: 1.2, spacing: -0.05),
      labelSm: s(12.5, FontWeight.w700, height: 1.2),
      caption: s(12.5, FontWeight.w500,
          height: 1.4, color: c.textSecondary),
      overline: s(11.5, FontWeight.w700,
          height: 1.2, spacing: 1.3, color: c.brandText),
      price: s(19, FontWeight.w800,
          height: 1.15, spacing: -0.2, color: c.brandText, tabular: true),
      priceLg: s(32, FontWeight.w800,
          height: 1.1, spacing: -0.6, color: c.brandText, tabular: true),
      numeric: s(15, FontWeight.w600, height: 1.3, tabular: true),
    );
  }

  /// Material bileşenlerinin varsayılan metinleri için eşleme.
  TextTheme toTextTheme() {
    return TextTheme(
      displayLarge: display,
      displayMedium: displaySm,
      displaySmall: h1,
      headlineLarge: h1,
      headlineMedium: h2,
      headlineSmall: h3,
      titleLarge: h3,
      titleMedium: subtitle,
      titleSmall: label,
      bodyLarge: body,
      bodyMedium: body,
      bodySmall: bodySm,
      labelLarge: label,
      labelMedium: labelSm,
      labelSmall: caption,
    );
  }

  @override
  ThType copyWith() => this;

  @override
  ThType lerp(covariant ThType? other, double t) {
    if (other == null) return this;
    TextStyle l(TextStyle a, TextStyle b) => TextStyle.lerp(a, b, t)!;
    return ThType(
      display: l(display, other.display),
      displaySm: l(displaySm, other.displaySm),
      h1: l(h1, other.h1),
      h2: l(h2, other.h2),
      h3: l(h3, other.h3),
      title: l(title, other.title),
      subtitle: l(subtitle, other.subtitle),
      bodyLg: l(bodyLg, other.bodyLg),
      body: l(body, other.body),
      bodySm: l(bodySm, other.bodySm),
      label: l(label, other.label),
      labelSm: l(labelSm, other.labelSm),
      caption: l(caption, other.caption),
      overline: l(overline, other.overline),
      price: l(price, other.price),
      priceLg: l(priceLg, other.priceLg),
      numeric: l(numeric, other.numeric),
    );
  }
}
