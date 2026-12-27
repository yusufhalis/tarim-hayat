import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';
import 'package:uuid/uuid.dart';

import '../backend/json.dart';
import '../backend/providers.dart';
import '../backend/rpc.dart';

/// Hayvan belgesi.
HerdAnimal herdAnimalFromJson(JsonMap j) {
  final vaccine = j.mapOrNull('last_vaccine');
  return HerdAnimal(
    id: j.str('id'),
    earTag: j.str('ear_tag'),
    name: j.strOrNull('name'),
    species: j.str('species'),
    breed: j.strOrNull('breed'),
    isFemale: j.strOrNull('gender') != 'male',
    birthDate: j.timeOrNull('birth_date'),
    birthApproximate: j.boolean('birth_approximate'),
    group: HerdGroup.fromDb(j.strOrNull('herd_group')),
    status: HerdStatus.fromDb(j.strOrNull('status')),
    weightKg: j.dblOrNull('weight_kg'),
    dailyMilk: j.dblOrNull('daily_milk_liters') ?? 0,
    expectedBirth: j.timeOrNull('expected_birth'),
    motherName: j.strOrNull('mother_name'),
    fatherName: j.strOrNull('father_name'),
    notes: j.strOrNull('notes'),
    exitType: j.strOrNull('exit_type'),
    exitDate: j.timeOrNull('exit_date'),
    lastVaccine: vaccine?.strOrNull('title'),
    lastVaccineDate: vaccine?.timeOrNull('date'),
  );
}

/// Takvim görevi belgesi.
HerdTask herdTaskFromJson(JsonMap j) => HerdTask(
      id: j.str('id'),
      type: HerdEventType.fromDb(j.strOrNull('type')),
      title: j.str('title'),
      note: j.strOrNull('note'),
      dueDate: j.time('due_date'),
      group: j['herd_group'] == null ? null : HerdGroup.fromDb(j.strOrNull('herd_group')),
      animalIds: j.strList('animal_ids'),
      animalName: j.strOrNull('animal_name'),
      repeatDays: j.intOrNull('repeat_days'),
      doneAt: j.timeOrNull('done_at'),
      targetCount: j.intOrNull('target_count') ?? 0,
      daysLeft: j.intOrNull('days_left') ?? 0,
    );

/// Sürü panosu belgesi (ana sayfada yalnızca süt ve görevler gelir).
HerdOverview herdOverviewFromJson(JsonMap j) {
  final milk = j.mapOrNull('milk') ?? const {};
  final finance = j.mapOrNull('finance') ?? const {};
  final groups = j.mapOrNull('group_counts') ?? const {};
  final byCategory = finance.mapOrNull('expense_by_category') ?? const {};
  return HerdOverview(
    animalCount: j.intOrNull('animal_count') ?? 0,
    animalDeltaPct: j.dblOrNull('animal_delta_pct'),
    milkToday: milk.dblOrNull('today'),
    milkLastLiters: milk.dblOrNull('last_liters'),
    milkEstimated: milk.dblOrNull('estimated') ?? 0,
    milkDeltaPct: milk.dblOrNull('delta_pct'),
    milkDays: milk.listOf('days', (d) => (day: d.time('day'), liters: d.dblOrNull('liters') ?? 0)),
    animalMilkDays: {for (final d in milk.mapList('days')) if (!d.boolean('herd_total', orElse: true)) d.time('day')},
    groupCounts: {for (final key in groups.keys) HerdGroup.fromDb(key): groups.integer(key)},
    pregnantCount: j.intOrNull('pregnant_count') ?? 0,
    nearBirthCount: j.intOrNull('near_birth_count') ?? 0,
    treatmentCount: j.intOrNull('treatment_count') ?? 0,
    pedigreeCount: j.intOrNull('pedigree_count') ?? 0,
    upcomingVaccineCount: j.intOrNull('upcoming_vaccine_count') ?? 0,
    tasks: j.listOf('tasks', herdTaskFromJson),
    income: finance.dblOrNull('income') ?? 0,
    expense: finance.dblOrNull('expense') ?? 0,
    net: finance.dblOrNull('net') ?? 0,
    netDeltaPct: finance.dblOrNull('net_delta_pct'),
    months: finance.listOf('months', (m) => (month: m.time('month'), income: m.dblOrNull('income') ?? 0, expense: m.dblOrNull('expense') ?? 0)),
    expenseByCategory: {for (final key in byCategory.keys) HerdFinanceCategory.fromDb(key): byCategory.dbl(key)},
  );
}

