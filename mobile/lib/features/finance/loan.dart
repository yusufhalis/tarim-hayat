import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'dial.dart';
import 'result.dart';
import 'saved.dart';

/// Eşit taksitli kredi hesabı.
class Loan extends Calculator {
  static const kind = 'loan';

  final amount = Dial('Kredi tutarı', 'TL', 1000000, min: 50000, max: 5000000, steps: 99);
  final months = Dial('Vade', 'ay', 36, min: 6, max: 84, steps: 26);
  final rate = Dial('Aylık faiz oranı', '%', 2, min: 0, max: 5, steps: 100, decimals: 2);

  @override
  late final dials = [amount, months, rate];

  double get installment {
    final r = rate.value / 100;
    if (r == 0) return amount.value / months.value;
    final p = math.pow(1 + r, months.value);
    return amount.value * r * p / (p - 1);
  }

  double get total => installment * months.value;

  Future<void> save(FinanceRepository repo) => repo.save(
    kind,
    input: {'amount': amount.value, 'months': months.value.round(), 'monthly_rate': rate.value},
    result: {'installment': round2(installment), 'total': round2(total)},
  );

  void open(SavedCalculation s) {
    amount.set(s.inputOf('amount'));
    months.set(s.inputOf('months'));
    rate.set(s.inputOf('monthly_rate'));
  }

  static (String, String, String) describe(SavedCalculation s) => (
    fmtTl(s.inputOf('amount')),
    '${s.inputOf('months').round()} ay  •  aylık ${Fmt.percent(s.inputOf('monthly_rate'), decimals: 2)} faiz',
    '${fmtTl(s.resultOf('installment'))} / ay',
  );
}

/// Geri ödemenin ne kadarı anapara, ne kadarı faiz.
class LoanSummary extends StatelessWidget {
  const LoanSummary(this.loan, {super.key});

  final Loan loan;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: loan.changes,
    builder: (context, _) => Panel(
      title: 'Ödeme planı özeti',
      icon: AppIcons.receipt,
      child: Dimmed(
        when: !loan.ok,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SplitBar([
              DonutSegment('Anapara', loan.amount.value, context.c.chart[0]),
              DonutSegment('Faiz', math.max(0, loan.total - loan.amount.value), context.c.chart[1]),
            ]),
            Divider(height: 17, color: context.c.borderSoft),
            DetailLine('Toplam geri ödeme', fmtTl(loan.total)),
          ],
        ),
      ),
    ),
  );
}
