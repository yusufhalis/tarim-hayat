import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../_internal/th_form_tap.dart';
import '../_internal/th_sliding_row.dart';
import 'th_segmented.dart';

/// [ThTabs] sekmesi.
///
/// `ThTab(value: 'vets', label: 'Veterinerler', count: 42)`
@immutable
class ThTab<T> {
  const ThTab({
    required this.value,
    required this.label,
    this.icon,
    this.count,
    this.enabled = true,
  });

  final T value;
  final String label;
  final IconData? icon;
  final int? count;
  final bool enabled;
}

/// Alt çizgili sekmeler ("Veterinerler | Hizmetler"). `TabController` gerekmez.
///
/// Gösterge seçili sekmeye kayar; sığmayan sekmeler yatay kayar; ← → ile gezilir.
///
/// ```dart
/// ThTabs<String>(
///   value: tab,
///   tabs: const [
///     ThTab(value: 'credit', label: 'Kredi / Hibe'),
///     ThTab(value: 'insurance', label: 'Sigorta'),
///   ],
///   onChanged: (v) => setState(() => tab = v),
/// )
/// ```
class ThTabs<T> extends StatefulWidget {
  const ThTabs({
    super.key,
    required this.tabs,
    required this.value,
    required this.onChanged,
    this.expanded = false,
    this.size = ThControlSize.md,
    this.showDivider = true,
  });

  final List<ThTab<T>> tabs;
  final T value;
  final ValueChanged<T>? onChanged;

  /// true: sekmeler satırı eşit genişlikte doldurur.
  final bool expanded;
  final ThControlSize size;

  /// Sekmelerin altındaki tam genişlikte ince çizgi.
  final bool showDivider;

  @override
  State<ThTabs<T>> createState() => _ThTabsState<T>();
}

class _ThTabsState<T> extends State<ThTabs<T>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _position;
  final List<FocusNode> _nodes = [];
  final List<GlobalKey> _keys = [];

  int get _index {
    final i = widget.tabs.indexWhere((t) => t.value == widget.value);
    return i < 0 ? 0 : i;
  }

  @override
  void initState() {
    super.initState();
    _position = AnimationController.unbounded(vsync: this, value: _index * 1.0);
    _syncNodes();
  }

  void _syncNodes() {
    while (_nodes.length < widget.tabs.length) {
      _nodes.add(FocusNode(debugLabel: 'tab-${_nodes.length}'));
      _keys.add(GlobalKey());
    }
    while (_nodes.length > widget.tabs.length) {
      _nodes.removeLast().dispose();
      _keys.removeLast();
    }
  }

  @override
  void didUpdateWidget(covariant ThTabs<T> oldWidget) {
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
    final tab = widget.tabs[index];
    if (widget.onChanged == null || !tab.enabled) return;
    if (tab.value != widget.value) widget.onChanged!(tab.value);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || widget.onChanged == null) {
      return KeyEventResult.ignored;
    }
    final focused = _nodes.indexWhere((n) => n.hasFocus);
    if (focused < 0) return KeyEventResult.ignored;
    final int direction;
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      direction = 1;
    } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      direction = -1;
    } else {
      return KeyEventResult.ignored;
    }
    var next = focused + direction;
    while (next >= 0 && next < widget.tabs.length && !widget.tabs[next].enabled) {
      next += direction;
    }
    if (next >= 0 && next < widget.tabs.length) {
      _nodes[next].requestFocus();
      _select(next);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (height, textStyle, gap) = switch (widget.size) {
      ThControlSize.sm => (38.0, context.tt.labelSm.copyWith(fontSize: 13), 20.0),
      ThControlSize.md => (46.0, context.tt.label, 28.0),
      ThControlSize.lg => (54.0, context.tt.label.copyWith(fontSize: 15.5), 32.0),
    };
    final selectedIndex = _index;

    final tabs = <Widget>[
      for (var i = 0; i < widget.tabs.length; i++)
        _TabButton<T>(
          key: _keys[i],
          tab: widget.tabs[i],
          selected: i == selectedIndex,
          enabled: widget.onChanged != null && widget.tabs[i].enabled,
          focusNode: _nodes[i],
          textStyle: textStyle,
          onTap: () => _select(i),
        ),
    ];

    final indicator = Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        height: 2.5,
        decoration: BoxDecoration(
          color: c.brandText,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(3)),
        ),
      ),
    );

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            if (widget.showDivider)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(height: 1, color: c.border),
              ),
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final sliding = AnimatedBuilder(
                    animation: _position,
                    builder: (context, _) => ThSlidingRow(
                      indicator: indicator,
                      segments: tabs,
                      position: _position.value,
                      height: height,
                      expanded: widget.expanded,
                      gap: widget.expanded ? 0 : gap,
                    ),
                  );
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: widget.expanded && constraints.hasBoundedWidth
                        ? ConstrainedBox(
                            constraints:
                                BoxConstraints(minWidth: constraints.maxWidth),
                            child: sliding,
                          )
                        : sliding,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabButton<T> extends StatelessWidget {
  const _TabButton({
    super.key,
    required this.tab,
    required this.selected,
    required this.enabled,
    required this.focusNode,
    required this.textStyle,
    required this.onTap,
  });

  final ThTab<T> tab;
  final bool selected;
  final bool enabled;
  final FocusNode focusNode;
  final TextStyle textStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ThFormTap(
      onTap: onTap,
      enabled: enabled,
      focusNode: focusNode,
      selected: selected,
      borderRadius: ThRadius.brXs,
      ringOffset: -2,
      builder: (context, states) {
        final Color color;
        if (!tab.enabled) {
          color = c.textMuted;
        } else if (selected) {
          color = c.brandText;
        } else if (states.hovered || states.pressed) {
          color = c.text;
        } else {
          color = c.textSecondary;
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (tab.icon != null) ...[
                  Icon(tab.icon, size: 18, color: color),
                  const SizedBox(width: 7),
                ],
                AnimatedDefaultTextStyle(
                  duration: thMotion(context, ThMotion.fast),
                  style: textStyle.copyWith(
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                  child: Text(tab.label, maxLines: 1, softWrap: false),
                ),
                if (tab.count != null) ...[
                  const SizedBox(width: 7),
                  ThCountBadge(
                    count: tab.count!,
                    tone: selected
                        ? ThCountBadgeTone.brand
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
