import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import 'th_tone.dart';

/// [ThBadge] ölçüleri.
enum ThBadgeSize {
  sm(20, 7, 11, 12),
  md(24, 9, 12, 13),
  lg(28, 11, 13, 15);

  const ThBadgeSize(this.height, this.paddingX, this.fontSize, this.iconSize);

  final double height;
  final double paddingX;
  final double fontSize;
  final double iconSize;
}

/// Durum / rol rozeti (hap biçimli).
///
/// Ton örnekleri: "İşveren" `brand`, "Çoban" `sky`, "Öne Çıkan" `gold`,
/// "Acil" `danger`, "Onaylı" `success`, "Beklemede" `warning`, "Taslak" `neutral`.
/// Fotoğraf üzerinde [solid] kullanın.
///
/// ```dart
/// const ThBadge('Onaylı', tone: ThTone.success, icon: ThIcons.verifiedFill)
/// const ThBadge('Öne Çıkan', tone: ThTone.gold, solid: true)
/// ```
class ThBadge extends StatelessWidget {
  const ThBadge(
    this.label, {
    super.key,
    this.tone = ThTone.brand,
    this.solid = false,
    this.icon,
    this.size = ThBadgeSize.md,
    this.dot = false,
  });

  final String label;
  final ThTone tone;

  /// Dolu zemin (varsayılan: yumuşak tonlu zemin).
  final bool solid;
  final IconData? icon;
  final ThBadgeSize size;

  /// İkon yerine solda küçük durum noktası.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fg = solid ? tone.onSolid(c) : tone.fg(c);
    return Container(
      height: size.height,
      padding: EdgeInsets.symmetric(horizontal: size.paddingX),
      decoration: BoxDecoration(
        color: solid ? tone.solid(c) : tone.soft(c),
        borderRadius: ThRadius.brPill,
        border: solid ? null : Border.all(color: tone.softBorder(c)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ] else if (icon != null) ...[
            Icon(icon, size: size.iconSize, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: context.tt.labelSm.copyWith(
                fontSize: size.fontSize,
                height: 1.1,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
