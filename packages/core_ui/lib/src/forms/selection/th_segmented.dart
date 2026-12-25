import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../_internal/th_form_tap.dart';
import '../_internal/th_sliding_row.dart';

/// [ThSegmented] ve [ThTabs] boyutları.
enum ThControlSize { sm, md, lg }

/// [ThSegmented] parçası.
///
/// `ThSegment(value: 'sale', label: 'Satılık', count: 128)`
@immutable
class ThSegment<T> {
  const ThSegment({
    required this.value,
    required this.label,
    this.icon,
    this.count,
    this.enabled = true,
  });

  final T value;
  final String label;
  final IconData? icon;

  /// Etiketin yanında gösterilen sayı (ör. ilan adedi).
  final int? count;
  final bool enabled;
}

/// Hap biçimli bölümlü seçici ("İş Arayan | İş Veren").
///
/// Seçili parça marka renginde bir haptır ve konumlar arasında kayar. Sığmazsa
/// yatay kayar; ← → ile seçim değişir, Enter / Boşluk odaktaki parçayı seçer.
///
/// ```dart
/// ThSegmented<String>(
///   value: mode,
///   segments: const [
///     ThSegment(value: 'seeker', label: 'İş Arayan'),
///     ThSegment(value: 'employer', label: 'İş Veren'),
///   ],
///   onChanged: (v) => setState(() => mode = v),
/// )
/// ```
class ThSegmented<T> extends StatefulWidget {
  const ThSegmented({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.expanded = true,
    this.size = ThControlSize.md,
    this.enabled = true,
    this.semanticLabel,
  });

  final List<ThSegment<T>> segments;
  final T value;
  final ValueChanged<T>? onChanged;

  /// true: parçalar eşit genişlikte ve satırı doldurur; false: içerik kadar.
  final bool expanded;
  final ThControlSize size;
  final bool enabled;
  final String? semanticLabel;

  @override
  State<ThSegmented<T>> createState() => _ThSegmentedState<T>();
}

class _ThSegmentedState<T> extends State<ThSegmented<T>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _position;
  final List<FocusNode> _nodes = [];
  final List<GlobalKey> _keys = [];

  int get _index {
    final i = widget.segments.indexWhere((s) => s.value == widget.value);
    return i < 0 ? 0 : i;
  }

  bool get _active => widget.enabled && widget.onChanged != null;

  @override
  void initState() {
    super.initState();
    _position = AnimationController.unbounded(vsync: this, value: _index * 1.0);
    _syncNodes();
  }

  void _syncNodes() {
    while (_nodes.length < widget.segments.length) {
      _nodes.add(FocusNode(debugLabel: 'segment-${_nodes.length}'));
      _keys.add(GlobalKey());
    }
    while (_nodes.length > widget.segments.length) {
      _nodes.removeLast().dispose();
      _keys.removeLast();
    }
  }

  @override
  void didUpdateWidget(covariant ThSegmented<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncNodes();
    final target = _index * 1.0;
    if (_position.value != target && !_position.isAnimating ||
        oldWidget.value != widget.value) {
      final duration = thMotion(context, ThMotion.base);
      if (duration == Duration.zero) {
        _position.value = target;
      } else {
        _position.animateTo(target,
            duration: duration, curve: ThMotion.standard);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  void _reveal() {
    if (!mounted) return;
    final ctx = _keys[_index].currentContext;
    if (ctx == null) return;
    final scrollable = Scrollable.maybeOf(ctx);
    if (scrollable == null || scrollable.position.maxScrollExtent <= 0) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.5,
      duration: thMotion(context, ThMotion.base),
      curve: ThMotion.standard,
    );
  }

  @override
  void dispose() {
    _position.dispose();
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _select(int index) {
    final segment = widget.segments[index];
    if (!_active || !segment.enabled) return;
    if (segment.value != widget.value) widget.onChanged!(segment.value);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !_active) return KeyEventResult.ignored;
    final focused = _nodes.indexWhere((n) => n.hasFocus);
    if (focused < 0) return KeyEventResult.ignored;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    int step;
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      step = rtl ? -1 : 1;
    } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      step = rtl ? 1 : -1;
    } else if (event.logicalKey == LogicalKeyboardKey.home) {
      step = -widget.segments.length;
    } else if (event.logicalKey == LogicalKeyboardKey.end) {
      step = widget.segments.length;
    } else {
      return KeyEventResult.ignored;
    }
    var next = focused;
    final direction = step.sign;
    var remaining = step.abs();
    while (remaining > 0) {
      var probe = next + direction;
      while (probe >= 0 &&
          probe < widget.segments.length &&
          !widget.segments[probe].enabled) {
        probe += direction;
      }
      if (probe < 0 || probe >= widget.segments.length) break;
      next = probe;
      remaining--;
    }
    if (next != focused) {
      _nodes[next].requestFocus();
      _select(next);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (height, padH, textStyle, iconSize) = switch (widget.size) {
      ThControlSize.sm => (32.0, 12.0, context.tt.labelSm, 15.0),
      ThControlSize.md => (40.0, 16.0, context.tt.label, 17.0),
      ThControlSize.lg => (46.0, 20.0, context.tt.label.copyWith(fontSize: 15), 19.0),
    };
    const trackPad = 4.0;
    final selectedIndex = _index;

    final segments = <Widget>[
      for (var i = 0; i < widget.segments.length; i++)
        _SegmentButton<T>(
          key: _keys[i],
          segment: widget.segments[i],
          selected: i == selectedIndex,
          enabled: _active && widget.segments[i].enabled,
          focusNode: _nodes[i],
          padding: padH,
          textStyle: textStyle,
          iconSize: iconSize,
          onTap: () => _select(i),
        ),
    ];

    final indicator = DecoratedBox(
      decoration: BoxDecoration(
        color: _active ? c.brand : c.textMuted,
        borderRadius: ThRadius.brPill,
        boxShadow: _active ? c.shadowSm : null,
      ),
    );

    Widget row(double minWidth) {
      final sliding = AnimatedBuilder(
        animation: _position,
        builder: (context, _) => ThSlidingRow(
          indicator: indicator,
          segments: segments,
          position: _position.value,
          height: height,
          expanded: widget.expanded,
          gap: 2,
          minSegmentWidth: height * 1.4,
        ),
      );
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: widget.expanded && minWidth > 0
            ? ConstrainedBox(
                constraints: BoxConstraints(minWidth: minWidth),
                child: sliding,
              )
            : sliding,
      );
    }

    final track = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: Semantics(
        container: true,
        label: widget.semanticLabel,
        child: Opacity(
          opacity: widget.enabled ? 1 : 0.6,
          child: Container(
            height: height + trackPad * 2,
            padding: const EdgeInsets.all(trackPad),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.fill,
              borderRadius: ThRadius.brPill,
              border: Border.all(color: c.borderSoft),
            ),
            child: widget.expanded
                ? LayoutBuilder(
                    builder: (context, constraints) => row(
                      constraints.hasBoundedWidth ? constraints.maxWidth : 0,
                    ),
                  )
                : row(0),
          ),
        ),
      ),
    );

    if (widget.expanded) return track;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      heightFactor: 1,
      child: track,
    );
  }
}

