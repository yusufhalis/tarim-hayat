// forms — tüm girdilerin ortak çerçevesi (dışa aktarılmaz).
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../inputs/th_field_label.dart';
import 'forms_utils.dart';

/// Tüm girdilerin ortak kabuğu: dolgu, 1 px çizgi, üzerine gelme / odak /
/// hata / devre dışı görünümleri.
class ThFieldFrame extends StatelessWidget {
  const ThFieldFrame({
    super.key,
    required this.child,
    this.focused = false,
    this.hovered = false,
    this.enabled = true,
    this.error = false,
    this.minHeight = 48,
    this.radius = const BorderRadius.all(Radius.circular(12)),
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
    this.alignment = Alignment.centerLeft,
  });

  final Widget child;
  final bool focused;
  final bool hovered;
  final bool enabled;
  final bool error;
  final double minHeight;
  final BorderRadius radius;
  final EdgeInsetsGeometry padding;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final Color accent = error ? c.danger : c.brandText;
    final Color borderColor = !enabled
        ? c.borderSoft
        : error
            ? c.danger
            : focused
                ? c.brandText
                : hovered
                    ? c.borderStrong
                    : c.border;
    final Color fill = !enabled
        ? c.bgAlt
        : focused
            ? c.surface
            : hovered
                ? c.fillHover
                : c.fill;
    final halo = focused && enabled
        ? accent.withValues(alpha: c.isDark ? 0.20 : 0.16)
        : accent.withValues(alpha: 0);

    return AnimatedContainer(
      duration: thDur(context, ThMotion.fast),
      curve: ThMotion.standard,
      constraints: BoxConstraints(minHeight: minHeight),
      padding: padding,
      alignment: alignment,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: radius,
        boxShadow: [BoxShadow(color: halo, spreadRadius: 3.5)],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: borderColor,
          width: (focused || error) && enabled ? 1.5 : 1,
        ),
      ),
      child: child,
    );
  }
}

/// Etiket + alan + yardım / hata satırı. Bütün girdiler bunu kullanır; böylece
/// dikey ritim her yerde aynıdır.
class ThFieldScaffold extends StatelessWidget {
  const ThFieldScaffold({
    super.key,
    required this.child,
    this.label,
    this.isRequired = false,
    this.optional = false,
    this.labelInfo,
    this.labelTrailing,
    this.helper,
    this.error,
    this.counter,
    this.enabled = true,
  });

  final Widget child;
  final String? label;
  final bool isRequired;
  final bool optional;
  final String? labelInfo;
  final Widget? labelTrailing;
  final String? helper;
  final String? error;
  final String? counter;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final hasError = error != null && error!.isNotEmpty;
    final hasHelper = helper != null && helper!.isNotEmpty;
    final hasMessage = hasError || hasHelper || counter != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          ThFieldLabel(
            label!,
            isRequired: isRequired,
            optional: optional,
            info: labelInfo,
            trailing: labelTrailing,
            enabled: enabled,
          ),
          const SizedBox(height: 8),
        ],
        child,
        AnimatedSize(
          duration: thDur(context, ThMotion.fast),
          curve: ThMotion.standard,
          alignment: Alignment.topLeft,
          child: !hasMessage
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (hasError) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 1.5),
                          child: Icon(
                            PhosphorIconsFill.warningCircle,
                            size: 14,
                            color: c.danger,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: hasError
                            ? Semantics(
                                liveRegion: true,
                                child: Text(
                                  error!,
                                  style: tt.caption.copyWith(color: c.danger),
                                ),
                              )
                            : Text(
                                hasHelper ? helper! : '',
                                style: tt.caption.copyWith(
                                  color:
                                      enabled ? c.textSecondary : c.textMuted,
                                ),
                              ),
                      ),
                      if (counter != null) ...[
                        const SizedBox(width: ThSpace.x3),
                        Text(
                          counter!,
                          style: tt.caption.copyWith(
                            color: c.textMuted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
