import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart' as xls;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tarimhayat_web/app/app_state.dart';
import 'package:tarimhayat_web/app/herd_report.dart';
import 'package:tarimhayat_web/app/router.dart';
import 'package:tarimhayat_web/app/sheet_import.dart';
import 'package:tarimhayat_web/data/data.dart';
import 'package:tarimhayat_web/main.dart';
import 'package:th_testing/th_testing.dart';

/// Sayfayı açar, [steps] adımlarını uygular ve son hâlin görüntüsünü alır.
Future<void> flow(WidgetTester tester, String name, String path, Future<void> Function(WidgetTester t) steps, {Size size = ShotSize.desktop, String theme = 'koyu'}) async {
  SharedPreferences.setMockInitialValues({'th_tema': theme});
  final prefs = await SharedPreferences.getInstance();
  // Harita, karo önbelleği için bir klasör ister.
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => Directory.systemTemp.path);
  final container = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
  addTearDown(container.dispose);
  container.read(routerProvider).go(path);
  await capture(tester, UncontrolledProviderScope(container: container, child: const TarimHayatApp()), name: name, size: size, beforeShot: steps);
}

Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 100));
  await t.tap(f);
  await pumpFor(t, const Duration(milliseconds: 500));
}

Finder field(String label) => find.descendant(of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first, matching: find.byType(EditableText)).first;

