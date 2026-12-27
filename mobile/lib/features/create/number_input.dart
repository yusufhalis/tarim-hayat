import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:flutter/services.dart';

/// Yazarken binlikleri noktayla ayırır (125000 → 125.000).
///
/// Elle konan nokta ve virgüle dokunmaz: "85.000" binlik, "24.5" ile "24,5" ondalık okunur (bkz. [Fmt.parse]).
class GroupedNumberFormatter extends TextInputFormatter {
  const GroupedNumberFormatter();

  static final _number = RegExp(r'^([\d.]*)(,\d*)?$');
  static final _grouped = RegExp(r'^(\d*|\d{1,3}(\.\d{3})+)$');

  static int _dots(String text) => '.'.allMatches(text).length;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue value) {
    final parts = _number.firstMatch(value.text);
    final before = old.text.split(',').first;
    // Rakam dışında bir şey yazıldıysa ya da noktayı kullanıcı koyduysa yazdığı gibi kalır.
    if (parts == null || !_grouped.hasMatch(before) || _dots(parts[1]!) > _dots(before)) return value;

    var digits = parts[1]!.replaceAll('.', '');
    final cursor = value.selection.end < 0 ? value.text.length : value.selection.end;
    if (_dots(parts[1]!) < _dots(before) && digits == before.replaceAll('.', '')) {
      // Ayırıcı silindi: solundaki rakam da silinmezse nokta geri gelir, silme tuşu yerinde sayar.
      final left = math.min(digits.length, cursor - _dots(value.text.substring(0, cursor)));
      if (left > 0) digits = digits.replaceRange(left - 1, left, '');
    }
    digits = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');

    final text = '${digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.')}${parts[2] ?? ''}';
    // Ayırıcılar sağdan sayılır; imlecin sağında kalanlar yer değiştirmez.
    final offset = math.max(0, text.length - (value.text.length - cursor));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
