import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart' as xls;
import 'package:file_selector/file_selector.dart';

/// Kullanıcının seçtiği tablo: başlık satırı ve veri satırları.
class SheetData {
  const SheetData(this.name, this.header, this.rows);

  final String name;
  final List<String> header;
  final List<List<String>> rows;

  /// En az bir hücresi boş olan satır sayısı.
  int get missing => rows.where((r) => r.any((v) => v.isEmpty)).length;
}

/// Excel veya CSV dosyası seçtirir; vazgeçilirse null döner.
Future<SheetData?> pickSheet() async {
  final file = await openFile(acceptedTypeGroups: const [XTypeGroup(label: 'Excel veya CSV', extensions: ['xlsx', 'csv'])]);
  return file == null ? null : parseSheet(file.name, await file.readAsBytes());
}

SheetData parseSheet(String name, Uint8List bytes) {
  final List<List<String>> table;
  if (name.toLowerCase().endsWith('.csv')) {
    // Türkçe Excel CSV'yi ";" ile ayırır; ayırıcı paket tarafından algılanır.
    final text = utf8.decode(bytes, allowMalformed: true);
    table = [
      for (final row in csv.decode(text)) [for (final v in row) '$v'.trim()],
    ];
  } else {
    final book = xls.Excel.decodeBytes(bytes);
    table = [
      for (final row in book.tables.values.first.rows) [for (final cell in row) (cell?.value?.toString() ?? '').trim()],
    ];
  }
  final filled = table.where((r) => r.any((v) => v.isNotEmpty)).toList();
  if (filled.isEmpty) {
    throw const FormatException('Boş dosya');
  }
  final header = filled.first;
  return SheetData(name, header, [
    for (final r in filled.skip(1)) [for (var i = 0; i < header.length; i++) i < r.length ? r[i] : ''],
  ]);
}
