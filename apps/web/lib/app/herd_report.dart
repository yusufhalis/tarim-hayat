import 'dart:typed_data';

import 'package:excel/excel.dart' as xls;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/data.dart';

const herdColumns = <String>['Küpe No', 'İsim', 'Irk', 'Cinsiyet', 'Yaş', 'Grup', 'Süt (lt)', 'Son aşı', 'Durum'];

List<String> herdRow(HerdAnimal a) => [a.tag, a.name, a.breed, a.gender, a.age, a.group, a.milk == 0 ? '-' : a.milk.toStringAsFixed(1).replaceAll('.', ','), a.lastVaccine, a.status];

/// Tarayıcıda dosya indirmesi başlatır.
Future<void> downloadBytes(String name, String mime, Uint8List bytes) => XFile.fromData(bytes, name: name, mimeType: mime).saveTo(name);

const xlsxMime = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// Sürü listesini Excel (.xlsx) dosyasına çevirir.
Uint8List buildHerdXlsx(List<HerdAnimal> animals) {
  final book = xls.Excel.createExcel();
  const name = 'Sürü';
  book.rename(book.getDefaultSheet()!, name);
  final sheet = book[name];
  sheet.appendRow([for (final h in herdColumns) xls.TextCellValue(h)]);
  for (final a in animals) {
    sheet.appendRow([
      for (final (i, v) in herdRow(a).indexed) i == 6 && a.milk > 0 ? xls.DoubleCellValue(a.milk) : xls.TextCellValue(v),
    ]);
  }
  return Uint8List.fromList(book.encode()!);
}

/// Çiftlik raporunu PDF olarak üretir (Türkçe karakterler için uygulama yazı tipiyle).
Future<Uint8List> buildHerdPdf(List<HerdAnimal> animals, {required String owner, required String place, required String date}) async {
  const dir = 'packages/core_theme/assets/fonts/PlusJakartaSans';
  final base = pw.Font.ttf(await rootBundle.load('$dir-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('$dir-Bold.ttf'));
  const green = PdfColor.fromInt(0xFF145C38);
  const soft = PdfColor.fromInt(0xFFE8F3EC);
  final doc = pw.Document(title: 'TarımHayat Çiftlik Raporu', author: 'TarımHayat');
  final milk = animals.fold<double>(0, (s, a) => s + a.milk);
  pw.Widget box(String v, String l) => pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: const pw.BoxDecoration(color: soft, borderRadius: pw.BorderRadius.all(pw.Radius.circular(6))),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [pw.Text(v, style: pw.TextStyle(font: bold, fontSize: 15, color: green)), pw.Text(l, style: const pw.TextStyle(fontSize: 8.5))]),
        ),
      );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      theme: pw.ThemeData.withFont(base: base, bold: bold),
      footer: (context) => pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('Örnek içerikle hazırlanmıştır  -  Sayfa ${context.pageNumber}/${context.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700))),
      build: (context) => [
        pw.Text('TarımHayat', style: pw.TextStyle(font: bold, fontSize: 12, color: green)),
        pw.SizedBox(height: 4),
        pw.Text('Çiftlik Raporu', style: pw.TextStyle(font: bold, fontSize: 24)),
        pw.Text('$owner  -  $place  -  $date', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
        pw.SizedBox(height: 16),
        pw.Row(
          children: [
            box('${animals.length}', 'Listelenen hayvan'),
            pw.SizedBox(width: 8),
            box('${animals.where((a) => a.milk > 0).length}', 'Sağılan hayvan'),
            pw.SizedBox(width: 8),
            box('${milk.toStringAsFixed(1).replaceAll('.', ',')} lt', 'Günlük süt'),
            pw.SizedBox(width: 8),
            box('${animals.where((a) => a.status == 'Gebe').length}', 'Gebe hayvan'),
          ],
        ),
        pw.SizedBox(height: 16),
        pw.TableHelper.fromTextArray(
          headers: herdColumns,
          data: [for (final a in animals) herdRow(a).map((s) => s.replaceAll('•', '-')).toList()],
          headerStyle: pw.TextStyle(font: bold, fontSize: 8, color: PdfColors.white),
          headerDecoration: const pw.BoxDecoration(color: green),
          cellStyle: const pw.TextStyle(fontSize: 8),
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
          border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
        ),
      ],
    ),
  );
  return doc.save();
}
