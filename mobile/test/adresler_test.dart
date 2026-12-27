// Sunucunun bildirimlerde, e-postalarda ve kayıtlı aramalarda yolladığı web adresleri telefonda da açılmalı.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/links.dart';

import 'support/uygulama.dart';

void main() {
  test('web adresinin telefondaki karşılığı', () {
    const pairs = {
      '/': '/ana-sayfa',
      '/ilanlar/hayvan': '/ilanlar',
      '/ilanlar/hayvan?irk=simental': '/ilanlar/hayvan?irk=simental',
      '/mesajlar': '/mesajlar',
      '/mesajlar?sohbet=c1': '/sohbet/c1',
      '/profil': '/profil',
      '/profil?sekme=ilanlarim': '/ilanlarim',
      '/profil?sekme=favoriler': '/favorilerim',
      '/profil?sekme=ayarlar': '/ayarlar',
      '/egitim-danismanlik?soru=q1': '/egitim/soru/q1',
      '/egitim-danismanlik?kurs=buzagi-bakimi': '/egitim/kurs/buzagi-bakimi',
      '/guven-sistemi?kayit=d1': '/uyusmazlik/d1',
      '/yardim?talep=t1': '/talep/t1',
      '/veteriner-hizmetleri?acil=e1': '/veteriner-hizmetleri?acil=e1',
      '/suru-yonetimi?sekme=takvim': '/suru-yonetimi?sekme=takvim',
      '/kurumsal?davet=t1': '/kurumsal?davet=t1',
    };
    expect({for (final from in pairs.keys) from: phoneAddress(from)}, pairs);
  });

  testWidgets('sekme adresi alt menüde açılır, öteki sayfalar geri tuşuyla kapanır', (t) async {
    final app = await openApp(t, '/ana-sayfa');
    Future<void> open(String address) async {
      openAddress(t.element(find.byType(Scaffold).first), address);
      await settle(t);
    }

    await open('/profil');
    expect(app.location, '/profil');
    await open('/yardim?talep=t1');
    expect(app.location, '/talep/t1');
    await app.back();
    expect(app.location, '/profil');
    await app.back();
    expect(app.location, '/ana-sayfa', reason: 'geri tuşu önce ana sayfaya döner');
  });

  testWidgets('karşılama yalnızca ilk açılışta gelir', (t) async {
    final first = await openApp(t, '/ana-sayfa', server: FakeServer.visitor(), prefs: {'th_karsilandi': false});
    expect(first.location, '/karsilama');
    final next = await openApp(t, '/ana-sayfa', server: FakeServer.visitor());
    expect(next.location, '/ana-sayfa');
  });

  testWidgets('olmayan sayfa ana sayfaya yol gösterir', (t) async {
    final app = await openApp(t, '/olmayan-sayfa');
    await press(t, 'Ana Sayfaya Dön');
    expect(app.location, '/ana-sayfa');
  });
}
