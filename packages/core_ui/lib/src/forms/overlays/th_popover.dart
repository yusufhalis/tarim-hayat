import 'dart:math' as math;

import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

/// Açılır panelin çapaya göre yerleşimi.
enum ThPopoverPlacement {
  bottomStart,
  bottomCenter,
  bottomEnd,
  topStart,
  topCenter,
  topEnd,
}

/// Açılır panel yüzeyi: yükseltilmiş zemin, ince kenarlık, yumuşak gölge.
///
/// `ThPopoverSurface(width: 280, child: ...)` — galeri ve satır içi önizlemeler
/// için doğrudan da kullanılabilir.
class ThPopoverSurface extends StatelessWidget {
  const ThPopoverSurface({
    super.key,
    required this.child,
    this.width,
    this.padding = EdgeInsets.zero,
    this.radius = ThRadius.brMd,
  });

  final Widget child;
  final double? width;
  final EdgeInsetsGeometry padding;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: radius,
        border: Border.all(color: c.isDark ? c.borderStrong : c.border),
        boxShadow: c.shadowLg,
      ),
      child: ClipRRect(
        borderRadius: radius.subtract(const BorderRadius.all(Radius.circular(1))),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// [context]'in ait olduğu bileşene tutturulmuş, görünüm alanının içinde kalan
/// yüzen panel açar. Dışarı tıklama ve Esc ile kapanır; `Navigator.pop(ctx, sonuç)`
/// ile sonuç döndürür.
///
/// ```dart
/// final picked = await showThPopover<String>(
///   context: anchorContext,
///   width: 280,
///   builder: (ctx) => MyPanel(onPick: (v) => Navigator.of(ctx).pop(v)),
/// );
/// ```
Future<T?> showThPopover<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  ThPopoverPlacement placement = ThPopoverPlacement.bottomStart,
  double gap = 6,
  double? width,
  bool matchAnchorWidth = false,
  double minWidth = 0,
  double maxWidth = 440,
  double maxHeight = 460,
  bool surface = true,
  EdgeInsetsGeometry padding = EdgeInsets.zero,
  bool useRootNavigator = true,
  Rect? anchorRect,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final overlayBox =
      navigator.overlay!.context.findRenderObject()! as RenderBox;
  Rect anchor;
  if (anchorRect != null) {
    anchor = anchorRect;
  } else {
    final box = context.findRenderObject()! as RenderBox;
    anchor = box.localToGlobal(Offset.zero, ancestor: overlayBox) & box.size;
  }
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return navigator.push<T>(
    _ThPopoverRoute<T>(
      anchor: anchor,
      placement: placement,
      gap: gap,
      width: matchAnchorWidth ? math.max(anchor.width, minWidth) : width,
      minWidth: minWidth,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      surface: surface,
      padding: padding,
      builder: builder,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      duration: reduceMotion ? Duration.zero : ThMotion.fast,
      textDirection: Directionality.of(context),
    ),
  );
}

class _ThPopoverRoute<T> extends PopupRoute<T> {
  _ThPopoverRoute({
    required this.anchor,
    required this.placement,
    required this.gap,
    required this.width,
    required this.minWidth,
    required this.maxWidth,
    required this.maxHeight,
    required this.surface,
    required this.padding,
    required this.builder,
    required this.themes,
    required this.duration,
    required this.textDirection,
  });

  final Rect anchor;
  final ThPopoverPlacement placement;
  final double gap;
  final double? width;
  final double minWidth;
  final double maxWidth;
  final double maxHeight;
  final bool surface;
  final EdgeInsetsGeometry padding;
  final WidgetBuilder builder;
  final CapturedThemes themes;
  final Duration duration;
  final TextDirection textDirection;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Kapat';

