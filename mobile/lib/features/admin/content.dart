import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'content_form.dart';
import 'content_types.dart';
import 'cover.dart';
import 'shared.dart';

/// İçerik değişince panel listeleri ve üyelerin gördüğü sayfalar yenilenir.
void _refreshContent(WidgetRef ref) => ref
  ..invalidate(adminContentProvider)
  ..invalidate(adminLessonsProvider)
  ..invalidate(faqsProvider)
  ..invalidate(financeContentProvider)
  ..invalidate(marketOverviewProvider)
  ..invalidate(coursesProvider)
  ..invalidate(courseProvider)
  ..invalidate(webinarsProvider);

/// Ekibin düzenlediği içeriklerin menüsü.
class ContentMenuPage extends StatelessWidget {
  const ContentMenuPage({super.key});

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'İçerik',
    children: [
      MenuGroup(
        children: [
          for (final t in contentTypes)
            MenuTile(
              icon: t.icon,
              title: t.label,
              subtitle: t.place,
              onTap: () => openSection<void>(context, ContentListPage(t)),
            ),
        ],
      ),
    ],
  );
}

/// Bir içerik tablosunun kayıtları; [course] verilirse o dersin bölümleri.
class ContentListPage extends ConsumerWidget {
  const ContentListPage(this.type, {super.key, this.course});

  final ContentType type;
  final JsonMap? course;

  FutureProvider<List<JsonMap>> get _source => course == null
      ? adminContentProvider((table: type.table, orderBy: type.orderBy, ascending: type.ascending))
      : adminLessonsProvider('${course!['id']}');

  /// Yeni kayıtta formda sorulmayan alanlar.
  JsonMap _hidden(List<JsonMap> rows, JsonMap values) {
    String slug(Object? text) {
      final taken = {for (final r in rows) r['slug']};
      final plain = TrText.slugify('$text', maxLength: 80);
      final base = plain.isEmpty ? 'icerik' : plain;
      var free = base;
      for (var i = 2; taken.contains(free); i++) {
        free = '$base-$i';
      }
      return free;
    }

    return switch (type.table) {
      'courses' => {'slug': slug(values['title'])},
      'market_products' => {'id': rows.map((r) => r['id'] as int).fold(0, math.max) + 1, 'slug': slug(values['name'])},
      'course_lessons' => {'course_id': course!['id']},
      _ => const {},
    };
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, List<JsonMap> rows, [JsonMap? row]) async {
    final saved = await openSection<bool>(
      context,
      ContentFormPage(type: type, row: row, nextOrder: type.nextOrder(rows), hidden: (values) => _hidden(rows, values)),
    );
    if (saved != true || !context.mounted) return;
    showToast(context, 'Kaydedildi.');
    _refreshContent(ref);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, JsonMap row) async {
    final sure = await confirmSheet(
      context,
      title: '${type.noun} silinsin mi?',
      text: [
        '“${row[type.titleKey]}” kalıcı olarak silinir. ${type.deleteNote}'.trim(),
        if (type.canHide) 'Yalnızca gizlemek istersen düzenleyip yayından kaldırman yeterli.',
      ].join('\n\n'),
      action: 'Sil',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    await runAction(
      context,
      () => ref.read(adminRepositoryProvider).deleteContent(type.table, '${row['id']}'),
      success: '${type.noun} silindi.',
    );
    if (context.mounted) _refreshContent(ref);
  }

  void _openLessons(BuildContext context, JsonMap row) =>
      openSection<void>(context, ContentListPage(lessonType, course: row));

  Future<void> _more(BuildContext context, WidgetRef ref, List<JsonMap> rows, JsonMap row) async {
    Future<void> Function()? run;
    await showActions(
      context,
      title: '${row[type.titleKey]}',
      actions: [
        SheetAction('Düzenle', AppIcons.edit, () => run = () => _edit(context, ref, rows, row)),
        SheetAction('Sil', AppIcons.trash, () => run = () => _delete(context, ref, row), danger: true),
      ],
    );
    await run?.call();
  }

  Widget _card(BuildContext context, WidgetRef ref, List<JsonMap> rows, JsonMap row) {
    final isCourse = type.table == 'courses';
    return RecordCard(
      onTap: () => _edit(context, ref, rows, row),
      leading: isCourse
          ? ClipRRect(
              borderRadius: ThRadius.brSm,
              child: SizedBox(width: 76, height: 58, child: CourseCover(row['cover'] as String?)),
            )
          : IconBox(type.icon),
      title: '${row[type.titleKey]}',
      badges: [if (row['is_published'] == false) const AppBadge('Yayında değil', tone: Tone.neutral)],
      lines: [type.describe(row).split('\n').first],
      maxLines: 2,
      trailing: MoreButton(tooltip: 'Seçenekler', onPressed: () => _more(context, ref, rows, row)),
      footer: isCourse
          ? OutlinedButton.icon(
              onPressed: () => _openLessons(context, row),
              icon: const Icon(AppIcons.book, size: 19),
              label: const Text('Bölümler'),
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = ref.watch(_source);
    final rows = source.value;
    return AppPage(
      title: type.label,
      onRefresh: () => pullToRefresh(() => ref.invalidate(_source), () => ref.read(_source.future)),
      bottom: rows == null
          ? null
          : BottomActions(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _edit(context, ref, rows),
                    icon: const Icon(AppIcons.add, size: 19),
                    label: Text('Yeni ${type.heading}'),
                  ),
                ),
              ],
            ),
      slivers: [
        if (rows != null)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(kGutter, course == null ? 16 : 12, kGutter, 0),
            sliver: SliverList.separated(
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) => _card(context, ref, rows, rows[i]),
            ),
          ),
      ],
      children: [
        if (course case final course?) SectionHeader('${course['title']}'),
        if (rows == null || rows.isEmpty)
          AsyncBody(
            source,
            onRetry: () => _refreshContent(ref),
            loading: const CardSkeletons(),
            builder: (_) => EmptyState(
              title: 'Henüz kayıt yok',
              text: 'Eklediğin içerik uygulamada kendiliğinden görünür.',
              icon: type.icon,
            ),
          ),
      ],
    );
  }
}
