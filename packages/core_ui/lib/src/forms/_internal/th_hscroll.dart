// forms — taşan içerik için yatay kaydırma (dışa aktarılmaz).
//
// Kaydırma çubuğu göstermez, fareyle sürüklenebilir ve kaydırılabilir içerik
// kaldığında kenarları yumuşakça soldurur.
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

class ThHScroll extends StatefulWidget {
  const ThHScroll({
    super.key,
    required this.child,
    this.controller,
    this.padding = EdgeInsets.zero,
    this.fade = true,
    this.fadeWidth = 28,
    this.clipBehavior = Clip.hardEdge,
  });

  final Widget child;
  final ScrollController? controller;
  final EdgeInsets padding;

  /// Taşma olduğunda kenarları soldur.
  final bool fade;
  final double fadeWidth;
  final Clip clipBehavior;

  @override
  State<ThHScroll> createState() => _ThHScrollState();
}

class _ThHScrollState extends State<ThHScroll> {
  final GlobalKey _scrollKey = GlobalKey(debugLabel: 'ThHScroll');
  final ValueNotifier<(bool, bool)> _edges = ValueNotifier((false, false));

  @override
  void dispose() {
    _edges.dispose();
    super.dispose();
  }

  void _update(ScrollMetrics metrics) {
    if (metrics.axis != Axis.horizontal) return;
    final next = (metrics.extentBefore > 1.0, metrics.extentAfter > 1.0);
    if (next == _edges.value) return;
    // Bildirim düzen sırasında gelebilir; dinleyicileri kare sonunda uyar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _edges.value = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scroll = SingleChildScrollView(
      key: _scrollKey,
      controller: widget.controller,
      scrollDirection: Axis.horizontal,
      padding: widget.padding,
      clipBehavior: widget.clipBehavior,
      child: widget.child,
    );

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        scrollbars: false,
        dragDevices: PointerDeviceKind.values.toSet(),
      ),
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) {
          if (n.depth == 0) _update(n.metrics);
          return false;
        },
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) {
            if (n.depth == 0) _update(n.metrics);
            return false;
          },
          child: !widget.fade
              ? scroll
              : ValueListenableBuilder<(bool, bool)>(
                  valueListenable: _edges,
                  child: scroll,
                  builder: (context, edges, child) {
                    final (start, end) = edges;
                    if (!start && !end) return child!;
                    return ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (rect) {
                        final w = rect.width <= 0 ? 1.0 : rect.width;
                        final f = (widget.fadeWidth / w).clamp(0.0, 0.45);
                        return ui.Gradient.linear(
                          rect.centerLeft,
                          rect.centerRight,
                          <Color>[
                            start
                                ? const Color(0x00000000)
                                : const Color(0xFF000000),
                            const Color(0xFF000000),
                            const Color(0xFF000000),
                            end
                                ? const Color(0x00000000)
                                : const Color(0xFF000000),
                          ],
                          <double>[0, f, 1 - f, 1],
                        );
                      },
                      child: child,
                    );
                  },
                ),
        ),
      ),
    );
  }
}
