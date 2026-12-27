import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../admin/shared.dart' show pullToRefresh;
import 'course_parts.dart';

/// Ders okuma ekranı: bölümün metni ya da videosu, "Tamamladım" ve bölümler arası geçiş.
class CourseScreen extends ConsumerStatefulWidget {
  const CourseScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<CourseScreen> createState() => _CourseScreenState();
}

class _CourseScreenState extends ConsumerState<CourseScreen> {
  final _scroll = ScrollController();

  /// Seçilen bölüm; seçilmediyse tamamlanmamış ilk bölüm.
  int? _index;

  late final _course = courseProvider(widget.slug);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _open(int i) {
    setState(() => _index = i);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _refresh() => pullToRefresh(() => ref.invalidate(_course), () => ref.read(_course.future));

  Future<void> _mark(Course x, int i, {required bool done}) async {
    if (!requireSignIn(context, ref, 'İlerlemeni kaydetmek için önce giriş yapmalısın.')) return;
    final saved = await runAction(
      context,
      () => ref.read(educationRepositoryProvider).setLessonDone(x.lessons[i].id, done: done),
    );
    if (!saved || !mounted) return;
    ref.invalidate(coursesProvider);
    // Sıradaki tamamlanmamış bölüme geçilir.
    final next = !done
        ? i
        : [
            for (var k = 1; k < x.lessons.length; k++)
              if (!x.lessons[(i + k) % x.lessons.length].done) (i + k) % x.lessons.length,
          ].firstOrNull;
    if (next == null) showToast(context, 'Tebrikler, dersin tamamını bitirdin!', icon: AppIcons.certificate);
    next == null || next == i ? setState(() => _index = i) : _open(next);
    // Aynı bölümde kalındıysa düğme, yeni durum gelene kadar kilitli dursun.
    await _refresh();
  }

  Future<void> _showLessons(Course x, int current) async {
    final picked = await showAppSheet<int>(
      context,
      (context) => AppSheet(
        title: 'Bölümler',
        subtitle: x.meta,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            if (x.summary case final summary?)
              Text(summary, style: context.tt.body.copyWith(color: context.c.textSecondary)),
            CourseProgress(x),
            LessonList(x, current: current, onOpen: (i) => Navigator.of(context).pop(i)),
          ],
        ),
      ),
    );
    if (picked != null && mounted) _open(picked);
  }

  void _toCourses() => context.canPop() ? context.pop() : context.go('/egitim-danismanlik');

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(_course);
    final course = value.value;
    final lessons = course?.lessons ?? const <Lesson>[];
    final i = lessons.isEmpty ? 0 : (_index ?? course!.nextLesson).clamp(0, lessons.length - 1);
    return AppPage(
      title: 'Ders',
      controller: _scroll,
      onRefresh: _refresh,
      bottom: lessons.isEmpty ? null : _actions(course!, i),
      children: [
        if (value case AsyncValue(hasValue: false, isLoading: false, error: NotFoundFailure()))
          _empty('Bu ders bulunamadı', 'Yayından kaldırılmış olabilir. Öteki derslere göz atabilirsin.')
        else
          AsyncBody(
            value,
            onRetry: () => ref.invalidate(_course),
            loading: const _Skeleton(),
            builder: (x) => x.lessons.isEmpty
                ? _empty('Bu dersin içeriği hazırlanıyor', 'Bölümler yayınlandığında burada okuyabileceksin.')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 14,
                    children: [
                      _CourseHeader(x, onTap: () => _showLessons(x, i)),
                      _LessonBody(
                        key: ValueKey(x.lessons[i].id),
                        x.lessons[i],
                        label: 'BÖLÜM ${i + 1} / ${x.lessons.length}',
                        onUndo: () => _mark(x, i, done: false),
                      ),
                    ],
                  ),
          ),
      ],
    );
  }

  Widget _empty(String title, String text) => EmptyState(
    title: title,
    text: text,
    icon: AppIcons.book,
    action: FilledButton(onPressed: _toCourses, child: const Text('Tüm Dersler')),
  );

  /// Başparmağın altında: önceki bölüm, asıl iş, sonraki bölüm.
  Widget _actions(Course x, int i) {
    final lesson = x.lessons[i];
    final last = i == x.lessons.length - 1;
    return BottomActions(
      children: [
        if (i > 0) _Step(AppIcons.arrowLeft, 'Önceki bölüm', () => _open(i - 1)),
        Expanded(
          child: switch (lesson.done) {
            false => ActionButton(
              key: ValueKey(lesson.id),
              label: 'Tamamladım',
              icon: AppIcons.check,
              onPressed: () => _mark(x, i, done: true),
            ),
            true when last => FilledButton(onPressed: _toCourses, child: const Text('Tüm Dersler')),
            true => FilledButton(onPressed: () => _open(i + 1), child: const Text('Sonraki Bölüm')),
          },
        ),
        if (!lesson.done && !last) _Step(AppIcons.arrowRight, 'Sonraki bölüm', () => _open(i + 1)),
      ],
    );
  }
}

