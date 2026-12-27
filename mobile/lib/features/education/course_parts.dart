import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../../app/icons.dart';
import '../../app/photos.dart';
import '../../kit/kit.dart';

/// 100 → "1 sa 40 dk"; satır sonunda bölünmez.
String durationText(int minutes) => minutes < 60
    ? '$minutes\u00A0dk'
    : ['${minutes ~/ 60}\u00A0sa', if (minutes % 60 > 0) '${minutes % 60}\u00A0dk'].join('\u00A0');

extension CourseStatus on Course {
  int get done => lessons.where((l) => l.done).length;

  bool get finished => lessons.isNotEmpty && done == lessons.length;

  /// Tamamlanmamış ilk bölümün sırası; hepsi bittiyse baştan.
  int get nextLesson {
    final i = lessons.indexWhere((l) => !l.done);
    return i < 0 ? 0 : i;
  }

  /// `4 bölüm • 8 dk`
  String get meta => '$lessonCount bölüm  •  ${durationText(minutes)}';
}

/// Web paketindeki kapakların telefona küçültülmüş kopyaları.
const _bundledCovers = {
  'vet/calf_care_01.jpg': 'ders_buzagi',
  'cattle/herd_barn_01.jpg': 'ders_ahir',
  'feed/silage_clamp_01.jpg': 'ders_silaj',
  'education/crop_rows_01.jpg': 'ders_tarla',
  'farm/drone_field_01.jpg': 'ders_dijital',
  'sheep_goat/lamb_02.jpg': 'ders_kuzu',
};

/// Ders kapağı: uygulamayla gelen (`asset:…`) ya da panelden yüklenen görsel.
class CourseCover extends StatelessWidget {
  const CourseCover(this.cover, {super.key});

  final String? cover;

  @override
  Widget build(BuildContext context) => switch (cover) {
    null => DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: context.c.brandGradient),
      ),
      child: const SizedBox.expand(),
    ),
    final path when path.startsWith('asset:') => AssetPhoto(switch (_bundledCovers[path.substring(6)]) {
      final name? => 'assets/images/$name.jpg',
      null => Photos.education,
    }),
    final path => StoredImage(path, bucket: FileBucket.contentMedia),
  };
}

/// Tamamlanan bölüm çubuğu.
class CourseProgress extends StatelessWidget {
  const CourseProgress(this.course, {super.key});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final total = course.lessons.length;
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: ThRadius.brPill,
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : course.done / total,
              minHeight: 7,
              backgroundColor: c.fill,
              color: c.brandText,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text('${course.done}/$total bölüm', style: context.tt.caption.copyWith(color: c.textSecondary)),
      ],
    );
  }
}

/// Numarası (ya da tamamlandı işareti), adı ve süresiyle bir ders bölümü.
class LessonRow extends StatelessWidget {
  const LessonRow(this.index, this.lesson, {super.key, this.onTap, this.current = false});

  final int index;
  final Lesson lesson;
  final VoidCallback? onTap;

  /// Okunan bölüm.
  final bool current;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Semantics(
      button: onTap != null,
      selected: current,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          color: current ? c.brandSoft : null,
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: lesson.done ? c.successSoft : (current ? c.surface : c.brandSoft),
                  shape: BoxShape.circle,
                ),
                child: lesson.done
                    ? Icon(AppIcons.check, size: 16, color: c.success, semanticLabel: 'Tamamlandı')
                    : Text(
                        '${index + 1}',
                        textScaler: TextScaler.noScaling,
                        style: tt.label.copyWith(color: c.brandText),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  lesson.title,
                  style: (current ? tt.label.copyWith(fontSize: 15) : tt.body).copyWith(
                    color: current ? c.brandText : c.text,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              if (lesson.hasVideo) ...[
                Icon(AppIcons.play, size: 15, color: c.brandText, semanticLabel: 'Videolu'),
                const SizedBox(width: 5),
              ],
              Text('${lesson.minutes} dk', style: tt.caption.copyWith(color: c.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dersin bölümleri; aralarında çizgi olan satırlar.
class LessonList extends StatelessWidget {
  const LessonList(this.course, {super.key, this.onOpen, this.current});

  final Course course;

  /// Verilmezse liste yalnızca konu başlıklarını gösterir.
  final ValueChanged<int>? onOpen;
  final int? current;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, lesson) in course.lessons.indexed) ...[
          if (i > 0) Divider(height: 1, color: context.c.borderSoft),
          LessonRow(i, lesson, current: i == current, onTap: onOpen == null ? null : () => onOpen!(i)),
        ],
      ],
    ),
  );
}
