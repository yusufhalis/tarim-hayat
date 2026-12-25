import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Parçaları yan yana dizen ve seçili parçanın arkasında / altında kayan bir
/// gösterge çizen düzen (paket içi). İlk çocuk göstergedir.
class ThSlidingRow extends MultiChildRenderObjectWidget {
  ThSlidingRow({
    super.key,
    required Widget indicator,
    required List<Widget> segments,
    required this.position,
    required this.height,
    this.expanded = false,
    this.gap = 0,
    this.minSegmentWidth = 0,
  }) : super(children: [indicator, ...segments]);

  /// Göstergenin konumu, parça sırası cinsinden (1.5 = 1 ile 2 arası).
  final double position;
  final double height;
  final bool expanded;
  final double gap;
  final double minSegmentWidth;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSlidingRow(
        position: position,
        rowHeight: height,
        expanded: expanded,
        gap: gap,
        minSegmentWidth: minSegmentWidth,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderSlidingRow)
      ..position = position
      ..rowHeight = height
      ..expanded = expanded
      ..gap = gap
      ..minSegmentWidth = minSegmentWidth;
  }
}

class _SlidingParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderSlidingRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SlidingParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SlidingParentData> {
  _RenderSlidingRow({
    required double position,
    required double rowHeight,
    required bool expanded,
    required double gap,
    required double minSegmentWidth,
  })  : _position = position,
        _rowHeight = rowHeight,
        _expanded = expanded,
        _gap = gap,
        _minSegmentWidth = minSegmentWidth;

  double _position;
  set position(double value) {
    if (_position == value) return;
    _position = value;
    markNeedsLayout();
  }

  double _rowHeight;
  set rowHeight(double value) {
    if (_rowHeight == value) return;
    _rowHeight = value;
    markNeedsLayout();
  }

  bool _expanded;
  set expanded(bool value) {
    if (_expanded == value) return;
    _expanded = value;
    markNeedsLayout();
  }

  double _gap;
  set gap(double value) {
    if (_gap == value) return;
    _gap = value;
    markNeedsLayout();
  }

  double _minSegmentWidth;
  set minSegmentWidth(double value) {
    if (_minSegmentWidth == value) return;
    _minSegmentWidth = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SlidingParentData) {
      child.parentData = _SlidingParentData();
    }
  }

  List<RenderBox> get _segments {
    final result = <RenderBox>[];
    var child = firstChild == null ? null : childAfter(firstChild!);
    while (child != null) {
      result.add(child);
      child = childAfter(child);
    }
    return result;
  }

  double _naturalWidth(RenderBox box) =>
      math.max(box.getMaxIntrinsicWidth(_rowHeight), _minSegmentWidth);

  double _totalIntrinsic() {
    final segments = _segments;
    if (segments.isEmpty) return 0;
    final gaps = _gap * (segments.length - 1);
    if (_expanded) {
      final widest = segments.map(_naturalWidth).fold<double>(0, math.max);
      return widest * segments.length + gaps;
    }
    return segments.map(_naturalWidth).fold<double>(0, (a, b) => a + b) + gaps;
  }

  @override
  double computeMinIntrinsicWidth(double height) => _totalIntrinsic();

  @override
  double computeMaxIntrinsicWidth(double height) => _totalIntrinsic();

  @override
  double computeMinIntrinsicHeight(double width) => _rowHeight;

  @override
  double computeMaxIntrinsicHeight(double width) => _rowHeight;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    return constraints.constrain(Size(_totalIntrinsic(), _rowHeight));
  }

  @override
  void performLayout() {
    final indicator = firstChild;
    final segments = _segments;
    if (indicator == null || segments.isEmpty) {
      size = constraints.constrain(Size(0, _rowHeight));
      return;
    }
    final n = segments.length;
    final gaps = _gap * (n - 1);
    final rects = <Rect>[];
    var x = 0.0;

    if (_expanded) {
      final target = constraints.minWidth > 0
          ? constraints.minWidth
          : (constraints.hasBoundedWidth ? constraints.maxWidth : 0.0);
      final widest = segments.map(_naturalWidth).fold<double>(0, math.max);
      final width = math.max(widest, (target - gaps) / n);
      for (final segment in segments) {
        segment.layout(BoxConstraints.tightFor(width: width, height: _rowHeight));
        (segment.parentData! as _SlidingParentData).offset = Offset(x, 0);
        rects.add(Rect.fromLTWH(x, 0, width, _rowHeight));
        x += width + _gap;
      }
    } else {
      for (final segment in segments) {
        segment.layout(
          BoxConstraints(
            minWidth: _minSegmentWidth,
            minHeight: _rowHeight,
            maxHeight: _rowHeight,
          ),
          parentUsesSize: true,
        );
        final width = segment.size.width;
        (segment.parentData! as _SlidingParentData).offset = Offset(x, 0);
        rects.add(Rect.fromLTWH(x, 0, width, _rowHeight));
        x += width + _gap;
      }
    }
    final total = x - _gap;

    final clamped = _position.clamp(0.0, (n - 1).toDouble());
    final lower = clamped.floor();
    final upper = clamped.ceil();
    final t = clamped - lower;
    final a = rects[lower];
    final b = rects[upper];
    final left = lerpDouble(a.left, b.left, t)!;
    final width = lerpDouble(a.width, b.width, t)!;
    indicator.layout(BoxConstraints.tightFor(width: width, height: _rowHeight));
    (indicator.parentData! as _SlidingParentData).offset = Offset(left, 0);

    size = constraints.constrain(Size(total, _rowHeight));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }
}
