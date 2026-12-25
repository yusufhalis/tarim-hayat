import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

/// Etkileşim durumu: üzerine gelme, basılı tutma, klavye odağı.
typedef ThTapStates = ({bool hovered, bool pressed, bool focused});

/// Form bileşenlerinin ortak dokunma yüzeyi (paket içi).
///
/// Fare imleci, hover / basılı / odak durumları, Enter–Boşluk ile etkinleştirme
/// ve 2 px odak halkası sağlar.
class ThFormTap extends StatefulWidget {
  const ThFormTap({
    super.key,
    required this.builder,
    this.onTap,
    this.enabled = true,
    this.borderRadius = ThRadius.brSm,
    this.ringOffset = 2,
    this.focusNode,
    this.autofocus = false,
    this.canRequestFocus = true,
    this.semanticLabel,
    this.selected,
    this.button = true,
    this.tooltip,
    this.minSize,
    this.onHoverChanged,
    this.excludeSemantics = false,
  });

  final Widget Function(BuildContext context, ThTapStates states) builder;
  final VoidCallback? onTap;
  final bool enabled;
  final BorderRadius borderRadius;

  /// Odak halkasının kenardan uzaklığı (negatif: içeride).
  final double ringOffset;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool canRequestFocus;
  final String? semanticLabel;
  final bool? selected;
  final bool button;
  final String? tooltip;

  /// En küçük dokunma alanı (görsel boyutu değiştirmeden ortalar).
  final Size? minSize;
  final ValueChanged<bool>? onHoverChanged;
  final bool excludeSemantics;

  @override
  State<ThFormTap> createState() => _ThFormTapState();
}

class _ThFormTapState extends State<ThFormTap> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _active => widget.enabled && widget.onTap != null;

  void _setPressed(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(covariant ThFormTap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_active && (_pressed || _hovered)) {
      _pressed = false;
      _hovered = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final states = (
      hovered: _hovered && _active,
      pressed: _pressed && _active,
      focused: _focused && _active,
    );

    Widget child = CustomPaint(
      foregroundPainter: states.focused
          ? _FocusRingPainter(
              color: c.focusRing,
              radius: widget.borderRadius,
              offset: widget.ringOffset,
            )
          : null,
      child: widget.builder(context, states),
    );

    if (widget.minSize case final min?) {
      child = ConstrainedBox(
        constraints:
            BoxConstraints(minWidth: min.width, minHeight: min.height),
        child: Center(widthFactor: 1, heightFactor: 1, child: child),
      );
    }

    child = GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapDown: _active ? (_) => _setPressed(true) : null,
      onTapUp: _active ? (_) => _setPressed(false) : null,
      onTapCancel: _active ? () => _setPressed(false) : null,
      onTap: _active ? widget.onTap : null,
      child: child,
    );

    child = FocusableActionDetector(
      enabled: _active && widget.canRequestFocus,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      mouseCursor: _active
          ? SystemMouseCursors.click
          : (widget.enabled ? MouseCursor.defer : SystemMouseCursors.forbidden),
      onShowHoverHighlight: (value) {
        if (_hovered == value) return;
        setState(() => _hovered = value);
        widget.onHoverChanged?.call(value);
      },
      onShowFocusHighlight: (value) {
        if (_focused != value) setState(() => _focused = value);
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) => widget.onTap?.call(),
        ),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
          onInvoke: (_) => widget.onTap?.call(),
        ),
      },
      child: child,
    );

    child = Semantics(
      container: true,
      button: widget.button,
      enabled: widget.enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      excludeSemantics: widget.excludeSemantics,
      onTap: _active ? widget.onTap : null,
      child: child,
    );

    if (widget.tooltip case final tip?) {
      child = Tooltip(message: tip, child: child);
    }
    return child;
  }
}

class _FocusRingPainter extends CustomPainter {
  const _FocusRingPainter({
    required this.color,
    required this.radius,
    required this.offset,
  });

  final Color color;
  final BorderRadius radius;
  final double offset;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).inflate(offset);
    Radius grow(Radius r) => Radius.circular(
          (r.x + offset).clamp(0, rect.shortestSide / 2).toDouble(),
        );
    final rrect = RRect.fromRectAndCorners(
      rect,
      topLeft: grow(radius.topLeft),
      topRight: grow(radius.topRight),
      bottomLeft: grow(radius.bottomLeft),
      bottomRight: grow(radius.bottomRight),
    );
    canvas.drawRRect(
      rrect.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_FocusRingPainter old) =>
      old.color != color || old.radius != radius || old.offset != offset;
}

/// Animasyonlar kapalıysa sıfır süre döndürür.
Duration thMotion(BuildContext context, Duration duration) {
  return MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}
