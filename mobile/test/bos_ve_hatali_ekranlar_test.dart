// Boş veri, ulaşılamayan sunucu ve bulunamayan kayıt: ekran çökmemeli, ne olduğunu söylemeli
// ve "Yeniden Dene" gerçekten yeniden denemeli.
import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/sayfalar.dart';
import 'support/uygulama.dart';

/// Yeni üyenin boş ekranlarında görünmesi gereken yönlendirme.
const _emptyText = {
  '/ana-sayfa': 'Henüz yayında ilan yok',
  '/ilanlar': 'Burada henüz ilan yok',
  '/uye/u2': 'Yayında ilan yok',
  '/makine-pazari': 'Burada henüz ilan yok',
  '/veteriner-hizmetleri': 'Acil Hekim Çağır',
  '/suru-yonetimi?sekme=takvim': 'Planlanmış iş yok',
  '/suru-yonetimi?sekme=gelir-gider': 'Bu ay kayıt yok',
  '/piyasa-raporlari': 'Piyasa verisi henüz yok',
  '/mesajlar': 'Henüz mesajın yok',
  '/sohbet/c1': 'Sohbeti sen başlat',
  '/egitim-danismanlik': 'Dersler hazırlanıyor',
  '/egitim/soru/q1': 'Henüz yanıt yok',
  '/ilanlarim': 'Henüz ilanın yok',
  '/favorilerim': 'Henüz favorin yok',
  '/kurumsal': 'Kurumsal hesabını aç',
  '/yardim': 'Henüz soru eklenmedi',
  '/admin': 'Bu alan ekibe özel',
};

/// Sunucudan veri beklemeyen ya da hatayı bilerek göstermeyen ekranlar.
const _needsNothing = {
  '/karsilama',
  '/giris',
  '/kayit',
  '/sifre-yenile',
  '/onay?kod=a1b2',
  '/ara',
  '/karsilastir',
  '/ilan-ver',
  '/ilan-ver?tur=job&side=seeker',
  '/suru-yonetimi/hayvan-ekle',
  '/kvkk',
  '/olmayan-sayfa',
};

/// Kayıt bulunamayınca görünen metin.
const _missing = {
  '/ilan/yok': 'İlan bulunamadı',
  '/ilan-ver?duzenle=yok': 'İlan bulunamadı',
  '/uye/yok': 'Üye bulunamadı',
  '/sohbet/yok': 'Sohbet bulunamadı',
  '/talep/yok': 'Destek talebi bulunamadı',
  '/kurumsal?davet=bozuk': 'Davet geçerli değil',
};

void main() {
  group('boş veri', () {
    for (final path in screens.keys) {
      testWidgets(path, (t) async {
        final errors = await collectErrors(() async {
          await openApp(t, path, server: FakeServer(empty: true), size: smallPhone);
          await scrollThrough(t);
        });
        await openApp(t, path, server: FakeServer(empty: true));
        expect([...errors, ...screenProblems(_emptyText[path])], isEmpty);
        expect(find.text('Yeniden Dene'), findsNothing, reason: 'boş yanıt hata sayılmış');
      });
    }
  });

  group('sunucuya ulaşılamıyor', () {
    for (final MapEntry(key: path, value: (text, _)) in screens.entries) {
      testWidgets(path, (t) async {
        final server = fullServer(signedIn: true)..failure = const NetworkFailure();
        final errors = await collectErrors(() async {
          await openApp(t, path, server: server);
          await settleRetries(t);
        });
        expect([...errors, ...screenProblems(null)], isEmpty);
        final retry = find.text('Yeniden Dene');
        expect(retry, _needsNothing.contains(path) ? anything : findsWidgets);

        // Bağlantı gelince düğmeler ekranı toparlamalı.
        server.failure = null;
        for (var i = 0; i < 12 && retry.evaluate().isNotEmpty; i++) {
          await tap(t, retry.first);
        }
        expect(retry, findsNothing);
        if (!_needsNothing.contains(path)) expect(screenProblems(text), isEmpty);
      });
    }
  });

  testWidgets('bulunamayan kayıt', (t) async {
    for (final MapEntry(key: path, value: text) in _missing.entries) {
      final errors = await collectErrors(() => openApp(t, path));
      expect([...errors, ...screenProblems(text)], isEmpty, reason: path);
    }
  });
}
