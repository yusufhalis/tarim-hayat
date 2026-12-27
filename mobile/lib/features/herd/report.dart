// Çiftlik raporu: sürünün tamamı önizlenir, PDF ya da Excel dosyası olarak paylaşılır.
import 'dart:isolate';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:excel/excel.dart' as xls;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'animals.dart' show addAnimalPath;

/// Raporda yazanlar.
typedef HerdReport = ({List<HerdAnimal> animals, String owner, String place, String date});

final _reportProvider = FutureProvider.autoDispose<HerdReport>((ref) async {
  final herd = ref.watch(herdRepositoryProvider);
  final user = await ref.watch(accountProvider.future);
  return (
    animals: await herd.export(),
    owner: user?.name ?? '',
    place: user?.place?.label ?? '',
    date: Fmt.date(DateTime.now()),
  );
});

/// `24,5`
String _milk(double liters) => Fmt.number(liters, decimals: 1, trimZeros: false);

double _totalMilk(List<HerdAnimal> animals) => animals.fold(0, (sum, a) => sum + a.dailyMilk);

String _about(HerdReport r, String separator) => [r.owner, r.place, r.date].where((s) => s.isNotEmpty).join(separator);

// ───────────────────────────────────────────────────────────── Dosyalar
const _columns = ['Küpe No', 'İsim', 'Irk', 'Cinsiyet', 'Yaş', 'Grup', 'Süt (lt)', 'Son aşı', 'Durum'];

List<String> _row(HerdAnimal a, DateTime now) => [
  a.tag,
  a.name ?? '',
  a.breedLabel,
  a.genderLabel,
  a.ageLabel(now),
  a.group.label,
  a.dailyMilk == 0 ? Fmt.dash : _milk(a.dailyMilk),
  a.lastVaccineLabel,
  a.status.label,
];

/// Sürü listesini Excel (.xlsx) dosyasına çevirir.
Uint8List buildHerdXlsx(List<HerdAnimal> animals) {
  final book = xls.Excel.createExcel();
  const name = 'Sürü';
  final now = DateTime.now();
  book.rename(book.getDefaultSheet()!, name);
  final sheet = book[name]..appendRow([for (final h in _columns) xls.TextCellValue(h)]);
  for (final a in animals) {
    sheet.appendRow([
      // Süt, toplanabilsin diye sayı olarak yazılır.
      for (final (i, text) in _row(a, now).indexed)
        i == 6 && a.dailyMilk > 0 ? xls.DoubleCellValue(a.dailyMilk) : xls.TextCellValue(text),
    ]);
  }
  return Uint8List.fromList(book.encode()!);
}