  @override
  Duration get transitionDuration => duration;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: ThMotion.standard,
      reverseCurve: Curves.easeIn,
    );
    final above = switch (placement) {
      ThPopoverPlacement.topStart ||
      ThPopoverPlacement.topCenter ||
      ThPopoverPlacement.topEnd =>
        true,
      _ => false,
    };
    final view = MediaQuery.of(context);
    return themes.wrap(
      Builder(
        builder: (context) {
          Widget panel = builder(context);
          if (surface) {
            panel = ThPopoverSurface(padding: padding, child: panel);
          }
          return CustomSingleChildLayout(
            delegate: _PopoverLayout(
              anchor: anchor,
              placement: placement,
              gap: gap,
              width: width,
              minWidth: minWidth,
              maxWidth: maxWidth,
              maxHeight: maxHeight,
              textDirection: textDirection,
              safe: view.padding + view.viewInsets,
            ),
            child: FadeTransition(
              opacity: curved,
              child: AnimatedBuilder(
                animation: curved,
                builder: (context, child) => Transform.translate(
                  offset: Offset(0, (above ? 6 : -6) * (1 - curved.value)),
                  child: child,
                ),
                child: panel,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PopoverLayout extends SingleChildLayoutDelegate {
  const _PopoverLayout({
    required this.anchor,
    required this.placement,
    required this.gap,
    required this.width,
    required this.minWidth,
    required this.maxWidth,
    required this.maxHeight,
    required this.textDirection,
    required this.safe,
  });

  static const double _margin = 8;

  final Rect anchor;
  final ThPopoverPlacement placement;
  final double gap;
  final double? width;
  final double minWidth;
  final double maxWidth;
  final double maxHeight;
  final TextDirection textDirection;
  final EdgeInsets safe;

  bool get _prefersAbove => switch (placement) {
        ThPopoverPlacement.topStart ||
        ThPopoverPlacement.topCenter ||
        ThPopoverPlacement.topEnd =>
          true,
        _ => false,
      };

  double _below(Size size) =>
      size.height - safe.bottom - _margin - anchor.bottom - gap;

  double _above(Size size) => anchor.top - gap - safe.top - _margin;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = constraints.biggest;
    final available = math.max(0.0, size.width - _margin * 2);
    final best = math.max(_below(size), _above(size));
    final height = math.max(120.0, math.min(maxHeight, best));
    if (width != null) {
      final w = math.min(width!, available);
      return BoxConstraints(minWidth: w, maxWidth: w, maxHeight: height);
    }
    return BoxConstraints(
      minWidth: math.min(minWidth, available),
      maxWidth: math.min(maxWidth, available),
      maxHeight: height,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final below = _below(size);
    final above = _above(size);
    bool placeAbove = _prefersAbove;
    if (placeAbove && childSize.height > above && below > above) {
      placeAbove = false;
    } else if (!placeAbove && childSize.height > below && above > below) {
      placeAbove = true;
    }
    var y = placeAbove
        ? anchor.top - gap - childSize.height
        : anchor.bottom + gap;
    y = y.clamp(
      safe.top + _margin,
      math.max(safe.top + _margin,
          size.height - safe.bottom - _margin - childSize.height),
    );

    final rtl = textDirection == TextDirection.rtl;
    final align = switch (placement) {
      ThPopoverPlacement.bottomStart || ThPopoverPlacement.topStart => rtl ? 1 : -1,
      ThPopoverPlacement.bottomEnd || ThPopoverPlacement.topEnd => rtl ? -1 : 1,
      _ => 0,
    };
    var x = switch (align) {
      -1 => anchor.left,
      1 => anchor.right - childSize.width,
      _ => anchor.center.dx - childSize.width / 2,
    };
    x = x.clamp(
      _margin,
      math.max(_margin, size.width - _margin - childSize.width),
    );
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_PopoverLayout old) =>
      old.anchor != anchor ||
      old.placement != placement ||
      old.width != width ||
      old.maxHeight != maxHeight ||
      old.safe != safe;
}

/// Bir tetikleyiciye bağlı açılır panel (bildirimler, profil menüsü, seçiciler).
///
/// ```dart
/// ThPopover(
///   width: 320,
///   placement: ThPopoverPlacement.bottomEnd,
///   builder: (context, toggle, isOpen) =>
///       IconButton(onPressed: toggle, icon: const Icon(PhosphorIcons.bell)),
///   panelBuilder: (context, close) => NotificationsPanel(onDone: close),
/// )
/// ```
class ThPopover extends StatefulWidget {
  const ThPopover({
    super.key,
    required this.builder,
    required this.panelBuilder,
    this.placement = ThPopoverPlacement.bottomStart,
    this.width,
    this.matchAnchorWidth = false,
    this.maxWidth = 440,
    this.maxHeight = 460,
    this.gap = 6,
    this.padding = EdgeInsets.zero,
    this.onOpenChanged,
  });

  /// Tetikleyiciyi kurar; `toggle` paneli açar, `isOpen` açık durumu bildirir.
  final Widget Function(BuildContext context, VoidCallback toggle, bool isOpen)
      builder;

  /// Panel içeriği; `close` paneli kapatır.
  final Widget Function(BuildContext context, VoidCallback close) panelBuilder;
  final ThPopoverPlacement placement;
  final double? width;
  final bool matchAnchorWidth;
  final double maxWidth;
  final double maxHeight;
  final double gap;
  final EdgeInsetsGeometry padding;
  final ValueChanged<bool>? onOpenChanged;

  @override
  State<ThPopover> createState() => _ThPopoverState();
}

class _ThPopoverState extends State<ThPopover> {
  bool _open = false;

  Future<void> _toggle() async {
    if (_open) return;
    setState(() => _open = true);
    widget.onOpenChanged?.call(true);
    await showThPopover<void>(
      context: context,
      placement: widget.placement,
      width: widget.width,
      matchAnchorWidth: widget.matchAnchorWidth,
      maxWidth: widget.maxWidth,
      maxHeight: widget.maxHeight,
      gap: widget.gap,
      padding: widget.padding,
      builder: (ctx) => widget.panelBuilder(
        ctx,
        () => Navigator.of(ctx).maybePop(),
      ),
    );
    if (!mounted) return;
    setState(() => _open = false);
    widget.onOpenChanged?.call(false);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _toggle, _open);
}
