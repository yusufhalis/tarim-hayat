import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../app/icons.dart';
import '../widgets/feedback.dart';
import '../widgets/form_dialog.dart';
import '../widgets/listing_results.dart' show Pager;
import '../widgets/photo_band.dart';
import '../widgets/thread.dart';
import '../widgets/ui.dart';

const _path = '/egitim-danismanlik';

/// 100 → "1 sa 40 dk"
String _duration(int minutes) => minutes < 60 ? '$minutes dk' : ['${minutes ~/ 60} sa', if (minutes % 60 > 0) '${minutes % 60} dk'].join(' ');

String _meta(Course x) => '${x.lessonCount} bölüm  •  ${_duration(x.minutes)}';

int _doneIn(Course x) => x.lessons.where((l) => l.done).length;

Tone _topicTone(QuestionTopic topic) => topic == QuestionTopic.vet ? Tone.sky : Tone.brand;

/// Eğitim ve uzman danışmanlık akademisi.
class EducationPage extends ConsumerStatefulWidget {
  const EducationPage({super.key, this.questionId, this.courseSlug});

  /// Açılacak soru (`?soru=`).
  final String? questionId;

  /// Okunacak ders (`?kurs=`).
  final String? courseSlug;

  @override
  ConsumerState<EducationPage> createState() => _EducationPageState();
}

class _EducationPageState extends ConsumerState<EducationPage> {
  String? _cat;
  QuestionTopic? _topic;
  int _page = 1;

  Future<void> _ask() async {
    if (!requireSignIn(context, ref, 'Soru sormak için önce giriş yapmalısın.')) return;
    final asked = await showDialog<Question>(context: context, barrierDismissible: false, builder: (context) => const _AskDialog());
    if (asked == null || !mounted) return;
    ref.invalidate(questionPageProvider);
    showToast(context, 'Sorun yayınlandı. Yanıt gelince haber vereceğiz.');
    context.go('$_path?soru=${asked.id}');
  }

  Future<void> _course(Course x) async {
    final choice = await showDialog<_CourseChoice>(context: context, builder: (context) => _CourseDialog(x));
    if (choice == null || !mounted) return;
    if (choice == _CourseChoice.read) {
      context.go('$_path?kurs=${x.slug}');
      return;
    }
    if (!requireSignIn(context, ref, 'Ders listesi oluşturmak için önce giriş yapmalısın.')) return;
    if (x.enrolled && _doneIn(x) > 0) {
      final sure = await confirmDialog(context, title: 'Listenden çıkarılsın mı?', text: 'Bu derste tamamladığın bölümlerin kaydı da silinir.', action: 'Çıkar');
      if (!sure || !mounted) return;
    }
    final saved = await runAction(context, () => ref.read(educationRepositoryProvider).enroll(x.id, on: !x.enrolled), success: x.enrolled ? 'Ders listenden çıkarıldı.' : 'Ders listene eklendi.');
    if (saved && mounted) ref.invalidate(coursesProvider);
  }

  Future<void> _join(Webinar w) async {
    if (!requireSignIn(context, ref, 'Seminere katılmak için önce giriş yapmalısın.')) return;
    if (w.registered) {
      final sure = await confirmDialog(context, title: 'Seminerden vazgeçiyor musun?', text: '“${w.title}” için yerin boşalır, hatırlatma da gelmez.', action: 'Kaydımı Sil', icon: AppIcons.calendar);
      if (!sure || !mounted) return;
    }
    final saved = await runAction(
      context,
      () => ref.read(educationRepositoryProvider).registerWebinar(w.id, on: !w.registered),
      success: w.registered ? 'Kaydın silindi.' : 'Yerin ayrıldı. Başlamadan önce hatırlatacağız.',
    );
    if (saved && mounted) ref.invalidate(webinarsProvider);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.courseSlug case final slug?) return _CourseReader(slug);
    if (widget.questionId case final id?) return _QuestionThread(id);
    final c = context.c;
    final tt = context.tt;
    final courses = ref.watch(coursesProvider);
    final all = courses.value ?? const <Course>[];
    final categories = {for (final x in all) x.category};
    final items = [
      for (final x in all)
        if (_cat == null || x.category == _cat) x,
    ];
    // Yarım kalan ders varsa oradan, yoksa ilk dersten başlanır.
    final next = all.where((x) => x.enrolled && _doneIn(x) < x.lessons.length).firstOrNull ?? all.firstOrNull;

