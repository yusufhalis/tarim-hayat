// Tarayıcının geri tuşu: önce açık pencere kapanır, sonra formun önceki adımı açılır, en son sayfa değişir.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/uygulama.dart';

void main() {
  /// Geri tuşuna basar; tuş bir soru penceresi açabildiği için yanıtı beklenmez.
  Future<void> back(WidgetTester t, App app) async {
    unawaited(app.browser.back());
    await settle(t);
  }

  testWidgets('ilan formunda önceki adıma döner, yazılanlar silinmeden önce sorar', (t) async {
    final app = await openApp(t, '/ilanlar/hayvan');
    await press(t, 'İlan Ver');
    await t.enterText(field('İlan başlığı'), 'Satılık Simental Düve');
    await press(t, 'Devam Et');
    expect(find.text('Fotoğraf Ekle'), findsOneWidget);

    await back(t, app);
    expect(app.browser.url, '/ilan-ver');
    expect(t.widget<EditableText>(field('İlan başlığı')).controller.text, 'Satılık Simental Düve');

    await back(t, app);
    expect(find.text('İlan formundan çıkılsın mı?'), findsOneWidget);
    await press(t, 'Vazgeç');
    expect(app.browser.url, '/ilan-ver');
    expect(t.widget<EditableText>(field('İlan başlığı')).controller.text, 'Satılık Simental Düve');

    await back(t, app);
    await press(t, 'Çık');
    expect(app.browser.url, '/ilanlar/hayvan');
    expect(find.text('Hayvan Alım-Satım'), findsWidgets);
    expect(find.text('İlan başlığı'), findsNothing);
  });

  testWidgets('boş ilan formundan sormadan çıkar', (t) async {
    final app = await openApp(t, '/ilanlar/hayvan');
    await press(t, 'İlan Ver');
    await back(t, app);
    expect(app.browser.url, '/ilanlar/hayvan');
    expect(find.text('İlan başlığı'), findsNothing);
  });

  testWidgets('telefonda açık menüyü kapatır, sayfa yerinde kalır', (t) async {
    final app = await openApp(t, '/ana-sayfa', size: phone);
    app.router.go('/yardim');
    await settle(t);
    await t.tap(find.byTooltip('Menü'));
    await settle(t);
    expect(find.byType(Drawer), findsOneWidget);
    await back(t, app);
    expect(find.byType(Drawer), findsNothing);
    expect(app.browser.url, '/yardim');
    await back(t, app);
    expect(app.browser.url, '/ana-sayfa');
  });

  testWidgets('açık pencereyi kapatır, sayfa yerinde kalır', (t) async {
    final app = await openApp(t, '/ana-sayfa');
    await press(t, 'Yardım Merkezi');
    await press(t, 'Bize yaz');
    expect(find.byType(AlertDialog), findsOneWidget);
    await back(t, app);
    expect(find.byType(AlertDialog), findsNothing);
    expect(app.browser.url, '/yardim');
  });
}
