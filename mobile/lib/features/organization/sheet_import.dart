import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:collection/collection.dart';
import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:csv/csv.dart';
import 'package:excel/excel.dart' as xls;
import 'package:file_selector/file_selector.dart';

import '../../app/device.dart';

/// Sunucunun bir dosyadan aldığı en çok satır.
const maxSheetRows = 1000;

/// Kullanıcının seçtiği tablo: başlık satırı ve veri satırları.
class SheetData {
  const SheetData(this.name, this.header, this.rows, this.lines);

  final String name;
  final List<String> header;
  final List<List<String>> rows;

  /// Satırların dosyadaki numaraları (hata bildirirken gösterilir).
  final List<int> lines;
}

/// Telefonlar CSV dosyasını farklı türlerle tanır; hepsi seçilebilsin.
const _sheetTypes = XTypeGroup(
  label: 'Excel veya CSV',
  extensions: ['xlsx', 'csv'],
  mimeTypes: [
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'application/vnd.ms-excel',
    'text/csv',
    'text/comma-separated-values',
    'application/csv',
    'text/plain',
  ],
  uniformTypeIdentifiers: ['org.openxmlformats.spreadsheetml.sheet', 'public.comma-separated-values-text'],
);

/// Excel veya CSV dosyası seçtirir; vazgeçilirse null döner.
Future<SheetData?> pickSheet() async {
  final file = await openFile(acceptedTypeGroups: const [_sheetTypes]);
  if (file == null) return null;
  final name = file.name;
  final bytes = await file.readAsBytes();
  // Bin satırlık dosya okunurken ekran donmasın.
  return Isolate.run(() => parseSheet(name, bytes));
}

/// Dosyanın türü içeriğinden anlaşılır: Android, CSV dosyasının adını seçilirken `.xls` ya da `.txt` yapabiliyor.
SheetData parseSheet(String name, Uint8List bytes) {
  bool startsWith(List<int> mark) => const ListEquality<int>().equals(bytes.take(mark.length).toList(), mark);
  final List<List<String>> table;
  if (startsWith(const [0xD0, 0xCF, 0x11, 0xE0])) {
    throw const FormatException('Eski Excel biçimi (.xls)');
  }
  if (!startsWith(const [0x50, 0x4B])) {
    // Türkçe Excel CSV'yi ";" ile ayırır; ayırıcı paket tarafından algılanır.
    table = [
      for (final row in Csv(skipEmptyLines: false).decode(_decodeText(bytes))) [for (final v in row) '$v'.trim()],
    ];
  } else {
    final book = xls.Excel.decodeBytes(_withResults(bytes));
    table = [
      for (final row in book.tables.values.first.rows) [for (final cell in row) _cellText(cell)],
    ];
  }
  final filled = [
    for (final (i, row) in table.indexed)
      if (row.any((v) => v.isNotEmpty)) (i + 1, row),
  ];
  if (filled.isEmpty) {
    throw const FormatException('Boş dosya');
  }
  final header = filled.first.$2;
  return SheetData(
    name,
    header,
    [
      for (final (_, r) in filled.skip(1)) [for (var i = 0; i < header.length; i++) i < r.length ? r[i] : ''],
    ],
    [for (final (line, _) in filled.skip(1)) line],
  );
}

