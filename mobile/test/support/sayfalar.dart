// Uygulamanın bütün ekranları ve hepsini açan ortak deneme.
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/kit/kit.dart';

import '../../../apps/web/test/support/veri.dart' as veri;
import 'uygulama.dart';

const _signIn = 'giriş yap';

/// Adres → ekran çizilince görünmesi gereken metin (üye, ziyaretçi).
const screens = <String, (String, String)>{
  '/karsilama': ('Giriş Yap', 'Giriş Yap'),
  '/giris': ('Çiftliğinde bugün', 'Tekrar hoş geldin'),
  '/kayit': ('Çiftliğinde bugün', 'Seni tanıyalım'),
  '/sifre-yenile': ('Şifreyi Kaydet', 'Bağlantı geçersiz'),
  '/onay?kod=a1b2': ('E-postamı Onayla', 'E-postamı Onayla'),
  '/ana-sayfa': ('Mehmet', 'Çiftliğin burada görünsün'),
  '/ara': ('Uygulamada bul', 'Uygulamada bul'),
  '/bildirimler': ('Bildirimler', _signIn),
  '/ilanlar': ('Hayvan Alım-Satım', 'Hayvan Alım-Satım'),
  '/ilanlar/hayvan?q=simantal': ('yazımı benzeyen ilanlar', 'Bütün pazarlarda aranıyor'),
  '/ilanlar/hayvan?kategori=B%C3%BCy%C3%BCkba%C5%9F&irk=simental&cinsiyet=disi&asili=1&min=10000&max=200000&il=46': (
    'Filtre (',
    'Filtre (',
  ),
  '/ilan/ilan-animal': ('Teklif Ver', 'Teklif Ver'),
  '/ilan/benim-animal': ('Yayından Kaldır', 'Teklif Ver'),
  '/ilan/ilan-machinery': ('Teklif Ver', 'Teklif Ver'),
  '/ilan/ilan-rental': ('Gün Seç', 'Gün Seç'),
  '/ilan/benim-rental': ('Seçili Günleri Kapat', 'Teklif İste'),
  '/ilan/ilan-feed': ('Toplu sipariş teklifi', 'Toplu sipariş teklifi'),
  '/ilan/ilan-job': ('Başvur', 'Başvur'),
  '/ilan/ilan-vet': ('Randevu Al', 'Randevu Al'),
  '/ilan/ilan-transport': ('Taşıma', 'Taşıma'),
  '/ilan/ilan-other': ('Teklif Ver', 'Teklif Ver'),
  '/uye/u2': ('ilan', 'ilan'),
  '/uye/me': ('ilan', 'ilan'),
  '/uye/u3': ('Bu hesap askıya alındı', 'Bu hesap askıya alındı'),
  '/karsilastir': ('Henüz ilan seçmedin', 'Henüz ilan seçmedin'),
  '/makine-pazari': ('Satılık', 'Satılık'),
  '/makine-pazari?sekme=tum&kategori=Trakt%C3%B6r&marka=Claas&yil=2015&min=5000&max=9000000': ('Filtre (', 'Filtre ('),
  '/kiralama': ('Makine Kiralama', 'Makine Kiralama'),
  '/yem-ve-urunler': ('Yem', 'Yem'),
  '/yem-ve-urunler?sekme=diger&nakliye=1': ('Yem', 'Yem'),
  '/coban-ilanlari': ('İş Veren', 'İş Veren'),
  '/coban-ilanlari?sekme=arayan': ('İş Arayan', 'İş Arayan'),
  '/veteriner-hizmetleri': ('Hekimlere haber verildi', 'Acil Hekim Çağır'),
  '/veteriner-hizmetleri?acil=yok&hizmet=ultrasound': ('Bu çağrı artık açık değil', 'Acil Hekim Çağır'),
  '/nakliye-agi': ('Nereden', 'Nereden'),
  '/nakliye-agi?nereden=46&nereye=3&sekme=urun&bos=1': ('Tahmini ücret', 'Tahmini ücret'),
  '/ilan-ver': ('İlan Bilgileri', _signIn),
  '/ilan-ver?tur=job&side=seeker': ('İş arıyorum', _signIn),
  '/ilan-ver?duzenle=benim-animal': ('İlan', _signIn),
  '/ilan-ver?duzenle=ilan-animal': ('Bu ilanı düzenleyemezsin', _signIn),
  '/ilanlarim': ('İlanlarım', _signIn),
  '/favorilerim': ('Favori', 'Favori'),
  '/kayitli-aramalar': ('Kayıtlı', _signIn),
  '/ayarlar': ('Ayarlar', _signIn),
  '/mesajlar': ('Sohbet', 'Mesajların burada'),
  '/mesajlar?sekme=teklif': ('Teklif', 'Mesajların burada'),
  '/sohbet/c1': ('Tamam, düşünüp döneceğim', _signIn),
  '/suru-yonetimi': ('Sürü', 'Sürü defterin seni bekliyor'),
  '/suru-yonetimi?sekme=hayvanlar': ('Hayvan', _signIn),
  '/suru-yonetimi?sekme=takvim': ('Takvim', _signIn),
  '/suru-yonetimi?sekme=gelir-gider': ('Gelir', _signIn),
  '/suru-yonetimi/hayvan-ekle': ('Küpe', _signIn),
  '/suru-yonetimi/hayvan/a1/duzenle': ('Küpe', _signIn),
  '/suru-yonetimi/hayvan/a1': ('Sarıkız', _signIn),
  '/finansman': ('Kredi', 'Kredi'),
  '/piyasa-raporlari': ('Piyasa', 'Piyasa'),
  '/egitim-danismanlik': ('Eğitim', 'Eğitim'),
  '/egitim/kurs/buzagi-bakimi': ('2 / 3', '2 / 3'),
  '/egitim/soru/q1': ('2 yanıt', _signIn),
  '/guven-sistemi': ('Güven Sistemi', 'Güven Sistemi'),
  '/uyusmazlik/d1': ('Kayıt #77', _signIn),
  '/profil': ('Karanlık Ekran Modu', 'Karanlık Ekran Modu'),
  '/profil/duzenle': ('Ad', _signIn),
  '/kurumsal': ('Ekip', 'Kurumsal hesabın burada'),
  '/kurumsal?davet=t1': ('Daveti Kabul Et', 'Giriş Yap ve Katıl'),
  '/yardim': ('Yardım', 'Yardım'),
  '/talep/t1': ('#512', _signIn),
  '/kvkk': ('Veri sorumlusu', 'Veri sorumlusu'),
  '/admin': ('Yönetim Paneli', 'Bu alan ekibe özel'),
  '/olmayan-sayfa': ('Bu sayfa artık yok', 'Bu sayfa artık yok'),
};

