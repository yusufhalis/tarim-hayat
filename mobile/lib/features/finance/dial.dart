import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../kit/kit.dart';

/// Hesaplayıcıdaki tek bir değer: kaydırıcıyla ayarlanır ya da rakamla yazılır.
///
/// Sınırlar web sitesindekilerle aynıdır; kayıtlı hesap iki yerde de aynı değerlerle açılır.
class Dial extends ChangeNotifier {
  Dial(
    this.label,
    this.unit,
    double start, {
    required this.min,
    required this.max,
    required this.steps,
    this.decimals = 0,
  }) : _value = start,
       text = TextEditingController(text: Fmt.number(start, decimals: decimals));

  final String label;
  final String unit;
  final double min;
  final double max;

  /// Kaydırıcının durak sayısı; yazılan değer duraklara uymak zorunda değildir.
  final int steps;
  final int decimals;
  final TextEditingController text;

  double _value;
  bool _typing = false;

  /// Son kullanılabilir değer.
  double get value => _value;

  double? get _typed => Fmt.parse(text.text)?.toDouble();

  /// Yazılan sayıyla hesap yapılabilir mi?
  bool get ok => switch (_typed) {
    final v? => v >= min && v <= max,
    null => false,
  };

  /// Sınır uyarısı. Sayı yazılırken henüz küçük olması hata sayılmaz, alandan çıkınca söylenir.
  String? get error =>
      ok || (_typing && (_typed ?? 0) <= max) ? null : 'En az ${describe(min)}, en çok ${describe(max)} olabilir';

  /// `1.000.000 TL`, `%2,5`
  String describe(double v) {
    final n = Fmt.number(v, decimals: decimals);
    return unit == '%' ? '%$n' : '$n $unit';
  }

  /// Kaydırıcıdan, kayıtlı hesaptan ya da başka bir hesaptan gelen değer.
  void set(double v) {
    _value = double.parse(v.clamp(min, max).toStringAsFixed(decimals));
    _typing = false;
    text.text = Fmt.number(_value, decimals: decimals);
    notifyListeners();
  }

  /// [text] elle değişti.
  void type() {
    _typing = true;
    if (ok) _value = _typed!;
    notifyListeners();
  }

  /// Alandan çıkıldı: boş bırakıldıysa eski değer döner, yanlış sayı uyarısıyla yerinde kalır.
  void leave() {
    if (ok || text.text.isEmpty) return set(_value);
    _typing = false;
    notifyListeners();
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }
}

/// Kaydırıcılı değerlerden oluşan hesap.
abstract class Calculator {
  List<Dial> get dials;

  /// Değerlerden biri değişince haber verir.
  late final Listenable changes = Listenable.merge(dials);

  /// Yazılan bütün sayılar kullanılabilir mi?
  bool get ok => dials.every((d) => d.ok);

  void dispose() {
    for (final d in dials) {
      d.dispose();
    }
  }
}

/// Bir hesabın bütün değerleri tek kartta.
class DialPanel extends StatelessWidget {
  const DialPanel(this.dials, {super.key, required this.hint});

  final List<Dial> dials;
  final String hint;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Text(hint, style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
        for (final d in dials) DialField(d, last: d == dials.last),
      ],
    ),
  );
}

/// Adı, rakamla yazılabilen değeri ve altında kaydırıcısı.
class DialField extends StatelessWidget {
  const DialField(this.dial, {super.key, this.last = false});

  final Dial dial;
  final bool last;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: dial,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NumberRow(
          dial.label,
          unit: dial.unit,
          text: dial.text,
          decimals: dial.decimals,
          error: dial.error,
          last: last,
          onChanged: dial.type,
          onLeave: dial.leave,
        ),
        // Klavyedeki "ileri" tuşu kaydırıcıya değil, sıradaki sayıya geçsin.
        ExcludeFocus(
          child: Slider(
            value: dial.value,
            min: dial.min,
            max: dial.max,
            divisions: dial.steps,
            padding: const EdgeInsets.symmetric(vertical: 8),
            semanticFormatterCallback: (v) => '${dial.label}: ${dial.describe(v)}',
            onChangeStart: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            onChanged: dial.set,
          ),
        ),
      ],
    ),
  );
}