/// Sürü yönetimi.
class HerdRepository {
  /// Depoyu oluşturur.
  HerdRepository(this._db);

  final SupabaseClient _db;

  /// Pano.
  Future<HerdOverview> overview() async => herdOverviewFromJson(await _db.callMap('herd_overview'));

  /// Hayvan listesi.
  Future<Paged<HerdAnimal>> animals({String? query, HerdGroup? group, HerdStatus? status, bool exited = false, int page = 1, int pageSize = 50}) async => pagedFromJson(
        await _db.callMap('list_herd_animals', {
          'p_query': query,
          'p_group': group?.dbValue,
          'p_status': status?.dbValue,
          'p_exited': exited,
          'p_page': page,
          'p_page_size': pageSize,
        }),
        herdAnimalFromJson,
      );

  /// Rapor için bütün sürü.
  Future<List<HerdAnimal>> export() async => (await _db.callList('export_herd_animals')).map(herdAnimalFromJson).toList();

  /// Hayvan sayfası.
  Future<HerdAnimalDetail> animal(String id) async {
    final j = await _db.callMap('get_herd_animal', {'p_id': id});
    final pedigree = j.mapOrNull('pedigree') ?? const {};
    return HerdAnimalDetail(
      animal: herdAnimalFromJson(j),
      pedigree: {
        for (final key in pedigree.keys)
          if (pedigree.mapOrNull(key) case final p?)
            if (p.strOrNull('name') ?? p.strOrNull('ear_tag') case final name?) key: (id: p.strOrNull('id'), name: name, earTag: p.strOrNull('ear_tag')),
      },
      offspringCount: j.intOrNull('offspring_count') ?? 0,
      lactation: j.listOf('lactation', (m) => (month: m.integer('month'), liters: m.dbl('liters'))),
      events: j.listOf(
        'events',
        (e) => HerdEvent(id: e.str('id'), type: HerdEventType.fromDb(e.strOrNull('type')), title: e.str('title'), date: e.time('event_date'), note: e.strOrNull('note')),
      ),
    );
  }

  /// Hayvan ekler ya da ([body] içinde `id` varsa) günceller. Yeni kayıtta gövdedeki
  /// `client_id` aynı kaldıkça yeniden deneme ikinci bir hayvan açmaz.
  Future<HerdAnimal> saveAnimal(JsonMap body) async =>
      herdAnimalFromJson(await _db.callMap('save_herd_animal', {'p': {if (!body.containsKey('id')) 'client_id': const Uuid().v4(), ...body}}));

  /// Sürüden çıkarır.
  Future<void> exit(String id, HerdExit type, {DateTime? date, double? amount}) =>
      _db.call<void>('exit_herd_animal', {'p_id': id, 'p_type': type.dbValue, 'p_date': dateOnly(date), 'p_amount': amount});

  /// Yanlış girilen kaydı siler.
  Future<void> deleteAnimal(String id) => _db.call<void>('delete_herd_animal', {'p_id': id});

