// Küçük araçlar: yem karışımı hesabı, sürüdeki hayvanı satışa çıkarma, fotoğrafı sürükleyip bırakma.
import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestFilterBuilder, SupabaseClient;
import 'package:tarimhayat_web/app/listing_form.dart';

import 'support/sunucu.dart';
import 'support/uygulama.dart';

/// Finans deposu gerçek olan sunucu: hesaplar [db] içinde JSON olarak durur.
class _FinanceServer extends FakeServer {
  final db = _Db();

  @override
  List<Override> get overrides => [
        for (final o in super.overrides)
          if (o.origin != financeRepositoryProvider) o,
        financeRepositoryProvider.overrideWithValue(FinanceRepository(db)),
      ];
}

class _Db extends Fake implements SupabaseClient {
  /// `save_calculation` işlevine gelen gövdeler.
  final saved = <Map<String, dynamic>>[];

  Map<String, dynamic> _row(Map<String, dynamic> p) => {...p, 'id': 'k${saved.indexOf(p)}', 'created_at': '2026-12-26T18:00:00Z'};

  @override
  PostgrestFilterBuilder<T> rpc<T>(String fn, {Map<String, dynamic>? params, dynamic get = false}) => _Reply(
        switch (fn) {
          'save_calculation' => _row((saved..add(params!['p'] as Map<String, dynamic>)).last),
          'my_calculations' => [for (final p in saved.reversed) if (p['kind'] == params!['p_kind']) _row(p)],
          _ => throw UnimplementedError(fn),
        } as T,
      );
}

class _Reply<T> extends Fake implements PostgrestFilterBuilder<T> {
  _Reply(this.value);

  final T value;

  @override
  Future<R> then<R>(FutureOr<R> Function(T value) onValue, {Function? onError}) => Future.value(value).then(onValue, onError: onError);
}

String _text(WidgetTester t, Finder f) => t.widget<EditableText>(f).controller.text;

/// [i]. yem satırını doldurur.
Future<void> _feed(WidgetTester t, int i, String name, String kg, String price, [String protein = '']) async {
  for (final (f, text) in [(field('${i + 1}. yem'), name), (field('Günlük miktar').at(i), kg), (field('Kilo fiyatı').at(i), price), (field('Ham protein').at(i), protein)]) {
    await t.enterText(f, text);
  }
  await settle(t);
}

/// Tarayıcının sürükle-bırak iletisi.
Future<void> _drag(WidgetTester t, String event, Object arguments) async {
  await t.binding.defaultBinaryMessenger.handlePlatformMessage('desktop_drop', const StandardMethodCodec().encodeMethodCall(MethodCall(event, arguments)), (_) {});
  await settle(t);
}

/// [size] baytlık [count] dosyayı bırakır.
Future<void> _drop(WidgetTester t, int count, int size) => _drag(t, 'performOperation_web', [
      for (var i = 0; i < count; i++)
        {'uri': 'blob:$i', 'children': <Object>[], 'data': Uint8List(1), 'name': '$i.jpg', 'type': 'image/jpeg', 'size': size, 'relativePath': '/$i.jpg', 'lastModified': 0},
    ]);