/// Bölümler arasında geçiren ok düğmesi.
class _Step extends StatelessWidget {
  const _Step(this.icon, this.tooltip, this.onTap);

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(minimumSize: const Size(56, 50), padding: EdgeInsets.zero),
      child: Icon(icon, size: 20, semanticLabel: tooltip),
    ),
  );
}

/// Dersin adı ve ilerlemesi; dokununca bölümler açılır.
class _CourseHeader extends StatelessWidget {
  const _CourseHeader(this.course, {required this.onTap});

  final Course course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Panel(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(course.title, style: tt.subtitle.copyWith(color: c.textStrong, height: 1.3)),
          const SizedBox(height: 10),
          CourseProgress(course),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AppBadge(course.level, tone: Tone.neutral),
                ),
              ),
              Text('Bölümler', style: tt.label.copyWith(color: c.brandText)),
              const SizedBox(width: 4),
              Icon(AppIcons.down, size: 15, color: c.brandText),
            ],
          ),
        ],
      ),
    );
  }
}

/// Okunan bölüm.
class _LessonBody extends StatelessWidget {
  const _LessonBody(this.lesson, {super.key, required this.label, required this.onUndo});

  final Lesson lesson;
  final String label;
  final Future<void> Function() onUndo;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: tt.overline),
          const SizedBox(height: 6),
          Text(lesson.title, style: tt.h3.copyWith(color: c.textStrong)),
          const SizedBox(height: 6),
          IconLabel(AppIcons.clock, '${lesson.minutes} dakika'),
          if (lesson.videoUrl case final url?) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => runAction(context, () => openLink(url)),
                icon: const Icon(AppIcons.play, size: 20),
                label: const Text('Videoyu İzle'),
              ),
            ),
          ],
          if (lesson.body case final body?) ...[
            const SizedBox(height: 16),
            SelectableText(body, style: tt.bodyLg.copyWith(color: c.text, height: 1.65)),
          ],
          if (lesson.done) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const AppBadge('Tamamlandı', tone: Tone.success, icon: AppIcons.checkCircle),
                _UndoButton(onUndo),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'Dersler genel bilgilendirme içindir. Hayvanının sağlığı için veteriner hekimine danış.',
            style: tt.caption.copyWith(color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

/// "Geri Al"; iş bitene kadar kilitli.
class _UndoButton extends StatefulWidget {
  const _UndoButton(this.onPressed);

  final Future<void> Function() onPressed;

  @override
  State<_UndoButton> createState() => _UndoButtonState();
}

class _UndoButtonState extends State<_UndoButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    await widget.onPressed();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => TextButton(onPressed: _busy ? null : _run, child: const Text('Geri Al'));
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => const Shimmer(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [SkeletonBox(height: 124, radius: 18), SkeletonBox(height: 420, radius: 18)],
    ),
  );
}
