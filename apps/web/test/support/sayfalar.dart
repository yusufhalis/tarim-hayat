// Uygulamanın bütün sayfaları ve hepsini açan ortak deneme.
import 'package:core_domain/core_domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:tarimhayat_web/app/app_state.dart';
import 'package:tarimhayat_web/widgets/feedback.dart';

import 'sunucu.dart';
import 'uygulama.dart';
import 'veri.dart' as veri;

const _signIn = 'giriş yap';

/// Adres → sayfa çizilince görünmesi gereken metin (üye, ziyaretçi).
const pages = <String, (String, String)>{
  '/': ('Panom', 'Öne çıkan ilanlar'),
  '/giris': ('Merhaba Mehmet', 'Tekrar hoş geldin'),
  '/kayit': ('Merhaba Mehmet', 'Seni tanıyalım'),
  '/sifre-yenile': ('Şifreyi Kaydet', 'Bağlantı geçersiz'),
  '/onay?kod=a1b2': ('E-postamı Onayla', 'E-postamı Onayla'),
  '/ana-sayfa': ('Merhaba Mehmet', 'Çiftliğin burada görünür'),
  '/ilanlar': ('Hayvan Alım-Satım', 'Hayvan Alım-Satım'),
  '/ilanlar/hayvan': ('Hayvan Alım-Satım', 'Hayvan Alım-Satım'),
  '/ilanlar/hayvan?gorunum=liste&q=simantal&sayfa=3': ('yazımı benzeyen ilanlar', 'Bütün pazarlarda aranıyor.'),
  '/ilanlar/hayvan?gorunum=harita&kategori=B%C3%BCy%C3%BCkba%C5%9F&irk=simental&cinsiyet=disi&asili=1&min=10000&max=200000&il=46': ('Filtrele', 'Filtrele'),
  '/ilan/ilan-animal': ('Teklif Ver', 'Teklif Ver'),
  '/ilan/benim-animal': ('Yayından Kaldır', 'Teklif Ver'),
  '/ilan/ilan-machinery': ('Teklif Ver', 'Teklif Ver'),
  '/ilan/ilan-rental': ('Gün Seç', 'Gün Seç'),
  '/ilan/benim-rental': ('Seçili Günleri Kapat', 'Anlık kira teklifi'),
  '/ilan/ilan-feed': ('Toplu sipariş teklifi', 'Toplu sipariş teklifi'),
  '/ilan/ilan-job': ('Başvur', 'Başvur'),
  '/ilan/ilan-vet': ('Randevu Al', 'Randevu Al'),
  '/ilan/ilan-transport': ('Taşıma Talebi', 'Taşıma Talebi'),
  '/ilan/ilan-other': ('Teklif Ver', 'Teklif Ver'),
  '/uye/u2': ('Yayındaki ilanları', 'Yayındaki ilanları'),
  '/uye/me': ('Profilimi Düzenle', 'Yayındaki ilanları'),
  '/uye/u3': ('Bu hesap askıya alındı', 'Bu hesap askıya alındı'),
  '/karsilastir': ('Henüz ilan seçmedin', 'Henüz ilan seçmedin'),
  '/makine-pazari': ('Tarım Makinesi Pazarı', 'Tarım Makinesi Pazarı'),
  '/makine-pazari?sekme=tum&kategori=Trakt%C3%B6r&marka=Claas&yil=2015&min=5000&max=9000000': ('2015 ve sonrası', '2015 ve sonrası'),
  '/kiralama': ('Müsaitlik takvimi', 'Müsaitlik takvimi'),
  '/yem-ve-urunler': ('Kilogram başına fiyat karşılaştırması', 'Kilogram başına fiyat karşılaştırması'),
  '/yem-ve-urunler?sekme=diger&nakliye=1': ('Yem ve Ürün Pazarı', 'Yem ve Ürün Pazarı'),
  '/coban-ilanlari': ('Aile evi', 'Aile evi'),
  '/coban-ilanlari?sekme=arayan&gorunum=harita': ('5 yıl ve üzeri deneyim', '5 yıl ve üzeri deneyim'),
  '/veteriner-hizmetleri': ('Hekimlere haber verildi', 'Acil Hekim Çağır'),
  '/veteriner-hizmetleri?acil=yok&hizmet=ultrasound': ('Bu çağrı artık açık değil', 'Acil Hekim Çağır'),
  '/nakliye-agi': ('Güzergâh ara', 'Güzergâh ara'),
  '/nakliye-agi?nereden=46&nereye=3&sekme=urun&bos=1': ('Tahmini ücret (14 ilandan)', 'Tahmini ücret (14 ilandan)'),
  '/ilan-ver': ('İlan tipi', 'İlan vermek için $_signIn'),
  '/ilan-ver?tur=job&side=seeker': ('İş arıyorum', _signIn),
  '/ilan-ver?duzenle=benim-animal': ('İlan başlığı', _signIn),
  '/ilan-ver?duzenle=ilan-animal': ('Bu ilanı düzenleyemezsin', _signIn),
  '/suru-yonetimi': ('Toplam hayvan', 'Sürü defterin seni bekliyor'),
  '/suru-yonetimi?sekme=hayvanlar': ('Soy ağacı', _signIn),
  '/suru-yonetimi?sekme=takvim': ('Aylık takvim', _signIn),
  '/suru-yonetimi?sekme=gelir-gider': ('Gider dağılımı', _signIn),
  '/finansman': ('Kayıtlı hesaplamalar', 'Taksit hesaplama'),
  '/piyasa-raporlari': ('Piyasa bülteni', 'Piyasa bülteni'),
  '/mesajlar': ('Sohbet ara', 'Mesajların burada'),
  '/mesajlar?sohbet=c1': ('düve hâlâ satılık mı?', _signIn),
  '/egitim-danismanlik': ('Kaldığın Yerden Devam Et', 'Canlı seminer takvimi'),
  '/egitim-danismanlik?kurs=buzagi-bakimi': ('BÖLÜM 2 / 3', 'BÖLÜM 2 / 3'),
  '/egitim-danismanlik?soru=q1': ('2 yanıt', 'Yanıt yazmak için $_signIn'),
  '/guven-sistemi': ('Emanet işlemlerin', 'Doğrulama adımların'),
  '/guven-sistemi?kayit=d1': ('Uyuşmazlık #77', 'Bu kaydı görmek için $_signIn'),
  '/profil': ('İlanlarım', 'Profilin burada'),
  '/profil?sekme=favoriler': ('Kayıtlı aramaların', _signIn),
  '/profil?sekme=ayarlar': ('Hesap ve güvenlik', _signIn),
  '/kurumsal': ('Ekip ve yetkiler', 'Kurumsal hesabın burada'),
  '/kurumsal?davet=t1': ('Daveti Kabul Et', 'Giriş Yap ve Katıl'),
  '/yardim': ('Destek taleplerin', 'Bize yaz'),
  '/yardim?talep=t1': ('Destek Talebi #512', 'Talebin burada'),
  '/kvkk': ('Veri sorumlusu', 'Veri sorumlusu'),
  '/admin': ('İlan onay kuyruğu', 'Bu alan ekibe özel'),
  '/olmayan-sayfa': ('Bu tarla boş', 'Bu tarla boş'),
};

