import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../buttons/th_link.dart';
import 'th_max_width.dart';

/// [ThSectionHeader] başlık ölçüsü.
enum ThSectionHeaderSize {
  /// Panel içi küçük başlık (`h3`).
  sm,

  /// Sayfa bölümü başlığı (`h2`) — varsayılan.
  md,

  /// Tanıtım sayfası büyük başlığı (`h1` / masaüstünde `displaySm`).
  lg,
}

/// Bölüm başlığı: üst etiket, başlık, alt başlık ve sağda eylem.
///
/// ```dart
/// ThSectionHeader(
///   overline: 'PAZAR YERİ',
///   title: 'Yakınınızdaki İlanlar',
///   actionLabel: 'Tümünü Gör',
///   onAction: () => context.go('/ilanlar'),
/// )
/// ```
class ThSectionHeader extends StatelessWidget {
  const ThSectionHeader({
    super.key,
    required this.title,
    this.overline,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.trailing,
    this.size = ThSectionHeaderSize.md,
    this.centered = false,
    this.onDeep = false,
  });

  final String title;

  /// Küçük, aralıklı üst etiket. BÜYÜK HARFLE yazın: `'PAZAR YERİ'`.
  final String? overline;
  final String? subtitle;

  /// Sağdaki bağlantının metni ("Tümünü Gör"). [onAction] ile birlikte verilir.
  final String? actionLabel;
  final VoidCallback? onAction;

  /// [actionLabel] yerine özel bir widget (buton, sekme…).
  final Widget? trailing;
  final ThSectionHeaderSize size;

  /// Metni ortalar (tanıtım bölümleri). Eylem başlığın altına iner.
  final bool centered;

  /// `bgDeep` / fotoğraf üzerinde kullanım için açık renkli metin.
  final bool onDeep;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final titleStyle = switch (size) {
      ThSectionHeaderSize.sm => tt.h3,
      ThSectionHeaderSize.md => context.responsive(mobile: tt.h3, tablet: tt.h2),
      ThSectionHeaderSize.lg => context.responsive(
          mobile: tt.h2,
          tablet: tt.h1,
          desktop: tt.displaySm,
        ),
    };
    final subtitleStyle =
        size == ThSectionHeaderSize.lg ? tt.bodyLg : tt.body;

    final action = trailing ??
        (actionLabel != null
            ? ThLink(actionLabel!, onTap: onAction, arrow: true)
            : null);

    final texts = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        if (overline != null) ...[
          Text(
            overline!,
            style: tt.overline
                .copyWith(color: onDeep ? c.gold : null),
            textAlign: centered ? TextAlign.center : TextAlign.start,
          ),
          SizedBox(height: size == ThSectionHeaderSize.lg ? 12 : 8),
        ],
        Semantics(
          header: true,
          child: Text(
            title,
            style: titleStyle.copyWith(color: onDeep ? c.onDeep : null),
            textAlign: centered ? TextAlign.center : TextAlign.start,
          ),
        ),
        if (subtitle != null) ...[
          SizedBox(height: size == ThSectionHeaderSize.lg ? 14 : 6),
          ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: ThBreakpoints.proseMax),
            child: Text(
              subtitle!,
              style: subtitleStyle.copyWith(
                color: onDeep ? c.onDeepSecondary : c.textSecondary,
              ),
              textAlign: centered ? TextAlign.center : TextAlign.start,
            ),
          ),
        ],
      ],
    );

    if (centered) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          texts,
          if (action != null) ...[const SizedBox(height: 16), action],
        ],
      );
    }
    if (action == null) return Align(alignment: Alignment.centerLeft, child: texts);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: texts),
        const SizedBox(width: ThSpace.x4),
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: action,
        ),
      ],
    );
  }
}

/// Sayfa bölümü: dikey ritim (mobil 40 / tablet 56 / masaüstü 72 px),
/// isteğe bağlı başlık ve [ThMaxWidth] ile ortalanmış içerik.
///
/// ```dart
/// ThSection(
///   title: 'Öne Çıkan İlanlar',
///   actionLabel: 'Tümünü Gör', onAction: openAll,
///   child: ThResponsiveGrid(children: cards),
/// )
/// ```
class ThSection extends StatelessWidget {
  const ThSection({
    super.key,
    required this.child,
    this.title,
    this.overline,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.trailing,
    this.header,
    this.headerSize = ThSectionHeaderSize.md,
    this.centeredHeader = false,
    this.background,
    this.onDeep = false,
    this.maxWidth = ThBreakpoints.contentMax,
    this.gutter,
    this.verticalPadding,
    this.headerGap,
  });

  final Widget child;
  final String? title;
  final String? overline;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;

  /// [title] ve arkadaşları yerine tamamen özel bir başlık.
  final Widget? header;
  final ThSectionHeaderSize headerSize;
  final bool centeredHeader;

  /// Bölümün tam genişlikteki zemin rengi (ör. `context.c.bgAlt`).
  final Color? background;

  /// Başlığı `bgDeep` üzerine uygun renklerle çizer.
  final bool onDeep;
  final double maxWidth;
  final double? gutter;

  /// Üst ve alt boşluk. `null` ise ekran sınıfına göre 40 / 56 / 72.
  final double? verticalPadding;

  /// Başlık ile içerik arası. `null` ise 20 / 24 / 28 (büyük başlıkta 32 / 40 / 48).
  final double? headerGap;

  @override
  Widget build(BuildContext context) {
    final v = verticalPadding ??
        context.responsive<double>(mobile: 40, tablet: 56, desktop: 72);
    final large = headerSize == ThSectionHeaderSize.lg;
    final gap = headerGap ??
        (large
            ? context.responsive<double>(mobile: 32, tablet: 40, desktop: 48)
            : context.responsive<double>(mobile: 20, tablet: 24, desktop: 28));
    final head = header ??
        (title != null
            ? ThSectionHeader(
                title: title!,
                overline: overline,
                subtitle: subtitle,
                actionLabel: actionLabel,
                onAction: onAction,
                trailing: trailing,
                size: headerSize,
                centered: centeredHeader,
                onDeep: onDeep,
              )
            : null);

    final content = Padding(
      padding: EdgeInsets.symmetric(vertical: v),
      child: ThMaxWidth(
        maxWidth: maxWidth,
        gutter: gutter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (head != null) ...[head, SizedBox(height: gap)],
            child,
          ],
        ),
      ),
    );
    if (background == null) return content;
    return ColoredBox(color: background!, child: content);
  }
}
