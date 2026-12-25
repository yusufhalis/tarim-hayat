import 'dart:math' as math;

import 'package:core_theme/core_theme.dart';
import 'package:flutter/widgets.dart';

/// İçeriği yatayda ortalar, en fazla [maxWidth] genişliğe sınırlar ve
/// duyarlı kenar boşluğu (mobil 16 / tablet 24 / masaüstü 32) ekler.
///
/// ```dart
/// ThMaxWidth(child: ListingGrid())
/// ThMaxWidth(maxWidth: ThBreakpoints.proseMax, child: Article())
/// ```
class ThMaxWidth extends StatelessWidget {
  const ThMaxWidth({
    super.key,
    required this.child,
    this.maxWidth = ThBreakpoints.contentMax,
    this.gutter,
    this.alignment = Alignment.topCenter,
  });

  final Widget child;

  /// Kenar boşlukları HARİÇ en fazla içerik genişliği.
  final double maxWidth;

  /// Yatay kenar boşluğu. `null` ise `context.gutter`, 0 ise boşluk yok.
  final double? gutter;

  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final g = gutter ?? context.gutter;
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth + g * 2),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: g),
          child: child,
        ),
      ),
    );
  }
}

/// [ThMaxWidth]'in sliver karşılığı: `CustomScrollView` içindeki bir sliver'ı
/// ortalar ve genişliğini sınırlar.
///
/// ```dart
/// ThSliverMaxWidth(sliver: ThSliverResponsiveGrid(itemCount: 40, itemBuilder: ...))
/// ```
class ThSliverMaxWidth extends StatelessWidget {
  const ThSliverMaxWidth({
    super.key,
    required this.sliver,
    this.maxWidth = ThBreakpoints.contentMax,
    this.gutter,
  });

  final Widget sliver;
  final double maxWidth;
  final double? gutter;

  @override
  Widget build(BuildContext context) {
    final g = gutter ?? context.gutter;
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final side =
            math.max(g, (constraints.crossAxisExtent - maxWidth) / 2);
        return SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: side),
          sliver: sliver,
        );
      },
    );
  }
}