/// Sayfaları dolu veriyle telefonda ve masaüstünde, gece ve gündüz temasında açar.
/// Çizim hatası, taşma, takılan yükleme ve eksik içerik testi düşürür.
void testAllPages({required bool signedIn}) {
  for (final MapEntry(key: path, value: (member, visitor)) in pages.entries) {
    group(signedIn ? 'üye' : 'ziyaretçi', () {
      testWidgets(path, (t) async {
        final problems = <String>[];
        for (final size in [phone, desktop]) {
          final server = signedIn ? FakeServer(account: veri.account(admin: true, orgRole: OrgRole.owner)) : FakeServer.visitor();
          server.organization = veri.organization(OrgRole.owner);
          late App app;
          final night = await collectErrors(() async {
            app = await openApp(t, path, server: server, size: size);
            await scrollLists(t);
          });
          final day = await collectErrors(() async {
            app.container.read(themeModeProvider.notifier).toggle();
            await settle(t);
          });
          final width = '${size.width.round()} px';
          problems.addAll([for (final e in night) '$width: $e', for (final e in day) '$width, gündüz: $e', for (final p in pageProblems(signedIn ? member : visitor)) '$width: $p']);
        }
        expect(problems, isEmpty);
      });
    });
  }
}

/// Açık sayfada [text] görünmüyorsa ya da sayfa takıldıysa sorunlar.
List<String> pageProblems(String? text) => [
      if (text != null && find.textContaining(text).evaluate().isEmpty) '"$text" görünmüyor',
      if (find.byType(LoadingBox).evaluate().isNotEmpty) 'sayfa yüklenirken takıldı',
      if (find.byType(ErrorWidget).evaluate().isNotEmpty) 'hata kutusu var',
    ];
