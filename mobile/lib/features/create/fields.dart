import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../app/listing_form.dart';
import '../../kit/kit.dart';
import 'draft.dart';
import 'number_input.dart';

/// 1. adım: ilan türü, başlık, fiyat ve türe özel alanlar.
///
/// Zorunlular ve fiyat üsttedir; altındaki ayrıntılar atlanabilir.
class InfoStep extends StatelessWidget {
  const InfoStep(this.draft, {super.key, this.kindGiven = false});

  final ListingDraft draft;

  /// Tür önceden belliyse (bir pazardan gelindiyse) seçimi tek satıra iner.
  final bool kindGiven;

  /// İş ilanında fiyatın yerini tutan alanlar.
  static const _salary = {'salary_min', 'salary_max', 'salary_period'};

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) {
      final spec = draft.spec;
      final shown = spec.fields.where(draft.shows);
      final flags = shown.where((f) => f.input == FieldInput.flag);
      final inputs = shown.where((f) => f.input != FieldInput.flag);
      bool salary(ListingField f) => _salary.contains(f.key);
      bool early(ListingField f) => f.required || f.key == 'clinic_name';
      // İşaretlenince çıkan alan (kaç aylık gebe) işaretin altında durur.
      bool follows(ListingField f) => f.when.keys.any((key) => flags.any((o) => o.key == key));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 18,
        children: [
          if (draft.edited == null) _KindPicker(draft, collapsed: kindGiven),
          KeyedSubtree(
            key: ValueKey(draft.kind),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 18,
              children: [
                ..._rows(context, inputs.where(early)),
                LabeledField(
                  'İlan başlığı',
                  child: TextFormField(
                    controller: draft.title,
                    validator: (v) => Validators.first([
                      Validators.required(v, field: 'Başlık'),
                      Validators.minLength(v, 5, field: 'Başlık'),
                      Validators.maxLength(v, 120, field: 'Başlık'),
                    ]),
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration(context, hint: draft.titleHint),
                  ),
                ),
                ..._rows(context, inputs.where(salary)),
                if (spec.price != null) _PriceInput(draft),
                if (spec.fields.isNotEmpty) const _DetailsHeading(),
                ..._rows(context, inputs.where((f) => !early(f) && !salary(f) && !follows(f))),
                if (flags.isNotEmpty) _FlagGroup(draft, flags.toList()),
                ..._rows(context, inputs.where(follows)),
                LabeledField(
                  'Açıklama',
                  child: TextFormField(
                    controller: draft.about,
                    validator: (v) => Validators.maxLength(v, 5000, field: 'Açıklama'),
                    minLines: 4,
                    maxLines: 10,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: _decoration(context, hint: draft.aboutHint),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );

  /// Alanlar alt alta; ekran genişse iki kısa alan yan yana durur.
  List<Widget> _rows(BuildContext context, Iterable<ListingField> fields) {
    final wide = MediaQuery.sizeOf(context).width / (MediaQuery.textScalerOf(context).scale(14) / 14) >= 340;
    bool short(ListingField f) =>
        f.input == FieldInput.number && f.label.length <= 21 ||
        const {'brand', 'model', 'capacity_label'}.contains(f.key);
    Widget input(ListingField f) => _FieldInput(draft, f, key: ValueKey(f.key));
    final left = [...fields];
    final rows = <Widget>[];
    while (left.isNotEmpty) {
      final f = left.removeAt(0);
      final pair = wide && short(f) ? left.where(short).firstOrNull : null;
      left.remove(pair);
      rows.add(
        pair == null
            ? input(f)
            : TileGrid(key: ValueKey('${f.key} ${pair.key}'), columns: 2, children: [input(f), input(pair)]),
      );
    }
    return rows;
  }
}

/// Alanın görünümü; [unit] yazı girilmeden de okunur.
InputDecoration _decoration(BuildContext context, {String? hint, String? unit}) => InputDecoration(
  hintText: hint == null ? null : 'Örn: $hint',
  hintMaxLines: 3,
  errorMaxLines: 3,
  suffixIconConstraints: const BoxConstraints(),
  suffixIcon: unit == null
      ? null
      : Padding(
          padding: const EdgeInsets.only(left: 6, right: 14),
          child: Text(unit, style: context.tt.label.copyWith(color: context.c.textSecondary)),
        ),
);

/// Klavyenin "ileri" tuşu, dokunarak seçilen alanları atlayıp sonraki yazı alanına geçer.
class _SkipFocus extends StatelessWidget {
  const _SkipFocus({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Focus(canRequestFocus: false, skipTraversal: true, descendantsAreTraversable: false, child: child);
}

// ───────────────────────────────────────────────────────────── İlan türü
class _KindPicker extends StatefulWidget {
  const _KindPicker(this.draft, {required this.collapsed});

  final ListingDraft draft;
  final bool collapsed;

  @override
  State<_KindPicker> createState() => _KindPickerState();
}

class _KindPickerState extends State<_KindPicker> {
  late bool _open = !widget.collapsed;

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    return _SkipFocus(
      child: LabeledField(
        'İlan tipi',
        child: AnimatedSize(
          duration: ThMotion.base,
          curve: ThMotion.standard,
          alignment: Alignment.topCenter,
          child: _open
              ? TileGrid(
                  columns: 2,
                  gap: 10,
                  children: [
                    for (final MapEntry(key: kind, value: form) in listingForms.entries)
                      _KindCard(
                        form,
                        selected: kind == draft.kind,
                        onTap: () {
                          if (kind == draft.kind) return;
                          unawaited(HapticFeedback.selectionClick());
                          draft.kind = kind;
                        },
                      ),
                  ],
                )
              : _KindCard(
                  draft.spec,
                  selected: true,
                  onTap: () => setState(() => _open = true),
                  trailing: Text('Değiştir', style: context.tt.label.copyWith(color: context.c.brandText)),
                ),
        ),
      ),
    );
  }
}

class _KindCard extends StatelessWidget {
  const _KindCard(this.form, {required this.selected, required this.onTap, this.trailing});

  final ListingForm form;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: ThMotion.fast,
        decoration: BoxDecoration(
          color: selected ? c.brandSoft : c.surface,
          borderRadius: ThRadius.brMd,
          border: Border.all(color: selected ? c.brandText : c.border, width: selected ? 1.8 : 1),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: ThRadius.brMd,
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: EdgeInsets.symmetric(horizontal: selected ? 11.2 : 12, vertical: 8),
              child: Row(
                children: [
                  Icon(form.icon, size: 25, color: selected ? c.brandText : c.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      form.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.label.copyWith(color: selected ? c.brandText : c.text, height: 1.2),
                    ),
                  ),
                  if (trailing != null) ...[const SizedBox(width: 10), trailing!],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Fiyat
class _PriceInput extends StatelessWidget {
  const _PriceInput(this.draft);

  final ListingDraft draft;

  @override
  Widget build(BuildContext context) {
    final units = draft.units;
    final unit = draft.priceUnit;
    // Yemde fiyat, seçilen satış biriminedir.
    final fixed = draft.kind == ListingKind.feed;
    final labels = [for (final u in units) u == PriceUnit.total ? 'Toplam' : '/ ${u.suffix}'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        LabeledField(
          draft.spec.price!,
          help: 'Boş bırakırsan "Fiyat sorunuz" yazar',
          child: TextFormField(
            controller: draft.price,
            validator: (v) => switch (v!.trim()) {
              '' => null,
              final text => numberError(text) ?? (Fmt.parse(text)! > 999999999 ? 'Fiyat çok yüksek' : null),
            },
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [GroupedNumberFormatter()],
            textInputAction: TextInputAction.next,
            style: context.tt.title.copyWith(color: context.c.textStrong),
            decoration: _decoration(
              context,
              hint: '85.000',
              unit: fixed && unit.suffix != null ? 'TL / ${unit.suffix}' : 'TL',
            ),
          ),
        ),
        if (!fixed && units.length > 1)
          Semantics(
            label: 'Fiyat birimi',
            container: true,
            child: units.length <= 3
                ? PillTabs(labels: labels, index: units.indexOf(unit), onChanged: (i) => draft.priceUnit = units[i])
                : _Pills(
                    children: [
                      for (final (i, u) in units.indexed)
                        ChoicePill(label: labels[i], selected: u == unit, onTap: () => draft.priceUnit = u),
                    ],
                  ),
          ),
        _Pills(
          children: [
            _Toggle('Pazarlık payı var', draft.negotiable, (on) => draft.negotiable = on),
            _Toggle('Acil', draft.urgent, (on) => draft.urgent = on),
          ],
        ),
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── Türe özel alanlar
class _DetailsHeading extends StatelessWidget {
  const _DetailsHeading();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(child: Text('Ayrıntılar', style: context.tt.h3.copyWith(fontSize: 19))),
        Text('isteğe bağlı', style: context.tt.caption.copyWith(color: context.c.textMuted)),
      ],
    ),
  );
}

class _Pills extends StatelessWidget {
  const _Pills({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: children);
}

/// Aç / kapa çipi; simgesi değişse de genişliği değişmez, satırlar oynamaz.
class _Toggle extends StatelessWidget {
  const _Toggle(this.label, this.on, this.onChanged);

  final String label;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => ChoicePill(
    label: label,
    icon: on ? AppIcons.check : AppIcons.add,
    selected: on,
    onTap: () {
      unawaited(HapticFeedback.selectionClick());
      onChanged(!on);
    },
  );
}

/// "Aşıları tam", "Kabinli" gibi işaretler; fiyatı sorulmayan türde "Acil" de buradadır.
class _FlagGroup extends StatelessWidget {
  const _FlagGroup(this.draft, this.flags);

  final ListingDraft draft;
  final List<ListingField> flags;

  @override
  Widget build(BuildContext context) => LabeledField(
    'Varsa işaretle',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        _Pills(
          children: [
            for (final f in flags) _Toggle(f.label, draft.isOn(f), (on) => draft.put(f, on)),
            if (draft.spec.price == null) _Toggle('Acil', draft.urgent, (on) => draft.urgent = on),
          ],
        ),
        for (final f in flags)
          if (f.hint != null && draft.isOn(f))
            Callout(
              title: f.label,
              text: f.hint!,
              action: _SkipFocus(
                child: OutlinedButton(
                  onPressed: () => context.push('/guven-sistemi'),
                  child: const Text('Güven Sistemi'),
                ),
              ),
            ),
      ],
    ),
  );
}

/// Türe özel tek alan, başlığıyla.
class _FieldInput extends StatelessWidget {
  const _FieldInput(this.draft, this.field, {super.key});

  final ListingDraft draft;
  final ListingField field;

  @override
  Widget build(BuildContext context) => LabeledField(
    field.key == 'clinic_name' ? '${field.label} (isteğe bağlı)' : field.label,
    child: switch (field.input) {
      FieldInput.text => _text(
        context,
        capitals: field.key == 'ear_tag_no' ? TextCapitalization.characters : TextCapitalization.sentences,
      ),
      FieldInput.number => _number(context),
      FieldInput.age => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Expanded(child: _number(context)),
          SizedBox(
            width: 150,
            child: PillTabs(
              labels: const ['Yıl', 'Ay'],
              index: draft.ageInMonths ? 1 : 0,
              onChanged: (i) => draft.ageInMonths = i == 1,
            ),
          ),
        ],
      ),
      FieldInput.suggest => _suggest(context),
      FieldInput.choice => _choice(),
      FieldInput.many => _many(context),
      FieldInput.date => _date(),
      FieldInput.province => _SkipFocus(
        child: TapField(
          text: TurkeyProvinces.nameOf(draft.provinceId(field)),
          hint: field.hint!,
          icon: AppIcons.pin,
          onClear: () => draft.put(field, null),
          onTap: () async {
            final picked = await pickPlace(context, title: field.label, districts: false);
            if (picked != null) draft.put(field, picked.provinceId);
          },
        ),
      ),
      FieldInput.flag => const SizedBox.shrink(),
    },
  );

  Widget _text(
    BuildContext context, {
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    TextCapitalization capitals = TextCapitalization.none,
  }) => TextFormField(
    controller: draft.text(field),
    validator: (v) => draft.check(field, v),
    keyboardType: keyboard,
    inputFormatters: formatters,
    textCapitalization: capitals,
    textInputAction: TextInputAction.next,
    decoration: _decoration(context, hint: field.hint, unit: draft.unitOf(field)),
  );

  Widget _number(BuildContext context) => _text(
    context,
    keyboard: TextInputType.numberWithOptions(decimal: field.decimal),
    formatters: field.key.endsWith('_year')
        ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)]
        : const [GroupedNumberFormatter()],
  );

  /// Az seçenek düğme, çok seçenek listedir. Zorunlu olmayan seçim ikinci dokunuşla kalkar.
  Widget _choice() {
    final options = field.options.entries.toList();
    final value = draft.choice(field);
    final clearable = !field.required && field.initial == null;
    if (field.initial != null && options.length <= 3) {
      return PillTabs(
        labels: [for (final o in options) o.value],
        index: options.indexWhere((o) => o.key == value),
        onChanged: (i) => draft.put(field, options[i].key),
      );
    }
    if (options.length <= 5) {
      return _Pills(
        children: [
          for (final o in options)
            ChoicePill(
              label: o.value,
              selected: o.key == value,
              onTap: () {
                unawaited(HapticFeedback.selectionClick());
                draft.put(field, clearable && o.key == value ? null : o.key);
              },
            ),
        ],
      );
    }
    return _SkipFocus(
      child: OptionField<String>(
        title: field.label,
        options: field.options,
        value: value,
        onChanged: (v) => draft.put(field, v),
        clearable: clearable,
        validator: (v) => field.required && v == null ? 'Seçim yap' : null,
      ),
    );
  }

  Widget _many(BuildContext context) {
    final picked = draft.picked(field);
    return FormField<void>(
      // İlk seçim yapılınca uyarı kalksın.
      key: ValueKey(picked.isEmpty),
      validator: (_) => field.required && picked.isEmpty ? 'En az bir seçim yap' : null,
      builder: (state) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          _Pills(
            children: [
              for (final o in field.options.entries)
                _Toggle(
                  o.value,
                  picked.contains(o.key),
                  (on) => draft.put(field, on ? {...picked, o.key} : picked.difference({o.key})),
                ),
            ],
          ),
          if (state.errorText case final error?)
            Text(error, style: context.tt.caption.copyWith(color: context.c.danger)),
        ],
      ),
    );
  }

  Widget _date() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final value = draft.date(field);
    return _SkipFocus(
      child: DateField(
        value: value,
        onChanged: (d) => draft.put(field, d?.toIso8601String().substring(0, 10)),
        // Eski ilandaki geçmiş gün de takvimde seçili durabilsin.
        first: value != null && value.isBefore(today) ? value : today,
        last: today.add(const Duration(days: 730)),
        clearable: true,
      ),
    );
  }

  Widget _suggest(BuildContext context) {
    final value = draft.text(field).text.trim();
    return _SkipFocus(
      child: FormField<void>(
        key: ValueKey(value),
        validator: (_) => draft.check(field, value),
        builder: (state) => TapField(
          text: value.isEmpty ? null : value,
          hint: 'Örn: ${field.hint}',
          errorText: state.errorText,
          onClear: () => draft.write(field, ''),
          onTap: () async {
            final picked = await showAppSheet<String>(
              context,
              (_) => _SuggestSheet(field, value: value, species: draft.species),
            );
            if (picked != null) draft.write(field, picked);
          },
        ),
      ),
    );
  }
}

