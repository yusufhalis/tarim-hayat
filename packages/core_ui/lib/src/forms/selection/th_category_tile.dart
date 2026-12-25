import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../_internal/th_form_tap.dart';

/// [ThCategoryTile] boyutu.
enum ThCategoryTileSize { sm, md, lg }

/// Yumuşak kare içinde ikon + etiket kutucuğu (ana sayfa ızgarası, hayvan
/// kategorileri, "İlan Tipi" seçimi).
///
/// ```dart
/// ThCategoryTile(
///   icon: PhosphorIcons.cow,
///   selectedIcon: PhosphorIconsFill.cow,
///   label: 'Büyükbaş',
///   selected: category == 'cattle',
///   onTap: () => setState(() => category = 'cattle'),
/// )
/// ```
class ThCategoryTile extends StatelessWidget {
  const ThCategoryTile({
    super.key,
    required this.label,
    this.icon,
    this.selectedIcon,
    this.leading,
    this.caption,
    this.selected = false,
    this.onTap,
    this.axis = Axis.vertical,
    this.size = ThCategoryTileSize.md,
    this.enabled = true,
    this.trailing,
  }) : assert(icon != null || leading != null, 'icon ya da leading verin');

  final String label;
  final IconData? icon;

  /// Seçiliyken gösterilecek ikon (genellikle Fill stili).
  final IconData? selectedIcon;

  /// İkon yerine özel içerik (çizim, görsel).
  final Widget? leading;

  /// Etiketin altındaki küçük açıklama (ör. "1.248 ilan").
  final String? caption;
  final bool selected;
  final VoidCallback? onTap;

  /// Dikey: ikon üstte, etiket altta. Yatay: ikon solda, etiket sağda.
  final Axis axis;
  final ThCategoryTileSize size;
  final bool enabled;

  /// Yatay düzende sağda gösterilen içerik (ok, rozet).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final (box, iconSize, pad, labelStyle) = switch (size) {
      ThCategoryTileSize.sm => (38.0, 19.0, 10.0, tt.labelSm),
      ThCategoryTileSize.md => (46.0, 23.0, 14.0, tt.label.copyWith(fontSize: 13.5)),
      ThCategoryTileSize.lg => (56.0, 28.0, 18.0, tt.label.copyWith(fontSize: 15)),
    };

    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: ThFormTap(
        onTap: onTap,
        enabled: enabled,
        selected: selected,
        borderRadius: ThRadius.brMd,
        builder: (context, states) {
          final lifted = states.hovered && !states.pressed;
          final Color border;
          if (selected) {
            border = c.brandText;
          } else if (states.hovered) {
            border = c.brandSoftBorder;
          } else {
            border = c.border;
          }
          final iconBox = AnimatedContainer(
            duration: thMotion(context, ThMotion.fast),
            width: box,
            height: box,
            decoration: BoxDecoration(
              color: selected ? c.brand : c.brandSoft,
              borderRadius: BorderRadius.circular(box * 0.3),
            ),
            alignment: Alignment.center,
            child: leading ??
                Icon(
                  selected ? (selectedIcon ?? icon) : icon,
                  size: iconSize,
                  color: selected ? c.onBrand : c.brandText,
                ),
          );
          final labelText = Text(
            label,
            maxLines: axis == Axis.vertical ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            textAlign: axis == Axis.vertical ? TextAlign.center : TextAlign.start,
            style: labelStyle.copyWith(
              color: selected ? c.brandText : c.text,
              fontWeight: FontWeight.w700,
            ),
          );
          final captionText = caption == null
              ? null
              : Text(
                  caption!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign:
                      axis == Axis.vertical ? TextAlign.center : TextAlign.start,
                  style: tt.caption.copyWith(fontSize: 12),
                );

          final Widget content = axis == Axis.vertical
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    iconBox,
                    SizedBox(height: pad * 0.72),
                    labelText,
                    if (captionText != null) ...[
                      const SizedBox(height: 2),
                      captionText,
                    ],
                  ],
                )
              : Row(
                  children: [
                    iconBox,
                    SizedBox(width: pad * 0.85),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          labelText,
                          if (captionText != null) ...[
                            const SizedBox(height: 2),
                            captionText,
                          ],
                        ],
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: ThSpace.x2),
                      trailing!,
                    ],
                  ],
                );

          return AnimatedContainer(
            duration: thMotion(context, ThMotion.base),
            curve: ThMotion.standard,
            transform: Matrix4.translationValues(0, lifted ? -2 : 0, 0),
            padding: EdgeInsets.symmetric(
              horizontal: axis == Axis.vertical ? pad * 0.7 : pad,
              vertical: pad,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? c.brandSoft
                  : (states.hovered ? c.surfaceHover : c.surface),
              borderRadius: ThRadius.brMd,
              border: Border.all(color: border, width: selected ? 1.5 : 1),
              boxShadow: lifted ? c.shadowMd : null,
            ),
            child: content,
          );
        },
      ),
    );
  }
}