    final webinars = Panel(
      title: 'Canlı seminer takvimi',
      icon: AppIcons.video,
      child: AsyncBody(
        ref.watch(webinarsProvider),
        compact: true,
        onRetry: () => ref.invalidate(webinarsProvider),
        builder: (list) => list.isEmpty
            ? const EmptyState(title: 'Yaklaşan seminer yok', text: 'Yeni bir canlı seminer planlandığında tarihi burada göreceksin.', icon: AppIcons.calendar, compact: true)
            : Column(children: [for (final w in list) _WebinarRow(w, key: ValueKey(w.id), onJoin: () => _join(w))]),
      ),
    );
    final forum = Panel(
      title: 'Uzmana sor',
      icon: AppIcons.help,
      trailing: FilledButton(onPressed: _ask, child: const Text('Soru Sor')),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in [null, ...QuestionTopic.values])
                ChoicePill(
                  label: t?.label ?? 'Tümü',
                  selected: _topic == t,
                  onTap: () => setState(() {
                    _topic = t;
                    _page = 1;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 6),
          AsyncBody(
            ref.watch(questionPageProvider((topic: _topic, page: _page))),
            compact: true,
            onRetry: () => ref.invalidate(questionPageProvider),
            builder: (paged) => paged.isEmpty
                ? const EmptyState(title: 'Henüz soru yok', text: 'İlk soruyu sen sor; veteriner hekimler ve işi bilen üyeler yanıtlayabilir.', icon: AppIcons.messages, compact: true)
                : Column(
                    children: [
                      for (final q in paged.items) _QuestionRow(q),
                      if (paged.totalPages > 1) ...[const SizedBox(height: 14), Pager(page: paged.page, last: paged.totalPages, onPage: (p) => setState(() => _page = p))],
                    ],
                  ),
          ),
        ],
      ),
    );
    return PageBody(
      children: [
        PhotoBand(
          image: 'vet/herd_check_tablet_01.jpg',
          alignment: const Alignment(0, -0.35),
          badge: const AppBadge('Ücretsiz', tone: Tone.gold, icon: AppIcons.sparkle, solid: true),
          title: 'Eğitim ve Danışmanlık',
          text: 'Modern hayvancılık, sürü besleme ve dijital çiftçilik: kısa, uygulanabilir dersler.',
          actions: [
            if (next != null)
              FilledButton.icon(
                onPressed: () => context.go('$_path?kurs=${next.slug}'),
                style: bandPrimary(),
                icon: const Icon(AppIcons.play, size: 18),
                label: Text(_doneIn(next) > 0 && next.enrolled ? 'Kaldığın Yerden Devam Et' : 'Öğrenmeye Başla'),
              ),
          ],
        ),
        const SizedBox(height: 24),
        if (categories.length > 1) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final k in [null, ...categories]) Padding(padding: const EdgeInsets.only(right: 8), child: ChoicePill(label: k ?? 'Tüm dersler', selected: _cat == k, onTap: () => setState(() => _cat = k))),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],
        AsyncBody(
          courses,
          onRetry: () => ref.invalidate(coursesProvider),
          builder: (_) => items.isEmpty
              ? const EmptyState(title: 'Dersler hazırlanıyor', text: 'Yayınlanan dersler burada listelenecek.', icon: AppIcons.book)
              : ResponsiveGrid(
                  minItemWidth: 300,
                  maxColumns: 3,
                  children: [
                    for (final x in items)
                      HoverCard(
                        onTap: () => _course(x),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AspectRatio(
                              aspectRatio: 16 / 9,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  CourseCover(x.cover),
                                  const ColoredBox(color: Color(0x33000000)),
                                  Center(child: Icon(x.lessons.any((l) => l.hasVideo) ? AppIcons.play : AppIcons.book, size: 58, color: Colors.white)),
                                  Positioned(left: 10, top: 10, child: Row(children: [AppBadge(x.category, solid: true)])),
                                  if (x.enrolled) const Positioned(right: 10, top: 10, child: Row(children: [AppBadge('Listende', tone: Tone.gold, icon: AppIcons.checkCircle, solid: true)])),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.title.copyWith(color: c.textStrong)),
                                  const SizedBox(height: 8),
                                  Row(children: [Expanded(child: IconLabel(AppIcons.clock, _meta(x))), AppBadge(x.level, tone: Tone.neutral)]),
                                  if (x.enrolled) ...[const SizedBox(height: 12), _Progress(x)],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 26),
        if (context.isDesktop) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: webinars), const SizedBox(width: 18), Expanded(child: forum)]) else ...[webinars, const SizedBox(height: 18), forum],
      ],
    );
  }
}