  /// Sağlık / bakım işlemi ekler. Gebelik kontrolünde [pregnant] ve
  /// [expectedBirth], tartımda [weightKg] hayvanın kaydına da işlenir.
  /// [taskId] verilirse işlem o takvim işinin sonucudur: iş de tamamlanır,
  /// tekrarlıysa sonraki tarihi açılır. Yeniden denemede aynı [clientId]
  /// gönderilirse işlem geçmişe iki kez yazılmaz.
  Future<void> addEvent(
    String animalId,
    HerdEventType type, {
    required String title,
    DateTime? date,
    String? note,
    double? weightKg,
    bool? pregnant,
    DateTime? expectedBirth,
    String? taskId,
    String? clientId,
  }) =>
      _db.call<void>('save_herd_event', {
        'p': compact({
          'animal_id': animalId,
          'type': type.dbValue,
          'title': title,
          'event_date': dateOnly(date),
          'note': note,
          'weight_kg': weightKg,
          'positive': pregnant,
          'expected_birth': dateOnly(expectedBirth),
          'task_id': taskId,
          'client_id': clientId ?? const Uuid().v4(),
        }),
      });

  /// İşlemi siler.
  Future<void> deleteEvent(String id) => _db.call<void>('delete_herd_event', {'p_id': id});

  /// Takvime görev ekler: [animalId] verilirse o hayvana, verilmezse [group]
  /// grubuna (o da yoksa bütün sürüye). Yeniden denemede aynı [clientId]
  /// gönderilirse ikinci bir iş açılmaz.
  Future<void> addTask(HerdEventType type, {required String title, required DateTime dueDate, HerdGroup? group, String? animalId, String? note, int? repeatDays, String? clientId}) =>
      _db.call<void>('save_herd_task', {
        'p': compact({
          'type': type.dbValue,
          'title': title,
          'due_date': dateOnly(dueDate),
          'group': group?.dbValue,
          'animal_ids': animalId == null ? null : [animalId],
          'note': note,
          'repeat_days': repeatDays,
          'client_id': clientId ?? const Uuid().v4(),
        }),
      });

  /// Görevi yapıldı işaretler; [HerdTask.writesHistory] ise hayvanların geçmişine de yazılır.
  Future<void> completeTask(String id) => _db.call<void>('complete_herd_task', {'p_id': id});

  /// Görevi siler.
  Future<void> deleteTask(String id) => _db.call<void>('delete_herd_task', {'p_id': id});

  /// Tarih aralığının görevleri ve beklenen doğumları.
  Future<HerdCalendar> calendar(DateTime from, DateTime to) async {
    final j = await _db.callMap('herd_calendar', {'p_from': dateOnly(from), 'p_to': dateOnly(to)});
    return (
      tasks: j.listOf('tasks', herdTaskFromJson),
      births: j.listOf('births', (b) => (animalId: b.str('animal_id'), name: b.strOrNull('name') ?? 'Doğum', date: b.time('date'))),
    );
  }

  /// Günün sütünü yazar: [animalId] verilirse o hayvanın, verilmezse sürünün
  /// toplamı. Aynı günün kaydı güncellenir; [liters] `null` ise kayıt silinir.
  Future<void> recordMilk(double? liters, {DateTime? day, String? animalId}) => _db.call<void>('record_herd_milk', {
        'p': compact({'day': dateOnly(day), 'liters': liters, 'animal_id': animalId}),
      });

  /// Gelir / gider ekler. Yeniden denemede aynı [clientId] gönderilirse tutar iki kez yazılmaz.
  Future<void> addFinance(HerdFinanceCategory category, double amount, {DateTime? date, String? note, String? clientId}) => _db.call<void>('save_herd_finance', {
        'p': compact({'category': category.dbValue, 'amount': amount, 'entry_date': dateOnly(date), 'note': note, 'client_id': clientId ?? const Uuid().v4()}),
      });

  /// Gelir / gider kaydını siler.
  Future<void> deleteFinance(String id) => _db.call<void>('delete_herd_finance', {'p_id': id});

