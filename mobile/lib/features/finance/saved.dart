import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';

/// Hesabı üyenin kayıtlı hesaplamalarına ekler.
Future<void> saveCalculation(
  BuildContext context,
  WidgetRef ref,
  String kind,
  Future<void> Function(FinanceRepository repo) save,
) async {
  if (!requireSignIn(context, ref, 'Hesaplamanı saklamak için giriş yapmalısın.')) return;
  await runAction(context, () async {
    await save(ref.read(financeRepositoryProvider));
    if (context.mounted) ref.invalidate(calculationsProvider(kind));
  }, success: 'Hesaplaman aşağıdaki listeye eklendi.');
}

/// Kuruş altı basamaklar kayda girmesin.
double round2(double v) => (v * 100).roundToDouble() / 100;

/// Üyenin kayıtlı hesaplamaları; satıra dokununca değerler hesaplayıcıya döner.
/// Kayıt yokken bölüm görünmez.
class SavedCalculations extends ConsumerWidget {
  const SavedCalculations({super.key, required this.kind, required this.describe, required this.onOpen});

  final String kind;
  final (String title, String detail, String result) Function(SavedCalculation s) describe;
  final ValueChanged<SavedCalculation> onOpen;

  Future<void> _delete(BuildContext context, WidgetRef ref, SavedCalculation s, String title) async {
    final sure = await confirmSheet(
      context,
      title: 'Hesaplama silinsin mi?',
      text: '$title listenden kalkar. Bu işlem geri alınamaz.',
      action: 'Sil',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    await runAction(context, () async {
      await ref.read(financeRepositoryProvider).delete(s.id);
      if (context.mounted) ref.invalidate(calculationsProvider(kind));
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(calculationsProvider(kind));
    if (!saved.hasError && (saved.value?.isEmpty ?? true)) return const SizedBox.shrink();
    final c = context.c;
    final tt = context.tt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        const SectionHeader('Kayıtlı hesaplamalar'),
        const SizedBox(height: 10),
        Panel(
          padding: EdgeInsets.zero,
          child: AsyncBody(
            saved,
            compact: true,
            onRetry: () => ref.invalidate(calculationsProvider(kind)),
            builder: (list) => Column(
              children: [
                for (final (i, s) in list.indexed)
                  if (describe(s) case (final title, final detail, final result)) ...[
                    if (i > 0) Divider(height: 1, color: c.borderSoft),
                    InkWell(
                      onTap: () => onOpen(s),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 13, 4, 13),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(title, style: tt.subtitle.copyWith(color: c.textStrong)),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$detail  •  ${Fmt.date(s.createdAt)}',
                                    style: tt.bodySm.copyWith(color: c.textSecondary),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    result,
                                    style: tt.price.copyWith(
                                      fontSize: 17,
                                      color: result.startsWith('-') ? c.danger : c.brandText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Sil',
                              onPressed: () => _delete(context, ref, s, title),
                              icon: Icon(AppIcons.trash, size: 20, color: c.textMuted),
                            ),
                          ],
                        ),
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
