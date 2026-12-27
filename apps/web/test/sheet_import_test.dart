// Kurumsal toplu yükleme: Excel ve CSV hücreleri sunucuya doğru değerle gitmeli,
// okunamayan hücre sessizce atlanmamalı.
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tarimhayat_web/app/sheet_import.dart';

/// Dosyadaki ham hücre: öznitelikleri ve içi. Yazı ve sayı için gerekmez.
typedef _Raw = (String attributes, String content);

/// Yüzde biçimli sayı.
_Raw _percent(num v) => ('s="1"', '<v>$v</v>');

/// Formüllü hücre; [result] Excel'in son hesapladığı değerdir.
_Raw _formula(String formula, [String? result, String type = 'n']) => ('t="$type"', '<f>$formula</f>${result == null ? '' : '<v>$result</v>'}');

String _piece(String s) => '<t xml:space="preserve">${const HtmlEscape(HtmlEscapeMode.element).convert(s)}</t>';

/// Parçaları ayrı biçimlenmiş yazı (örneğin tek sözcüğü kalın).
String _pieces(List<String> parts) => [for (final p in parts) '<r><rPr><b/></rPr>${_piece(p)}</r>'].join();

/// Excel'in kaydettiği biçimde, tek sayfalı bir dosya.
Uint8List _xlsx(List<List<Object>> rows) {
  const main = 'xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"';
  const office = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const package = 'http://schemas.openxmlformats.org/package/2006';
  // Yazılar ayrı bir listede bir kez durur, hücre sırasını tutar.
  final texts = <String, int>{};
  int shared(String xml) => texts.putIfAbsent(xml, () => texts.length);
  String cell(String at, Object value) => switch (value) {
        final String s => '<c r="$at" t="s"><v>${shared(_piece(s))}</v></c>',
        final List<String> parts => '<c r="$at" t="s"><v>${shared(_pieces(parts))}</v></c>',
        (final String attributes, final String content) => '<c r="$at" $attributes>$content</c>',
        _ => '<c r="$at"><v>$value</v></c>',
      };
  final data = [
    for (final (r, row) in rows.indexed) '<row r="${r + 1}">${[for (final (i, v) in row.indexed) cell('${String.fromCharCode(65 + i)}${r + 1}', v)].join()}</row>',
  ].join();
  final files = {
    '[Content_Types].xml': '<Types xmlns="$package/content-types"/>',
    'xl/workbook.xml': '<workbook $main xmlns:r="$office"><sheets><sheet name="Stok" sheetId="1" r:id="rId1"/></sheets></workbook>',
    'xl/_rels/workbook.xml.rels': '<Relationships xmlns="$package/relationships">${[for (final (i, (type, part)) in const [('worksheet', 'worksheets/sheet1'), ('styles', 'styles'), ('sharedStrings', 'sharedStrings')].indexed) '<Relationship Id="rId${i + 1}" Type="$office/$type" Target="$part.xml"/>'].join()}</Relationships>',
    'xl/styles.xml': '<styleSheet $main><cellXfs count="2"><xf numFmtId="0"/><xf numFmtId="9"/></cellXfs></styleSheet>',
    'xl/sharedStrings.xml': '<sst $main>${[for (final xml in texts.keys) '<si>$xml</si>'].join()}</sst>',
    'xl/worksheets/sheet1.xml': '<worksheet $main><sheetData>$data</sheetData></worksheet>',
  };
  final zip = Archive();
  for (final MapEntry(key: name, value: text) in files.entries) {
    final bytes = utf8.encode(text);
    zip.addFile(ArchiveFile(name, bytes.length, bytes));
  }
  return Uint8List.fromList(ZipEncoder().encode(zip)!);
}

/// [header] başlıklı, tek satırlık CSV dosyasının okunmuş hâli.
SheetImport _csv(ListingKind kind, String header, String cells) => SheetImport.of(parseSheet('stok.csv', utf8.encode('Başlık;İl;$header\nDeneme;Sivas;$cells\n')), kind);

