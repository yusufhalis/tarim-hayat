import 'dart:async';
import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'animals.dart';
import 'fields.dart';

/// Yeni hayvan ya da ([id] verilirse) düzenleme sayfası.
class HerdAnimalFormScreen extends ConsumerWidget {
  const HerdAnimalFormScreen({super.key, this.id});

  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = this.id;
    final title = id == null ? 'Hayvan Ekle' : 'Hayvanı Düzenle';
    if (!ref.watch(isSignedInProvider)) {
      return AppPage(
        title: title,
        children: const [SignInPanel(title: 'Sürü defterin seni bekliyor', text: 'Hayvan kaydetmek için giriş yap.')],
      );
    }
    if (id == null) return const _AnimalForm();
    final detail = ref.watch(herdAnimalProvider(id));
    if (detail.value case final loaded?) return _AnimalForm(detail: loaded);
    return AppPage(
      title: title,
      children: [
        AsyncBody(
          detail,
          onRetry: () => ref.invalidate(herdAnimalProvider(id)),
          builder: (_) => const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// Doğum bilgisinin yazılış biçimi.
enum _BirthBy {
  years('Yaş', 'yaş'),
  months('Ay', 'ay'),
  date('Doğum tarihi', '');

  const _BirthBy(this.label, this.unit);

  final String label;
  final String unit;
}

/// Anne ya da baba: sürüden seçilirse kayda bağlanır, elle yazılırsa yalnızca adı saklanır.
typedef _Parent = ({String? id, String name});

class _AnimalForm extends ConsumerStatefulWidget {
  const _AnimalForm({this.detail});

  /// Düzenlenen hayvan; boşsa yeni kayıt.
  final HerdAnimalDetail? detail;

  @override
  ConsumerState<_AnimalForm> createState() => _AnimalFormState();
}

class _AnimalFormState extends ConsumerState<_AnimalForm> {
  static const _maleGroups = [HerdGroup.fattening, HerdGroup.calf, HerdGroup.other];
  static const _maleStatuses = [HerdStatus.healthy, HerdStatus.treatment];

  final _form = GlobalKey<FormState>();

  /// Yanıtı yolda kaybolan kayıt yeniden gönderilirse ikinci hayvan eklenmez.
  final _requestId = const Uuid().v4();
  late final HerdAnimal? _old = widget.detail?.animal;
  late final _tag = TextEditingController(text: _TagFormatter.group(_old?.earTag.substring(2) ?? ''));
  late final _name = TextEditingController(text: _old?.name);
  late final _age = TextEditingController(text: _oldAge?.text);
  late final _milk = TextEditingController(text: _numberText(_old?.dailyMilk));
  late final _weight = TextEditingController(text: _numberText(_old?.weightKg));
  late final _notes = TextEditingController(text: _old?.notes);
  final _vaccine = TextEditingController();
  late _BirthBy _birthBy = _oldAge?.by ?? (_old?.birthDate == null ? _BirthBy.years : _BirthBy.date);
  late DateTime? _born = _oldAge == null ? _old?.birthDate : null;
  DateTime? _vaccineDate;
  late String _species = _old?.species ?? 'cattle';
  late String? _breed = _old?.breed;
  late bool _female = _old?.isFemale ?? true;
  late HerdGroup _group = _old?.group ?? HerdGroup.milking;
  late HerdStatus _status = _old?.status ?? HerdStatus.healthy;
  late DateTime? _expected = _old?.expectedBirth;
  late _Parent _mother = _parentOf('mother');
  late _Parent _father = _parentOf('father');
  late bool _more = _old != null;
  late final List<Object?> _start = _values;
  bool _busy = false;
  String? _error;

  static String _numberText(double? v) => v == null || v == 0 ? '' : Fmt.number(v, decimals: 1);

  /// Yaklaşık doğum günü olan kayıtta yaş, yazıldığı birimle gösterilir (`4 yaş`, `8 ay`).
  late final ({_BirthBy by, String text})? _oldAge = switch (_old) {
    HerdAnimal(birthDate: _?, birthApproximate: true) => switch (_old.ageLabel(DateTime.now()).split(' ')) {
      [final text, 'ay'] => (by: _BirthBy.months, text: text),
      [final text, _] => (by: _BirthBy.years, text: text),
      _ => null,
    },
    _ => null,
  };

  _Parent _parentOf(String key) {
    final parent = widget.detail?.pedigree[key];
    return (id: parent?.id, name: parent?.name ?? '');
  }

  /// Doğum bilgisi; kayıttakiyle aynıysa sunucuya gönderilmez.
  List<Object?> get _birthValues => [_birthBy, if (_birthBy == _BirthBy.date) _born else _age.text.trim()];

  late final List<Object?> _startBirth = _birthValues;

  /// Formda yazılı olanlar; çıkarken değişip değişmediği buna bakılarak anlaşılır.
  List<Object?> get _values => [
    for (final t in [_tag, _name, _milk, _weight, _notes, _vaccine]) t.text.trim(),
    ..._birthValues,
    _vaccineDate,
    _species,
    _breed,
    _female,
    _group,
    _status,
    _expected,
    _mother,
    _father,
  ];

  static bool _same(List<Object?> a, List<Object?> b) =>
      [for (final (i, v) in a.indexed) v == b[i]].every((same) => same);

  @override
  void initState() {
    super.initState();
    // Değiştirilmeden önceki hâl, ilk dokunuştan önce saklanır.
    _start;
    _startBirth;
    if (ref.read(breedsProvider).hasError) ref.invalidate(breedsProvider);
  }

  @override
  void dispose() {
    for (final t in [_tag, _name, _age, _milk, _weight, _notes, _vaccine]) {
      t.dispose();
    }
    super.dispose();
  }

  /// Doğumu yazılmamış eski kayıt boş bırakılabilir.
  bool get _birthRequired => _old == null || _old.birthDate != null;

  void _setGender(bool female) => setState(() {
    _female = female;
    if (female) return;
    // Erkek hayvanda süt, gebelik ve dişi grupları olmaz.
    if (!_maleGroups.contains(_group)) _group = HerdGroup.fattening;
    if (!_maleStatuses.contains(_status)) _status = HerdStatus.healthy;
  });

  /// Sağlıklı işaretlenen hayvan gebe değildir; gebe inek kuruda ya da tedavide de olabilir.
  bool get _mayCalve => _female && _status != HerdStatus.healthy;

  /// Yazılan yaşın ay karşılığı.
  int? get _ageMonths {
    final value = herdNumber(_age.text);
    return value == null ? null : (value * (_birthBy == _BirthBy.months ? 1 : 12)).round();
  }

  ({DateTime date, bool approximate})? get _birth {
    if (_birthBy == _BirthBy.date) return _born == null ? null : (date: _born!, approximate: false);
    final months = _ageMonths;
    final now = DateTime.now();
    return months == null ? null : (date: DateTime(now.year, now.month - months, now.day), approximate: true);
  }

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_busy || !checkForm(_form)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final birth = _same(_birthValues, _startBirth) ? null : _birth;
    try {
      final saved = await writeHerd(
        ref,
        (r) => r.saveAnimal({
          if (_old == null) 'client_id': _requestId else 'id': _old.id,
          'ear_tag': Validators.normalizeEarTag(_tag.text),
          'name': _name.text.trim(),
          'species': _species,
          'breed': _breed,
          'gender': _female ? 'female' : 'male',
          if (birth != null) ...{'birth_date': dateOnly(birth.date), 'birth_approximate': birth.approximate},
          'group': _group.dbValue,
          'status': _status.dbValue,
          'daily_milk_liters': _female ? herdNumber(_milk.text) : null,
          'expected_birth': _mayCalve ? dateOnly(_expected) : null,
          'weight_kg': herdNumber(_weight.text),
          for (final (key, parent) in [('mother', _mother), ('father', _father)]) ...{
            '${key}_id': parent.id,
            '${key}_name': parent.id == null ? parent.name.trim() : null,
          },
          'notes': _notes.text.trim(),
          if (_vaccine.text.trim().isNotEmpty)
            'last_vaccine': {'title': _vaccine.text.trim(), 'date': dateOnly(_vaccineDate)},
        }),
      );
      if (!mounted) return;
      if (_old == null) {
        showToast(context, '${saved.displayName} sürü defterine eklendi.');
        context.pushReplacement(animalPath(saved.id));
      } else {
        showToast(context, '${saved.displayName} güncellendi.');
        context.pop();
      }
    } on Object catch (e, st) {
      if (e is! AppFailure) FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st));
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = AppFailure.from(e).message;
      });
    }
  }

  Future<void> _leave() async {
    if (_busy) return;
    final sure = await confirmSheet(
      context,
      title: 'Kaydetmeden çıkılsın mı?',
      text: 'Yazdıkların deftere geçmez.',
      action: 'Kaydetmeden Çık',
      danger: true,
    );
    if (sure && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final breeds = [
      for (final b in ref.watch(breedsProvider).value ?? const <Breed>[])
        if (b.species == _species) b.name,
    ];
    return PopScope(
      canPop: !_busy && _same(_values, _start),
      onPopInvokedWithResult: (popped, _) {
        if (!popped) unawaited(_leave());
      },
      child: Form(
        key: _form,
        // Çıkış sorusunun gerekip gerekmediği yazdıkça yenilenir.
        onChanged: () => setState(() {}),
        child: AppPage(
          title: _old == null ? 'Hayvan Ekle' : 'Hayvanı Düzenle',
          spacing: 14,
          bottom: BottomActions(
            above: _error == null
                ? null
                : Callout(title: 'Kaydedilemedi', text: _error!, icon: AppIcons.warning, tone: Tone.danger),
            children: [
              Expanded(
                child: FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Bekle…' : 'Kaydet')),
              ),
            ],
          ),
          children: [
            _section([
              LabeledField(
                'Küpe No',
                child: TextFormField(
                  controller: _tag,
                  autofocus: _old == null,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [_TagFormatter()],
                  style: context.tt.title.copyWith(letterSpacing: 0.6),
                  decoration: InputDecoration(
                    hintText: '25 0001 4610',
                    prefixIcon: Padding(
                      padding: const EdgeInsets.only(left: 16, right: 8),
                      child: Text('TR', style: context.tt.title.copyWith(color: context.c.textMuted)),
                    ),
                    prefixIconConstraints: const BoxConstraints(),
                  ),
                  validator: (v) => (v ?? '').isEmpty ? 'Bu alanı doldur' : Validators.earTag(v),
                ),
              ),
              HerdInput(
                'İsim',
                _name,
                hint: 'Örneğin: Sarıkız',
                optional: true,
                maxLength: 60,
                capitals: TextCapitalization.words,
              ),
              LabeledField(
                'Cinsiyet',
                child: PillTabs(
                  labels: const ['Dişi', 'Erkek'],
                  index: _female ? 0 : 1,
                  onChanged: (i) => _setGender(i == 0),
                ),
              ),
              _birthField(now),
            ]),
            _section([
              HerdPills(
                'Tür',
                options: ListingLabels.species,
                value: _species,
                onChanged: (s) => setState(() {
                  _species = s;
                  _breed = null;
                }),
              ),
              LabeledField(
                'Irk',
                child: OptionField<String>(
                  title: 'Irk',
                  hint: 'Belirtilmedi',
                  // Listeden kaldırılmış bir ırk da kayıtta kalabilir.
                  options: {
                    for (final b in {...breeds, ?_breed}) b: b,
                  },
                  value: _breed,
                  clearable: true,
                  onChanged: (b) => setState(() => _breed = b),
                ),
              ),
              HerdPills(
                'Grup',
                options: {for (final g in _female ? HerdGroup.values : _maleGroups) g: g.label},
                value: _group,
                onChanged: (g) => setState(() => _group = g),
              ),
              HerdPills(
                'Durum',
                options: {for (final s in _female ? HerdStatus.values : _maleStatuses) s: s.label},
                value: _status,
                onChanged: (s) => setState(() => _status = s),
              ),
              if (_mayCalve)
                LabeledField(
                  'Beklenen doğum (isteğe bağlı)',
                  child: DateField(
                    value: _expected,
                    first: DateTime(now.year, now.month - 1, now.day),
                    last: DateTime(now.year, now.month + 12, now.day),
                    clearable: true,
                    onChanged: (d) => setState(() => _expected = d),
                  ),
                ),
            ]),
            _section([
              if (_female) HerdInput('Günlük süt', _milk, unit: 'litre', number: true, optional: true),
              HerdInput('Ağırlık', _weight, unit: 'kg', number: true, optional: true),
              if (_old == null) ...[
                HerdInput('Son aşı', _vaccine, hint: 'Şap', optional: true),
                if (_vaccine.text.trim().isNotEmpty)
                  LabeledField(
                    'Aşı tarihi',
                    child: DateField(
                      value: _vaccineDate,
                      first: DateTime(now.year - 10),
                      last: now,
                      validator: (d) => d == null ? 'Bir tarih seç' : null,
                      onChanged: (d) => setState(() => _vaccineDate = d),
                    ),
                  ),
              ],
            ]),
            if (_more)
              _section([
                _parentField('Anne', _mother, female: true, onChanged: (p) => _mother = p),
                _parentField('Baba', _father, female: false, onChanged: (p) => _father = p),
                HerdInput('Not', _notes, lines: 3, optional: true, maxLength: 1000),
              ])
            else
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _more = true),
                  icon: const Icon(AppIcons.add, size: 16),
                  label: const Text('Anne, baba ve not ekle'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _section(List<Widget> fields) => Panel(
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 18, children: fields),
  );

  Widget _birthField(DateTime now) => LabeledField(
    'Doğum tarihi ya da yaş',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        PillTabs(
          labels: [for (final by in _BirthBy.values) by.label],
          index: _birthBy.index,
          onChanged: (i) => setState(() => _birthBy = _BirthBy.values[i]),
        ),
        if (_birthBy == _BirthBy.date)
          DateField(
            value: _born,
            first: DateTime(now.year - 59),
            last: now,
            validator: (d) => d == null && _birthRequired ? 'Bir tarih seç' : null,
            onChanged: (d) => setState(() => _born = d),
          )
        else
          TextFormField(
            controller: _age,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
              LengthLimitingTextInputFormatter(5),
            ],
            decoration: unitDecoration(context, unit: _birthBy.unit, hint: _birthBy == _BirthBy.years ? '3' : '8'),
            validator: (v) {
              if ((v ?? '').trim().isEmpty) return _birthRequired ? 'Bu alanı doldur' : null;
              final months = _ageMonths;
              return months == null || months > 720 ? 'Örneğin 3 yaş ya da 8 ay' : null;
            },
          ),
      ],
    ),
  );

  Widget _parentField(String label, _Parent value, {required bool female, required ValueChanged<_Parent> onChanged}) =>
      LabeledField(
        '$label (isteğe bağlı)',
        child: TapField(
          text: value.name.isEmpty ? null : value.name,
          hint: 'Sürüden seç ya da adını yaz',
          icon: female ? AppIcons.female : AppIcons.male,
          trailing: AppIcons.right,
          onClear: () => setState(() => onChanged((id: null, name: ''))),
          onTap: () async {
            final picked = await pickAnimal(
              context,
              title: label,
              subtitle: 'Sürüden seç ya da adını yaz',
              female: female,
              exclude: _old?.id,
              free: true,
            );
            if (picked == null || !mounted) return;
            setState(() => onChanged((id: picked.animal?.id, name: picked.name)));
          },
        ),
      );
}

/// Küpe numarasını yazarken okunur kümelere böler: `2500014610` → `25 0001 4610`.
/// Yapıştırılan `TR25 0001 4610` da kabul edilir.
class _TagFormatter extends TextInputFormatter {
  static const _breaks = [2, 6, 10];

  static String group(String digits) =>
      [for (final (i, d) in digits.split('').indexed) _breaks.contains(i) ? ' $d' : d].join();

  static String _digits(String text) => text.replaceAll(RegExp(r'\D'), '');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = _digits(newValue.text);
    final caret = _digits(newValue.text.substring(0, math.max(0, newValue.selection.extentOffset))).length;
    final text = group(digits);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: caret + _breaks.where((b) => b < caret).length),
    );
  }
}