/// Ders kapağı: uygulamayla gelen (`asset:…`) ya da panelden yüklenen görsel.
class CourseCover extends StatelessWidget {
  const CourseCover(this.cover, {super.key});

  final String? cover;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return switch (cover) {
      null => DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c.brandGradient)),
          child: const SizedBox.expand(),
        ),
      final path when path.startsWith('asset:') => AppImage(path.substring(6)),
      final path => StoredImage(path, bucket: FileBucket.contentMedia),
    };
  }
}

/// Tamamlanan bölüm çubuğu.
class _Progress extends StatelessWidget {
  const _Progress(this.course);

  final Course course;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final done = _doneIn(course);
    final total = course.lessons.length;
    return Row(
      children: [
        Expanded(child: ClipRRect(borderRadius: ThRadius.brPill, child: LinearProgressIndicator(value: total == 0 ? 0 : done / total, minHeight: 7, backgroundColor: c.fill, color: c.brandText))),
        const SizedBox(width: 10),
        Text('$done/$total bölüm', style: context.tt.caption.copyWith(color: c.textSecondary)),
      ],
    );
  }
}

enum _CourseChoice { read, toggle }

/// Ders tanıtımı: konu başlıkları, listeye ekleme ve başlatma.
class _CourseDialog extends StatelessWidget {
  const _CourseDialog(this.course);

  final Course course;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final x = course;
    return AppDialog(
      title: x.title,
      subtitle: '${x.category}  •  ${_meta(x)}',
      icon: AppIcons.book,
      actions: [
        TextButton.icon(
          onPressed: () => Navigator.of(context).pop(_CourseChoice.toggle),
          icon: Icon(x.enrolled ? AppIcons.close : AppIcons.add, size: 16),
          label: Text(x.enrolled ? 'Listemden Çıkar' : 'Listeme Ekle'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(_CourseChoice.read),
          icon: const Icon(AppIcons.play, size: 16),
          label: Text(_doneIn(x) > 0 ? 'Devam Et' : 'Derse Başla'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(borderRadius: ThRadius.brMd, child: AspectRatio(aspectRatio: 16 / 7.5, child: CourseCover(x.cover))),
          if (x.summary != null) ...[const SizedBox(height: 14), Text(x.summary!, style: tt.body.copyWith(color: c.textSecondary))],
          const SizedBox(height: 16),
          Row(children: [Expanded(child: Text('Neler öğreneceksin?', style: tt.title.copyWith(color: c.textStrong))), AppBadge(x.level, tone: Tone.neutral)]),
          const SizedBox(height: 8),
          for (final (i, l) in x.lessons.indexed) Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: _LessonLine(i, l)),
        ],
      ),
    );
  }
}

/// Numarası (ya da tamamlandı işareti), adı ve süresiyle bir ders bölümü.
class _LessonLine extends StatelessWidget {
  const _LessonLine(this.index, this.lesson, {this.current = false});

  final int index;
  final Lesson lesson;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: lesson.done ? c.successSoft : c.brandSoft, shape: BoxShape.circle),
          child: lesson.done ? Icon(AppIcons.check, size: 15, color: c.success) : Text('${index + 1}', style: tt.labelSm.copyWith(color: c.brandText)),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(lesson.title, style: (current ? tt.label : tt.body).copyWith(color: current ? c.brandText : c.text))),
        const SizedBox(width: 8),
        Text('${lesson.minutes} dk', style: tt.caption.copyWith(color: c.textMuted)),
      ],
    );
  }
}

/// Ders okuma ekranı: bölümler, metin / video ve "Tamamladım".
class _CourseReader extends ConsumerStatefulWidget {
  const _CourseReader(this.slug);

  final String slug;

  @override
  ConsumerState<_CourseReader> createState() => _CourseReaderState();
}

class _CourseReaderState extends ConsumerState<_CourseReader> {
  /// Seçilen bölüm; seçilmediyse tamamlanmamış ilk bölüm.
  int? _index;

