import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';
import 'package:uuid/uuid.dart';

import '../backend/json.dart';
import '../backend/providers.dart';
import '../backend/rpc.dart';
import '../profile/profile_mappers.dart';

Course _course(JsonMap j) => Course(
      id: j.str('id'),
      slug: j.str('slug'),
      title: j.str('title'),
      category: j.str('category'),
      level: j.str('level'),
      summary: j.strOrNull('summary'),
      cover: j.strOrNull('cover'),
      lessonCount: j.intOrNull('lesson_count') ?? 0,
      minutes: j.intOrNull('minutes') ?? 0,
      enrolled: j.boolean('enrolled'),
      doneCount: j.intOrNull('done_count') ?? 0,
      lessons: j.listOf(
        'lessons',
        (l) => Lesson(
          id: l.str('id'),
          title: l.str('title'),
          minutes: l.intOrNull('minutes') ?? 0,
          hasVideo: l.boolean('has_video'),
          done: l.boolean('done'),
          body: l.strOrNull('body'),
          videoUrl: l.strOrNull('video_url'),
        ),
      ),
    );

Question _question(JsonMap j) => Question(
      id: j.str('id'),
      topic: QuestionTopic.fromDb(j.strOrNull('topic')),
      body: j.str('body'),
      answerCount: j.intOrNull('answer_count') ?? 0,
      authorName: j.strOrNull('author_name'),
      isMine: j.boolean('is_mine'),
      hasExpertAnswer: j.boolean('has_expert_answer'),
      createdAt: j.time('created_at'),
      answers: j.listOf(
        'answers',
        (a) => Answer(id: a.str('id'), body: a.str('body'), isExpert: a.boolean('is_expert'), author: sellerOrNull(a.mapOrNull('author')), isMine: a.boolean('is_mine'), createdAt: a.time('created_at')),
      ),
    );

/// Kurs, webinar ve uzmana sorular.
class EducationRepository {
  /// Depoyu oluşturur.
  EducationRepository(this._db);

  final SupabaseClient _db;

  /// Yayındaki kurslar.
  Future<List<Course>> courses() async => (await _db.callList('list_courses')).map(_course).toList();

  /// Kurs sayfası (ders metinleriyle).
  Future<Course> course(String slug) async => _course(await _db.callMap('get_course', {'p_slug': slug}));

  /// Kursu listeye ekler / çıkarır.
  Future<void> enroll(String courseId, {required bool on}) => _db.call<void>('set_course_enrollment', {'p_course_id': courseId, 'p_enrolled': on});

  /// Dersi tamamlandı işaretler.
  Future<void> setLessonDone(String lessonId, {required bool done}) => _db.call<void>('set_lesson_done', {'p_lesson_id': lessonId, 'p_done': done});

  /// Yaklaşan webinarlar.
  Future<List<Webinar>> webinars() async => [
        for (final j in await _db.callList('list_webinars'))
          Webinar(
            id: j.str('id'),
            title: j.str('title'),
            description: j.strOrNull('description'),
            host: j.strOrNull('host'),
            startsAt: j.time('starts_at'),
            minutes: j.intOrNull('minutes') ?? 60,
            registered: j.boolean('registered'),
            joinUrl: j.strOrNull('join_url'),
            registrationCount: j.intOrNull('registration_count') ?? 0,
          ),
      ];

  /// Webinara kaydolur / kaydını siler.
  Future<void> registerWebinar(String id, {required bool on}) => _db.call<void>('set_webinar_registration', {'p_webinar_id': id, 'p_registered': on});

  /// Sorular (yeniden eskiye).
  Future<Paged<Question>> questions({QuestionTopic? topic, int page = 1}) async =>
      pagedFromJson(await _db.callMap('list_questions', {'p_topic': topic?.dbValue, 'p_page': page}), _question);

  /// Soru ve yanıtları.
  Future<Question> question(String id) async => _question(await _db.callMap('get_question', {'p_id': id}));

  /// Soru sorar. Yeniden denemede aynı [clientId] gönderilirse soru iki kez yayınlanmaz.
  Future<Question> ask(QuestionTopic topic, String body, {String? clientId}) async => _question(await _db.callMap('ask_question', {
        'p': {'topic': topic.dbValue, 'body': body, 'client_id': clientId ?? const Uuid().v4()},
      }));

  /// Yanıtlar.
  Future<Question> answer(String questionId, String body) async => _question(await _db.callMap('answer_question', {'p_question_id': questionId, 'p_body': body}));

  /// Kendi sorusunu siler.
  Future<void> deleteQuestion(String id) => _db.call<void>('delete_question', {'p_id': id});

  /// Kendi yanıtını siler.
  Future<void> deleteAnswer(String id) => _db.call<void>('delete_answer', {'p_id': id});
}

/// Eğitim deposu.
final educationRepositoryProvider = Provider<EducationRepository>((ref) => EducationRepository(ref.watch(supabaseClientProvider)));

/// Kurslar.
final coursesProvider = FutureProvider.autoDispose<List<Course>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(educationRepositoryProvider).courses();
});

/// Kurs sayfası.
final courseProvider = FutureProvider.autoDispose.family<Course, String>((ref, slug) {
  ref.watch(currentUserIdProvider);
  return ref.watch(educationRepositoryProvider).course(slug);
});

/// Webinarlar.
final webinarsProvider = FutureProvider.autoDispose<List<Webinar>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(educationRepositoryProvider).webinars();
});

/// Sorular (ilk sayfa).
final questionsProvider = FutureProvider.autoDispose<Paged<Question>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(educationRepositoryProvider).questions();
});

/// Soruların istenen sayfası; alan verilirse yalnızca o alanın soruları.
final questionPageProvider = FutureProvider.autoDispose.family<Paged<Question>, ({QuestionTopic? topic, int page})>((ref, q) {
  ref.watch(currentUserIdProvider);
  return ref.watch(educationRepositoryProvider).questions(topic: q.topic, page: q.page);
});

/// Soru sayfası.
final questionProvider = FutureProvider.autoDispose.family<Question, String>((ref, id) {
  ref.watch(currentUserIdProvider);
  return ref.watch(educationRepositoryProvider).question(id);
});
