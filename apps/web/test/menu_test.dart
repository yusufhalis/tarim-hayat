// Sol menü, üst çubuk ve bildirim kutusu.
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/sunucu.dart';
import 'support/uygulama.dart';
import 'support/veri.dart' as veri;

/// Menüdeki satır (aynı yazı sayfa başlığında da geçebilir; menü ağaçta önce gelir).
Finder _row(String label) => find.text(label).first;

void main() {
  testWidgets('açık sayfanın satırına dokununca sayfa ilk hâline döner', (t) async {
    final app = await openApp(t, '/suru-yonetimi');
    await t.tap(find.text('Hayvanlar').first);
    await settle(t);
    expect(find.text('Tedavide'), findsWidgets);
    final history = app.browser.history.length;

    await t.tap(_row('Sürü Yönetimi'));
    await settle(t);
    expect(find.text('Tedavide'), findsNothing);
    expect(app.browser.url, '/suru-yonetimi');
    expect(app.browser.history, hasLength(history), reason: 'Geri tuşu aynı sayfada iki kez durmamalı');
  });

  testWidgets('alçak ekranda seçili satır görünür', (t) async {
    await openApp(t, '/guven-sistemi', size: const Size(1280, 560));
    final row = t.getRect(_row('Güven Sistemi'));
    expect(row.bottom, lessThanOrEqualTo(t.getRect(_row('Yardım Merkezi')).top));
    expect(row.top, greaterThan(t.getRect(_row('İlan Ver')).bottom));
  });

  testWidgets('Kurumsal Panel satırını yalnızca kurumu olan üye görür', (t) async {
    await openApp(t, '/yardim', server: FakeServer(account: veri.account(orgRole: OrgRole.viewer)));
    expect(find.text('Kurumsal Panel'), findsOneWidget);
    await openApp(t, '/yardim');
    expect(find.text('Kurumsal Panel'), findsNothing);
  });

  for (final width in [360.0, 600.0, 1024.0]) {
    for (final visitor in [true, false]) {
      testWidgets('üst çubuk büyük yazıda sığar: ${width.round()} px, ${visitor ? 'ziyaretçi' : 'üye'}', (t) async {
        t.platformDispatcher.textScaleFactorTestValue = 1.3;
        await openApp(t, '/yardim', size: Size(width, 780), server: visitor ? FakeServer.visitor() : FakeServer());
        expect(t.takeException(), isNull);
      });
    }
  }
}
