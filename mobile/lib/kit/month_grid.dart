import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../app/icons.dart';
import 'basics.dart';

/// Ay ızgarası (pazartesi başlangıçlı). [onMonth] verilirse aylar arasında gezilir.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.month,
    this.selected = const <int>{},
    this.busy = const <int>{},
    this.events = const <int, Tone>{},
    this.today,
    this.onTap,
    this.onMonth,
    this.firstMonth,
  });

  /// Gösterilen ayın ilk günü.
  final DateTime month;
  final Set<int> selected;
  final Set<int> busy;
  final Map<int, Tone> events;
  final DateTime? today;
  final ValueChanged<int>? onTap;
  final ValueChanged<DateTime>? onMonth;

  /// Bundan önceki aylara gidilemez.
  final DateTime? firstMonth;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final first = month.weekday - 1;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final rows = ((first + days) / 7).ceil();
    final canGoBack = firstMonth == null || month.isAfter(firstMonth!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(Fmt.monthYear(month), style: tt.title.copyWith(color: c.textStrong)),
            ),
            if (onMonth != null) ...[
              IconButton(
                tooltip: 'Önceki ay',
                onPressed: canGoBack ? () => onMonth!(DateTime(month.year, month.month - 1)) : null,
                icon: const Icon(AppIcons.left, size: 17),
              ),
              IconButton(
                tooltip: 'Sonraki ay',
                onPressed: () => onMonth!(DateTime(month.year, month.month + 1)),
                icon: const Icon(AppIcons.right, size: 17),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final w in Fmt.weekdaysShort)
              Expanded(
                child: Center(
                  child: Text(w, style: tt.caption.copyWith(color: c.textMuted)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var r = 0; r < rows; r++)
          Row(children: [for (var d = 0; d < 7; d++) Expanded(child: _day(context, r * 7 + d - first + 1, days))]),
      ],
    );
  }

  Widget _day(BuildContext context, int day, int days) {
    if (day < 1 || day > days) {
      return const SizedBox(height: 46);
    }
    final c = context.c;
    final isBusy = busy.contains(day);
    final isSel = selected.contains(day);
    final isToday = today != null && today!.year == month.year && today!.month == month.month && today!.day == day;
    final ev = events[day];
    return GestureDetector(
      onTap: isBusy ? null : () => onTap?.call(day),
      child: AnimatedContainer(
        duration: ThMotion.fast,
        height: 42,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: isSel ? c.brand : (isBusy ? c.fill : (ev != null ? toneColors(context, ev).$1 : Colors.transparent)),
          borderRadius: ThRadius.brSm,
          border: Border.all(color: isToday ? c.brandText : c.borderSoft),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              '$day',
              style: context.tt.label.copyWith(
                color: isSel ? c.onBrand : (isBusy ? c.textMuted : c.text),
                decoration: isBusy ? TextDecoration.lineThrough : null,
              ),
            ),
            if (ev != null)
              Positioned(
                bottom: 4,
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(color: toneColors(context, ev).$2, shape: BoxShape.circle),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