void main() {
  group('Excel', () {
    test('formüllü hücrede hesaplanmış sonuç okunur, sonucu olmayan satırıyla bildirilir', () {
      final read = SheetImport.of(
        parseSheet('stok.xlsx', _xlsx([
          ['Başlık', 'İl', 'Fiyat', 'Adet'],
          // Aşağı doğru çoğaltılan formül dosyada yalnızca ilk hücrede yazılıdır.
          ['Düve', 'Sivas', ('', '<f t="shared" ref="C2:C3" si="0">D2*1000</f><v>125000</v>'), 3],
          ['Tosun', 'Sivas', ('', '<f t="shared" si="0"/><v>98500.5</v>'), 2],
          [_formula('CONCATENATE("Simental ","düve")', 'Simental düve', 'str'), 'Sivas', _formula('1/0', '#DIV/0!', 'e'), 1],
          ['Kuzu', 'Sivas', _formula('D5*2'), 1],
        ])),
        ListingKind.animal,
      );
      expect([for (final r in read.rows) (r['title'], r['price'])], [('Düve', 125000), ('Tosun', 98500.5), ('Simental düve', null), ('Kuzu', null)]);
      expect(read.problems, [
        (row: 4, text: 'Fiyat hücresinin formülü sonuç vermiyor: "#DIV/0!"'), //
        (row: 5, text: 'Fiyat hücresinin formülü sonuç vermiyor: "#VALUE!"'),
      ]);
    });

    test('yüzde ve ondalık sayı', () {
      final sheet = parseSheet('stok.xlsx', _xlsx([
        ['Başlık', 'İl', 'Protein (%)', 'Fiyat', 'Satış Birimi'],
        ['Süt yemi', 'Sivas', _percent(0.165), 14850.125, 'ton'],
        ['Arpa & yulaf', 'Sivas', 18.5, 450.125, 'ton'],
      ]));
      expect([for (final r in SheetImport.of(sheet, ListingKind.feed).rows) (r['title'], (r['details'] as Map)['protein_pct'], r['price'])], [('Süt yemi', 16.5, 14850.125), ('Arpa & yulaf', 18.5, 450.125)]);
    });

    for (final (where, cell) in [
      ('ortak yazı listesinde', const ['Süt ', 'yemi']),
      ('hücrenin içinde', ('t="inlineStr"', '<is>${_pieces(['Süt ', 'yemi'])}</is>')),
    ]) {
      test('parçaları ayrı biçimlenmiş yazı bütün okunur ($where)', () {
        expect(parseSheet('stok.xlsx', _xlsx([['Başlık'], [cell]])).rows, [['Süt yemi']]);
      });
    }
  });

  test('yemin satış birimi fiyat biriminden bulunur, uyuşmayan birim bildirilir', () {
    const cases = {
      // Fiyat birimi;satış birimi → satış birimi, fiyat birimi, bildirilen sorun.
      ';': ('ton', 'per_ton', null),
      ';balya': ('bale', 'per_bale', null),
      'TL/çuval;': ('bag', 'per_bag', null),
      'Toplam;çuval': ('bag', 'per_bag', 'Yemin fiyat birimi "Toplam" olamaz (ton, çuval, balya ya da kg yaz); fiyat çuval başına alınacak'),
      'kg;çuval': ('bag', 'per_kg', 'Fiyat birimi kg, satış birimi çuval yazılmış; ikisi aynı olmalı'),
    };
    for (final MapEntry(key: cells, value: (unit, priceUnit, problem)) in cases.entries) {
      final read = _csv(ListingKind.feed, 'Fiyat Birimi;Satış Birimi;Paket Ağırlığı (kg)', '$cells;22,5');
      expect(read.rows.single, {'row': 2, 'title': 'Deneme', 'province': 'Sivas', 'price_unit': priceUnit, 'details': {'package_weight_kg': 22.5, 'unit': unit}}, reason: cells);
      expect(read.problems.map((p) => p.text), [?problem], reason: cells);
    }
  });

  test('yaş ay olarak gider', () {
    for (final (header, text, months) in [('Yaş (ay)', '3 yaş', 36), ('Yaş (ay)', '8', 8), ('Yaş', '1,5', 18), ('Yaş', '8 aylık', 8)]) {
      expect(_csv(ListingKind.animal, header, text).rows.single['details'], {'age_months': months}, reason: '$header: $text');
    }
  });

  test('Türkçe Excel’in eski kodlamayla kaydettiği CSV bozulmadan okunur', () {
    const windows1254 = {'Ğ': 0xD0, 'İ': 0xDD, 'Ş': 0xDE, 'ğ': 0xF0, 'ı': 0xFD, 'ş': 0xFE};
    const text = 'Başlık;İl;Açıklama\nŞarole düve;Iğdır;Sağlıklı, "çok" uysal ÜÖÇ\n';
    final sheet = parseSheet('STOK.CSV', Uint8List.fromList([for (final letter in text.split('')) windows1254[letter] ?? letter.codeUnitAt(0)]));
    expect(sheet.header, ['Başlık', 'İl', 'Açıklama']);
    expect(sheet.rows, [['Şarole düve', 'Iğdır', 'Sağlıklı, "çok" uysal ÜÖÇ']]);
  });
}
