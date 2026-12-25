import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../_internal/pressable.dart';

/// [ThCard] yüzey çeşitleri.
enum ThCardVariant {
  /// Varsayılan kart: `surface` zemin + 1 px kenarlık.
  surface,

  /// Zeminden yükselen kart: `surfaceRaised` + yumuşak gölge.
  raised,

  /// İçe gömük / dolgu: `fill` zemin (kuyu, özet kutusu).
  sunken,

  /// Marka tonlu: `brandSoft` zemin (vurgulu bilgi, seçili plan).
  brand,

  /// Her iki temada da KOYU kalan `bgDeep` yüzeyi (tanıtım bandı, CTA).
  deep,
}

final ThemeData _deepTheme = ThTheme.dark();

/// Tasarım sisteminin temel kartı: 14 px köşe, 1 px kenarlık, tema yüzeyi.
///
/// [onTap] verilirse kart etkileşimli olur: üzerine gelince hafifçe yükselir,
/// kenarlığı marka rengine kayar, klavye ile odaklanılabilir.
///
/// `ThCardVariant.deep` içinde tema karanlığa çevrilir; iç içe `Th*` bileşenleri
/// kendiliğinden uyum sağlar. Dışarıdaki `context` ile stil verdiğiniz metinlerde
/// `context.c.onDeep` / `onDeepSecondary` kullanın.
///
/// ```dart
/// ThCard(onTap: openListing, child: Text('Satılık Simental Düve'))
/// ```
class ThCard extends StatelessWidget {
  const ThCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(ThSpace.x4),
    this.variant = ThCardVariant.surface,
    this.radius = ThRadius.md,
    this.onTap,
    this.selected = false,
    this.glow = false,
    this.bordered = true,
    this.hoverLift = 3,
    this.color,
    this.borderColor,
    this.clipBehavior = Clip.antiAlias,
    this.width,
    this.height,
    this.semanticLabel,
  });

  final Widget child;

  /// İç boşluk. Fotoğraflı kartlarda `EdgeInsets.zero` verin.
  final EdgeInsetsGeometry padding;
  final ThCardVariant variant;
  final double radius;

  /// Verilirse kart tıklanabilir olur (hover / odak / basılı durumları).
  final VoidCallback? onTap;

  /// Seçili durum: marka renginde 1.5 px kenarlık + tonlu zemin.
  final bool selected;

  /// Üzerine gelince (ya da [selected] iken) marka ışıması ekler.
  final bool glow;
  final bool bordered;

  /// Üzerine gelince yukarı kayma miktarı (px). 0 = kayma yok.
  final double hoverLift;

  /// Çeşidin zemin rengini ezer.
  final Color? color;

  /// Çeşidin kenarlık rengini ezer.
  final Color? borderColor;

  /// İçeriğin köşelere göre kırpılması (fotoğraflar için varsayılan açık).
  final Clip clipBehavior;
  final double? width;
  final double? height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) {
      return _surface(
        context,
        const ThPressState(
          hovered: false,
          focused: false,
          pressed: false,
          enabled: false,
        ),
      );
    }
    return ThPressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      selected: selected ? true : null,
      builder: _surface,
    );
  }

  Widget _surface(BuildContext context, ThPressState s) {
    final c = context.c;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final deep = variant == ThCardVariant.deep;

    var background = color ??
        switch (variant) {
          ThCardVariant.surface => c.surface,
          ThCardVariant.raised => c.surfaceRaised,
          ThCardVariant.sunken => c.fill,
          ThCardVariant.brand => c.brandSoft,
          ThCardVariant.deep => c.bgDeep,
        };
    var border = borderColor ??
        switch (variant) {
          ThCardVariant.surface || ThCardVariant.raised => c.border,
          ThCardVariant.sunken => c.borderSoft,
          ThCardVariant.brand => c.brandSoftBorder,
          ThCardVariant.deep => Colors.white.withValues(alpha: 0.08),
        };
    var borderWidth = 1.0;
    var shadows = switch (variant) {
      ThCardVariant.raised => c.shadowMd,
      ThCardVariant.surface when !c.isDark => c.shadowSm,
      _ => const <BoxShadow>[],
    };

    if (selected) {
      border = c.brandText;
      borderWidth = 1.5;
      if (variant == ThCardVariant.surface && color == null) {
        background = Color.alphaBlend(
          c.brandSoft.withValues(alpha: c.isDark ? 0.55 : 0.6),
          c.surface,
        );
      }
      if (glow) shadows = c.glow;
    }
    if (s.hovered || s.pressed) {
      if (!selected) {
        border = deep
            ? Colors.white.withValues(alpha: 0.22)
            : Color.lerp(c.brandSoftBorder, c.brandText, c.isDark ? 0.45 : 0.55)!;
      }
      if (color == null && variant == ThCardVariant.surface && !selected) {
        background = c.surfaceHover;
      }
      shadows = glow ? c.glow : (c.isDark ? c.shadowMd : c.shadowMd);
    }
    if (s.focused) shadows = [...shadows, ...thFocusRing(c)];

    final lift = (s.hovered && !s.pressed && !reduceMotion) ? -hoverLift : 0.0;
    final br = BorderRadius.circular(radius);

    Widget content = Padding(padding: padding, child: child);
    if (deep) {
      content = Theme(
        data: _deepTheme,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: c.onDeep),
          child: IconTheme.merge(
            data: IconThemeData(color: c.onDeep),
            child: content,
          ),
        ),
      );
    }

    return AnimatedContainer(
      duration: reduceMotion ? Duration.zero : ThMotion.base,
      curve: ThMotion.standard,
      width: width,
      height: height,
      transform: Matrix4.translationValues(0, lift, 0),
      clipBehavior: clipBehavior,
      decoration: BoxDecoration(
        color: background,
        borderRadius: br,
        boxShadow: shadows,
      ),
      foregroundDecoration: bordered
          ? BoxDecoration(
              borderRadius: br,
              border: Border.all(color: border, width: borderWidth),
            )
          : null,
      child: content,
    );
  }
}
