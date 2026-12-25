import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

/// Bir etkileşimli öğenin anlık durumu.
@immutable
class ThPressState {
  const ThPressState({
    required this.hovered,
    required this.focused,
    required this.pressed,
    required this.enabled,
  });

  final bool hovered;

  /// Yalnızca klavye ile odaklanıldığında (focus-visible) doğrudur.
  final bool focused;
  final bool pressed;
  final bool enabled;

  /// Üzerinde, basılı ya da odakta.
  bool get active => enabled && (hovered || pressed || focused);
}

/// basics bileşenlerinin ortak etkileşim çekirdeği: üzerine gelme, basma,
/// klavye odağı (Enter / Boşluk ile tetikleme), imleç ve erişilebilirlik.
///
/// Paket içi kullanım içindir; sayfa kodu `ThCard(onTap: ...)` kullanmalıdır.
class ThPressable extends StatefulWidget {
  const ThPressable({
    super.key,
    required this.builder,
    this.onTap,
    this.enabled = true,
    this.semanticLabel,
    this.selected,
    this.isButton = true,
    this.isLink = false,
    this.focusNode,
    this.autofocus = false,
    this.canRequestFocus = true,
    this.onHoverChanged,
  });

  final Widget Function(BuildContext context, ThPressState state) builder;
  final VoidCallback? onTap;
  final bool enabled;
  final String? semanticLabel;
  final bool? selected;
  final bool isButton;
  final bool isLink;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool canRequestFocus;
  final ValueChanged<bool>? onHoverChanged;

  @override
  State<ThPressable> createState() => _ThPressableState();
}

class _ThPressableState extends State<ThPressable> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  bool get _active => widget.enabled && widget.onTap != null;

  late final Map<Type, Action<Intent>> _actions = <Type, Action<Intent>>{
    ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _invoke()),
    ButtonActivateIntent:
        CallbackAction<ButtonActivateIntent>(onInvoke: (_) => _invoke()),
  };

  Object? _invoke() {
    if (_active) widget.onTap!();
    return null;
  }

  void _setPressed(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(covariant ThPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_active && (_pressed || _hovered)) {
      _pressed = false;
      _hovered = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _active;
    final state = ThPressState(
      hovered: active && _hovered,
      focused: active && _focused,
      pressed: active && _pressed,
      enabled: active,
    );
    return FocusableActionDetector(
      enabled: active && widget.canRequestFocus,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      mouseCursor: active ? SystemMouseCursors.click : MouseCursor.defer,
      actions: _actions,
      onShowHoverHighlight: (value) {
        if (_hovered == value) return;
        setState(() => _hovered = value);
        widget.onHoverChanged?.call(value);
      },
      onShowFocusHighlight: (value) {
        if (_focused != value) setState(() => _focused = value);
      },
      child: Semantics(
        container: true,
        button: widget.isButton && !widget.isLink,
        link: widget.isLink,
        enabled: active,
        selected: widget.selected,
        label: widget.semanticLabel,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: active ? (_) => _setPressed(true) : null,
          onTapUp: active ? (_) => _setPressed(false) : null,
          onTapCancel: active ? () => _setPressed(false) : null,
          onTap: active ? widget.onTap : null,
          child: widget.builder(context, state),
        ),
      ),
    );
  }
}

/// Klavye odağında çizilen 2 px halka (gölge olarak; yerleşimi etkilemez).
List<BoxShadow> thFocusRing(ThColors c) => <BoxShadow>[
      BoxShadow(color: c.focusRing, spreadRadius: 2.5),
    ];

/// Zemin rengine göre okunabilir (koyu / açık) ön plan rengi seçer.
Color thOnColor(Color background, {required Color dark, required Color light}) {
  return ThemeData.estimateBrightnessForColor(background) == Brightness.dark
      ? light
      : dark;
}

/// Tek bir harfi Türkçe kurallarıyla büyütür (i → İ, ı → I).
String thUpperTr(String letter) {
  return switch (letter) {
    'i' => 'İ',
    'ı' => 'I',
    _ => letter.toUpperCase(),
  };
}