/// Bütün verisi olan üye (ekipte yönetici, kurumunda sahip) ya da ziyaretçi.
FakeServer fullServer({required bool signedIn}) =>
    (signedIn ? FakeServer(account: veri.account(admin: true, orgRole: OrgRole.owner)) : FakeServer.visitor())
      ..organization = veri.organization(OrgRole.owner);

/// Ekranları gündüz normal telefonda, gece küçük telefonda ve büyük yazıyla sonuna kadar kaydırarak açar.
/// Çizim hatası, taşma, takılan yükleme ve eksik içerik testi düşürür.
void testAllScreens({required bool signedIn}) {
  for (final MapEntry(key: path, value: (member, visitor)) in screens.entries) {
    testWidgets('${signedIn ? 'üye' : 'ziyaretçi'} $path', (t) async {
      final problems = <String>[];
      for (final small in [false, true]) {
        final errors = await collectErrors(() async {
          await openApp(
            t,
            path,
            server: fullServer(signedIn: signedIn),
            size: small ? smallPhone : phone,
            textScale: small ? 1.35 : 1,
            dark: small,
          );
          problems.addAll(screenProblems(small ? null : (signedIn ? member : visitor)));
          await scrollThrough(t);
        });
        problems.addAll([for (final e in errors) '${small ? 'küçük telefon' : 'telefon'}: $e']);
      }
      expect(problems, isEmpty);
    });
  }
}

/// Açık ekranda [text] görünmüyorsa ya da ekran takıldıysa sorunlar.
List<String> screenProblems(String? text) => [
  if (text != null && find.textContaining(text, findRichText: true).evaluate().isEmpty) '"$text" görünmüyor',
  // Uzun listenin sonundaki alçak gösterge sıradaki sayfayı bekler; takılma sayılmaz.
  if (find.byWidgetPredicate((w) => w is LoadingBox && w.height >= 100).evaluate().isNotEmpty ||
      find.byType(Shimmer).evaluate().isNotEmpty)
    'yüklenirken takıldı',
  if (find.byType(ErrorWidget).evaluate().isNotEmpty) 'hata kutusu var',
];