/// Solda adı, sağda rakamla yazılan değeri olan satır.
class NumberRow extends StatelessWidget {
  const NumberRow(
    this.label, {
    super.key,
    required this.unit,
    required this.text,
    required this.onChanged,
    this.onLeave,
    this.hint,
    this.error,
    this.decimals = 0,
    this.last = true,
  });

  final String label;
  final String unit;
  final TextEditingController text;
  final VoidCallback onChanged;
  final VoidCallback? onLeave;
  final String? hint;
  final String? error;
  final int decimals;

  /// Klavyede "ileri" yerine "bitti" çıkar.
  final bool last;

  /// Alana girince bütün sayı seçilir ki yenisi doğrudan yazılabilsin.
  void _focus(bool focused) {
    if (!focused) return onLeave?.call();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => text.selection = TextSelection(baseOffset: 0, extentOffset: text.text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final name = Text(label, style: tt.body.copyWith(color: c.text, height: 1.3));
    final input = Semantics(
      label: label,
      child: Focus(
        canRequestFocus: false,
        onFocusChange: _focus,
        child: TextField(
          controller: text,
          onChanged: (_) => onChanged(),
          textAlign: TextAlign.end,
          keyboardType: TextInputType.numberWithOptions(decimal: decimals > 0),
          textInputAction: last ? TextInputAction.done : TextInputAction.next,
          inputFormatters: [NumberInput(decimals: decimals)],
          scrollPadding: const EdgeInsets.symmetric(vertical: 40),
          style: tt.title.copyWith(fontSize: 18),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            hintText: hint,
            suffixText: ' $unit',
            suffixStyle: tt.bodySm.copyWith(color: c.textSecondary),
            // Birim, alan boşken de görünsün.
            floatingLabelBehavior: FloatingLabelBehavior.always,
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Büyük yazıda ad ile değer yan yana sığmaz.
        if (MediaQuery.textScalerOf(context).scale(10) > 12) ...[
          name,
          const SizedBox(height: 6),
          input,
        ] else
          Row(
            children: [
              Expanded(child: name),
              const SizedBox(width: 12),
              SizedBox(width: 158, child: input),
            ],
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(error!, style: tt.caption.copyWith(color: c.danger)),
          ),
      ],
    );
  }
}

/// Sayı yazılırken binlik noktalarını koyar. Ondalık ayırıcı virgüldür; telefon klavyesinden
/// gelen nokta da virgül sayılır.
class NumberInput extends TextInputFormatter {
  const NumberInput({this.decimals = 0});

  final int decimals;

  static String _digits(String s) => s.replaceAll(RegExp('[^0-9,]'), '');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) {
    final caret = now.selection.isValid ? now.selection.end : now.text.length;
    final after = now.text.substring(caret);
    var left = now.text.substring(0, caret);
    var right = _digits(after);
    if (caret > 0 && left.substring(0, caret - 1) + after == old.text) {
      // Tek karakter yazıldı.
      left = _digits(left.endsWith('.') ? '${left.substring(0, caret - 1)},' : left);
    } else if (now.text.length < old.text.length && old.text.startsWith(left) && old.text.endsWith(after)) {
      left = _digits(left);
      // Yalnızca binlik noktası silindiyse önündeki rakam da gider; yoksa silme tuşu takılır.
      if (left.isNotEmpty && left + right == _digits(old.text)) left = left.substring(0, left.length - 1);
    } else {
      // Yapıştırılan ya da baştan yazılan sayı.
      final n = Fmt.parse(now.text);
      if (n == null && now.text.isNotEmpty) return old;
      left = n == null ? '' : _digits(Fmt.number(n.abs(), decimals: decimals));
      right = '';
    }

    final [first, ...rest] = (left + right).split(',');
    final whole = first.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (whole.length > 9) return old;
    final part = decimals == 0 || rest.isEmpty ? null : rest.join();
    final text = [
      if (whole.isNotEmpty) Fmt.number(int.parse(whole)) else if (part != null) '0',
      if (part != null) ',${part.length > decimals ? part.substring(0, decimals) : part}',
    ].join();

    // İmleç, sağındaki rakam sayısı değişmeyecek yere konur.
    var at = text.length;
    for (var behind = right.length; behind > 0 && at > 0; at--) {
      if (text[at - 1] != '.') behind--;
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: at),
    );
  }
}