/// Formüllü hücrede formülün metni yerine Excel'in hesapladığı sonuç okunsun diye
/// sayfalardaki formüller atılır. Sonucu saklanmamış formül hata sayılır.
Uint8List _withResults(Uint8List bytes) {
  final out = Archive();
  for (final f in ZipDecoder().decodeBytes(bytes).files.where((f) => f.isFile)) {
    var data = f.content as List<int>;
    if (f.name.startsWith('xl/worksheets/') && f.name.endsWith('.xml')) {
      data = utf8.encode(
        utf8.decode(data).replaceAllMapped(RegExp(r'<c\b[^>]*(?<!/)>.*?</c>', dotAll: true), (m) {
          final cell = m[0]!;
          // Paket, parçaları ayrı biçimlenmiş yazının yalnızca ilk parçasını okur.
          if (cell.contains('<is>')) {
            final pieces = RegExp(r'<t(?:\s[^>]*)?(?<!/)>(.*?)</t>', dotAll: true).allMatches(cell);
            return cell.replaceFirst(
              RegExp(r'<is>.*</is>', dotAll: true),
              '<is><t>${[for (final p in pieces) p[1]].join()}</t></is>',
            );
          }
          if (!cell.contains(RegExp('<f[ />]'))) return cell;
          if (cell.contains('<v')) {
            return cell.replaceAll(RegExp(r'<f\b[^>]*/>|<f\b[^>]*>.*?</f>', dotAll: true), '');
          }
          return '<c ${RegExp(r'\br="\w+"').firstMatch(cell)?[0] ?? ''} t="str"><v>#VALUE!</v></c>';
        }),
      );
    }
    out.addFile(ArchiveFile(f.name, data.length, data)..compress = false);
  }
  return Uint8List.fromList(ZipEncoder().encode(out)!);
}

/// Excel sayıları ondalık noktayla verir; Türkçe yazıma çevrilir ki "450.125" binlik
/// sanılmasın. Yüzde biçimli hücrede %16, 0.16 olarak saklanır.
String _cellText(xls.Data? cell) {
  final percent = cell?.cellStyle?.numberFormat.formatCode.contains('%') ?? false;
  return switch (cell?.value) {
    null => '',
    xls.IntCellValue(value: final v) when percent => '${v * 100}',
    xls.DoubleCellValue(value: final v) => Fmt.number(percent ? v * 100 : v, decimals: 6).replaceAll('.', ''),
    final value => '$value'.trim(),
  };
}

/// Excel'in hesaplayamadığı hücreye yazdığı işaret (dosyada İngilizce, CSV'de Türkçe durur).
final _cellError = RegExp(r'^#(DIV/0!|N/A|NAME\?|NULL!|NUM!|REF!|VALUE!|SAYI/0!|YOK|AD\?|BOŞ!|SAYI!|BAŞV!|DEĞER!)$');

/// Türkçe Excel'in düz "CSV" seçeneği UTF-8 yerine Windows-1254 ile kaydeder.
String _decodeText(Uint8List bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    const special = {
      0x80: 0x20AC,
      0x91: 0x2018,
      0x92: 0x2019,
      0x93: 0x201C,
      0x94: 0x201D,
      0x96: 0x2013,
      0x97: 0x2014,
      0xD0: 0x11E,
      0xDD: 0x130,
      0xDE: 0x15E,
      0xF0: 0x11F,
      0xFD: 0x131,
      0xFE: 0x15F,
    };
    return String.fromCharCodes([for (final b in bytes) special[b] ?? b]);
  }
}

/// Toplu yüklemede tanınan sütun.
class SheetColumn {
  const SheetColumn(this.key, this.label, this.names, this.read);

  /// Sunucudaki alan; `details.` ile başlayanlar ilanın türüne özel bilgidir.
  final String key;
  final String label;

  /// Başlığın kabul edilen sade yazımları ([label] dışında).
  final List<String> names;

  /// Hücreyi sunucunun beklediği değere çevirir; anlaşılmazsa null döner.
  final Object? Function(String text) read;

  bool matches(String header) => header.trSlug == label.trSlug || names.contains(header.trSlug);
}

Object? _text(String s) => s;
Object? _whole(String s) => Fmt.parse(s)?.round();
Object? _earTag(String s) => Validators.normalizeEarTag(s) ?? s;

/// Birim yazılmadıysa ay kabul edilir ("3 yaş" → 36).
Object? _months(String s) {
  final n = Fmt.parse(s);
  return n == null ? null : (RegExp('yas|yil').hasMatch(s.trSlug) ? n * 12 : n).round();
}