  Future<void> _mark(Course x, int i, {required bool done}) async {
    if (!requireSignIn(context, ref, 'İlerlemeni kaydetmek için önce giriş yapmalısın.')) return;
    final saved = await runAction(context, () => ref.read(educationRepositoryProvider).setLessonDone(x.lessons[i].id, done: done));
    if (!saved || !mounted) return;
    ref
      ..invalidate(courseProvider(widget.slug))
      ..invalidate(coursesProvider);
    if (!done) {
      setState(() => _index = i);
      return;
    }
    // Sıradaki tamamlanmamış bölüme geçilir.
    final left = [
      for (var k = 1; k < x.lessons.length; k++)
        if (!x.lessons[(i + k) % x.lessons.length].done) (i + k) % x.lessons.length,
    ];
    if (left.isEmpty) showToast(context, 'Tebrikler, dersin tamamını bitirdin!', icon: AppIcons.certificate);
    setState(() => _index = left.firstOrNull ?? i);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return PageBody(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(onPressed: () => context.go(_path), icon: const Icon(AppIcons.arrowLeft, size: 18), label: const Text('Tüm Dersler')),
        ),
        const SizedBox(height: 10),
        AsyncBody(
          ref.watch(courseProvider(widget.slug)),
          onRetry: () => ref.invalidate(courseProvider(widget.slug)),
          builder: (x) {
            if (x.lessons.isEmpty) return const EmptyState(title: 'Bu dersin içeriği hazırlanıyor', text: 'Bölümler yayınlandığında burada okuyabileceksin.', icon: AppIcons.book);
            final undone = x.lessons.indexWhere((l) => !l.done);
            final i = (_index ?? (undone < 0 ? 0 : undone)).clamp(0, x.lessons.length - 1);
            final lesson = x.lessons[i];
            final list = Panel(
              title: 'Bölümler',
              icon: AppIcons.book,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Progress(x),
                  const SizedBox(height: 10),
                  for (final (k, l) in x.lessons.indexed)
                    InkWell(
                      onTap: () => setState(() => _index = k),
                      borderRadius: ThRadius.brSm,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                        decoration: BoxDecoration(color: k == i ? c.brandSoft : null, borderRadius: ThRadius.brSm),
                        child: _LessonLine(k, l, current: k == i),
                      ),
                    ),
                ],
              ),
            );
            final reader = Panel(
              padding: EdgeInsets.all(context.isMobile ? 20 : 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('BÖLÜM ${i + 1} / ${x.lessons.length}', style: tt.overline),
                  const SizedBox(height: 8),
                  Text(lesson.title, style: context.isMobile ? tt.h3 : tt.h2),
                  const SizedBox(height: 6),
                  IconLabel(AppIcons.clock, '${lesson.minutes} dakika'),
                  if (lesson.videoUrl case final url?) ...[
                    const SizedBox(height: 18),
                    FilledButton.icon(onPressed: () => launchUrl(Uri.parse(url), webOnlyWindowName: '_blank'), icon: const Icon(AppIcons.play, size: 18), label: const Text('Videoyu İzle')),
                  ],
                  if (lesson.body case final body?) ...[const SizedBox(height: 18), SelectableText(body, style: tt.bodyLg.copyWith(color: c.text, height: 1.7))],
                  const SizedBox(height: 26),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (lesson.done) ...[
                        const AppBadge('Tamamlandı', tone: Tone.success, icon: AppIcons.checkCircle),
                        TextButton(onPressed: () => _mark(x, i, done: false), child: const Text('Geri Al')),
                      ] else
                        ActionButton(label: 'Tamamladım', icon: AppIcons.check, onPressed: () => _mark(x, i, done: true)),
                      if (i > 0) OutlinedButton(onPressed: () => setState(() => _index = i - 1), child: const Text('Önceki')),
                      if (i < x.lessons.length - 1) OutlinedButton(onPressed: () => setState(() => _index = i + 1), child: const Text('Sonraki')),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text('Dersler genel bilgilendirme içindir. Hayvanının sağlığı için veteriner hekimine danış.', style: tt.caption.copyWith(color: c.textMuted)),
                ],
              ),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(x.title, style: context.isMobile ? tt.h2 : tt.h1)),
                    const SizedBox(width: 12),
                    AppBadge(x.level, tone: Tone.neutral),
                  ],
                ),
                if (x.summary != null) ...[const SizedBox(height: 6), Text(x.summary!, style: tt.body.copyWith(color: c.textSecondary))],
                const SizedBox(height: 20),
                if (context.isDesktop)
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 4, child: list), const SizedBox(width: 18), Expanded(flex: 9, child: reader)])
                else ...[list, const SizedBox(height: 18), reader],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Seminer takvimindeki satır.
class _WebinarRow extends StatefulWidget {
  const _WebinarRow(this.webinar, {super.key, required this.onJoin});

  final Webinar webinar;
  final Future<void> Function() onJoin;

