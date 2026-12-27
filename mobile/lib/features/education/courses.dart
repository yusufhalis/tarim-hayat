import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../app/photos.dart';
import '../../kit/kit.dart';
import 'course_parts.dart';
import 'intro.dart';

/// Ders listesi: üstte kalınan yer, altında kategoriler ve dersler.
class CourseList extends ConsumerWidget {
  const CourseList({super.key, required this.category, required this.onCategory, required this.onAsk});

  /// Seçili kategori; null ise bütün dersler.
  final String? category;
  final ValueChanged<String?> onCategory;

  /// Ders yokken soru sormaya götüren düğme.
  final VoidCallback onAsk;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncBody(
    ref.watch(coursesProvider),
    onRetry: () => ref.invalidate(coursesProvider),
    loading: const _Skeleton(),
    builder: (all) {
      if (all.isEmpty) {
        return EmptyState(
          title: 'Dersler hazırlanıyor',
          text: 'Yayınlanan dersler burada listelenecek.',
          icon: AppIcons.book,
          action: FilledButton(onPressed: onAsk, child: const Text('Uzmana Sor')),
        );
      }
      final categories = {for (final x in all) x.category};
      final picked = categories.contains(category) ? category : null;
      // Yarım kalan ders varsa oradan, yoksa bitmemiş ilk dersten sürülür.
      final open = all.where((x) => x.lessons.isNotEmpty && !x.finished);
      final next = open.where((x) => x.enrolled).firstOrNull ?? open.firstOrNull;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          if (next != null) next.enrolled ? _Continue(next) : _Start(next),
          if (categories.length > 1)
            EdgeToEdge(
              child: PillRow(
                children: [
                  for (final k in [null, ...categories])
                    ChoicePill(label: k ?? 'Tüm dersler', selected: picked == k, onTap: () => onCategory(k)),
                ],
              ),
            ),
          for (final x in all)
            if (picked == null || x.category == picked) _CourseTile(x),
        ],
      );
    },
  );
}

/// Henüz derse başlamamış üyeye ve ziyaretçiye: ilk dersi açan kart.
class _Start extends StatelessWidget {
  const _Start(this.course);

  final Course course;

  @override
  Widget build(BuildContext context) => PhotoCard(
    photo: Photos.education,
    alignment: const Alignment(0, -0.35),
    badge: const AppBadge('Ücretsiz', tone: Tone.gold, icon: AppIcons.sparkle, solid: true),
    title: 'Öğrenmeye Başla',
    text: 'Modern hayvancılık, sürü besleme ve dijital çiftçilik: kısa, uygulanabilir dersler.',
    onTap: () => readCourse(context, course),
  );
}

/// Listedeki yarım dersin kaldığı yer.
class _Continue extends StatelessWidget {
  const _Continue(this.course);

  final Course course;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final x = course;
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: ThRadius.brMd,
                child: SizedBox.square(dimension: 76, child: CourseCover(x.cover)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      x.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodySm.copyWith(color: c.textSecondary),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      x.lessons[x.nextLesson].title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: tt.subtitle.copyWith(color: c.textStrong),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          CourseProgress(x),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => readCourse(context, x),
            icon: const Icon(AppIcons.play, size: 18),
            label: Text(x.done > 0 ? 'Kaldığın Yerden Devam Et' : 'Öğrenmeye Başla'),
          ),
        ],
      ),
    );
  }
}

/// Dersin kapağı, adı, süresi, seviyesi ve listedeyse ilerlemesi.
class _CourseTile extends ConsumerWidget {
  const _CourseTile(this.course);

  final Course course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final x = course;
    return Panel(
      padding: const EdgeInsets.all(10),
      onTap: () => openCourse(context, ref, x),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: ThRadius.brMd,
            child: SizedBox(
              width: 104,
              height: 100,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CourseCover(x.cover),
                  Positioned(
                    left: 7,
                    bottom: 7,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(color: Color(0x8C06100A), shape: BoxShape.circle),
                      child: Icon(
                        x.lessons.any((l) => l.hasVideo) ? AppIcons.play : AppIcons.book,
                        size: 17,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  x.category,
                  style: tt.caption.copyWith(color: c.brandText, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 1),
                Text(x.title, style: tt.subtitle.copyWith(color: c.textStrong, height: 1.25)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    IconLabel(AppIcons.clock, x.meta, maxLines: 2),
                    AppBadge(x.level, tone: Tone.neutral),
                    if (x.finished)
                      const AppBadge('Tamamlandı', tone: Tone.success, icon: AppIcons.checkCircle)
                    else if (x.enrolled)
                      const AppBadge('Listende', tone: Tone.gold, icon: AppIcons.checkCircle),
                  ],
                ),
                if (x.enrolled) ...[const SizedBox(height: 9), CourseProgress(x)],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => Shimmer(
    child: Column(
      spacing: 14,
      children: [
        const SkeletonBox(height: 148, radius: 24),
        for (var i = 0; i < 4; i++) const SkeletonBox(height: 120, radius: 18),
      ],
    ),
  );
}