/// Irk ve marka seçimi: öneriler dokunarak seçilir, listede olmayan ad yazılarak kullanılır.
class _SuggestSheet extends ConsumerStatefulWidget {
  const _SuggestSheet(this.field, {required this.value, required this.species});

  final ListingField field;
  final String value;
  final String species;

  @override
  ConsumerState<_SuggestSheet> createState() => _SuggestSheetState();
}

class _SuggestSheetState extends ConsumerState<_SuggestSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _pick(String value) => Navigator.of(context).pop(value);

  @override
  Widget build(BuildContext context) {
    final brand = widget.field.key == 'brand';
    final options = brand
        ? ref.watch(machineryBrandsProvider)
        : ref
              .watch(breedsProvider)
              .whenData(
                (all) => [
                  for (final b in all)
                    if (b.species == widget.species) b.name,
                ],
              );
    final typed = _text.text.trim();
    final q = typed.trNormalized;
    final known = options.value?.any((o) => o.trNormalized == q) ?? false;
    return AppSheet(
      title: widget.field.label,
      scroll: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.62,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SearchField(
              controller: _text,
              hint: '${widget.field.label} ara ya da yaz',
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => typed.isEmpty ? null : _pick(typed),
            ),
            const SizedBox(height: 6),
            if (typed.isNotEmpty && !known)
              OptionRow('"$typed" olarak kullan', icon: AppIcons.edit, onTap: () => _pick(typed)),
            Expanded(
              child: AsyncBody(
                options,
                compact: true,
                onRetry: () => ref.invalidate(brand ? machineryBrandsProvider : breedsProvider),
                builder: (all) {
                  final found = [
                    for (final o in all)
                      if (q.isEmpty || o.trNormalized.contains(q)) o,
                  ];
                  return ListView.builder(
                    itemCount: found.length,
                    itemBuilder: (context, i) =>
                        OptionRow(found[i], selected: found[i] == widget.value, onTap: () => _pick(found[i])),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
