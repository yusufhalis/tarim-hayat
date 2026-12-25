import 'dart:math' as math;

import 'package:core_theme/core_theme.dart';
import 'package:flutter/widgets.dart';

/// Kullanılabilir genişliğe göre sütun sayısını hesaplar.
///
/// Her sütun en az [minTileWidth] genişliğinde olacak şekilde sığan en fazla
/// sütun seçilir; sonuç [minColumns]–[maxColumns] aralığına sıkıştırılır.
int thGridColumns(
  double width, {
  required double minTileWidth,
  double gap = ThSpace.x4,
  int minColumns = 1,
  int? maxColumns,
}) {
  assert(minTileWidth > 0 && minColumns >= 1);
  if (!width.isFinite || width <= 0) return minColumns;
  var columns = ((width + gap) / (minTileWidth + gap)).floor();
  columns = math.max(columns, minColumns);
  if (maxColumns != null) columns = math.min(columns, maxColumns);
  return math.max(columns, 1);
}

/// En küçük döşeme genişliğinden sütun sayısı türeten duyarlı ızgara
/// (tembel DEĞİL — onlarca öğeye kadar; uzun listeler için [ThSliverResponsiveGrid]).
///
/// Yükseklik seçenekleri: [childAspectRatio] (sabit oran), [tileHeight]
/// (sabit yükseklik) ya da hiçbiri (her döşeme kendi yüksekliğinde;
/// [stretch] ile aynı satırdakiler eşitlenir).
///
/// ```dart
/// ThResponsiveGrid(
///   minTileWidth: 260,
///   childAspectRatio: 4 / 5,
///   children: [for (final l in listings) ListingCard(l)],
/// )
/// ```
class ThResponsiveGrid extends StatelessWidget {
  const ThResponsiveGrid({
    super.key,
    required this.children,
    this.minTileWidth = 260,
    this.gap = ThSpace.x4,
    this.runGap,
    this.minColumns = 1,
    this.maxColumns,
    this.columns,
    this.childAspectRatio,
    this.tileHeight,
    this.stretch = false,
  }) : assert(childAspectRatio == null || tileHeight == null);

  final List<Widget> children;
  final double minTileWidth;

  /// Sütunlar arası boşluk.
  final double gap;

  /// Satırlar arası boşluk (`null` ise [gap]).
  final double? runGap;
  final int minColumns;
  final int? maxColumns;

  /// Verilirse hesaplama atlanır ve tam bu kadar sütun kullanılır.
  final int? columns;

  /// Genişlik / yükseklik oranı.
  final double? childAspectRatio;

  /// Sabit döşeme yüksekliği.
  final double? tileHeight;

  /// Oran / yükseklik verilmediğinde aynı satırdaki döşemeleri en uzununun
  /// yüksekliğine eşitler (`IntrinsicHeight` kullanır; içinde `LayoutBuilder`
  /// barındıran çocuklarla KULLANMAYIN).
  final bool stretch;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = columns ??
            thGridColumns(
              constraints.maxWidth,
              minTileWidth: minTileWidth,
              gap: gap,
              minColumns: minColumns,
              maxColumns: maxColumns,
            );
        final rows = <Widget>[];
        for (var start = 0; start < children.length; start += count) {
          if (start > 0) rows.add(SizedBox(height: runGap ?? gap));
          rows.add(_row(start, count));
        }
        return Column(mainAxisSize: MainAxisSize.min, children: rows);
      },
    );
  }

  Widget _row(int start, int count) {
    final cells = <Widget>[];
    for (var i = 0; i < count; i++) {
      if (i > 0) cells.add(SizedBox(width: gap));
      final index = start + i;
      Widget cell =
          index < children.length ? children[index] : const SizedBox.shrink();
      if (index < children.length) {
        if (childAspectRatio != null) {
          cell = AspectRatio(aspectRatio: childAspectRatio!, child: cell);
        } else if (tileHeight != null) {
          cell = SizedBox(height: tileHeight, child: cell);
        }
      }
      cells.add(Expanded(child: cell));
    }
    final equalise =
        stretch && childAspectRatio == null && tileHeight == null;
    final row = Row(
      crossAxisAlignment:
          equalise ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
      children: cells,
    );
    return equalise ? IntrinsicHeight(child: row) : row;
  }
}

/// [ThResponsiveGrid]'in tembel (lazy) sliver sürümü — uzun ilan listeleri için.
///
/// [childAspectRatio] ya da [tileHeight] verildiğinde gerçek `SliverGrid`
/// kullanılır; ikisi de yoksa satırlar kendi yüksekliğinde (satır satır
/// tembel) kurulur.
///
/// ```dart
/// CustomScrollView(slivers: [
///   ThSliverResponsiveGrid(
///     itemCount: listings.length,
///     minTileWidth: 260,
///     tileHeight: 336,
///     itemBuilder: (context, i) => ListingCard(listings[i]),
///   ),
/// ])
/// ```
class ThSliverResponsiveGrid extends StatelessWidget {
  const ThSliverResponsiveGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.minTileWidth = 260,
    this.gap = ThSpace.x4,
    this.runGap,
    this.minColumns = 1,
    this.maxColumns,
    this.columns,
    this.childAspectRatio,
    this.tileHeight,
  }) : assert(childAspectRatio == null || tileHeight == null);

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double minTileWidth;
  final double gap;
  final double? runGap;
  final int minColumns;
  final int? maxColumns;
  final int? columns;
  final double? childAspectRatio;
  final double? tileHeight;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final count = columns ??
            thGridColumns(
              constraints.crossAxisExtent,
              minTileWidth: minTileWidth,
              gap: gap,
              minColumns: minColumns,
              maxColumns: maxColumns,
            );
        final run = runGap ?? gap;
        if (childAspectRatio != null || tileHeight != null) {
          return SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: count,
              crossAxisSpacing: gap,
              mainAxisSpacing: run,
              childAspectRatio: childAspectRatio ?? 1,
              mainAxisExtent: tileHeight,
            ),
            delegate: SliverChildBuilderDelegate(
              itemBuilder,
              childCount: itemCount,
            ),
          );
        }
        final rowCount = (itemCount / count).ceil();
        return SliverList(
          delegate: SliverChildBuilderDelegate(
            childCount: rowCount,
            (context, row) {
              final cells = <Widget>[];
              for (var i = 0; i < count; i++) {
                if (i > 0) cells.add(SizedBox(width: gap));
                final index = row * count + i;
                cells.add(
                  Expanded(
                    child: index < itemCount
                        ? itemBuilder(context, index)
                        : const SizedBox.shrink(),
                  ),
                );
              }
              return Padding(
                padding:
                    EdgeInsets.only(bottom: row == rowCount - 1 ? 0 : run),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: cells,
                ),
              );
            },
          ),
        );
      },
    );
  }
}
