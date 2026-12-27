// Boş veri ve ulaşılamayan sunucu: sayfa çökmemeli, ne olduğunu söylemeli ve
// "Yeniden Dene" gerçekten yeniden denemeli.
import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/sayfalar.dart';
import 'support/sunucu.dart';
import 'support/uygulama.dart';
import 'support/veri.dart' as veri;

/// Yeni üyenin boş sayfalarında görünmesi gereken yönlendirme.
const _emptyText = {
  '/': 'Vitrin ilk ilanını bekliyor',
  '/ana-sayfa': 'Henüz yayında ilan yok',
  '/ilanlar/hayvan': 'Burada henüz ilan yok',
  '/ilan/ilan-animal': 'Fiyat sorunuz',
  '/uye/u2': 'Yayında ilan yok',
  '/makine-pazari': 'Burada henüz ilan yok',
  '/yem-ve-urunler': 'Fiyatı belli yem ilanları geldikçe',
  '/veteriner-hizmetleri': 'Acil Hekim Çağır',
  '/nakliye-agi?nereden=46&nereye=3&sekme=urun&bos=1': 'Yeterli ilan yok',
  '/suru-yonetimi': 'Sürü defterin hazır',
  '/suru-yonetimi?sekme=hayvanlar': 'Sürü defterin hazır',
  '/suru-yonetimi?sekme=takvim': 'Planlanmış iş yok',
  '/suru-yonetimi?sekme=gelir-gider': 'Bu ay kayıt yok',
  '/piyasa-raporlari': 'Piyasa verisi henüz yok',
  '/mesajlar': 'Henüz mesajın yok',
  '/mesajlar?sohbet=c1': 'Sohbeti sen başlat',
  '/egitim-danismanlik': 'Dersler hazırlanıyor',
  '/egitim-danismanlik?kurs=buzagi-bakimi': 'Bu dersin içeriği hazırlanıyor',
  '/egitim-danismanlik?soru=q1': 'Henüz yanıt yok',
  '/guven-sistemi': 'Numaranı SMS koduyla doğrula',
  '/profil': 'Henüz ilanın yok',
  '/profil?sekme=favoriler': 'Henüz favorin yok',
  '/profil?sekme=ayarlar': 'Kimseyi engellemedin',
  '/kurumsal': 'Kurumsal hesabını aç',
  '/yardim': 'Henüz soru eklenmedi',
  '/admin': 'Bu alan ekibe özel',
};

/// Sunucudan veri beklemeyen ya da hatayı bilerek göstermeyen sayfalar.
const _needsNothing = {'/', '/sifre-yenile', '/onay?kod=a1b2', '/karsilastir', '/ilan-ver', '/ilan-ver?tur=job&side=seeker', '/kvkk', '/olmayan-sayfa'};

/// Kayıt bulunamayınca görünen metin.
const _missing = {
  '/ilan/yok': 'İlan bulunamadı',
  '/ilan-ver?duzenle=yok': 'İlan bulunamadı.',
  '/uye/yok': 'Üye bulunamadı',
  '/mesajlar?sohbet=yok': 'Sohbet bulunamadı.',
  '/yardim?talep=yok': 'Destek talebi bulunamadı.',
  '/kurumsal?davet=bozuk': 'Davet geçerli değil',
};

void main() {
  group('boş veri', () {
    for (final path in pages.keys) {
      testWidgets(path, (t) async {
        final problems = <String>[];
        for (final size in [phone, desktop]) {
          final errors = await collectErrors(() => openApp(t, path, server: FakeServer(empty: true), size: size));
          problems.addAll([for (final e in [...errors, ...pageProblems(_emptyText[path])]) '${size.width.round()} px: $e']);
          if (find.text('Yeniden Dene').evaluate().isNotEmpty) problems.add('boş yanıt hata sayılmış');
        }
        expect(problems, isEmpty);
      });
    }
  });

  group('sunucuya ulaşılamıyor', () {
    for (final MapEntry(key: path, value: (text, _)) in pages.entries) {
      testWidgets(path, (t) async {
        final server = FakeServer(account: veri.account(admin: true, orgRole: OrgRole.owner), failure: const NetworkFailure())..organization = veri.organization(OrgRole.owner);
        final errors = await collectErrors(() async {
          await openApp(t, path, server: server, size: phone);
          await settleRetries(t);
        });
        expect([...errors, ...pageProblems(null)], isEmpty);
        final retry = find.text('Yeniden Dene');
        expect(retry, _needsNothing.contains(path) ? findsNothing : findsWidgets);

        // Bağlantı gelince düğmeler sayfayı toparlamalı.
        server.failure = null;
        for (var i = 0; i < 12 && retry.evaluate().isNotEmpty; i++) {
          await tap(t, retry.first);
        }
        expect(retry, findsNothing);
        // Sohbetin ilk mesajı ancak oraya kaydırılınca çizilir.
        await scrollLists(t);
        if (!_needsNothing.contains(path)) expect(pageProblems(text), isEmpty);
      });
    }

    testWidgets('masaüstünde de çökmez', (t) async {
      for (final path in ['/ana-sayfa', '/ilanlar/hayvan', '/mesajlar', '/suru-yonetimi?sekme=takvim', '/guven-sistemi', '/admin']) {
        final errors = await collectErrors(() async {
          await openApp(t, path, server: FakeServer(failure: const UnknownFailure()));
        });
        expect([...errors, ...pageProblems(null)], isEmpty, reason: path);
        expect(find.text('Beklenmeyen bir hata oluştu. Yeniden dene.'), findsWidgets, reason: path);
      }
    });
  });

  testWidgets('bulunamayan kayıt', (t) async {
    for (final MapEntry(key: path, value: text) in _missing.entries) {
      final errors = await collectErrors(() => openApp(t, path));
      expect([...errors, ...pageProblems(text)], isEmpty, reason: path);
    }
  });
}
