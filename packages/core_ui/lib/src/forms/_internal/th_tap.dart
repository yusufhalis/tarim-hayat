// forms — etkileşim çekirdeği (dışa aktarılmaz).
//
// Üzerine gelme, basma, klavye odağı (yalnızca klavyeyle gezinirken görünen
// halka), imleç, Enter/Boşluk ile etkinleştirme ve erişilebilirlik bilgisini
// tek yerde toplar. Görünüm tamamen `builder` ile çizilir.
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

/// [ThTap.builder]'a verilen anlık etkileşim durumu.
@immutable
class ThTapState {
  const ThTapState({
    this.hovered = false,
    this.pressed = false,
    this.focused = false,
    this.enabled = true,
  });

  /// Fare üzerinde.
  final bool hovered;

  /// Basılı tutuluyor.
  final bool pressed;

  /// Klavye odağı görünür (focus-visible).
  final bool focused;
  final bool enabled;
}

typedef ThTapBuilder = Widget Function(BuildContext context, ThTapState state);

/// Görünümü olmayan tıklanabilir alan.
class ThTap extends StatefulWidget {
  const ThTap({
    super.key,
    required this.builder,
    this.onTap,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
    this.focusable = true,
    this.cursor = SystemMouseCursors.click,
    this.semanticLabel,
    this.tooltip,
    this.button = true,
    this.selected,
    this.checked,
    this.toggled,
    this.expanded,
    this.inMutuallyExclusiveGroup,
    this.excludeSemantics = false,
    this.shortcuts,
    this.actions,
    this.onHoverChanged,
    this.onFocusChanged,
  });

  final ThTapBuilder builder;
  final VoidCallback? onTap;
  final bool enabled;
  final FocusNode? focusNode;
  final bool autofocus;

  /// false ise Tab sırasına girmez (ör. alan içindeki "temizle" düğmesi).
  final bool focusable;
  final MouseCursor cursor;
  final String? semanticLabel;
  final String? tooltip;
  final bool button;
  final bool? selected;
  final bool? checked;
  final bool? toggled;
  final bool? expanded;
  final bool? inMutuallyExclusiveGroup;
  final bool excludeSemantics;
  final Map<ShortcutActivator, Intent>? shortcuts;
  final Map<Type, Action<Intent>>? actions;
  final ValueChanged<bool>? onHoverChanged;
  final ValueChanged<bool>? onFocusChanged;

  @override
  State<ThTap> createState() => _ThTapState();
}

class _ThTapState extends State<ThTap> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;
  FocusNode? _passiveNode;

  bool get _enabled => widget.enabled && widget.onTap != null;

  @override
  void didUpdateWidget(covariant ThTap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled && (_hovered || _pressed || _focused)) {
      _hovered = false;
      _pressed = false;
      _focused = false;
    }
  }

  @override
  void dispose() {
    _passiveNode?.dispose();
    super.dispose();
  }

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  void _activate() {
    if (!_enabled) return;
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    FocusNode? node = widget.focusNode;
    if (!widget.focusable && node == null) {
      node = _passiveNode ??= FocusNode(
        canRequestFocus: false,
        skipTraversal: true,
        debugLabel: 'ThTap(passive)',
      );
    }

    Widget child = widget.builder(
      context,
      ThTapState(
        hovered: _hovered && enabled,
        pressed: _pressed && enabled,
        focused: _focused && enabled,
        enabled: enabled,
      ),
    );

    child = GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapDown: enabled ? (_) => _setPressed(true) : null,
      onTapUp: enabled ? (_) => _setPressed(false) : null,
      onTapCancel: enabled ? () => _setPressed(false) : null,
      onTap: enabled ? widget.onTap : null,
      child: child,
    );

    child = FocusableActionDetector(
      enabled: enabled,
      focusNode: node,
      autofocus: widget.autofocus && enabled,
      mouseCursor: enabled ? widget.cursor : SystemMouseCursors.basic,
      shortcuts: widget.shortcuts,
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _activate();
            return null;
          },
        ),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
          onInvoke: (_) {
            _activate();
            return null;
          },
        ),
        ...?widget.actions,
      },
      onShowHoverHighlight: (value) {
        if (_hovered == value) return;
        setState(() => _hovered = value);
        widget.onHoverChanged?.call(value);
      },
      onShowFocusHighlight: (value) {
        if (_focused == value) return;
        setState(() => _focused = value);
      },
      onFocusChange: widget.onFocusChanged,
      child: child,
    );

    child = Semantics(
      container: true,
      button: widget.button ? true : null,
      enabled: widget.button ? enabled : null,
      selected: widget.selected,
      checked: widget.checked,
      toggled: widget.toggled,
      expanded: widget.expanded,
      inMutuallyExclusiveGroup: widget.inMutuallyExclusiveGroup,
      label: widget.semanticLabel,
      excludeSemantics: widget.excludeSemantics,
      onTap: enabled ? widget.onTap : null,
      child: child,
    );

    final tooltip = widget.tooltip;
    if (tooltip != null && tooltip.isNotEmpty) {
      child = Tooltip(message: tooltip, child: child);
    }
    return child;
  }
}

/// Klavye odağı halkası: öğenin 2 px dışında, 2 px kalınlığında.
class ThFocusRing extends StatelessWidget {
  const ThFocusRing({
    super.key,
    required this.visible,
    this.radius = ThRadius.brSm,
    this.gap = 2,
    this.child,
  });

  final bool visible;
  final BorderRadius radius;
  final double gap;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: visible
          ? _FocusRingPainter(
              color: context.c.focusRing,
              radius: radius,
              gap: gap,
            )
          : null,
      child: child,
    );
  }
}

class _FocusRingPainter extends CustomPainter {
  const _FocusRingPainter({
    required this.color,
    required this.radius,
    required this.gap,
  });

  final Color color;
  final BorderRadius radius;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = radius.toRRect(Offset.zero & size).inflate(gap + 1);
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _FocusRingPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.radius != radius ||
        oldDelegate.gap != gap;
  }
}

/// Alan içi küçük ikon düğmesi (temizle, göster/gizle, kaldır…).
class ThMiniIconButton extends StatelessWidget {
  const ThMiniIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.size = 28,
    this.iconSize = 16,
    this.color,
    this.hoverColor,
    this.focusable = true,
  });

  final IconData icon;

  /// Erişilebilirlik etiketi ve ipucu balonu.
  final String label;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Color? color;
  final Color? hoverColor;
  final bool focusable;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ThTap(
      onTap: onTap,
      tooltip: label,
      semanticLabel: label,
      excludeSemantics: true,
      focusable: focusable,
      builder: (context, state) {
        final Color fg = !state.enabled
            ? c.textMuted
            : state.hovered || state.pressed
                ? (hoverColor ?? c.text)
                : (color ?? c.textSecondary);
        return ThFocusRing(
          visible: state.focused,
          radius: ThRadius.brPill,
          gap: 0,
          child: AnimatedContainer(
            duration: ThMotion.fast,
            curve: ThMotion.standard,
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: state.pressed
                  ? c.text.withValues(alpha: 0.12)
                  : state.hovered
                      ? c.text.withValues(alpha: 0.07)
                      : c.text.withValues(alpha: 0),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: iconSize, color: fg),
          ),
        );
      },
    );
  }
}
