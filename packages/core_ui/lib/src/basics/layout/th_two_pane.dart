import 'package:core_theme/core_theme.dart';
import 'package:flutter/widgets.dart';

/// Yan panelin yeri.
enum ThPaneSide { start, end }

/// Sabit genişlikte yan panel + esnek içerik (filtre paneli + sonuçlar gibi).
///
/// Ekran [breakpoint]'ten (varsayılan masaüstü, 1200 px) dar olduğunda yan
/// panel satır içinde GÖSTERİLMEZ; [builder]'a `sideInline == false` gelir ve
/// çağıran taraf paneli bir "Filtrele" butonuyla alt sayfada açar.
///
/// ```dart
/// ThTwoPane(
///   side: const FilterPanel(),
///   builder: (context, sideInline) => Column(children: [
///     if (!sideInline) ThButton(label: 'Filtrele', onPressed: openFilterSheet),
///     const Results(),
///   ]),
/// )
/// ```
class ThTwoPane extends StatelessWidget {
  const ThTwoPane({
    super.key,
    required this.side,
    required this.builder,
    this.sideWidth = ThLayout.filterPanelWidth,
    this.gap = ThSpace.x6,
    this.sidePosition = ThPaneSide.start,
    this.breakpoint = ThBreakpoints.desktop,
  });

  /// Masaüstünde satır içinde gösterilen yan panel.
  final Widget side;

  /// İçerik. `sideInline`, yan panelin şu anda satır içinde görünüp
  /// görünmediğini söyler.
  final Widget Function(BuildContext context, bool sideInline) builder;
  final double sideWidth;
  final double gap;
  final ThPaneSide sidePosition;

  /// Yan panelin satır içinde gösterildiği en küçük EKRAN genişliği.
  final double breakpoint;

  /// Verilen ekran genişliğinde yan panel satır içinde mi?
  static bool isInline(
    BuildContext context, {
    double breakpoint = ThBreakpoints.desktop,
  }) =>
      MediaQuery.sizeOf(context).width >= breakpoint;

  @override
  Widget build(BuildContext context) {
    final inline = isInline(context, breakpoint: breakpoint);
    final content = builder(context, inline);
    if (!inline) return content;
    final panel = SizedBox(width: sideWidth, child: side);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (sidePosition == ThPaneSide.start) ...[panel, SizedBox(width: gap)],
        Expanded(child: content),
        if (sidePosition == ThPaneSide.end) ...[SizedBox(width: gap), panel],
      ],
    );
  }
}