/// Birim yazılmadıysa yıl kabul edilir ("8 ay" → 8).
Object? _years(String s) {
  final n = Fmt.parse(s);
  return n == null ? null : (s.trSlug.contains('ay') ? n : n * 12).round();
}

Object? _yesNo(String s) => switch (s.trSlug) {
  'evet' || 'e' || 'var' || 'x' || '1' || 'true' || 'tam' || 'tamam' || 'gebe' || 'asili' => true,
  'hayir' || 'h' || 'yok' || '0' || 'false' || 'degil' || 'bos' => false,
  _ => null,
};

Object? _species(String s) => _oneOf(ListingLabels.species, s, const {
  'inek': 'cattle',
  'duve': 'cattle',
  'dana': 'cattle',
  'tosun': 'cattle',
  'buzagi': 'cattle',
  'boga': 'cattle',
  'okuz': 'cattle',
  'buyukbas': 'cattle',
  'malak': 'buffalo',
  'kuzu': 'sheep',
  'koc': 'sheep',
  'toklu': 'sheep',
  'oglak': 'goat',
  'teke': 'goat',
});
Object? _gender(String s) => _oneOf(ListingLabels.gender, s, const {'d': 'female', 'e': 'male'});
Object? _machinery(String s) => _oneOf(ListingLabels.machinery, s, const {
  'diger': 'other',
  'mibzer': 'seeder',
  'ilaclama-makinesi': 'sprayer',
  'sagim-makinesi': 'milking',
});
Object? _condition(String s) =>
    _oneOf(ListingLabels.condition, s, const {'yeni': 'brand_new', '2-el': 'used', 'kullanilmis': 'used'});
Object? _feedType(String s) => _oneOf(ListingLabels.feedType, s, const {'silaj': 'corn_silage'});
Object? _feedUnit(String s) => _oneOf(ListingLabels.feedUnit, s, const {'kilo': 'kg'});
Object? _priceUnit(String s) => _oneOf(
  {for (final u in PriceUnit.values) u.dbValue: u.label},
  s.trSlug.replaceFirst(RegExp('^tl-'), '').replaceFirst(RegExp(r'-(basi|basina)$'), ''),
  const {'kilo': 'per_kg', 'adet': 'per_head'},
);

String? _oneOf(Map<String, String> labels, String text, Map<String, String> words) {
  final slug = text.trSlug;
  return labels.entries.firstWhereOrNull((e) => e.value.trSlug == slug)?.key ?? words[slug];
}

const _common = [
  SheetColumn('title', 'Başlık', ['ilan-basligi', 'ilan-adi'], _text),
  SheetColumn('price', 'Fiyat', ['fiyati', 'fiyat-tl', 'tutar'], Fmt.parse),
  SheetColumn('price_unit', 'Fiyat Birimi', [], _priceUnit),
  SheetColumn('negotiable', 'Pazarlık', ['pazarlik-payi', 'pazarlikli'], _yesNo),
  SheetColumn('province', 'İl', ['sehir'], _text),
  SheetColumn('district', 'İlçe', [], _text),
  SheetColumn('description', 'Açıklama', ['detay', 'not'], _text),
];

