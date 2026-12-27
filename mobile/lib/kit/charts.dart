import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import 'basics.dart';

Path _smoothPath(List<Offset> pts) {
  final p = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (var i = 0; i < pts.length - 1; i++) {
    final a = pts[i];
    final b = pts[i + 1];
    final mx = (a.dx + b.dx) / 2;
    p.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
  }
  return p;
}

class Sparkline extends StatelessWidget {
  const Sparkline(this.values, {super.key, this.color, this.width = 96, this.height = 34});

  final List<double> values;
  final Color? color;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(painter: _SparkPainter(values, color ?? context.c.brandText)),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) {
      return;
    }
    final lo = values.reduce(math.min);
    final hi = values.reduce(math.max);
    final span = (hi - lo).abs() < 1e-9 ? 1.0 : hi - lo;
    final pts = <Offset>[
      for (var i = 0; i < values.length; i++)
        Offset(size.width * i / (values.length - 1), size.height - 3 - (size.height - 6) * (values[i] - lo) / span),
    ];
    final line = _smoothPath(pts);
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) => old.values != values || old.color != color;
}

/// Alan dolgulu çizgi grafik (isteğe bağlı ikinci seri).
class LineAreaChart extends StatelessWidget {
  const LineAreaChart({
    super.key,
    required this.values,
    this.secondary,
    this.labels = const <String>[],
    this.height = 240,
    this.color,
    this.secondaryColor,
    this.unit = '',
  });

  final List<double> values;
  final List<double>? secondary;
  final List<String> labels;
  final double height;
  final Color? color;
  final Color? secondaryColor;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      height: height,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1100),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => CustomPaint(
          size: Size.infinite,
          painter: _LinePainter(
            values: values,
            secondary: secondary,
            labels: labels,
            color: color ?? c.brandText,
            secondaryColor: secondaryColor ?? c.gold,
            grid: c.borderSoft,
            labelStyle: context.tt.caption.copyWith(color: c.textMuted, fontSize: 11),
            unit: unit,
            progress: t,
            dotFill: c.surface,
          ),
        ),
      ),
    );
  }
}

/// Grafik ekseni: çizgiler yuvarlak değerlere oturur, eksi değer içermeyen veride
/// eksen sıfırın altına inmez.
({double lo, double hi, double step}) chartAxis(double min, double max) {
  final raw = (max - min < 1e-9 ? math.max(max.abs() * 0.2, 4) : max - min) / 4;
  final unit = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final step = unit * const <int>[1, 2, 5, 10].firstWhere((m) => m * unit >= raw * 0.999);
  var lo = (min / step + 1e-9).floor() * step;
  var hi = (max / step - 1e-9).ceil() * step;
  if (hi - lo < step / 2) {
    lo -= 2 * step;
    hi += 2 * step;
  }
  return (lo: min >= 0 && lo < 0 ? 0 : lo, hi: hi, step: step);
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.values,
    required this.secondary,
    required this.labels,
    required this.color,
    required this.secondaryColor,
    required this.grid,
    required this.labelStyle,
    required this.unit,
    required this.progress,
    required this.dotFill,
  });

  final List<double> values;
  final List<double>? secondary;
  final List<String> labels;
  final Color color;
  final Color secondaryColor;
  final Color grid;
  final TextStyle labelStyle;
  final String unit;
  final double progress;
  final Color dotFill;

  void _text(Canvas canvas, String s, Offset at, {bool right = false, bool center = false}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    var dx = at.dx;
    if (right) {
      dx -= tp.width;
    } else if (center) {
      dx -= tp.width / 2;
    }
    tp.paint(canvas, Offset(dx, at.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) {
      return;
    }
    const left = 46.0;
    const bottom = 24.0;
    const top = 8.0;
    final all = <double>[...values, ...?secondary];
    final (:lo, :hi, :step) = chartAxis(all.reduce(math.min), all.reduce(math.max));
    final chart = Rect.fromLTRB(left, top, size.width - 6, size.height - bottom);

    // Izgara ve y ekseni etiketleri
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    final lines = ((hi - lo) / step).round();
    for (var i = 0; i <= lines; i++) {
      final y = chart.bottom - chart.height * i / lines;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
      _text(
        canvas,
        '${Fmt.number(lo + step * i, decimals: step < 1 ? 2 : 0)}$unit',
        Offset(chart.left - 8, y),
        right: true,
      );
    }
    // x ekseni etiketleri
    if (labels.length > 1) {
      final every = math.max(1, (labels.length / 6).ceil());
      for (var i = 0; i < labels.length; i += every) {
        final x = chart.left + chart.width * i / (labels.length - 1);
        _text(canvas, labels[i], Offset(x, size.height - 8), center: true);
      }
    }

    List<Offset> points(List<double> v) => <Offset>[
      for (var i = 0; i < v.length; i++)
        Offset(chart.left + chart.width * i / (v.length - 1), chart.bottom - chart.height * (v[i] - lo) / (hi - lo)),
    ];

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, chart.left + chart.width * progress + 4, size.height));

    if (secondary != null && secondary!.length > 1) {
      canvas.drawPath(
        _smoothPath(points(secondary!)),
        Paint()
          ..color = secondaryColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
    }

    final pts = points(values);
    final line = _smoothPath(pts);
    final area = Path.from(line)
      ..lineTo(chart.right, chart.bottom)
      ..lineTo(chart.left, chart.bottom)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.30), color.withValues(alpha: 0.0)],
        ).createShader(chart),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    if (progress > 0.98) {
      final last = pts.last;
      canvas.drawCircle(last, 6.5, Paint()..color = color.withValues(alpha: 0.25));
      canvas.drawCircle(last, 4, Paint()..color = dotFill);
      canvas.drawCircle(
        last,
        4,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) =>
      old.progress != progress || old.values != values || old.color != color || old.grid != grid;
}