  /// Ayın gelir / gider kayıtları.
  Future<Paged<HerdFinanceEntry>> finance({DateTime? month, int page = 1}) async => pagedFromJson(
        await _db.callMap('list_herd_finance', {'p_month': dateOnly(month), 'p_page': page}),
        (j) => HerdFinanceEntry(id: j.str('id'), category: HerdFinanceCategory.fromDb(j.strOrNull('category')), amount: j.dbl('amount'), date: j.time('entry_date'), note: j.strOrNull('note')),
      );
}

/// Sürü deposu.
final herdRepositoryProvider = Provider<HerdRepository>((ref) => HerdRepository(ref.watch(supabaseClientProvider)));

/// Sürüde değişiklik oldu: sürüyle ilgili bütün sorgular yenilenir.
class HerdRevision extends Notifier<int> {
  @override
  int build() {
    ref.watch(currentUserIdProvider);
    return 0;
  }

  /// [action] çalışır; başarılıysa sürü ekranları tazelenir.
  Future<T> run<T>(Future<T> Function(HerdRepository repo) action) async {
    final result = await action(ref.read(herdRepositoryProvider));
    if (ref.mounted) state++;
    return result;
  }
}

/// Bkz. [HerdRevision].
final herdRevisionProvider = NotifierProvider<HerdRevision, int>(HerdRevision.new);

/// Sürü listesi süzgeci.
typedef HerdFilter = ({String query, HerdGroup? group});

/// Pano; ziyaretçide boş.
final herdOverviewProvider = FutureProvider.autoDispose<HerdOverview>((ref) async {
  ref.watch(herdRevisionProvider);
  return ref.watch(currentUserIdProvider) == null ? const HerdOverview() : ref.watch(herdRepositoryProvider).overview();
});

/// Hayvan listesi (ilk 50).
final herdAnimalsProvider = FutureProvider.autoDispose.family<Paged<HerdAnimal>, HerdFilter>((ref, filter) async {
  ref.watch(herdRevisionProvider);
  if (ref.watch(currentUserIdProvider) == null) return const Paged.empty();
  return ref.watch(herdRepositoryProvider).animals(query: filter.query.isEmpty ? null : filter.query, group: filter.group);
});

/// Sürü listesinin bir sayfası için ölçüt; [exited] sürüden çıkanları getirir.
typedef HerdPageQuery = ({String query, HerdGroup? group, HerdStatus? status, bool exited, int page});

/// Hayvan listesinin bir sayfası (50 kayıt).
final herdAnimalPageProvider = FutureProvider.autoDispose.family<Paged<HerdAnimal>, HerdPageQuery>((ref, q) async {
  ref.watch(herdRevisionProvider);
  if (ref.watch(currentUserIdProvider) == null) return const Paged.empty();
  return ref.watch(herdRepositoryProvider).animals(query: q.query.isEmpty ? null : q.query, group: q.group, status: q.status, exited: q.exited, page: q.page);
});

/// Hayvan sayfası.
final herdAnimalProvider = FutureProvider.autoDispose.family<HerdAnimalDetail, String>((ref, id) {
  ref.watch(herdRevisionProvider);
  return ref.watch(herdRepositoryProvider).animal(id);
});

/// Takvim ayı; parametre ayın ilk günü.
final herdCalendarProvider = FutureProvider.autoDispose.family<HerdCalendar, DateTime>((ref, month) async {
  ref.watch(herdRevisionProvider);
  if (ref.watch(currentUserIdProvider) == null) return (tasks: const <HerdTask>[], births: const <({String animalId, String name, DateTime date})>[]);
  return ref.watch(herdRepositoryProvider).calendar(month, DateTime(month.year, month.month + 1, 0));
});

/// Bir ayın gelir / gider kayıtları (sayfa başına 30); `month` ayın ilk günü.
final herdFinanceProvider = FutureProvider.autoDispose.family<Paged<HerdFinanceEntry>, ({DateTime month, int page})>((ref, q) async {
  ref.watch(herdRevisionProvider);
  if (ref.watch(currentUserIdProvider) == null) return const Paged.empty();
  return ref.watch(herdRepositoryProvider).finance(month: q.month, page: q.page);
});
