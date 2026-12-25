import 'dart:math' as math;

import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

/// Kaydırma alanına girince bir kez beliren içerik.
///
/// Konumunu doğrudan kaydırma pozisyonundan hesaplar; zamanlayıcı kullanmaz.
class ScrollReveal extends StatefulWidget {
  const ScrollReveal({super.key, required this.child, this.delay = Duration.zero, this.dx = 0, this.dy = 28});

  final Widget child;
  final Duration delay;
  final double dx;
  final double dy;

  @override
  State<ScrollReveal> createState() => _ScrollRevealState();
}

class _ScrollRevealState extends State<ScrollReveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _anim;
  ScrollPosition? _position;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    final total = ThMotion.reveal + widget.delay;
    _controller = AnimationController(vsync: this, duration: total);
    final start = widget.delay.inMilliseconds / total.inMilliseconds;
    _anim = CurvedAnimation(parent: _controller, curve: Interval(start, 1, curve: Curves.easeOutCubic));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _position?.removeListener(_check);
    _position = Scrollable.maybeOf(context)?.position;
    if (!_shown) {
      _position?.addListener(_check);
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    }
  }

  void _check() {
    if (_shown || !mounted) {
      return;
    }
    if (MediaQuery.disableAnimationsOf(context) || _position == null) {
      _show(instant: true);
      return;
    }
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) {
      return;
    }
    if (box.localToGlobal(Offset.zero).dy < MediaQuery.sizeOf(context).height * 0.94) {
      _show();
    }
  }

  void _show({bool instant = false}) {
    _shown = true;
    _position?.removeListener(_check);
    if (instant) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _position?.removeListener(_check);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _anim.value.clamp(0, 1),
        child: Transform.translate(offset: Offset(widget.dx * (1 - _anim.value), widget.dy * (1 - _anim.value)), child: child),
      ),
    );
  }
}

/// Yavaşça süzülen kart (kahraman alanındaki ilanlar).
class FloatDrift extends StatefulWidget {
  const FloatDrift({super.key, required this.child, this.phase = 0, this.amplitude = 9});

  final Widget child;
  final double phase;
  final double amplitude;

  @override
  State<FloatDrift> createState() => _FloatDriftState();
}

class _FloatDriftState extends State<FloatDrift> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 7))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final t = (_c.value + widget.phase) * math.pi * 2;
          return Transform.translate(offset: Offset(math.cos(t) * widget.amplitude * 0.35, math.sin(t) * widget.amplitude), child: child);
        },
      ),
    );
  }
}

/// Kesintisiz yatay kayan bant. Her öğe [itemWidth] genişliğindedir.
class Ticker2 extends StatefulWidget {
  const Ticker2({super.key, required this.children, required this.itemWidth, this.height = 56, this.pixelsPerSecond = 36});

  final List<Widget> children;
  final double itemWidth;
  final double height;
  final double pixelsPerSecond;

  @override
  State<Ticker2> createState() => _Ticker2State();
}

class _Ticker2State extends State<Ticker2> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  double get _loop => widget.itemWidth * widget.children.length;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: Duration(milliseconds: (_loop / widget.pixelsPerSecond * 1000).round()))..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => _c.stop(),
      onExit: (_) => _c.repeat(),
      child: SizedBox(
        height: widget.height,
        child: ClipRect(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final copies = (constraints.maxWidth / _loop).ceil() + 1;
              final row = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var k = 0; k < copies; k++)
                    for (final w in widget.children) SizedBox(width: widget.itemWidth, height: widget.height, child: w),
                ],
              );
              return RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _c,
                  child: OverflowBox(alignment: Alignment.centerLeft, minWidth: 0, maxWidth: double.infinity, child: row),
                  builder: (context, child) => Transform.translate(offset: Offset(-_c.value * _loop, 0), child: child),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Fotoğrafı çok yavaş yakınlaştıran arka plan.
class KenBurns extends StatefulWidget {
  const KenBurns({super.key, required this.child});

  final Widget child;

  @override
  State<KenBurns> createState() => _KenBurnsState();
}

class _KenBurnsState extends State<KenBurns> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 26))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) => Transform.scale(scale: 1.02 + Curves.easeInOut.transform(_c.value) * 0.07, child: child),
      ),
    );
  }
}

/// Degrade dolgulu metin.
class GradientText extends StatelessWidget {
  const GradientText(this.text, {super.key, required this.style, required this.colors, this.textAlign});

  final String text;
  final TextStyle style;
  final List<Color> colors;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final label = Text(text, style: style.copyWith(color: Colors.white), textAlign: textAlign);
    // Maske yalnızca kendi kutusunu boyar; satır yüksekliği dar olduğunda harf
    // kuyrukları (j, ş) kutunun dışına taşar. Boyalı katman bu yüzden daha uzundur,
    // yerleşimi ise görünmeyen eşi belirler.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ExcludeSemantics(child: Visibility.maintain(visible: false, child: label)),
        Positioned.fill(
          bottom: -(style.fontSize ?? 16) * 0.3,
          child: ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (rect) => LinearGradient(colors: colors).createShader(rect),
            child: Align(alignment: Alignment.topLeft, child: label),
          ),
        ),
      ],
    );
  }
}

/// Yumuşak renkli ışık lekeleri (arka plan).
class GlowField extends StatelessWidget {
  const GlowField({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget blob(Color color, double size) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
          ),
        );
    final k = context.isDark ? 1.0 : 0.55;
    return IgnorePointer(
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(left: -160, top: -120, child: blob(c.brandText.withValues(alpha: 0.16 * k), 560)),
          Positioned(right: -200, bottom: -180, child: blob(c.gold.withValues(alpha: 0.10 * k), 620)),
        ],
      ),
    );
  }
}
