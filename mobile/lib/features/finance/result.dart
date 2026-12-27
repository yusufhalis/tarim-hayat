import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../../kit/kit.dart';

/// Ekranın altında sabit duran sonuç ve kaydetme düğmesi.
class ResultBar extends StatelessWidget {
  const ResultBar({super.key, required this.label, required this.value, required this.onSave, this.loss = false});

  final String label;

  /// Yazılan bir sayı kullanılamıyorsa null.
  final String? value;
  final Future<void> Function() onSave;

  /// Zarar kırmızı yazılır.
  final bool loss;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return BottomActions(
      children: [
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: tt.bodySm.copyWith(color: c.textSecondary, height: 1.3)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value ?? Fmt.dash,
                    style: tt.priceLg.copyWith(fontSize: 26, color: loss ? c.danger : c.brandText),
                  ),
                ),
              ],
            ),
          ),
        ),
        ActionButton(label: 'Kaydet', onPressed: onSave),
      ],
    );
  }
}

/// Bir toplamın parçaları: üstte bölünmüş çubuk, altında tutarları ve payları.
class SplitBar extends StatelessWidget {
  const SplitBar(this.parts, {super.key});

  final List<DonutSegment> parts;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final total = parts.fold<double>(0, (sum, p) => sum + p.value);
    int share(DonutSegment p) => total <= 0 ? 0 : (p.value / total * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: ThRadius.brPill,
            child: SizedBox(
              height: 10,
              child: Row(
                spacing: 2,
                children: [
                  for (final p in parts)
                    if (p.value > 0)
                      Expanded(
                        flex: (p.value / total * 1000).ceil(),
                        child: ColoredBox(color: p.color, child: const SizedBox.expand()),
                      ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (final p in parts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: p.color, borderRadius: BorderRadius.circular(3)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(p.label, style: tt.body.copyWith(color: c.textSecondary, height: 1.3)),
                ),
                const SizedBox(width: 8),
                Text(fmtTl(p.value), style: tt.label.copyWith(color: c.textStrong)),
                SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(44),
                  child: Text(
                    '%${share(p)}',
                    textAlign: TextAlign.end,
                    style: tt.bodySm.copyWith(color: c.textSecondary),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Yazılan sayı kullanılamazken önceki sonucu soluk gösterir.
class Dimmed extends StatelessWidget {
  const Dimmed({super.key, required this.when, required this.child});

  final bool when;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      AnimatedOpacity(opacity: when ? 0.35 : 1, duration: ThMotion.fast, child: child);
}