  @override
  State<_WebinarRow> createState() => _WebinarRowState();
}

class _WebinarRowState extends State<_WebinarRow> {
  bool _busy = false;

  Future<void> _join() async {
    setState(() => _busy = true);
    try {
      await widget.onJoin();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final w = widget.webinar;
    final at = w.startsAt;
    final join = _busy ? null : _join;
    final actions = [
      if (w.joinUrl case final url?) IconButton(tooltip: 'Yayın bağlantısını aç', onPressed: () => launchUrl(Uri.parse(url), webOnlyWindowName: '_blank'), icon: Icon(AppIcons.video, size: 19, color: c.brandText)),
      if (w.registered) TextButton.icon(onPressed: join, icon: const Icon(AppIcons.checkCircle, size: 17), label: const Text('Katılıyorsun')) else TextButton(onPressed: join, child: const Text('Katıl')),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: context.isMobile ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Container(
            width: 52,
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.goldSoft, borderRadius: ThRadius.brSm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${at.day}'.padLeft(2, '0'), style: tt.title.copyWith(color: c.goldText, height: 1.1)),
                Text(Fmt.monthsShort[at.month - 1], style: tt.caption.copyWith(color: c.goldText, fontSize: 11, height: 1.1)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(w.title, style: tt.label.copyWith(color: c.textStrong)),
                Text(['${Fmt.weekday(at)} ${Fmt.time(at)}', _duration(w.minutes), ?w.host].join('  •  '), style: tt.caption.copyWith(color: c.textSecondary)),
                if (w.description != null) Text(w.description!, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textMuted)),
                // Dar ekranda düğmeler seminerin adını sıkıştırmasın.
                if (context.isMobile) Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
              ],
            ),
          ),
          if (!context.isMobile) ...actions,
        ],
      ),
    );
  }
}

/// Soru listesindeki satır.
class _QuestionRow extends StatelessWidget {
  const _QuestionRow(this.question);

  final Question question;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final q = question;
    return InkWell(
      onTap: () => context.go('$_path?soru=${q.id}'),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.borderSoft))),
        child: Row(
          children: [
            Icon(AppIcons.messages, size: 20, color: c.brandText),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(q.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong)),
                  Text(
                    [q.answerCount == 0 ? 'Yanıt bekliyor' : '${q.answerCount} yanıt', if (q.hasExpertAnswer) 'Uzman yanıtladı', Fmt.relativeDay(q.createdAt, DateTime.now())].join('  •  '),
                    style: tt.caption.copyWith(color: c.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            AppBadge(q.topic.label, tone: _topicTone(q.topic)),
          ],
        ),
      ),
    );
  }
}

/// Soru sorma penceresi. Sunucu hata verirse yazılan soru kaybolmaz.
class _AskDialog extends ConsumerStatefulWidget {
  const _AskDialog();

  @override
  ConsumerState<_AskDialog> createState() => _AskDialogState();
}

class _AskDialogState extends ConsumerState<_AskDialog> {
  /// Yanıtı yolda kaybolan soru yeniden gönderilirse iki kez yayınlanmaz.
  final _requestId = const Uuid().v4();
  final _text = TextEditingController();
  QuestionTopic _topic = QuestionTopic.vet;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.length < 10) {
      setState(() => _error = 'Biraz daha ayrıntı yaz.');
      return;
    }
    setState(() => _error = null);
    try {
      final q = await ref.read(educationRepositoryProvider).ask(_topic, body, clientId: _requestId);
      if (mounted) Navigator.of(context).pop(q);
    } on Object catch (e) {
      if (mounted) setState(() => _error = AppFailure.from(e).message);
    }
  }

  @override
  Widget build(BuildContext context) => AppDialog(
        title: 'Uzmana Sor',
        subtitle: 'Sorun herkese açık yayınlanır; kişisel bilgi yazma',
        icon: AppIcons.help,
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
          ActionButton(label: 'Soruyu Yayınla', onPressed: _send),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const FieldLabel('Alan'),
            Wrap(spacing: 8, children: [for (final t in QuestionTopic.values) ChoicePill(label: t.label, selected: _topic == t, onTap: () => setState(() => _topic = t))]),
            const SizedBox(height: 14),
            LabeledField('Soru', child: TextField(controller: _text, maxLines: 4, maxLength: 1000, decoration: InputDecoration(hintText: 'Örneğin: Gebe düveye hangi aşılar yapılır?', errorText: _error, errorMaxLines: 3))),
          ],
        ),
      );
}

