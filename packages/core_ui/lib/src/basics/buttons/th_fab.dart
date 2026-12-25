import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../_internal/pressable.dart';

/// Mobil alt çubuğun ortasındaki yuvarlak "+" (İlan Ver) butonu.
/// Karanlık temada marka ışıması yayar. [label] verilirse geniş (hap) biçim alır.
///
/// ```dart
/// ThFab(onPressed: () => context.go('/ilan-ver'))
/// ThFab(label: 'İlan Ver', onPressed: createListing)   // masaüstü: geniş
/// ```
class ThFab extends StatelessWidget {
  const ThFab({
    super.key,
    required this.onPressed,
    this.icon = PhosphorIconsBold.plus,
    this.tooltip = 'İlan Ver',
    this.label,
    this.size = 56,
  });

  final VoidCallback? onPressed;
  final IconData icon;

  /// İpucu ve ekran okuyucu etiketi.
  final String tooltip;

  /// Verilirse ikonun yanında metin gösterilir (geniş FAB).
  final String? label;

  /// Çap (geniş biçimde yükseklik).
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: ThPressable(
        onTap: onPressed,
        semanticLabel: tooltip,
        builder: (context, s) {
          final c = context.c;
          final reduceMotion = MediaQuery.disableAnimationsOf(context);
          final enabled = s.enabled;
          final colors = !enabled
              ? [c.fill, c.fill]
              : s.pressed
                  ? [c.brandPressed, c.brandPressed]
                  : s.hovered
                      ? [c.brandHover, c.brandHover]
                      : [
                          Color.lerp(c.brandGradient.first, c.brand, 0.3)!,
                          Color.lerp(c.brandGradient.last, c.brand, 0.3)!,
                        ];
          final fg = enabled ? c.onBrand : c.textMuted;
          return AnimatedScale(
            duration: reduceMotion ? Duration.zero : ThMotion.fast,
            curve: ThMotion.standard,
            scale: s.pressed
                ? 0.96
                : s.hovered
                    ? 1.05
                    : 1,
            child: AnimatedContainer(
              duration: reduceMotion ? Duration.zero : ThMotion.fast,
              height: size,
              width: label == null ? size : null,
              padding: label == null
                  ? EdgeInsets.zero
                  : EdgeInsets.only(left: size * 0.32, right: size * 0.42),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: colors,
                ),
                borderRadius: ThRadius.brPill,
                boxShadow: [
                  if (enabled) ...(c.isDark || s.hovered ? c.glow : c.shadowMd),
                  if (s.focused) ...thFocusRing(c),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: size * 0.43, color: fg),
                  if (label != null) ...[
                    const SizedBox(width: 10),
                    Text(
                      label!,
                      style: context.tt.label.copyWith(color: fg, fontSize: 15),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