const _animal = [
  SheetColumn('details.species', 'Tür', ['turu', 'hayvan-turu'], _species),
  SheetColumn('details.breed', 'Irk', ['irki', 'cins', 'cinsi'], _text),
  SheetColumn('details.gender', 'Cinsiyet', ['cinsiyeti'], _gender),
  SheetColumn('details.age_months', 'Yaş (ay)', ['yasi-ay', 'ay'], _months),
  SheetColumn('details.age_months', 'Yaş', ['yasi', 'yas-yil'], _years),
  SheetColumn('details.weight_kg', 'Kilo', [
    'kilosu',
    'kilo-kg',
    'agirlik',
    'agirlik-kg',
    'canli-agirlik',
    'canli-agirlik-kg',
  ], Fmt.parse),
  SheetColumn('details.quantity', 'Adet', ['bas', 'bas-sayisi', 'sayi'], _whole),
  SheetColumn('details.ear_tag_no', 'Küpe No', ['kupe', 'kupe-numarasi'], _earTag),
  SheetColumn('details.vaccinated', 'Aşılı', ['asi', 'asilari-tam'], _yesNo),
  SheetColumn('details.health_report', 'Sağlık Raporu', ['rapor'], _yesNo),
  SheetColumn('details.pregnant', 'Gebe', ['gebelik'], _yesNo),
  SheetColumn('details.daily_milk_liters', 'Günlük Süt (lt)', ['gunluk-sut', 'sut', 'sut-verimi'], Fmt.parse),
];

const _machine = [
  SheetColumn('details.category', 'Makine Türü', ['tur', 'turu', 'kategori'], _machinery),
  SheetColumn('details.brand', 'Marka', ['markasi'], _text),
  SheetColumn('details.model', 'Model', ['modeli'], _text),
  SheetColumn('details.model_year', 'Model Yılı', ['yil', 'yili'], _whole),
  SheetColumn('details.working_hours', 'Çalışma Saati', ['saat'], _whole),
  SheetColumn('details.horsepower', 'Beygir Gücü', ['beygir', 'hp', 'motor-gucu'], _whole),
  SheetColumn('details.condition', 'Durum', ['durumu'], _condition),
];

const _feed = [
  SheetColumn('details.feed_type', 'Ürün Türü', ['yem-turu', 'tur', 'turu', 'kategori'], _feedType),
  SheetColumn('details.unit', 'Satış Birimi', ['birim'], _feedUnit),
  SheetColumn('details.package_weight_kg', 'Paket Ağırlığı (kg)', [
    'paket-agirligi',
    'cuval-agirligi',
    'cuval-agirligi-kg',
    'balya-agirligi',
    'balya-agirligi-kg',
  ], Fmt.parse),
  SheetColumn('details.stock_quantity', 'Stok', ['stok-miktari', 'miktar'], Fmt.parse),
  SheetColumn('details.min_order_quantity', 'En Az Sipariş', ['minimum-siparis', 'min-siparis'], Fmt.parse),
  SheetColumn('details.protein_pct', 'Protein (%)', ['protein-orani', 'ham-protein'], Fmt.parse),
];

/// Toplu yüklenebilen ilan türleri.
const sheetKinds = [ListingKind.animal, ListingKind.machinery, ListingKind.rental, ListingKind.feed];

/// [kind] ilanlarında tanınan sütunlar; "Başlık" ve "İl" zorunludur.
List<SheetColumn> sheetColumns(ListingKind kind) => [
  ..._common,
  ...switch (kind) {
    ListingKind.animal => _animal,
    ListingKind.machinery || ListingKind.rental => _machine,
    ListingKind.feed => _feed,
    _ => const <SheetColumn>[],
  },
];

/// Başlıkları [sheetColumns] listesine en çok uyan ilan türü.
ListingKind guessKind(SheetData sheet) {
  int hits(List<SheetColumn> columns) => sheet.header.where((h) => columns.any((c) => c.matches(h))).length;
  final (animal, machine, feed) = (hits(_animal), hits(_machine), hits(_feed));
  if (feed > animal && feed > machine) return ListingKind.feed;
  return machine > animal ? ListingKind.machinery : ListingKind.animal;
}

/// Dosyadaki sorun: satır numarası ve açıklaması.
typedef SheetProblem = ({int row, String text});

/// Tablonun sunucuya gidecek hâli.
class SheetImport {
  const SheetImport({required this.rows, required this.unknown, required this.problems, required this.lacking});