void main() {
  tearDown(() {
    sessionAnimals.clear();
    sessionListings.clear();
  });

  testWidgets('hayvan ekleme: boş alan uyarır, geçerli kayıt listeye girer', (tester) async {
    await flow(tester, 'f_hayvan_form', '/suru-yonetimi', (t) async {
      await tap(t, find.text('Hayvan Ekle'));
      await tap(t, find.text('Kaydet'));
      expect(find.text('Bu alanı doldur'), findsWidgets);
      expect(find.text('TR ve 10 rakam olmalı'), findsOneWidget);
    });
    await flow(tester, 'f_hayvan_liste', '/suru-yonetimi', (t) async {
      await tap(t, find.text('Hayvan Ekle'));
      await t.enterText(field('Küpe No'), 'tr25 0001 4610');
      await t.enterText(field('İsim'), 'Zeytin');
      await t.enterText(field('Yaş'), '3');
      await tap(t, find.text('Kaydet'));
      expect(sessionAnimals.single.tag, 'TR25 0001 4610');
      expect(find.text('Zeytin'), findsWidgets);
    });
  });

  testWidgets('rapor önizleme (masaüstü ve mobil)', (tester) async {
    await flow(tester, 'f_rapor', '/suru-yonetimi', (t) => tap(t, find.text('PDF Rapor')));
    await flow(tester, 'f_rapor_m', '/suru-yonetimi', (t) => tap(t, find.text('PDF Rapor')), size: ShotSize.mobile, theme: 'acik');
  });

  testWidgets('PDF ve Excel dosyaları geçerli üretilir', (tester) async {
    await tester.runAsync(() async {
      final pdf = await buildHerdPdf(herdAnimals, owner: 'Mehmet Yılmaz', place: 'Erzurum / Oltu', date: '24.12.2026');
      expect(ascii.decode(pdf.sublist(0, 5)), '%PDF-');
      File('build/shots/rapor.pdf').writeAsBytesSync(pdf);
      final book = xls.Excel.decodeBytes(buildHerdXlsx(herdAnimals));
      final rows = book.tables['Sürü']!.rows;
      expect(book.tables.length, 1);
      expect(rows.length, herdAnimals.length + 1);
      expect(rows[1][1]!.value.toString(), 'Sarıkız');
    });
  });

  test('toplu yükleme: noktalı virgüllü CSV ve Excel okunur', () {
    final csv = parseSheet('a.csv', Uint8List.fromList(utf8.encode('\uFEFFBaşlık;Fiyat;İl\r\nSimental Düve;125000;Erzurum\r\nKoç;;Kars\r\n')));
    expect(csv.header, ['Başlık', 'Fiyat', 'İl']);
    expect(csv.rows, [['Simental Düve', '125000', 'Erzurum'], ['Koç', '', 'Kars']]);
    expect(csv.missing, 1);
    final x = parseSheet('a.xlsx', buildHerdXlsx(herdAnimals));
    expect(x.header, herdColumns);
    expect(x.rows.length, herdAnimals.length);
  });

  testWidgets('ilan ver: yayınlanan ilan detayda ve pazarda görünür', (tester) async {
    await flow(tester, 'f_ilan_yayin', '/ilan-ver', (t) async {
      await tap(t, find.text('Tarım Makinesi').first);
      expect(find.text('Satılık Traktör'), findsWidgets);
      await tap(t, find.text('Devam Et'));
      await tap(t, find.text('Devam Et'));
      await tap(t, find.text('İlanı Yayınla'));
      expect(sessionListings.single.title, 'Satılık Traktör');
      expect(listingsOf([ListingKind.machinery]).first.title, 'Satılık Traktör');
      expect(find.text('Satılık Traktör'), findsWidgets);
    });
  });

  testWidgets('profil düzenleme adı her yerde değiştirir', (tester) async {
    await flow(tester, 'f_profil', '/profil', (t) async {
      await tap(t, find.text('Profili Düzenle'));
      await t.enterText(field('Ad soyad'), 'Ahmet Kaya');
      await tap(t, find.text('Kaydet'));
      expect(find.text('Ahmet Kaya'), findsOneWidget);
    });
  });

  testWidgets('kurumsal: üye daveti', (tester) async {
    await flow(tester, 'f_ekip', '/kurumsal', (t) async {
      await tap(t, find.text('Üye Davet Et').first);
      await t.enterText(field('Ad soyad'), 'Ayşe Kaya');
      await t.enterText(field('E-posta'), 'yanlis');
      await tap(t, find.text('Ekibe Ekle'));
      expect(find.text('Geçerli bir e-posta yaz'), findsOneWidget);
      await t.enterText(field('E-posta'), 'ayse@ornek.com');
      await tap(t, find.text('Ekibe Ekle'));
      expect(find.text('Davet bekliyor'), findsOneWidget);
    });
  });

  testWidgets('eğitim: ders penceresi ve soru sorma', (tester) async {
    await flow(tester, 'f_ders', '/egitim-danismanlik', (t) => tap(t, find.text('Öğrenmeye Başla')));
    await flow(tester, 'f_soru', '/egitim-danismanlik', (t) async {
      await tap(t, find.text('Soru Sor'));
      await t.enterText(field('Soru'), 'Gebe düveye hangi aşılar yapılır?');
      await tap(t, find.text('Soruyu Ekle'));
      expect(find.text('Yanıt bekliyor'), findsOneWidget);
    });
  });

  testWidgets('güven: uyuşmazlık kaydı, finans: hesap kaydı, yardım: destek formu', (tester) async {
    await flow(tester, 'f_uyusmazlik', '/guven-sistemi', (t) async {
      await tap(t, find.text('Kayıt Aç'));
      await t.enterText(field('İlan No'), '10482');
      await t.enterText(field('Açıklama'), 'Teslim edilen hayvanın küpesi ilandakiyle aynı değil.');
      await tap(t, find.text('Kaydı Oluştur'));
      expect(find.text('Kayıtların'), findsOneWidget);
    });
    await flow(tester, 'f_hesap', '/finansman', (t) async {
      await tap(t, find.text('Hesaplamayı Kaydet'));
      expect(find.text('Kayıtlı hesaplamalar'), findsOneWidget);
    });
    await flow(tester, 'f_destek_m', '/yardim', (t) => tap(t, find.text('Canlı destek')), size: ShotSize.mobile, theme: 'acik');
  });
}
