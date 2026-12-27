// Sürü defterine hızlı girişler: işlem, takvim işi, süt, sürüden çıkış, gelir ve gider.
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'fields.dart';

// ───────────────────────────────────────────────────────────── İşlem
/// [animal] verilirse o hayvana, verilmezse gruba ya da sürüye yazılabilecek türler.
List<HerdEventType> _typesFor(HerdAnimal? animal) => [
  for (final t in HerdEventType.values)
    if (animal == null
        ? t.forGroups || t == HerdEventType.other
        : animal.isFemale ||
              !const {HerdEventType.insemination, HerdEventType.pregnancyCheck, HerdEventType.birth}.contains(t))
      t,
];

/// Aşının adı yazılmalı; diğer türlerde başlık türün adıyla dolu gelir.
String _defaultTitle(HerdEventType type) =>
    type == HerdEventType.vaccination || type == HerdEventType.other ? '' : type.label;

/// Tür değişince hazır başlık da değişir; elle yazılmış başlığa dokunulmaz.
void _retitle(TextEditingController title, HerdEventType from, HerdEventType to) {
  if (title.text.trim() == _defaultTitle(from)) title.text = _defaultTitle(to);
}

String? _titleError(String s) => s.length < 2 ? 'En az 2 harf yaz' : null;

/// Hayvana işlem yazar; [task] verilirse o takvim işinin sonucu sorulur ve iş de tamamlanır.
Future<void> addHerdEvent(BuildContext context, HerdAnimal animal, {HerdEventType? type, HerdTask? task}) async {
  final saved = await showAppSheet<HerdEventType>(context, (context) => _EventSheet(animal, type: type, task: task));
  if (saved == null || !context.mounted) return;
  showToast(
    context,
    saved == HerdEventType.birth
        ? 'Doğum kaydedildi. Yavruyu “Hayvan Ekle” ile deftere yazabilirsin.'
        : 'İşlem ${animal.displayName} geçmişine yazıldı.',
  );
}

/// Aşı, muayene, doğum gibi yapılmış bir işlem; kaydedilen türle kapanır.
class _EventSheet extends ConsumerStatefulWidget {
  const _EventSheet(this.animal, {this.type, this.task});

  final HerdAnimal animal;

  /// Açılışta seçili tür.
  final HerdEventType? type;

  /// Tamamlanan takvim işi; tür ondan gelir.
  final HerdTask? task;

  @override
  ConsumerState<_EventSheet> createState() => _EventSheetState();
}