class _SegmentButton<T> extends StatelessWidget {
  const _SegmentButton({
    super.key,
    required this.segment,
    required this.selected,
    required this.enabled,
    required this.focusNode,
    required this.padding,
    required this.textStyle,
    required this.iconSize,
    required this.onTap,
  });

  final ThSegment<T> segment;
  final bool selected;
  final bool enabled;
  final FocusNode focusNode;
  final double padding;
  final TextStyle textStyle;
  final double iconSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ThFormTap(
      onTap: onTap,
      enabled: enabled,
      focusNode: focusNode,
      selected: selected,
      borderRadius: ThRadius.brPill,
      ringOffset: -1,
      builder: (context, states) {
        final Color color;
        if (selected) {
          color = c.onBrand;
        } else if (!segment.enabled) {
          color = c.textMuted;
        } else if (states.hovered || states.pressed) {
          color = c.text;
        } else {
          color = c.textSecondary;
        }
        return AnimatedContainer(
          duration: thMotion(context, ThMotion.fast),
          padding: EdgeInsets.symmetric(horizontal: padding),
          decoration: BoxDecoration(
            borderRadius: ThRadius.brPill,
            color: !selected && states.hovered
                ? c.fillHover
                : c.fillHover.withValues(alpha: 0),
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (segment.icon != null) ...[
                  TweenAnimationBuilder<Color?>(
                    tween: ColorTween(end: color),
                    duration: thMotion(context, ThMotion.fast),
                    builder: (context, value, _) =>
                        Icon(segment.icon, size: iconSize, color: value),
                  ),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: AnimatedDefaultTextStyle(
                    duration: thMotion(context, ThMotion.fast),
                    style: textStyle.copyWith(
                      color: color,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                    child: Text(
                      segment.label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.fade,
                    ),
                  ),
                ),
                if (segment.count != null) ...[
                  const SizedBox(width: 7),
                  ThCountBadge(
                    count: segment.count!,
                    tone: selected
                        ? ThCountBadgeTone.onBrand
                        : ThCountBadgeTone.neutral,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// [ThCountBadge] renk tonu.
enum ThCountBadgeTone { neutral, brand, onBrand }

/// Sekme, çip ve bölümlerde kullanılan küçük sayı rozeti.
///
/// `ThCountBadge(count: 1248)` → "1.248"
class ThCountBadge extends StatelessWidget {
  const ThCountBadge({
    super.key,
    required this.count,
    this.tone = ThCountBadgeTone.neutral,
  });

  final int count;
  final ThCountBadgeTone tone;

  static String _format(int value) {
    final digits = value.abs().toString();
    final buffer = StringBuffer(value < 0 ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = switch (tone) {
      ThCountBadgeTone.neutral => (
          c.textSecondary.withValues(alpha: 0.14),
          c.textSecondary
        ),
      ThCountBadgeTone.brand => (c.brandSoft, c.brandText),
      ThCountBadgeTone.onBrand => (c.onBrand.withValues(alpha: 0.18), c.onBrand),
    };
    return AnimatedContainer(
      duration: thMotion(context, ThMotion.fast),
      constraints: const BoxConstraints(minWidth: 20),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: ThRadius.brPill),
      child: Text(
        _format(count),
        textAlign: TextAlign.center,
        maxLines: 1,
        style: context.tt.labelSm.copyWith(
          fontSize: 11,
          height: 1.25,
          color: fg,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