/// Bir soru, yanıtları ve yanıt kutusu.
class _QuestionThread extends ConsumerWidget {
  const _QuestionThread(this.id);

  final String id;

  Future<void> _deleteQuestion(BuildContext context, WidgetRef ref) async {
    if (!await confirmDialog(context, title: 'Soru silinsin mi?', text: 'Yanıtlarıyla birlikte kalıcı olarak silinir.', action: 'Sil', icon: AppIcons.trash) || !context.mounted) return;
    if (!await runAction(context, () => ref.read(educationRepositoryProvider).deleteQuestion(id), success: 'Soru silindi.') || !context.mounted) return;
    ref.invalidate(questionPageProvider);
    context.go(_path);
  }

  Future<void> _deleteAnswer(BuildContext context, WidgetRef ref, Answer a) async {
    if (!await confirmDialog(context, title: 'Yanıtın silinsin mi?', text: 'Bu işlem geri alınamaz.', action: 'Sil', icon: AppIcons.trash) || !context.mounted) return;
    if (await runAction(context, () => ref.read(educationRepositoryProvider).deleteAnswer(a.id), success: 'Yanıt silindi.') && context.mounted) _refresh(ref);
  }

  void _refresh(WidgetRef ref) => ref
    ..invalidate(questionProvider(id))
    ..invalidate(questionPageProvider);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    Widget remove(VoidCallback onPressed) => IconButton(tooltip: 'Sil', onPressed: onPressed, icon: Icon(AppIcons.trash, size: 18, color: c.textMuted));
    Widget flag(String target, String targetId) => IconButton(tooltip: 'Şikâyet et', onPressed: () => reportDialog(context, ref, target: target, id: targetId), icon: Icon(AppIcons.flag, size: 18, color: c.textMuted));
    return PageBody(
      maxWidth: 900,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(onPressed: () => context.go(_path), icon: const Icon(AppIcons.arrowLeft, size: 18), label: const Text('Eğitim ve Danışmanlık')),
        ),
        const SizedBox(height: 10),
        AsyncBody(
          ref.watch(questionProvider(id)),
          onRetry: () => ref.invalidate(questionProvider(id)),
          builder: (q) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        AppBadge(q.topic.label, tone: _topicTone(q.topic)),
                        const SizedBox(width: 10),
                        Expanded(child: Text([?q.authorName, Fmt.relativeDay(q.createdAt, DateTime.now())].join('  •  '), style: tt.caption.copyWith(color: c.textMuted))),
                        if (q.isMine) remove(() => _deleteQuestion(context, ref)) else flag('question', q.id),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SelectableText(q.body, style: tt.h3),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Panel(
                title: q.answers.isEmpty ? 'Yanıtlar' : '${q.answers.length} yanıt',
                icon: AppIcons.messages,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (q.answers.isEmpty) Text('Henüz yanıt yok. Bilgin varsa ilk yanıtı sen yaz.', style: tt.bodySm.copyWith(color: c.textSecondary)),
                    for (final a in q.answers)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.borderSoft))),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InitialsAvatar(a.author?.displayName ?? 'Üye', verified: a.author?.isVerified ?? false, photo: a.author?.avatarPath),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Text(a.author?.displayName ?? 'Üye', style: tt.label.copyWith(color: c.textStrong)),
                                      if (a.isExpert) const AppBadge('Uzman yanıtı', tone: Tone.success, icon: AppIcons.verified),
                                      Text([?a.author?.roleLabel, Fmt.relativeDay(a.createdAt, DateTime.now())].join('  •  '), style: tt.caption.copyWith(color: c.textMuted)),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  SelectableText(a.body, style: tt.body.copyWith(color: c.text)),
                                ],
                              ),
                            ),
                            if (a.isMine) remove(() => _deleteAnswer(context, ref, a)) else flag('answer', a.id),
                          ],
                        ),
                      ),
                    const SizedBox(height: 16),
                    if (ref.watch(isSignedInProvider))
                      ReplyBox(
                        hint: 'Yanıtını yaz',
                        button: 'Yanıtla',
                        minLength: 5,
                        onSend: (text) async {
                          final sent = await runAction(context, () => ref.read(educationRepositoryProvider).answer(q.id, text), success: 'Yanıtın yayınlandı.');
                          if (sent && context.mounted) _refresh(ref);
                          return sent;
                        },
                      )
                    else
                      const SignInPanel(title: 'Yanıt yazmak için giriş yap', text: 'Soruları herkes okuyabilir; yanıtları üyeler yazar.', compact: true),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
