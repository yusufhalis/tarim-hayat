// Finansman: hesaplar elle bulunmuş sonuçlarla karşılaştırılır; kaydetme ve hesaplar arası aktarma denenir.
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/finance/dial.dart';
import 'package:mobile/features/finance/fattening.dart';
import 'package:mobile/kit/kit.dart';

import 'support/uygulama.dart';

Finder _number(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is NumberRow && w.label == label, description: '"$label" sayısı'),
  matching: find.byType(EditableText),
);

Future<void> _type(WidgetTester t, Map<String, String> values) async {
  for (final MapEntry(key: label, :value) in values.entries) {
    await t.enterText(_number(label), value);
    await t.pump();
  }
  FocusManager.instance.primaryFocus?.unfocus();
  await settle(t);
}

String _text(WidgetTester t, String label) => t.widget<EditableText>(_number(label)).controller.text;

/// Etiketi [label] olan satırın değeri.
Finder _line(String label, String value) =>
    find.byWidgetPredicate((w) => w is DetailLine && w.label == label && w.value == value);

Future<void> _addFeed(WidgetTester t, String name, {required String kg, required String price, String? protein}) async {
  await press(t, 'Yem Ekle');
  await t.enterText(field('Yem'), name);
  await t.enterText(field('Günlük miktar'), kg);
  await t.enterText(field('Kilo fiyatı'), price);
  if (protein != null) await t.enterText(field('Ham protein (isteğe bağlı)'), protein);
  await settle(t);
  await press(t, 'Karışıma Ekle');
}

