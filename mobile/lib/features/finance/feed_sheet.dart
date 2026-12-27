import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'dial.dart';
import 'feed_mix.dart';

/// Her yem türünün ilanlardaki en uygun kilogram fiyatı.
final _feedPrices = FutureProvider.autoDispose((ref) => ref.watch(listingRepositoryProvider).feedPrices(limit: 12));

/// Karışıma yem ekler ya da [at] sırasındaki yemi düzeltir.
Future<void> editFeed(BuildContext context, FeedMix mix, {int? at}) =>
    showAppSheet<void>(context, (_) => _FeedSheet(mix, at));

class _FeedSheet extends ConsumerStatefulWidget {
  const _FeedSheet(this.mix, this.at);

  final FeedMix mix;
  final int? at;

  @override
  ConsumerState<_FeedSheet> createState() => _FeedSheetState();
}

class _FeedSheetState extends ConsumerState<_FeedSheet> {
  final _form = GlobalKey<FormState>();
  final _kgFocus = FocusNode();
  late final RationFeed? _feed = widget.at == null ? null : widget.mix.feeds[widget.at!];

  /// Hazır yem adları; düzeltilen yemin adı başa gelir ki seçili olduğu görünsün.
  late final _names = [
    for (final MapEntry(:key, :value) in ListingLabels.feedType.entries)
      if (!const {'seed', 'fertilizer', 'other'}.contains(key)) value,
  ]..sort((a, b) => (b == _feed?.name ? 1 : 0) - (a == _feed?.name ? 1 : 0));

  late final _name = TextEditingController(text: _feed?.name);
  late final _kg = _number(_feed?.kg);
  late final _price = _number(_feed?.price);
  late final _protein = _number(_feed?.protein);

  static TextEditingController _number(double? v) =>
      TextEditingController(text: v == null ? null : Fmt.number(v, decimals: 3));

  @override
  void dispose() {
    _kgFocus.dispose();
    for (final t in [_name, _kg, _price, _protein]) {
      t.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!checkForm(_form)) return;
    final name = _name.text.trim();
    // Adsız yem sırasıyla anılır; aradan yem silindiyse sıradaki boş numarayı alır.
    final feeds = widget.mix.feeds;
    var n = (widget.at ?? feeds.length) + 1;
    while (feeds.indexed.any((f) => f.$1 != widget.at && f.$2.name == '$n. yem')) {
      n++;
    }
    widget.mix.put((
      name: name.isEmpty ? '$n. yem' : name,
      kg: Fmt.parse(_kg.text)!.toDouble(),
      price: Fmt.parse(_price.text)!.toDouble(),
      protein: Fmt.parse(_protein.text)?.toDouble(),
    ), at: widget.at);
    Navigator.of(context).pop();
  }

  Widget _numberField(
    String label,
    TextEditingController text, {
    required String hint,
    required String unit,
    required String help,
    required double max,
    required String tooBig,
    bool required = true,
    bool positive = false,
    bool last = false,
    FocusNode? focus,
  }) => LabeledField(
    label,
    help: help,
    child: TextFormField(
      controller: text,
      focusNode: focus,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: last ? TextInputAction.done : TextInputAction.next,
      inputFormatters: const [NumberInput(decimals: 3)],
      onChanged: (_) => setState(() {}),
      onFieldSubmitted: last ? (_) => _submit() : null,
      decoration: InputDecoration(
        hintText: hint,
        suffixText: unit,
        // Birim, alan boşken de görünsün.
        floatingLabelBehavior: FloatingLabelBehavior.always,
      ),
      validator: (v) => switch (Fmt.parse(v)) {
        null => required ? 'Bu alanı doldur' : null,
        final n when n > max => tooBig,
        0 when positive => 'Sıfırdan büyük bir miktar yaz',
        _ => null,
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final typed = _name.text.trNormalized;
    final chosen = _names.any((n) => n.trNormalized == typed);
    final names = [
      for (final n in _names)
        if (chosen || n.trNormalized.contains(typed)) n,
    ];
    final offer = ref.watch(_feedPrices).value?.where((p) => p.feedType.trNormalized == typed).firstOrNull;
    final best = offer == null ? null : Fmt.number(offer.pricePerKg, decimals: 2);
    return AppSheet(
      title: _feed == null ? 'Yem ekle' : 'Yemi düzelt',
      actions: [
        if (widget.at case final at?)
          OutlinedButton(
            onPressed: () {
              Navigator.of(context).pop();
              widget.mix.remove(at);
            },
            child: Text('Kaldır', style: TextStyle(color: context.c.danger)),
          ),
        FilledButton(onPressed: _submit, child: Text(_feed == null ? 'Karışıma Ekle' : 'Tamam')),
      ],
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledField(
              'Yem',
              child: TextField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                // Sunucu bir hesaba 4 KB yer ayırır.
                inputFormatters: [LengthLimitingTextInputFormatter(60)],
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(hintText: 'Yemi seç ya da adını yaz'),
              ),
            ),
            if (names.isNotEmpty) ...[
              const SizedBox(height: 8),
              PillRow(
                padding: EdgeInsets.zero,
                children: [
                  for (final n in names)
                    ChoicePill(
                      label: n,
                      selected: n.trNormalized == typed,
                      onTap: () {
                        setState(() => _name.text = n);
                        _kgFocus.requestFocus();
                      },
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Expanded(
                  child: _numberField(
                    'Günlük miktar',
                    _kg,
                    hint: '5',
                    unit: 'kg',
                    help: 'Bir hayvana günde verdiğin',
                    max: 100,
                    tooBig: 'En çok 100 kg olabilir',
                    positive: true,
                    focus: _kgFocus,
                  ),
                ),
                Expanded(
                  child: _numberField(
                    'Kilo fiyatı',
                    _price,
                    hint: '8,50',
                    unit: 'TL',
                    help: 'Kendi aldığın fiyat',
                    max: 1000,
                    tooBig: 'Tonun değil, kilonun fiyatını yaz',
                  ),
                ),
              ],
            ),
            if (best != null && best != _price.text)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => setState(() => _price.text = best),
                  icon: const Icon(AppIcons.tag, size: 17),
                  label: Text('Uygulamadaki en uygun: $best TL/kg'),
                ),
              ),
            const SizedBox(height: 16),
            _numberField(
              'Ham protein (isteğe bağlı)',
              _protein,
              hint: '17',
              unit: '%',
              help: 'Yem çuvalının etiketinde yazar; bilmiyorsan boş bırak.',
              max: 100,
              tooBig: 'En çok 100 olabilir',
              required: false,
              last: true,
            ),
          ],
        ),
      ),
    );
  }
}
