import 'dart:math' as math;

import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import 'th_tone.dart';

/// Dönen yükleniyor göstergesi (ince halka + marka renginde yay).
///
/// ```dart
/// const ThSpinner()                       // 20 px, marka rengi
/// ThSpinner(size: 32, color: context.c.onBrand)
/// ```
class ThSpinner extends StatefulWidget {
  const ThSpinner({
    super.key,
    this.size = 20,
    this.strokeWidth,
    this.color,
    this.semanticLabel = 'Yükleniyor',
  });

  final double size;

  /// Çizgi kalınlığı (`null` ise boyuta göre: size / 9, en az 2).
  final double? strokeWidth;

  /// Yay rengi (varsayılan `brandText`). İz, aynı rengin soluk tonudur.
  final Color? color;
  final String semanticLabel;

  @override
  State<ThSpinner> createState() => _ThSpinnerState();
}

class _ThSpinnerState extends State<ThSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      _controller.stop();
      _controller.value = 0.12;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.c.brandText;
    return Semantics(
      label: widget.semanticLabel,
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: widget.size,
          child: CustomPaint(
            painter: _SpinnerPainter(
              animation: _controller,
              color: color,
              stroke:
                  widget.strokeWidth ?? math.max(2, widget.size / 9),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpinnerPainter extends CustomPainter {
  _SpinnerPainter({
    required this.animation,
    required this.color,
    required this.stroke,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = color.withValues(alpha: color.a * 0.22);
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    final start = animation.value * math.pi * 2 - math.pi / 2;
    canvas.drawArc(rect, start, math.pi * 0.62, false, arc);
  }

  @override
  bool shouldRepaint(_SpinnerPainter old) =>
      old.color != color || old.stroke != stroke;
}

/// İlerleme çubuğu. [value] 0–1 arası ise belirli, `null` ise belirsiz
/// (soldan sağa akan parça) çizilir.
///
/// ```dart
/// ThProgressBar(value: 0.62, label: 'Profil doluluğu', showPercent: true)
/// const ThProgressBar(value: null)   // belirsiz
/// ```
class ThProgressBar extends StatefulWidget {
  const ThProgressBar({
    super.key,
    required this.value,
    this.tone = ThTone.brand,
    this.height = 6,
    this.label,
    this.showPercent = false,
    this.trailing,
    this.color,
  });

  /// 0–1 arası ilerleme; `null` → belirsiz.
  final double? value;
  final ThTone tone;
  final double height;

  /// Çubuğun üstünde solda etiket.
  final String? label;

  /// Çubuğun üstünde sağda yüzde ("%62").
  final bool showPercent;

  /// [showPercent] yerine sağda gösterilecek özel metin ("3 / 5").
  final String? trailing;

  /// Ton rengini ezer.
  final Color? color;

  @override
  State<ThProgressBar> createState() => _ThProgressBarState();
}

class _ThProgressBarState extends State<ThProgressBar>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  void _sync() {
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (widget.value == null && !reduce) {
      _controller ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1500),
      );
      if (!_controller!.isAnimating) _controller!.repeat();
    } else {
      _controller?.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant ThProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final color = widget.color ?? widget.tone.solid(c);
    final value = widget.value?.clamp(0.0, 1.0);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final percent = value == null ? null : (value * 100).round();

    final Widget bar;
    if (value != null) {
      bar = TweenAnimationBuilder<double>(
        tween: Tween<double>(end: value),
        duration: reduce ? Duration.zero : ThMotion.slow,
        curve: ThMotion.standard,
        builder: (context, v, _) => CustomPaint(
          painter: _BarPainter(track: c.fill, color: color, start: 0, end: v),
        ),
      );
    } else if (_controller != null && !reduce) {
      bar = RepaintBoundary(
        child: CustomPaint(
          painter: _BarPainter(
            track: c.fill,
            color: color,
            animation: _controller,
          ),
        ),
      );
    } else {
      bar = CustomPaint(
        painter: _BarPainter(track: c.fill, color: color, start: 0.3, end: 0.7),
      );
    }

    final sized = SizedBox(
      height: widget.height,
      width: double.infinity,
      child: bar,
    );
    final trailingText =
        widget.trailing ?? (widget.showPercent && percent != null ? '%$percent' : null);

    return Semantics(
      label: widget.label ?? 'İlerleme',
      value: percent != null ? '%$percent' : 'Yükleniyor',
      child: widget.label == null && trailingText == null
          ? sized
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.label ?? '',
                        style: tt.bodySm.copyWith(color: c.textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (trailingText != null)
                      Text(
                        trailingText,
                        style: tt.labelSm.copyWith(
                          color: c.text,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                sized,
              ],
            ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.track,
    required this.color,
    this.start = 0,
    this.end = 0,
    this.animation,
  }) : super(repaint: animation);

  final Color track;
  final Color color;
  final double start;
  final double end;
  final Animation<double>? animation;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    final full = RRect.fromRectAndRadius(Offset.zero & size, radius);
    canvas.drawRRect(full, Paint()..color = track);
    var a = start;
    var b = end;
    final anim = animation;
    if (anim != null) {
      // Parça, çubuğun dışından girip dışına çıkar.
      const segment = 0.36;
      final t = Curves.easeInOut.transform(anim.value);
      a = -segment + t * (1 + segment);
      b = a + segment;
    }
    if (b <= a) return;
    canvas.save();
    canvas.clipRRect(full);
    final w = math.max((b - a) * size.width, b > a ? size.height : 0.0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(a * size.width, 0, w, size.height),
        radius,
      ),
      Paint()..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.track != track ||
      old.color != color ||
      old.start != start ||
      old.end != end ||
      old.animation != animation;
}
