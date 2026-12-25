import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import 'th_tone.dart';

/// Küçük sayı balonu (okunmamış mesaj, sepet, bildirim).
/// [max]'tan büyük değerler "99+" biçiminde gösterilir.
///
/// ```dart
/// const ThCountBadge(3)
/// ThCountBadge(128, tone: ThTone.brand)   // "99+"
/// ```
class ThCountBadge extends StatelessWidget {
  const ThCountBadge(
    this.count, {
    super.key,
    this.max = 99,
    this.tone = ThTone.danger,
    this.ringColor,
    this.soft = false,
  });

  final int count;
  final int max;
  final ThTone tone;

  /// Verilirse balonun çevresine bu renkte 1.5 px halka çizilir
  /// (bir ikonun üzerine bindiğinde zeminden ayırmak için).
  final Color? ringColor;

  /// Yumuşak (tonlu) görünüm — sekme / menü sayaçları.
  final bool soft;

  /// Gösterilecek metin.
  static String textFor(int count, {int max = 99}) =>
      count > max ? '$max+' : '$count';

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final text = textFor(count, max: max);
    return Semantics(
      label: '$count',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(
          color: soft ? tone.soft(c) : tone.solid(c),
          borderRadius: ThRadius.brPill,
          border: ringColor != null
              ? Border.all(
                  color: ringColor!,
                  width: 1.5,
                  strokeAlign: BorderSide.strokeAlignOutside,
                )
              : null,
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            text,
            style: context.tt.labelSm.copyWith(
              fontSize: 10.5,
              height: 1.1,
              color: soft ? tone.fg(c) : tone.onSolid(c),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}
