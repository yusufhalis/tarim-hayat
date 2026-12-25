import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../_internal/pressable.dart';

/// Satır içi metin bağlantısı: üzerine gelince altı çizilir; [arrow] ile
/// sağında hafifçe kayan bir ok gösterir ("Tümünü Gör →").
///
/// ```dart
/// ThLink('Tümünü Gör', arrow: true, onTap: () => context.go('/ilanlar'))
/// ThLink('Kullanım Koşulları', onTap: openTerms, style: context.tt.bodySm)
/// ```
class ThLink extends StatelessWidget {
  const ThLink(
    this.label, {
    super.key,
    required this.onTap,
    this.arrow = false,
    this.icon,
    this.style,
    this.color,
    this.muted = false,
    this.underline = false,
  });

  final String label;

  /// `null` ise bağlantı devre dışıdır.
  final VoidCallback? onTap;

  /// Sağda ok gösterir.
  final bool arrow;

  /// Metnin solunda küçük ikon.
  final IconData? icon;

  /// Temel metin stili (varsayılan `context.tt.label`). Renk bağlantı rengine çevrilir.
  final TextStyle? style;
  final Color? color;

  /// İkincil renkte (alt bilgi bağlantıları); üzerine gelince marka rengine döner.
  final bool muted;

  /// Altı her zaman çizili (paragraf içi bağlantı).
  final bool underline;

  @override
  Widget build(BuildContext context) {
    return ThPressable(
      onTap: onTap,
      isLink: true,
      builder: (context, s) {
        final c = context.c;
        final base = style ?? context.tt.label;
        final fg = !s.enabled
            ? c.textMuted
            : muted && !s.hovered && !s.focused
                ? c.textSecondary
                : (color ?? c.brandText);
        final size = (base.fontSize ?? 14) + 2;
        final lined = underline || s.hovered || s.pressed;
        return AnimatedContainer(
          duration: ThMotion.fast,
          padding: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            borderRadius: ThRadius.brXs,
            boxShadow: s.focused ? thFocusRing(c) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: size, color: fg),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: base.copyWith(
                    color: fg,
                    decoration:
                        lined ? TextDecoration.underline : TextDecoration.none,
                    decorationColor: fg.withValues(alpha: 0.55),
                    decorationThickness: 1.5,
                  ),
                ),
              ),
              if (arrow) ...[
                const SizedBox(width: 4),
                AnimatedSlide(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : ThMotion.base,
                  curve: ThMotion.standard,
                  offset: Offset(s.hovered ? 0.22 : 0, 0),
                  child: Icon(
                    PhosphorIconsBold.arrowRight,
                    size: size - 2,
                    color: fg,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