class _EventSheetState extends ConsumerState<_EventSheet> {
  /// Yeniden denemede aynı kalır; işlem geçmişe iki kez yazılmaz.
  final _requestId = const Uuid().v4();
  late HerdEventType _type = widget.task?.type ?? widget.type ?? HerdEventType.vaccination;
  late final _title = TextEditingController(text: widget.task?.title ?? _defaultTitle(_type));
  late final _note = TextEditingController(text: widget.task?.note);
  final _weight = TextEditingController();
  DateTime _date = herdToday();
  DateTime? _expected;
  bool _pregnant = true;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _weight.dispose();
    super.dispose();
  }

  /// Sunucu 30 günden eski işlemi yalnızca geçmişe yazar; hayvanın bugünkü durumu değişmez.
  bool get _historyOnly {
    final today = herdToday();
    return _date.isBefore(DateTime(today.year, today.month, today.day - 30));
  }

  Future<HerdEventType> _save() async {
    final check = _type == HerdEventType.pregnancyCheck;
    final weight = _type == HerdEventType.weighing ? herdNumber(_weight.text) : null;
    // Sonuç ve ağırlık geçmişte de okunabilsin.
    final note = [
      if (check) _pregnant ? 'Gebe' : 'Gebe değil',
      if (weight != null) Fmt.weightKg(weight),
      if (_note.text.trim().isNotEmpty) _note.text.trim(),
    ].join(' • ');
    await writeHerd(
      ref,
      (r) => r.addEvent(
        widget.animal.id,
        _type,
        title: _title.text.trim(),
        date: _date,
        note: note.isEmpty ? null : note,
        weightKg: weight,
        pregnant: check ? _pregnant : null,
        expectedBirth: check && _pregnant && !_historyOnly ? _expected : null,
        taskId: widget.task?.id,
        clientId: _requestId,
      ),
    );
    return _type;
  }

  @override
  Widget build(BuildContext context) {
    final today = herdToday();
    final vaccine = _type == HerdEventType.vaccination;
    final check = _type == HerdEventType.pregnancyCheck;
    return HerdSheet<HerdEventType>(
      title: widget.task == null ? 'İşlem Ekle' : 'İşi Tamamla',
      subtitle: widget.animal.displayName,
      onSave: _save,
      fields: (_) => [
        if (widget.task == null)
          HerdPills(
            'İşlem',
            options: {for (final t in _typesFor(widget.animal)) t: t.label},
            value: _type,
            onChanged: (type) => setState(() {
              _retitle(_title, _type, type);
              _type = type;
            }),
          ),
        if (check)
          HerdPills(
            'Sonuç',
            options: const {true: 'Gebe', false: 'Gebe değil'},
            value: _pregnant,
            onChanged: (p) => setState(() => _pregnant = p),
          ),
        if (_type == HerdEventType.weighing) HerdInput('Ağırlık', _weight, unit: 'kg', number: true),
        HerdInput(vaccine ? 'Aşının adı' : 'Başlık', _title, hint: vaccine ? 'Şap' : null, validator: _titleError),
        HerdDay('Tarih', value: _date, onChanged: (d) => setState(() => _date = d)),
        if (check && _pregnant && !_historyOnly)
          LabeledField(
            'Beklenen doğum (isteğe bağlı)',
            child: DateField(
              value: _expected,
              first: today,
              last: DateTime(today.year, today.month + 12, today.day),
              clearable: true,
              onChanged: (d) => setState(() => _expected = d),
            ),
          ),
        if (_historyOnly && _type.updatesAnimal)
          Text(
            '30 günden eski kayıt yalnızca geçmişe yazılır; hayvanın bugünkü bilgileri değişmez. Onları “Düzenle” ile değiştirebilirsin.',
            style: context.tt.caption.copyWith(color: context.c.textMuted),
          ),
        // Sonuç ve ağırlık da nota eklendiği için 1000 harflik sınırdan pay bırakılır.
        HerdInput('Not', _note, lines: 2, optional: true, maxLength: 950),
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── Takvim işi
const _repeats = <int?, String>{
  null: 'Tekrarlanmaz',
  30: 'Ayda bir',
  90: '3 ayda bir',
  180: '6 ayda bir',
  365: 'Yılda bir',
};

/// `6 ayda bir`, `45 günde bir`.
String repeatLabel(int days) => _repeats[days] ?? '$days günde bir';

/// Takvime iş ekler: [animal] verilirse o hayvana, verilmezse gruba ya da bütün sürüye.
Future<void> addHerdTask(BuildContext context, {DateTime? date, HerdAnimal? animal}) async {
  final due = await showAppSheet<DateTime>(context, (context) => _TaskSheet(date: date, animal: animal));
  if (due == null || !context.mounted) return;
  // Hatırlatma sabah gider; bugünün işine artık gelmez.
  showToast(
    context,
    due.isAfter(DateTime.now()) ? 'Takvime eklendi. Günü yaklaşınca haber vereceğiz.' : 'Takvime eklendi.',
  );
}

/// Yapılacak iş; işin günüyle kapanır.
class _TaskSheet extends ConsumerStatefulWidget {
  const _TaskSheet({this.date, this.animal});

  final DateTime? date;
  final HerdAnimal? animal;

  @override
  ConsumerState<_TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends ConsumerState<_TaskSheet> {
  /// Yanıtı yolda kaybolan kayıt yeniden gönderilirse iş iki kez eklenmez.
  final _requestId = const Uuid().v4();
  final _title = TextEditingController();
  final _note = TextEditingController();
  HerdEventType _type = HerdEventType.vaccination;
  HerdGroup? _group;
  int? _repeat;
  late DateTime? _date = widget.date;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<DateTime> _save() async {
    final note = _note.text.trim();
    await writeHerd(
      ref,
      (r) => r.addTask(
        _type,
        title: _title.text.trim(),
        dueDate: _date!,
        group: _group,
        animalId: widget.animal?.id,
        repeatDays: _repeat,
        note: note.isEmpty ? null : note,
        clientId: _requestId,
      ),
    );
    return _date!;
  }

  @override
  Widget build(BuildContext context) {
    final today = herdToday();
    final day = widget.date;
    final animal = widget.animal;
    return HerdSheet<DateTime>(
      title: animal == null ? 'İş Ekle' : 'İş Planla',
      subtitle: animal == null ? 'Aşı ve bakım takvimi' : animal.displayName,
      onSave: _save,
      fields: (_) => [
        HerdPills(
          'Tür',
          options: {
            for (final t in _typesFor(animal))
              // Hastalık planlanmaz.
              if (t != HerdEventType.illness) t: t.label,
          },
          value: _type,
          onChanged: (type) => setState(() {
            _retitle(_title, _type, type);
            _type = type;
          }),
        ),
        HerdInput('Yapılacak iş', _title, hint: 'Şap aşısı', validator: _titleError),
        LabeledField(
          'Tarih',
          child: DateField(
            value: _date,
            first: day != null && day.isBefore(today) ? day : today,
            last: DateTime(today.year + 3),
            validator: (d) => d == null ? 'Bir tarih seç' : null,
            onChanged: (d) => setState(() => _date = d),
          ),
        ),
        if (animal == null)
          HerdPills<HerdGroup?>(
            'Hangi hayvanlar',
            options: {null: 'Tüm sürü', for (final g in HerdGroup.values) g: g.label},
            value: _group,
            onChanged: (g) => setState(() => _group = g),
            help: 'Doğum, gebelik kontrolü ya da tedavi gibi tek hayvanın işini, o hayvanın sayfasındaki “İş Planla” ile ekle.',
          ),
        HerdPills<int?>('Tekrar', options: _repeats, value: _repeat, onChanged: (d) => setState(() => _repeat = d)),
        HerdInput('Not', _note, lines: 2, optional: true, maxLength: 1000),
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── Süt
/// [animal] verilirse o hayvanın, verilmezse sürünün günlük sütü. [overview], seçilen günün
/// toplamı daha önce yazıldıysa alanı doldurmak içindir.
Future<void> enterHerdMilk(BuildContext context, {HerdAnimal? animal, HerdOverview? overview}) async {
  final done = await showAppSheet<String>(
    context,
    (context) => _MilkSheet(
      animal: animal,
      days: animal == null ? overview?.milkDays ?? const [] : const [],
      summed: animal == null ? overview?.animalMilkDays ?? const {} : const {},
    ),
  );
  if (done != null && context.mounted) showToast(context, done);
}

class _MilkSheet extends ConsumerStatefulWidget {
  const _MilkSheet({required this.animal, required this.days, required this.summed});

  final HerdAnimal? animal;

  /// Son 30 günün sürü sütü.
  final List<({DateTime day, double liters})> days;

  /// [days] içinde sürü toplamı yazılmamış, hayvan kayıtlarından toplanan günler.
  final Set<DateTime> summed;

  @override
  ConsumerState<_MilkSheet> createState() => _MilkSheetState();
}

class _MilkSheetState extends ConsumerState<_MilkSheet> {
  final _liters = TextEditingController();
  DateTime _date = herdToday();
  String? _error;

  ({DateTime day, double liters})? get _day => widget.days.where((d) => DateUtils.isSameDay(d.day, _date)).firstOrNull;

  /// Hayvan kayıtlarından toplanan miktar; silinecek bir sürü kaydı yoktur.
  double? get _summed => widget.summed.contains(_day?.day) ? _day!.liters : null;

  double? get _recorded => _summed == null ? _day?.liters : null;

  @override
  void initState() {
    super.initState();
    _fill();
  }

  @override
  void dispose() {
    _liters.dispose();
    super.dispose();
  }

  /// Dolu gelen miktar seçilidir; yeni sayı yazınca üstüne yazılır.
  void _fill() {
    final text = _recorded == null ? '' : Fmt.number(_recorded!, decimals: 1);
    _liters.value = TextEditingValue(
      text: text,
      selection: TextSelection(baseOffset: 0, extentOffset: text.length),
    );
  }

  Future<String> _save() async {
    await writeHerd(ref, (r) => r.recordMilk(herdNumber(_liters.text), day: _date, animalId: widget.animal?.id));
    return 'Süt kaydı yazıldı.';
  }

  Future<void> _remove() async {
    setState(() => _error = null);
    try {
      await writeHerd(ref, (r) => r.recordMilk(null, day: _date));
      if (mounted) Navigator.of(context).pop('Süt kaydı silindi.');
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = herdToday();
    return HerdSheet<String>(
      title: 'Süt Gir',
      subtitle: widget.animal == null ? 'Sürünün günlük toplamı' : widget.animal!.displayName,
      onSave: _save,
      fields: (save) => [
        HerdInput(
          'Süt miktarı',
          _liters,
          unit: 'litre',
          number: true,
          autofocus: true,
          onDone: save,
          help: _summed == null
              ? 'Aynı güne yeniden yazarsan kayıt güncellenir.'
              : 'Bu gün hayvanlara tek tek yazılan süt ${Fmt.number(_summed!, decimals: 1)} litre. Sürünün toplamını yazarsan o geçerli olur.',
        ),
        HerdDay(
          'Gün',
          value: _date,
          first: DateTime(today.year, today.month, today.day - 720),
          onChanged: (d) => setState(() {
            _date = d;
            _error = null;
            _fill();
          }),
        ),
        if (_recorded != null)
          ActionButton(
            label: 'Bu günün kaydını sil',
            icon: AppIcons.trash,
            outlined: true,
            style: OutlinedButton.styleFrom(foregroundColor: context.c.danger),
            onPressed: _remove,
          ),
        if (_error != null) SheetError(_error!, title: 'Silinemedi'),
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── Sürüden çıkış
/// Satış, kesim, ölüm ya da devir: hayvan listeden çıkar, geçmişi saklanır. Çıktıysa true döner.
Future<bool> exitHerdAnimal(BuildContext context, HerdAnimal animal) async =>
    await showAppSheet<bool>(context, (context) => _ExitSheet(animal)) ?? false;

class _ExitSheet extends ConsumerStatefulWidget {
  const _ExitSheet(this.animal);

  final HerdAnimal animal;

  @override
  ConsumerState<_ExitSheet> createState() => _ExitSheetState();
}

class _ExitSheetState extends ConsumerState<_ExitSheet> {
  final _amount = TextEditingController();
  HerdExit _type = HerdExit.sold;
  DateTime _date = herdToday();

  bool get _paid => _type == HerdExit.sold || _type == HerdExit.slaughtered;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<bool> _save() async {
    await writeHerd(
      ref,
      (r) => r.exit(widget.animal.id, _type, date: _date, amount: _paid ? herdNumber(_amount.text) : null),
    );
    return true;
  }

  @override
  Widget build(BuildContext context) => HerdSheet<bool>(
    title: 'Sürüden Çıkar',
    subtitle: widget.animal.displayName,
    submit: 'Sürüden Çıkar',
    onSave: _save,
    fields: (save) => [
      HerdPills(
        'Neden',
        options: {for (final t in HerdExit.values) t: t.label},
        value: _type,
        onChanged: (t) => setState(() => _type = t),
      ),
      HerdDay('Tarih', value: _date, onChanged: (d) => setState(() => _date = d)),
      if (_paid)
        HerdInput(
          'Satış tutarı',
          _amount,
          unit: 'TL',
          number: true,
          optional: true,
          onDone: save,
          help: 'Tutar yazarsan gelirlerine hayvan satışı olarak eklenir.',
        ),
    ],
  );
}

// ───────────────────────────────────────────────────────────── Gelir ve gider
/// Gelir ya da gider kaydı ekler; kaydın gününü döndürür, vazgeçilirse null.
Future<DateTime?> addHerdMoney(BuildContext context) async {
  final day = await showAppSheet<DateTime>(context, (context) => const _MoneySheet());
  if (day != null && context.mounted) showToast(context, 'Kayıt eklendi.');
  return day;
}

class _MoneySheet extends ConsumerStatefulWidget {
  const _MoneySheet();

  @override
  ConsumerState<_MoneySheet> createState() => _MoneySheetState();
}

class _MoneySheetState extends ConsumerState<_MoneySheet> {
  /// Yanıtı yolda kaybolan kayıt yeniden gönderilirse tutar iki kez yazılmaz.
  final _requestId = const Uuid().v4();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  HerdFinanceCategory _category = HerdFinanceCategory.feed;
  DateTime _date = herdToday();

  static Iterable<HerdFinanceCategory> _options({required bool income}) =>
      HerdFinanceCategory.values.where((c) => c.isIncome == income);

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<DateTime> _save() async {
    final note = _note.text.trim();
    await writeHerd(
      ref,
      (r) => r.addFinance(
        _category,
        herdNumber(_amount.text)!,
        date: _date,
        note: note.isEmpty ? null : note,
        clientId: _requestId,
      ),
    );
    return _date;
  }

  @override
  Widget build(BuildContext context) => HerdSheet<DateTime>(
    title: 'Gelir / Gider Ekle',
    onSave: _save,
    fields: (save) => [
      PillTabs(
        labels: const ['Gider', 'Gelir'],
        index: _category.isIncome ? 1 : 0,
        onChanged: (i) => setState(() => _category = _options(income: i == 1).first),
      ),
      HerdPills(
        'Kalem',
        options: {for (final c in _options(income: _category.isIncome)) c: c.label},
        value: _category,
        onChanged: (c) => setState(() => _category = c),
      ),
      HerdInput(
        'Tutar',
        _amount,
        unit: 'TL',
        number: true,
        validator: (s) => herdNumber(s) == 0 ? 'Tutar sıfırdan büyük olmalı' : null,
      ),
      HerdDay('Tarih', value: _date, onChanged: (d) => setState(() => _date = d)),
      HerdInput('Not', _note, optional: true, maxLength: 300, onDone: save),
    ],
  );
}
