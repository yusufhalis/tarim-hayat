import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'course_parts.dart';

enum _Choice { read, toggle }

void readCourse(BuildContext context, Course x) => context.push('/egitim/kurs/${x.slug}');

/// Dersin tanıtımını açar; seçilen işi (okuma, listeye ekleme / çıkarma) yapar.
Future<void> openCourse(BuildContext context, WidgetRef ref, Course x) async {
  final choice = await showAppSheet<_Choice>(context, (_) => _Intro(x));
  if (choice == null || !context.mounted) return;
  if (choice == _Choice.read) return readCourse(context, x);
  if (!requireSignIn(context, ref, 'Ders listesi oluşturmak için önce giriş yapmalısın.')) return;
  if (x.enrolled && x.done > 0) {
    final sure = await confirmSheet(
      context,
      title: 'Listenden çıkarılsın mı?',
      text: 'Bu derste tamamladığın bölümlerin kaydı da silinir.',
      action: 'Çıkar',
      danger: true,
    );
    if (!sure || !context.mounted) return;
  }
  final saved = await runAction(
    context,
    () => ref.read(educationRepositoryProvider).enroll(x.id, on: !x.enrolled),
    success: x.enrolled ? 'Ders listenden çıkarıldı.' : 'Ders listene eklendi.',
  );
  if (saved && context.mounted) ref.invalidate(coursesProvider);
}

/// Ders tanıtımı: özet, konu başlıkları, listeye ekleme ve başlatma.
class _Intro extends StatelessWidget {
  const _Intro(this.course);

  final Course course;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final x = course;
    void choose(_Choice choice) => Navigator.of(context).pop(choice);
    return AppSheet(
      title: x.title,
      subtitle: '${x.category}  •  ${x.meta}',
      actions: [
        FilledButton.icon(
          onPressed: () => choose(_Choice.read),
          icon: const Icon(AppIcons.play, size: 19),
          label: Text(x.finished ? 'Yeniden Oku' : (x.done > 0 ? 'Devam Et' : 'Derse Başla')),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: ThRadius.brMd,
            child: AspectRatio(aspectRatio: 16 / 7.5, child: CourseCover(x.cover)),
          ),
          if (x.summary case final summary?) ...[
            const SizedBox(height: 14),
            Text(summary, style: tt.body.copyWith(color: c.textSecondary)),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text('Neler öğreneceksin?', style: tt.title.copyWith(color: c.textStrong)),
              ),
              const SizedBox(width: 8),
              AppBadge(x.level, tone: Tone.neutral),
            ],
          ),
          if (x.enrolled) ...[const SizedBox(height: 10), CourseProgress(x)],
          const SizedBox(height: 10),
          LessonList(x),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => choose(_Choice.toggle),
            icon: Icon(x.enrolled ? AppIcons.close : AppIcons.add, size: 17),
            label: Text(x.enrolled ? 'Listemden Çıkar' : 'Listeme Ekle'),
          ),
        ],
      ),
    );
  }
}