void main() {
  group('yem karışımı', () {
    test('protein ağırlıklı ortalamadır; bir yeminki bile bilinmiyorsa söylenmez', () {
      const alfalfa = (name: 'Yonca', kg: 5.0, price: 8.5, protein: 18.0);
      const straw = (name: 'Saman', kg: 2.5, price: 4.0, protein: null);
      const salt = (name: 'Tuz', kg: 0.0, price: 6.0, protein: null);
      const full = Ration([alfalfa, (name: 'Arpa', kg: 2.5, price: 12.0, protein: 12.0), salt]);
      expect((full.kg, full.cost, full.protein), (7.5, 72.5, 16.0), reason: 'verilmeyen yemin (0 kg) protein oranı aranmaz');
      const part = Ration([alfalfa, straw]);
      expect((part.cost, part.protein, part.withoutProtein.single), (52.5, null, 'Saman'));
      const none = Ration([]);
      expect((none.kg, none.cost, none.protein), (0.0, 0.0, null));
    });

    testWidgets('hesaplanır, kaydedilir ve listeden geri açılır', (t) async {
      final server = _FinanceServer();
      await openApp(t, '/finansman', server: server);
      await press(t, 'Yem Karışımı');
      expect(find.text('Karışımını yaz'), findsOneWidget);

      await t.enterText(field('Hayvan sayısı'), '20');
      await _feed(t, 0, 'Yonca', '5', '', '18');
      await press(t, 'Sitedeki en uygun: 8,33 TL/kg');
      await _feed(t, 1, 'Arpa kırması', '2,5', '12,4');
      expect(find.text('72,65 TL'), findsNWidgets(2));
      expect(find.text('1.453 TL'), findsOneWidget, reason: '20 hayvan, bir gün');
      expect(find.text('43.590 TL'), findsOneWidget, reason: '20 hayvan, 30 gün');
      expect(find.textContaining('7,5 kg yem  •  Protein için oranı eksik: Arpa kırması'), findsOneWidget);
      expect(find.text('%57'), findsOneWidget, reason: 'yoncanın maliyetteki payı');
      await t.enterText(field('Ham protein').at(1), '12');
      await settle(t);
      expect(find.textContaining('%16 ham protein'), findsOneWidget);

      // Yanlış yazılan satır yanında uyarılır, hesaba girmez, düzeltilmeden de kaydedilmez.
      await press(t, 'Yem Ekle');
      await _feed(t, 2, '', 'çok', '14.850');
      expect(find.text('Rakamla yaz'), findsOneWidget);
      expect(find.text('Tonun değil, kilonun fiyatını yaz'), findsOneWidget);
      expect(find.textContaining('eksik ya da yanlış yazılmış: 3. yem'), findsOneWidget);
      expect(find.text('72,65 TL'), findsNWidgets(2));
      await press(t, 'Hesaplamayı Kaydet');
      expect(toast('Önce eksik ya da yanlış yazılan yerleri düzelt.'), findsOneWidget);
      expect(server.db.saved, isEmpty);
      await tap(t, find.byTooltip('Kaldır').last);

      await press(t, 'Hesaplamayı Kaydet');
      final body = {...server.db.saved.single};
      expect(body.remove('client_id'), matches(RegExp(r'^[0-9a-f-]{36}$')));
      expect(body, {
        'kind': 'ration',
        'input': {
          'heads': 20,
          'feeds': [
            {'name': 'Yonca', 'kg': 5.0, 'price': 8.33, 'protein': 18.0},
            {'name': 'Arpa kırması', 'kg': 2.5, 'price': 12.4, 'protein': 12.0},
          ],
        },
        'result': {'cost_per_head': 72.65, 'kg_per_head': 7.5},
      });

      for (var i = 0; i < 2; i++) {
        await tap(t, find.byTooltip('Kaldır').first);
      }
      expect(find.text('Karışımını yaz'), findsOneWidget, reason: 'son satır silinince boş bir satır kalır');
      expect(_text(t, field('1. yem')), isEmpty);
      await press(t, 'Yonca, Arpa kırması');
      expect([_text(t, field('Hayvan sayısı')), _text(t, field('2. yem')), _text(t, field('Kilo fiyatı').at(0)), _text(t, field('Günlük miktar').at(1)), _text(t, field('Ham protein').at(1))], ['20', 'Arpa kırması', '8,33', '2,5', '12']);
      expect(find.text('72,65 TL'), findsNWidgets(2));
    });

    testWidgets('maliyeti besi hesabına, kaydırıcının sınırları içinde geçer', (t) async {
      await openApp(t, '/finansman', server: _FinanceServer());
      await press(t, 'Yem Karışımı');
      await _feed(t, 0, 'Besi Yemi', '8', '15,5');
      await press(t, 'Besi hesabında kullan');
      expect(find.text('124 TL'), findsOneWidget);
      expect(toast('Günlük yem gideri 124 TL olarak yazıldı.'), findsOneWidget);
      await press(t, 'Yem Karışımı');
      expect(_text(t, field('1. yem')), 'Besi Yemi', reason: 'sekme değişince yazılanlar durur');
      await t.enterText(field('Günlük miktar').at(0), '1');
      await settle(t);
      await press(t, 'Besi hesabında kullan');
      expect(toast('60 TL ile 350 TL arasında olabilir. 60 TL yazıldı.'), findsOneWidget);
    });
  });

  group('sürüden satışa', () {
    final now = DateTime(2026, 12, 26, 19);

    test('hayvanın kaydı formun alanlarına ve başlığa çevrilir', () {
      final heifer = herdListing(HerdAnimal(id: 'h', earTag: 'TR2500014482', species: 'cattle', breed: 'Simental', isFemale: true, group: HerdGroup.heifer, status: HerdStatus.pregnant, birthDate: DateTime(2024, 12, 27), expectedBirth: DateTime(2027, 3, 26)), now);
      expect(heifer.title, 'Simental düve, 2 yaşında');
      expect(heifer.specs.values, {
        'species': 'cattle', 'breed': 'Simental', 'gender': 'female', 'age_months': 23, 'weight_kg': null, 'daily_milk_liters': null, 'ear_tag_no': 'TR25 0001 4482', //
        'purposes': ['breeding'], 'pregnant': true, 'pregnancy_months': 6,
      });
      final fields = {for (final f in listingForms[ListingKind.animal]!.fields) f.key: f};
      expect(fields.keys, containsAll(heifer.specs.values.keys), reason: 'formda olmayan alan sessizce kaybolurdu');

      final goat = herdListing(const HerdAnimal(id: 'k', earTag: 'TR2500014482', species: 'goat', breed: 'Kıl Keçisi', isFemale: false, group: HerdGroup.other, status: HerdStatus.healthy), now);
      expect((goat.title, goat.specs.text('gender'), goat.specs.values['age_months'], goat.specs.list('purposes').length), ('Kıl Keçisi', 'male', null, 0));
      for (final species in ListingLabels.species.keys) {
        for (final group in HerdGroup.values) {
          final draft = herdListing(HerdAnimal(id: 'x', earTag: 'TR2500014482', species: species, isFemale: false, group: group, status: HerdStatus.healthy), now);
          expect(Validators.minLength(draft.title, 5, field: 'Başlık'), isNull);
          for (final p in draft.specs.list('purposes')) {
            expect(fields['purposes']!.options, contains(p));
          }
        }
      }
    });

    testWidgets('düğme formu doldurur, ilan hayvana bağlanır', (t) async {
      final app = await openApp(t, '/suru-yonetimi?sekme=hayvanlar');
      await press(t, 'Satışa Çıkar');
      expect(app.browser.url, '/ilan-ver?tur=animal&suru=a1');
      expect(find.text('Bilgiler sürü defterinden geldi'), findsOneWidget);
      expect(_text(t, field('İlan başlığı')), 'Simental inek, 4 yaşında');
      for (final step in ['Devam Et', 'Devam Et', 'İlanı Yayınla']) {
        await press(t, step);
      }
      final body = app.server.bodies['create']! as Map;
      expect(body['title'], 'Simental inek, 4 yaşında');
      expect(body['details'], {
        'species': 'cattle', 'breed': 'Simental', 'gender': 'female', 'age_months': 48, 'weight_kg': 512.5, 'quantity': null, 'daily_milk_liters': 24.5, 'ear_tag_no': 'TR25 0001 4482', //
        'purposes': ['dairy'], 'vaccinated': false, 'health_report': false, 'pedigree_registered': false, 'with_offspring': false, 'pregnant': false, 'pregnancy_months': null,
        'herd_animal_id': 'a1',
      });
    });

    testWidgets('kayıt açılamazsa form boş gelir, bağ gönderilmez', (t) async {
      final server = FakeServer();
      final app = await openApp(t, '/suru-yonetimi?sekme=hayvanlar', server: server);
      server.failure = const NotFoundFailure('Hayvan bulunamadı.');
      app.router.go('/ilan-ver?tur=animal&suru=silinmis');
      await settle(t);
      server.failure = null;
      expect(find.text('Hayvanın kaydı açılamadı'), findsOneWidget);
      expect(_text(t, field('İlan başlığı')), isEmpty);
      await t.enterText(field('İlan başlığı'), 'Satılık inek');
      for (final step in ['Devam Et', 'Devam Et', 'İlanı Yayınla']) {
        await press(t, step);
      }
      expect((server.bodies['create']! as Map)['details'], isNot(contains('herd_animal_id')));
    });

    testWidgets('düzenlemede bağ boşaltılmaz: alan hiç gönderilmez', (t) async {
      final app = await openApp(t, '/ilan-ver?duzenle=benim-animal');
      for (final step in ['Devam Et', 'Devam Et', 'Değişiklikleri Kaydet']) {
        await press(t, step);
      }
      expect((app.server.bodies['update']! as Map)['details'], isNot(contains('herd_animal_id')));
    });

    testWidgets('ziyaretçi önce giriş yapar, dönünce aynı hayvana gelir', (t) async {
      final app = await openApp(t, '/ilan-ver?tur=animal&suru=a1', server: FakeServer.visitor());
      await press(t, 'Giriş Yap');
      expect(Uri.parse(app.browser.url).queryParameters['donus'], '/ilan-ver?tur=animal&suru=a1');
    });
  });

  group('fotoğrafı sürükleyip bırakma', () {
    Future<Offset> open(WidgetTester t, Size size, String title) async {
      await openApp(t, '/ilan-ver', size: size);
      await t.enterText(field('İlan başlığı'), 'Satılık inek');
      await press(t, 'Devam Et');
      return t.getCenter(find.text(title));
    }

    testWidgets('dosya seçme penceresiyle aynı yoldan geçer', (t) async {
      final at = await open(t, desktop, 'Bilgisayarından fotoğraf seç ya da buraya sürükle');
      await _drag(t, 'entered', [at.dx, at.dy]);
      expect(find.text('Fotoğrafları buraya bırak'), findsOneWidget);
      await _drag(t, 'updated', [10.0, 10.0]);
      expect(find.text('Fotoğrafları buraya bırak'), findsNothing);
      await _drop(t, 1, 100);
      expect(t.takeException(), isNull, reason: 'alanın dışına bırakılan dosya eklenmez');

      await _drag(t, 'updated', [at.dx, at.dy]);
      await _drop(t, 8, 11 * 1024 * 1024);
      expect(toast('8 fotoğraf eklenmedi. En fazla 6 adet ve 10 MB.'), findsOneWidget);
      expect(find.text('Fotoğrafları buraya bırak'), findsNothing);

      await _drag(t, 'entered', [at.dx, at.dy]);
      await _drop(t, 1, 100);
      expect(t.takeException(), isUnsupportedError, reason: 'uygun dosya küçültmeye gider; o adım yalnızca tarayıcıda çalışır');
    });

    testWidgets('telefonda kapalıdır', (t) async {
      final at = await open(t, phone, 'Telefonundan fotoğraf seç');
      await _drag(t, 'entered', [at.dx, at.dy]);
      expect(find.text('Fotoğrafları buraya bırak'), findsNothing);
    });
  });
}
