import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';

/// Sürü defterinde değişiklik yapar; bütün sürü ekranları kendiliğinden tazelenir.
Future<T> writeHerd<T>(WidgetRef ref, Future<T> Function(HerdRepository repo) action) =>
    ref.read(herdRevisionProvider.notifier).run(action);

/// `24,5` ve `1.050` gibi yazılan sayı; okunamazsa null.
double? herdNumber(String text) => Fmt.parse(text)?.toDouble();

/// Bugün, saati olmadan.
DateTime herdToday() => DateUtils.dateOnly(DateTime.now());

/// Alanın sonundaki birim (`litre`, `TL`). `suffixText`'ten farkı: alan boşken de görünür.
InputDecoration unitDecoration(BuildContext context, {String? unit, String? hint}) => InputDecoration(
  hintText: hint,
  suffixIcon: unit == null
      ? null
      : Padding(
          padding: const EdgeInsets.only(left: 8, right: 16),
          child: Text(unit, style: context.tt.body.copyWith(color: context.c.textMuted)),
        ),
  suffixIconConstraints: const BoxConstraints(),
);

/// Başlıklı yazı alanı. [number] açıkken yalnızca sayı yazılır.
class HerdInput extends StatelessWidget {
  const HerdInput(
    this.label,
    this.controller, {
    super.key,
    this.hint,
    this.unit,
    this.help,
    this.number = false,
    this.optional = false,
    this.autofocus = false,
    this.lines = 1,
    this.maxLength = 120,
    this.capitals = TextCapitalization.sentences,
    this.onDone,
    this.validator,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? unit;
  final String? help;
  final bool number;
  final bool optional;
  final bool autofocus;
  final int lines;

  /// Sunucunun kabul ettiği uzunluk.
  final int maxLength;
  final TextCapitalization capitals;

  /// Klavyenin "bitti" tuşu; verilmezse sıradaki alana geçilir.
  final VoidCallback? onDone;

  /// Boş olmayan değer için ek denetim.
  final String? Function(String value)? validator;

  @override
  Widget build(BuildContext context) => LabeledField(
    optional ? '$label (isteğe bağlı)' : label,
    help: help,
    child: TextFormField(
      // Türe göre araya giren alanlar birbirinin yazısını ve imlecini devralmasın.
      key: ObjectKey(controller),
      controller: controller,
      autofocus: autofocus,
      minLines: lines > 1 ? lines : null,
      maxLines: lines > 1 ? lines + 3 : 1,
      keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : null,
      textCapitalization: number ? TextCapitalization.none : capitals,
      textInputAction: lines > 1 ? null : (onDone == null ? TextInputAction.next : TextInputAction.done),
      inputFormatters: [
        if (number) FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
        LengthLimitingTextInputFormatter(number ? 16 : maxLength),
      ],
      decoration: unitDecoration(context, unit: unit, hint: hint),
      onFieldSubmitted: onDone == null ? null : (_) => onDone!(),
      validator: (v) {
        final s = (v ?? '').trim();
        if (s.isEmpty) return optional ? null : 'Bu alanı doldur';
        if (number && herdNumber(s) == null) return 'Geçerli bir sayı yaz';
        return validator?.call(s);
      },
    ),
  );
}

/// Az seçenekli alan: seçeneklerin hepsi görünür, tek dokunuşla seçilir.
class HerdPills<T> extends StatelessWidget {
  const HerdPills(
    this.label, {
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.help,
  });

  final String label;
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;
  final String? help;

  @override
  Widget build(BuildContext context) => LabeledField(
    label,
    help: help,
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final MapEntry(:key, value: text) in options.entries)
          ChoicePill(
            label: text,
            selected: key == value,
            onTap: () {
              if (key == value) return;
              unawaited(HapticFeedback.selectionClick());
              onChanged(key);
            },
          ),
      ],
    ),
  );
}

/// Yapılmış bir işin günü: çoğu kez bugün ya da dündür, başka gün takvimden seçilir.
class HerdDay extends StatelessWidget {
  const HerdDay(this.label, {super.key, required this.value, required this.onChanged, this.first});

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  /// Seçilebilecek ilk gün; verilmezse on yıl öncesi.
  final DateTime? first;

  @override
  Widget build(BuildContext context) {
    final today = herdToday();
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final other = value != today && value != yesterday;
    return LabeledField(
      label,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoicePill(label: 'Bugün', selected: value == today, onTap: () => onChanged(today)),
          ChoicePill(label: 'Dün', selected: value == yesterday, onTap: () => onChanged(yesterday)),
          ChoicePill(
            label: other ? Fmt.dateLong(value) : 'Başka gün',
            icon: AppIcons.calendar,
            selected: other,
            onTap: () async {
              final picked = await pickDate(
                context,
                initial: value,
                first: first ?? DateTime(today.year - 10),
                last: today,
              );
              if (picked != null) onChanged(picked);
            },
          ),
        ],
      ),
    );
  }
}

/// Kayıt sunucuya yazılana kadar açık kalan alt sayfa: hata olursa yazılanlar kaybolmaz,
/// nedeni sayfada görünür. Başarılı olunca [onSave] sonucuyla kapanır.
class HerdSheet<T> extends StatefulWidget {
  const HerdSheet({
    super.key,
    required this.title,
    required this.onSave,
    required this.fields,
    this.subtitle,
    this.submit = 'Kaydet',
  });

  final String title;
  final String? subtitle;
  final String submit;
  final Future<T> Function() onSave;

  /// `save`, klavyenin "bitti" tuşuyla da kaydedilebilsin diye verilir.
  final List<Widget> Function(VoidCallback save) fields;

  @override
  State<HerdSheet<T>> createState() => _HerdSheetState<T>();
}

class _HerdSheetState<T> extends State<HerdSheet<T>> {
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    if (_busy || !checkForm(_form)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.onSave();
      if (mounted) Navigator.of(context).pop(result);
    } on Object catch (e, st) {
      if (e is! AppFailure) FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st));
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = AppFailure.from(e).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Kayıt sürerken sayfa yanlışlıkla kapanmasın; sonuç görünmeden kaybolurdu.
    canPop: !_busy,
    child: AppSheet(
      title: widget.title,
      subtitle: widget.subtitle,
      actions: [FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Bekle…' : widget.submit))],
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: 16,
              children: widget.fields(_save),
            ),
            if (_error != null) SheetError(_error!, title: 'Kaydedilemedi'),
          ],
        ),
      ),
    ),
  );
}
