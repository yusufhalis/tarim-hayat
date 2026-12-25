import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../_internal/pressable.dart';
import '../indicators/th_count_badge.dart';
import '../indicators/th_progress.dart';

/// [ThIconButton] görünüm çeşitleri.
enum ThIconButtonVariant {
  /// Zeminsiz; üzerine gelince dolgu (araç çubukları) — varsayılan.
  ghost,

  /// Marka tonlu yumuşak zemin.
  tonal,

  /// 1 px çerçeveli, kart zeminli.
  outline,

  /// Dolu marka zemini.
  filled,

  /// Fotoğraf üzerinde koyu yarı saydam zemin + beyaz ikon (favori, paylaş).
  overlay,
}

/// [ThIconButton] ölçüleri: sm 32, md 40, lg 48 px.
enum ThIconButtonSize {
  sm(32, 16, 8),
  md(40, 20, 10),
  lg(48, 22, 12);

  const ThIconButtonSize(this.box, this.icon, this.radius);

  final double box;
  final double icon;
  final double radius;
}

/// Yalnızca ikonlu buton. [tooltip] zorunludur (erişilebilirlik etiketi de odur).
///
/// ```dart
/// ThIconButton(
///   icon: ThIcons.favorite, selectedIcon: ThIcons.favoriteFill,
///   selected: isFavorite, selectedColor: context.c.heart,
///   tooltip: 'Favorilere ekle', onPressed: toggleFavorite,
/// )
/// ThIconButton(icon: ThIcons.notifications, tooltip: 'Bildirimler', count: 3, onPressed: open)
/// ```
class ThIconButton extends StatelessWidget {
  const ThIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selectedIcon,
    this.selected = false,
    this.selectedColor,
    this.variant = ThIconButtonVariant.ghost,
    this.size = ThIconButtonSize.md,
    this.round = false,
    this.count,
    this.dot = false,
    this.loading = false,
    this.color,
    this.autofocus = false,
  });

  final IconData icon;

  /// İpucu ve ekran okuyucu etiketi.
  final String tooltip;

  /// `null` ise devre dışıdır.
  final VoidCallback? onPressed;

  /// [selected] iken gösterilecek ikon (genellikle Fill stili).
  final IconData? selectedIcon;
  final bool selected;

  /// Seçili ikon rengi (varsayılan `brandText`; favori için `context.c.heart`).
  final Color? selectedColor;
  final ThIconButtonVariant variant;
  final ThIconButtonSize size;

  /// Tam daire biçimi.
  final bool round;

  /// Sağ üstte sayı balonu (0 ya da `null` ise gizli).
  final int? count;

  /// Sağ üstte sayısız küçük nokta (okunmamış işareti).
  final bool dot;
  final bool loading;

  /// Normal durumdaki ikon rengini ezer.
  final Color? color;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null && !loading;
    return Tooltip(
      message: tooltip,
      child: ThPressable(
        onTap: loading ? null : onPressed,
        semanticLabel: tooltip,
        selected: selected ? true : null,
        autofocus: autofocus,
        builder: (context, s) => _build(context, s, disabled),
      ),
    );
  }

  Widget _build(BuildContext context, ThPressState s, bool disabled) {
    final c = context.c;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final hover = s.hovered;
    final press = s.pressed;

    Color bg;
    Color fg;
    Color? border;
    switch (variant) {
      case ThIconButtonVariant.ghost:
        bg = press
            ? c.fillHover
            : hover
                ? c.fill
                : Colors.transparent;
        fg = color ?? (hover ? c.text : c.textSecondary);
      case ThIconButtonVariant.tonal:
        bg = press || hover
            ? Color.alphaBlend(
                c.brandText.withValues(alpha: press ? 0.18 : 0.10),
                c.brandSoft,
              )
            : c.brandSoft;
        fg = color ?? c.brandText;
      case ThIconButtonVariant.outline:
        bg = press
            ? c.fill
            : hover
                ? c.surfaceHover
                : c.surface;
        fg = color ?? (hover ? c.text : c.textSecondary);
        border = hover ? c.borderStrong : c.border;
      case ThIconButtonVariant.filled:
        bg = press
            ? c.brandPressed
            : hover
                ? c.brandHover
                : c.brand;
        fg = color ?? c.onBrand;
      case ThIconButtonVariant.overlay:
        bg = Colors.black.withValues(alpha: press ? 0.62 : (hover ? 0.52 : 0.38));
        fg = color ?? Colors.white;
        border = Colors.white.withValues(alpha: hover ? 0.30 : 0.16);
    }

    if (selected) {
      final accent = selectedColor ?? c.brandText;
      switch (variant) {
        case ThIconButtonVariant.ghost || ThIconButtonVariant.outline:
          fg = accent;
          if (selectedColor == null) {
            bg = hover
                ? Color.alphaBlend(
                    c.brandText.withValues(alpha: 0.10),
                    c.brandSoft,
                  )
                : c.brandSoft;
            if (variant == ThIconButtonVariant.outline) {
              border = c.brandSoftBorder;
            }
          }
        case ThIconButtonVariant.tonal || ThIconButtonVariant.overlay:
          fg = selectedColor ?? (variant == ThIconButtonVariant.overlay ? Colors.white : accent);
        case ThIconButtonVariant.filled:
          break;
      }
    }

    if (disabled) {
      fg = variant == ThIconButtonVariant.overlay
          ? Colors.white.withValues(alpha: 0.45)
          : c.textMuted;
      bg = switch (variant) {
        ThIconButtonVariant.ghost => Colors.transparent,
        ThIconButtonVariant.outline => c.surface,
        ThIconButtonVariant.overlay => Colors.black.withValues(alpha: 0.24),
        _ => c.fill,
      };
      if (variant == ThIconButtonVariant.outline) border = c.border;
    }

    final glyph = selected ? (selectedIcon ?? icon) : icon;

    Widget box = AnimatedContainer(
      duration: reduceMotion ? Duration.zero : ThMotion.fast,
      curve: ThMotion.standard,
      width: size.box,
      height: size.box,
      decoration: BoxDecoration(
        color: bg,
        borderRadius:
            BorderRadius.circular(round ? ThRadius.pill : size.radius),
        border: border != null ? Border.all(color: border) : null,
        boxShadow: [
          if (variant == ThIconButtonVariant.filled && hover && !press)
            ...c.glow,
          if (s.focused) ...thFocusRing(c),
        ],
      ),
      alignment: Alignment.center,
      child: loading
          ? ThSpinner(size: size.icon, strokeWidth: 2, color: fg)
          : Icon(glyph, size: size.icon, color: fg),
    );

    final showCount = (count ?? 0) > 0;
    if (showCount || dot) {
      box = Stack(
        clipBehavior: Clip.none,
        children: [
          box,
          if (showCount)
            Positioned(
              top: -4,
              right: -5,
              child: ThCountBadge(count!, ringColor: c.bg),
            )
          else
            Positioned(
              top: size.box * 0.2,
              right: size.box * 0.2,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: c.danger,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.surface, width: 1.5),
                ),
              ),
            ),
        ],
      );
    }

    // Mobilde küçük butonun dokunma alanını 40 px'e tamamla.
    if (size == ThIconButtonSize.sm && context.isMobile) {
      box = Padding(padding: const EdgeInsets.all(4), child: box);
    }
    return box;
  }
}