  /// Sütunları tanır, hücreleri çevirir. Anlaşılmayan hücre boş bırakılır ve
  /// [problems] içinde bildirilir; satır yine de gönderilir.
  factory SheetImport.of(SheetData sheet, ListingKind kind) {
    final known = <int, SheetColumn>{};
    for (final (i, header) in sheet.header.indexed) {
      final column = sheetColumns(kind).firstWhereOrNull((c) => c.matches(header));
      if (column != null && !known.values.any((k) => k.key == column.key)) known[i] = column;
    }
    final lacking = [
      for (final c in _common)
        if ((c.key == 'title' || c.key == 'province') && !known.containsValue(c)) c.label,
    ];
    final problems = <SheetProblem>[];
    final rows = <JsonMap>[];
    for (final (n, cells) in sheet.rows.indexed) {
      final line = sheet.lines[n];
      final row = <String, dynamic>{'row': line};
      final details = <String, dynamic>{};
      known.forEach((i, column) {
        final text = cells[i];
        if (text.isEmpty) return;
        if (_cellError.hasMatch(text)) {
          problems.add((row: line, text: '${column.label} hücresinin formülü sonuç vermiyor: "$text"'));
          return;
        }
        final value = column.read(text);
        if (value == null) {
          problems.add((row: line, text: '${column.label} anlaşılamadı: "$text"'));
        } else if (column.key.startsWith('details.')) {
          details[column.key.substring('details.'.length)] = value;
        } else {
          row[column.key] = value;
        }
      });
      if (lacking.isEmpty) {
        if (row['title'] == null) problems.add((row: line, text: 'Başlık boş'));
        if (row['province'] == null) problems.add((row: line, text: 'İl boş'));
      }
      // Fiyat birimi yazılmadıysa: kiralama günlük, yem satış birimi başına.
      if (kind == ListingKind.rental) row['price_unit'] ??= 'per_day';
      if (kind == ListingKind.feed) {
        final unit = switch (row['price_unit']) {
          final String u when ListingLabels.feedUnit.containsKey(u.substring(4)) => u.substring(4),
          _ => null,
        };
        if (unit == null && row['price_unit'] != null) {
          final chosen = ListingLabels.feedUnit[details['unit'] ?? 'ton'];
          problems.add((
            row: line,
            text:
                'Yemin fiyat birimi "${PriceUnit.fromDb(row['price_unit'] as String).label}" olamaz (ton, çuval, balya ya da kg yaz); fiyat $chosen başına alınacak',
          ));
          row.remove('price_unit');
        }
        if (unit != null && details['unit'] != null && details['unit'] != unit) {
          problems.add((
            row: line,
            text:
                'Fiyat birimi ${ListingLabels.feedUnit[unit]}, satış birimi ${ListingLabels.feedUnit[details['unit']]} yazılmış; ikisi aynı olmalı',
          ));
        }
        details['unit'] ??= unit ?? 'ton';
        row['price_unit'] ??= 'per_${details['unit']}';
      }
      if (details.isNotEmpty) row['details'] = details;
      rows.add(row);
    }
    return SheetImport(
      rows: rows,
      unknown: [
        for (final (i, h) in sheet.header.indexed)
          if (h.isNotEmpty && !known.containsKey(i)) h,
      ],
      problems: problems,
      lacking: lacking,
    );
  }

  final List<JsonMap> rows;

  /// Tanınmadığı için alınmayacak sütunlar.
  final List<String> unknown;
  final List<SheetProblem> problems;

  /// Dosyada bulunmayan zorunlu sütunlar.
  final List<String> lacking;
}

/// Yalnızca başlık satırı olan boş şablonu paylaşma ekranına verir; Türkçe Excel'de doğrudan açılır.
Future<void> shareTemplate(ListingKind kind) {
  final keys = <String>{};
  final header = [
    for (final c in sheetColumns(kind))
      if (keys.add(c.key)) c.label,
  ];
  return shareFile(
    utf8.encode(Csv.excel().encode([header])),
    name: 'tarimhayat-${kind.label.trSlug}.csv',
    mimeType: 'text/csv',
  );
}