/// Çiftlik raporunu PDF olarak üretir; [regular] ve [bold], Türkçe harfleri olan yazı tipidir.
Future<Uint8List> buildHerdPdf(HerdReport report, {required ByteData regular, required ByteData bold}) {
  final animals = report.animals;
  final strong = pw.Font.ttf(bold);
  const green = PdfColor.fromInt(0xFF145C38);
  const soft = PdfColor.fromInt(0xFFE8F3EC);
  final now = DateTime.now();
  pw.Widget box(String value, String label) => pw.Expanded(
    child: pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: const pw.BoxDecoration(color: soft, borderRadius: pw.BorderRadius.all(pw.Radius.circular(6))),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            value,
            style: pw.TextStyle(font: strong, fontSize: 15, color: green),
          ),
          pw.Text(label, style: const pw.TextStyle(fontSize: 8.5)),
        ],
      ),
    ),
  );
  final doc = pw.Document(title: 'TarımHayat Çiftlik Raporu', author: 'TarımHayat')
    ..addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        maxPages: 500, // Varsayılan 20 sayfa, büyük sürüde (yaklaşık 700 baş) hata verir.
        margin: const pw.EdgeInsets.all(32),
        theme: pw.ThemeData.withFont(base: pw.Font.ttf(regular), bold: strong),
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            '${report.date}  -  Sayfa ${context.pageNumber}/${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ),
        build: (context) => [
          pw.Text(
            'TarımHayat',
            style: pw.TextStyle(font: strong, fontSize: 12, color: green),
          ),
          pw.SizedBox(height: 4),
          pw.Text('Çiftlik Raporu', style: pw.TextStyle(font: strong, fontSize: 24)),
          pw.Text(_about(report, '  -  '), style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
          pw.SizedBox(height: 16),
          pw.Row(
            children: [
              box('${animals.length}', 'Listelenen hayvan'),
              pw.SizedBox(width: 8),
              box('${animals.where((a) => a.dailyMilk > 0).length}', 'Sağılan hayvan'),
              pw.SizedBox(width: 8),
              box('${_milk(_totalMilk(animals))} lt', 'Günlük süt'),
              pw.SizedBox(width: 8),
              box('${animals.where((a) => a.isPregnant).length}', 'Gebe hayvan'),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: _columns,
            data: [for (final a in animals) _row(a, now)],
            headerStyle: pw.TextStyle(font: strong, fontSize: 8, color: PdfColors.white),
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

/// Binlerce hayvanlık dosya saniyeler sürebilir; ekran donmasın diye ayrı iş parçacığında hazırlanır.
Future<void> _shareXlsx(HerdReport report) async => shareFile(
  await Isolate.run(() => buildHerdXlsx(report.animals)),
  name: 'tarimhayat-suru.xlsx',
  mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
);

Future<void> _sharePdf(HerdReport report) async {
  const font = 'packages/core_theme/assets/fonts/PlusJakartaSans';
  final regular = await rootBundle.load('$font-Regular.ttf');
  final bold = await rootBundle.load('$font-Bold.ttf');
  await shareFile(
    await Isolate.run(() => buildHerdPdf(report, regular: regular, bold: bold)),
    name: 'tarimhayat-ciftlik-raporu.pdf',
    mimeType: 'application/pdf',
  );
}

// ───────────────────────────────────────────────────────────── Önizleme
/// Raporu önizlemesiyle açar; dosya oradan paylaşılır.
Future<void> openHerdReport(BuildContext context) => showAppSheet<void>(context, (context) => const _ReportSheet());

class _ReportSheet extends ConsumerWidget {
  const _ReportSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(_reportProvider);
    return AppSheet(
      title: 'Çiftlik Raporu',
      subtitle: 'Paylaşmadan önce göz at',
      actions: [
        if (report.value case final r? when r.animals.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              ActionButton(
                label: 'PDF Olarak Paylaş',
                icon: AppIcons.pdf,
                onPressed: () => runAction(context, () => _sharePdf(r)),
              ),
              ActionButton(
                label: 'Excel Olarak Paylaş',
                icon: AppIcons.xls,
                outlined: true,
                onPressed: () => runAction(context, () => _shareXlsx(r)),
              ),
            ],
          ),
      ],
      child: AsyncBody(
        report,
        onRetry: () => ref.invalidate(_reportProvider),
        loading: const Shimmer(child: SkeletonBox(height: 380, radius: 14)),
        builder: (r) => r.animals.isEmpty
            ? EmptyState(
                compact: true,
                title: 'Rapor için önce hayvan ekle',
                text: 'Sürü listen, günlük süt toplamı ve gebe sayısı bu raporda yer alır.',
                icon: AppIcons.cow,
                action: FilledButton(
                  onPressed: () {
                    final router = GoRouter.of(context);
                    Navigator.of(context).pop();
                    router.push<void>(addAnimalPath);
                  },
                  child: const Text('Hayvan Ekle'),
                ),
              )
            : _Paper(r),
      ),
    );
  }
}

/// PDF raporunun ekrandaki kâğıt görünümü; gece temasında da beyazdır.
class _Paper extends StatelessWidget {
  const _Paper(this.report);

  final HerdReport report;

  static const _shown = 8;

  @override
  Widget build(BuildContext context) {
    const c = ThColors.light;
    final tt = context.tt;
    final animals = report.animals;
    Widget box(String value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FitText(value, style: tt.title.copyWith(color: c.brandText)),
            FitText(label, style: tt.caption.copyWith(color: c.textSecondary)),
          ],
        ),
      ),
    );
    Widget row(List<String> cells, TextStyle style) => Row(
      spacing: 8,
      children: [
        for (final (i, text) in cells.indexed)
          Expanded(
            flex: const [5, 4, 3][i],
            child: FitText(text, style: style),
          ),
      ],
    );
    return MediaQuery.withClampedTextScaling(
      // Kâğıdın küçük bir resmidir; yazı büyüdükçe sütunlar sığmazdı.
      maxScaleFactor: 1.1,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: ThRadius.brMd,
          border: Border.all(color: c.border),
          boxShadow: c.shadowSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TarimLogo(height: 26, color: c.brandText),
            ),
            const SizedBox(height: 14),
            Text('Çiftlik Raporu', style: tt.h2.copyWith(color: c.textStrong)),
            Text(_about(report, '  •  '), style: tt.caption.copyWith(color: c.textSecondary)),
            const SizedBox(height: 14),
            Row(
              spacing: 8,
              children: [
                box(Fmt.count(animals.length), 'Listelenen'),
                box('${_milk(_totalMilk(animals))} lt', 'Günlük süt'),
                box(Fmt.count(animals.where((a) => a.isPregnant).length), 'Gebe'),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: c.brand,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
              ),
              child: row(const ['Küpe No', 'İsim', 'Durum'], tt.labelSm.copyWith(color: c.onBrand)),
            ),
            for (final a in animals.take(_shown))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.border)),
                ),
                child: row([a.tag, a.name ?? Fmt.dash, a.status.label], tt.caption.copyWith(color: c.text)),
              ),
            if (animals.length > _shown)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  '+${Fmt.count(animals.length - _shown)} hayvan daha dosyada',
                  style: tt.caption.copyWith(color: c.textSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