/// İki serili sütun grafik (ör. gelir / gider).
class DualBarChart extends StatelessWidget {
  const DualBarChart({
    super.key,
    required this.a,
    required this.b,
    required this.labels,
    this.height = 240,
    this.colorA,
    this.colorB,
  });

  final List<double> a;
  final List<double> b;
  final List<String> labels;
  final double height;
  final Color? colorA;
  final Color? colorB;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      height: height,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => CustomPaint(
          size: Size.infinite,
          painter: _BarPainter(
            a,
            b,
            labels,
            colorA ?? c.brandText,
            colorB ?? c.gold,
            c.borderSoft,
            context.tt.caption.copyWith(color: c.textMuted, fontSize: 11),
            t,
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.a, this.b, this.labels, this.colorA, this.colorB, this.grid, this.labelStyle, this.progress);

  final List<double> a;
  final List<double> b;
  final List<String> labels;
  final Color colorA;
  final Color colorB;
  final Color grid;
  final TextStyle labelStyle;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (a.isEmpty) {
      return;
    }
    const left = 40.0;
    const bottom = 24.0;
    final hi = math.max(1.0, [...a, ...b].reduce(math.max) * 1.12);
    final chart = Rect.fromLTRB(left, 6, size.width - 4, size.height - bottom);
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = chart.bottom - chart.height * i / 4;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(text: fmtInt(hi * i / 4), style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(chart.left - 8 - tp.width, y - tp.height / 2));
    }
    final n = a.length;
    final slot = chart.width / n;
    final bar = math.min(14.0, slot * 0.28);
    for (var i = 0; i < n; i++) {
      final cx = chart.left + slot * (i + 0.5);
      for (final (j, v, col) in [(0, a[i], colorA), (1, b[i], colorB)]) {
        final h = chart.height * (v / hi) * progress;
        final x = cx + (j == 0 ? -bar - 1.5 : 1.5);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(x, chart.bottom - h, bar, h),
            topLeft: const Radius.circular(4),
            topRight: const Radius.circular(4),
          ),
          Paint()..color = col,
        );
      }
      if (i < labels.length && (n <= 8 || i.isEven)) {
        final tp = TextPainter(
          text: TextSpan(text: labels[i], style: labelStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(cx - tp.width / 2, size.height - 16));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) =>
      old.progress != progress || old.a != a || old.b != b || old.colorA != colorA || old.grid != grid;
}

class DonutSegment {
  const DonutSegment(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;
}

/// Halka grafik + açıklama listesi.
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.segments,
    required this.centerLabel,
    required this.centerValue,
    this.size = 168,
  });

  final List<DonutSegment> segments;
  final String centerLabel;
  final String centerValue;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final total = segments.fold<double>(0, (a, s) => a + s.value);
    final ring = SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1000),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => CustomPaint(painter: _DonutPainter(segments, total, t, c.fill), child: child),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(centerValue, style: context.tt.h3.copyWith(color: c.textStrong)),
              Text(centerLabel, style: context.tt.caption.copyWith(color: c.textMuted)),
            ],
          ),
        ),
      ),
    );
    final legend = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final s in segments)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: s.color, borderRadius: BorderRadius.circular(3)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(s.label, style: context.tt.bodySm.copyWith(color: c.textSecondary)),
                ),
                Text(
                  total <= 0 ? '%0' : '%${(s.value / total * 100).round()}',
                  style: context.tt.labelSm.copyWith(color: c.text),
                ),
              ],
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 360
          ? Column(children: [ring, const SizedBox(height: 16), legend])
          : Row(
              children: [
                ring,
                const SizedBox(width: 24),
                Expanded(child: legend),
              ],
            ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segments, this.total, this.progress, this.track);

  final List<DonutSegment> segments;
  final double total;
  final double progress;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 20.0;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (total <= 0) {
      return;
    }
    var start = -math.pi / 2;
    const gap = 0.045;
    for (final s in segments) {
      final sweep = (s.value / total) * math.pi * 2 * progress;
      if (sweep > gap) {
        canvas.drawArc(
          rect,
          start + gap / 2,
          sweep - gap,
          false,
          Paint()
            ..color = s.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..strokeCap = StrokeCap.butt,
        );
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.progress != progress || old.segments != segments || old.track != track;
}

/// Grafik açıklaması (renkli nokta + etiket).
class LegendDot extends StatelessWidget {
  const LegendDot(this.label, this.color, {super.key});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: context.tt.caption.copyWith(color: context.c.textSecondary)),
      ],
    );
  }
}