void main() {
  testWidgets('kredi: 100.000 TL, 12 ay, aylık %1 → taksit 8.884,88 TL; sınır dışı tutar kaydedilmez', (t) async {
    final app = await openApp(t, '/finansman');
    await _type(t, {'Kredi tutarı': '9000000', 'Vade': '12', 'Aylık faiz oranı': '1'});
    expect(find.text('En az 50.000 TL, en çok 5.000.000 TL olabilir'), findsOne);
    await press(t, 'Kaydet');
    expect(app.server.called('saveCalculation'), isEmpty);

    // 100.000 × 0,01 × 1,01¹² / (1,01¹² − 1) = 8.884,8789
    await _type(t, {'Kredi tutarı': '100000'});
    expect(find.text('8.885 TL'), findsOne);
    expect(_line('Toplam geri ödeme', '106.619 TL'), findsOne);
    await press(t, 'Kaydet');
    expect(app.server.called('saveCalculation'), ['saveCalculation(loan)']);
    expect(app.server.bodies['saveCalculation'], {
      'input': {'amount': 100000.0, 'months': 12, 'monthly_rate': 1.0},
      'result': {'installment': 8884.88, 'total': 106618.55},
    });

    // Kayıtlı hesap değerleriyle geri açılır.
    await press(t, '2.500.000 TL');
    expect(_text(t, 'Kredi tutarı'), '2.500.000');
    expect(_text(t, 'Aylık faiz oranı'), '3,25');
  });

  testWidgets('besi: elle hesaplanan kâr ekrana ve kayda aynı gelir', (t) async {
    final app = await openApp(t, '/finansman?sekme=besi');
    await _type(t, {
      'Hayvan sayısı': '10',
      'Alış fiyatı (baş)': '50000',
      'Alış ağırlığı': '200',
      'Günlük canlı ağırlık artışı': '1',
      'Besi süresi': '100',
      'Günlük yem gideri (baş)': '100',
      'Canlı satış fiyatı': '300',
    });
    // Gelir 300 kg × 300 TL × 10 = 900.000; gider (500.000 alış + 100.000 yem) × 1,06 = 636.000.
    expect(find.text('264.000 TL'), findsOne);
    expect(_line('Baş başına', '26.400 TL'), findsOne);
    expect(_line('Satış ağırlığı', '300 kg'), findsOne);
    await press(t, 'Kaydet');
    expect((app.server.bodies['saveCalculation']! as Map)['result'], {
      'profit': 264000.0,
      'cost': 636000.0,
      'income': 900000.0,
    });
  });

  testWidgets('yem karışımının gideri besi hesabına taşınır; besinin sınırı altındaysa söylenir', (t) async {
    final app = await openApp(t, '/finansman?sekme=yem');
    await press(t, 'Yem Ekle');
    await t.enterText(field('Günlük miktar'), '0');
    await t.enterText(field('Kilo fiyatı'), '9,5');
    await press(t, 'Karışıma Ekle');
    expect(find.text('Sıfırdan büyük bir miktar yaz'), findsOne);
    await app.back();

    await _addFeed(t, 'Arpa', kg: '5', price: '9,5', protein: '12');
    await press(t, 'Besi hesabında kullan');
    expect(toast('60 TL yazıldı.'), findsOne);
    expect(_text(t, 'Günlük yem gideri (baş)'), '60');

    // 5 × 9,50 + 4 × 10 = 87,50 TL; protein (5 × 12 + 4 × 17) / 9 = %14,2.
    await press(t, 'Yem Karışımı');
    await _addFeed(t, 'Yonca', kg: '4', price: '10', protein: '17');
    expect(find.text('87,50 TL'), findsOne);
    expect(_line('Ham protein', '%14,2'), findsOne);
    await _type(t, {'Hayvan sayısı': '20'});
    expect(_line('20 baş, günde', '1.750 TL'), findsOne);
    expect(_line('20 baş, 30 günde', '52.500 TL'), findsOne);
    await press(t, 'Kaydet');
    expect((app.server.bodies['saveRation']! as Map)['heads'], 20);
    expect((app.server.bodies['saveRation']! as Map)['feeds'], [
      (name: 'Arpa', kg: 5.0, price: 9.5, protein: 12.0),
      (name: 'Yonca', kg: 4.0, price: 10.0, protein: 17.0),
    ]);

    await press(t, 'Besi hesabında kullan');
    expect(toast('Günlük yem gideri 87,50 TL olarak yazıldı.'), findsOne);
    expect(_text(t, 'Günlük yem gideri (baş)'), '87,5');
  });

  testWidgets('aradan yem silinse de adsız yemlerin numarası karışmaz', (t) async {
    await openApp(t, '/finansman?sekme=yem');
    await _addFeed(t, '', kg: '1', price: '9');
    await _addFeed(t, '', kg: '2', price: '9');
    await press(t, '1. yem');
    await press(t, 'Kaldır');
    await _addFeed(t, '', kg: '3', price: '9');
    expect(find.text('2. yem'), findsOne);
    expect(find.text('3. yem'), findsOne);
  });

  testWidgets('ziyaretçi hesap yapar; kaydetmek için girişe yönlendirilir, yazdıkları durur', (t) async {
    final app = await openApp(t, '/finansman', server: FakeServer.visitor());
    await _type(t, {'Kredi tutarı': '250000'});
    await press(t, 'Kaydet');
    expect(app.location, '/giris');
    expect(app.server.called('saveCalculation'), isEmpty);
    await app.back();
    expect(_text(t, 'Kredi tutarı'), '250.000');

    await press(t, 'Kaydet');
    app.server.session('me');
    await settle(t);
    if (app.location == '/giris') await app.back();
    expect(_text(t, 'Kredi tutarı'), '250.000', reason: 'giriş yapınca');
    app.server.session(null);
    await settle(t);
    expect(_text(t, 'Kredi tutarı'), isNot('250.000'), reason: 'üye çıkınca');
  });

  test('kayıtlı besi hesabında satış fiyatının kuruşu durur', () {
    final saved = SavedCalculation(
      id: 'c',
      kind: 'fattening',
      input: const {'heads': 10, 'days': 200, 'buy_price': 60000, 'sell_price_kg': 267.5},
      result: const {'profit': 1000},
      createdAt: DateTime(2026),
    );
    expect(Fattening.describe(saved).$2, contains('satış 267,50 TL/kg'));
  });

  testWidgets('küçük telefonda klavye açıkken sonuç klavyenin hemen üstünde, yazılan alan görünür kalır', (t) async {
    const keyboard = 290.0;
    final errors = await collectErrors(() async {
      await openApp(t, '/finansman', size: smallPhone, textScale: 1.35);
      await tap(t, _number('Kredi tutarı'));
      t.view.viewInsets = const FakeViewPadding(bottom: keyboard);
      await settle(t);
    });
    expect(errors, isEmpty);
    final bar = t.getRect(find.byType(BottomActions));
    expect(bar.bottom, smallPhone.height);
    expect(t.getRect(find.text('Kaydet')).bottom, inInclusiveRange(250, smallPhone.height - keyboard));
    expect(t.getRect(_number('Kredi tutarı')).bottom, lessThan(bar.top));
  });
}
