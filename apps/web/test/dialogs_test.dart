// Sayfaların içinden açılan her pencere, menü ve sekme telefonda (klavye açıkken de)
// ve masaüstünde hatasız ve taşmadan açılmalı; hesabın ya da sunucunun durumuna
// göre değişen kutular da doğrusunu göstermeli.
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tarimhayat_web/app/app_state.dart';
import 'package:tarimhayat_web/pages/listing_detail.dart';

import 'support/sayfalar.dart';
import 'support/sunucu.dart';
import 'support/uygulama.dart';
import 'support/veri.dart' as veri;

/// Bir sayfada sırayla dokunulan yerler ve sonunda görünmesi gereken metin.
class _Scene {
  const _Scene(this.path, this.taps, this.shows, {this.hides, this.server, this.sizes = const [phone, desktop]});

  final String path;

  /// Düğme yazısı (`#` ile başlıyorsa ipucu metni, `>` ile başlıyorsa aynı yazılı
  /// düğmelerin sonuncusu) ya da [_Step] türünde bir adım.
  final List<Object> taps;
  final String shows;

  /// O durumda görünmemesi gereken metin.
  final String? hides;
  final FakeServer Function()? server;
  final List<Size> sizes;

  String get name => '$path → ${[for (final x in taps) x is String ? x : '…', '“$shows”'].join(' → ')}';
}

typedef _Step = Future<void> Function(WidgetTester t, App app);

FakeServer _staff() => FakeServer(account: veri.account(admin: true));
FakeServer _vet() => FakeServer(account: veri.account(role: UserRole.vet));
FakeServer _owner() => FakeServer()..organization = veri.organization(OrgRole.owner);
FakeServer _empty() => FakeServer(empty: true);
FakeServer _waitingVet() => _vet()..answers['verifications'] = <VerificationEntry>[(type: VerificationType.vetDiploma, status: VerificationStatus.pending, rejectReason: null, documentPath: 'me/diploma.jpg')];
FakeServer _emailOnly() => FakeServer.visitor()..authOptions = (phone: false, email: true, signupOpen: true, emailAutoConfirm: false);

/// Son çalışması [hours] saat önce olan ilk [ran] otomatik görev; ötekiler hiç çalışmamış.
FakeServer _jobs(int ran, {int hours = 0, bool newSite = false}) => FakeServer(account: veri.account(admin: true, since: newSite ? veri.now : null))
  ..answers['adminHealth'] = AdminHealth(jobs: [for (final job in veri.jobs.take(ran)) (job: job, lastRunAt: veri.ago(hours: hours), error: null)]);

/// Yanıt bekleyen tek fiyat teklifi olan sohbet.
FakeServer _offerIn({ListingStatus listing = ListingStatus.active, bool blocked = false}) => FakeServer()
  ..answers['conversation'] = veri.talk('c1', veri.ayse, 'Teklif', about: veri.listing(ListingKind.animal, status: listing), blocked: blocked)
  ..answers['messages'] = CursorPage(items: [for (final m in veri.messages) if (m.offer?.id == 'o2') m]);

Future<void> _findProvince(WidgetTester t, App app) async {
  await t.enterText(find.widgetWithText(TextField, 'İl ara'), 'kahraman');
  await settle(t);
  await tap(t, find.text('Kahramanmaraş').last);
}

Future<void> _openPhoto(WidgetTester t, App app) => tap(t, find.byType(PhotoGallery));

Future<void> _compareFour(WidgetTester t, App app) async {
  for (final id in ['animal', 'machinery', 'feed', 'other']) {
    app.container.read(compareProvider.notifier).toggle(id);
  }
  await settle(t);
}

Future<void> _escrowSwitch(WidgetTester t, App app) => tap(t, find.byType(Switch).first);

/// Takvimde tek hayvana planlanmış işi bitirir.
Future<void> _finishBirth(WidgetTester t, App app) => tap(t, find.byTooltip('Yapıldı').last);

Future<void> _reviewFirst(WidgetTester t, App app) => tap(t, find.text(veri.listings.first.title).first);

/// Eski mesajlardaki teklif kartına kaydırır.
Future<void> _olderMessages(WidgetTester t, App app) async {
  await t.dragUntilVisible(find.text('İptal Et'), find.byWidgetPredicate((w) => w is ListView && w.reverse), const Offset(0, 250));
  await t.pump();
}

const _scenes = <_Scene>[
  // Kabuk
  _Scene('/ana-sayfa', ['#Bildirimler'], 'Düven için yeni teklif geldi'),
  _Scene('/ana-sayfa', ['#Menü'], 'Sürü Yönetimi', sizes: [phone]),
  _Scene('/ana-sayfa', ['#Konum seç', _findProvince], 'Onikişubat', sizes: [desktop]),

  // İlan sayfası
  _Scene('/ilan/ilan-animal', ['Teklif Ver'], 'Teklifi Gönder'),
  _Scene('/ilan/ilan-animal', ['Şikâyet Et'], 'Ekibimiz inceler'),
  _Scene('/ilan/ilan-animal', [_openPhoto], '1 / 3'),
  _Scene('/ilan/ilan-animal', ['Mesaj Gönder'], 'Sohbet ara', sizes: [desktop]),
  _Scene('/ilan/ilan-job', ['Başvur'], 'Beklediğin aylık ücret'),
  _Scene('/ilan/ilan-transport', ['Taşıma Talebi'], 'Talebi Gönder'),
  _Scene('/ilan/benim-animal', ['Sil'], 'İlan silinsin mi?'),
  _Scene('/ilan/benim-animal', ['Satıldı'], 'yeni teklif alamaz'),
  _Scene('/karsilastir', [_compareFour], 'Listeyi Temizle'),

  // Pazarlar
  _Scene('/ilanlar/hayvan', ['Filtrele'], 'İlanı Göster', sizes: [phone]),
  _Scene('/ilanlar/hayvan', ['#Aramayı kaydet, yeni ilan gelince haber ver'], 'Arama adı'),
  _Scene('/ilanlar/hayvan', ['#Sırala'], 'Fiyat: azalan'),
  _Scene('/makine-pazari', ['Filtrele'], 'En eski model yılı'),
  _Scene('/veteriner-hizmetleri', ['Acil Hekim Çağır'], 'Çağrıyı Gönder', server: _empty),
  _Scene('/veteriner-hizmetleri', ['Randevu Saatlerim'], 'Bütün günlere uygula', server: _vet),
  _Scene('/uye/u2', ['Değerlendir'], 'Puan vermek için bir yıldıza dokun'),
  _Scene('/uye/u2', ['Engelle'], 'engellensin mi?'),
  _Scene('/uye/me', ['Yanıtı düzenle'], 'Yanıtın herkese görünür'),

  // Sürü
  _Scene('/suru-yonetimi', ['Hayvan Ekle', 'Anne, baba ve not ekle'], 'Anne (isteğe bağlı)'),
  _Scene('/suru-yonetimi', ['Süt Gir'], 'Sürünün günlük toplamı'),
  _Scene('/suru-yonetimi', ['PDF Rapor'], 'İndirmeden önce göz at'),
  _Scene('/suru-yonetimi?sekme=hayvanlar', ['Düzenle'], 'Hayvanı Düzenle'),
  _Scene('/suru-yonetimi?sekme=hayvanlar', ['İşlem Ekle'], 'Aşının adı'),
  _Scene('/suru-yonetimi?sekme=hayvanlar', ['Sürüden Çıkar'], 'Satış tutarı'),
  _Scene('/suru-yonetimi?sekme=hayvanlar', ['Sil'], 'Sarıkız silinsin mi?'),
  _Scene('/suru-yonetimi?sekme=hayvanlar', ['İş Planla'], 'Tekrarlanmaz'),
  _Scene('/suru-yonetimi?sekme=takvim', ['İş Ekle'], 'Yapılacak iş'),
  _Scene('/suru-yonetimi?sekme=takvim', ['#Yapıldı'], '18 hayvanın geçmişine'),
  _Scene('/suru-yonetimi?sekme=takvim', [_finishBirth], 'İşi Tamamla'),
  _Scene('/suru-yonetimi?sekme=gelir-gider', ['Kayıt Ekle'], 'Gelir / Gider Ekle'),

  // Finansman, eğitim, güven
  _Scene('/finansman', ['Hibe ve Destekler'], 'Güncel şartları resmi kaynaktan doğrula'),
  _Scene('/finansman', ['Sigorta'], 'TARSİM'),
  _Scene('/finansman', ['Besi Hesaplayıcı'], 'Baş başına'),
  _Scene('/egitim-danismanlik', ['Dijital çiftçilik'], 'Neler öğreneceksin?'),
  _Scene('/egitim-danismanlik', ['Soru Sor'], 'Soruyu Yayınla'),
  _Scene('/guven-sistemi', ['Kayıt Aç'], 'Kanıt (isteğe bağlı)'),
  _Scene('/guven-sistemi', ['Doğrula'], 'Kod Gönder'),
  _Scene('/guven-sistemi', ['Belgemi sil'], 'Belgen silinsin mi?'),
  _Scene('/guven-sistemi', ['Teslim Aldım, Onayla'], 'Teslimatı onaylıyor musun?'),
  _Scene('/guven-sistemi?kayit=d1', ['Kanıt 1'], 'Yeni Sekmede Aç', sizes: [desktop]),

  // Hesap ve kurum
  _Scene('/profil', ['Profili Düzenle'], 'Görünen ad'),
  _Scene('/profil', ['#Profil fotoğrafı'], 'Fotoğrafı kaldır'),
  _Scene('/profil', ['#Seçenekler'], 'Satıldı olarak işaretle'),
  _Scene('/profil?sekme=ayarlar', ['Değiştir'], 'Telefonunu Değiştir'),
  _Scene('/profil?sekme=ayarlar', ['>Değiştir'], 'Şu anki şifren'),
  _Scene('/profil?sekme=ayarlar', ['Hesabımı Sil'], 'Bu işlem geri alınamaz'),
  _Scene('/kurumsal', ['Kurum Aç'], 'Kurumu Aç'),
  _Scene('/kurumsal', ['Bilgileri Düzenle'], 'Kurum türü', server: _owner),
  _Scene('/kurumsal', ['Üye Davet Et'], 'Davet Oluştur', server: _owner),
  _Scene('/kurumsal', ['#Seçenekler'], 'Kurumu kapat', server: _owner),
  _Scene('/kurumsal', ['duveler.csv'], 'Satır 4', server: _owner),
  _Scene('/kurumsal', ['Hangi sütunlar tanınır?'], 'Boş şablonu indir', server: _owner),
  _Scene('/yardim', ['Öncelikli destek'], 'Talep Oluştur'),
  _Scene('/yardim', ['Bize yaz'], 'E-posta veya telefon', server: FakeServer.visitor),
  _Scene('/giris', ['Şifremi unuttum'], 'Bağlantı Gönder', server: _emailOnly),
  _Scene('/kayit', ['Devam Et'], 'KVKK aydınlatma metnini okudum.', server: FakeServer.visitor),

  // Mesajlar
  _Scene('/mesajlar', ['Teklif'], 'Gelen (27)'),
  _Scene('/mesajlar', ['Arşiv'], 'Teşekkürler'),
  _Scene('/mesajlar?sohbet=c1', ['#Telefonu göster'], '0532 111 22 33'),
  _Scene('/mesajlar?sohbet=c1', ['#Seçenekler', '>Teklif Ver'], 'Teklif tutarı'),
  _Scene('/mesajlar?sohbet=c1', [_olderMessages, 'İptal Et'], 'Karşı tarafa haber verilir'),
  _Scene('/mesajlar?sohbet=c1', [_olderMessages, 'Tamamlandı'], 'İş tamamlandı mı?'),

  // Yönetim paneli
  _Scene('/admin', [_reviewFirst], 'Açıklamada telefon numarası var', server: _staff),
  _Scene('/admin', ['#Reddet'], 'İlanı Reddet', server: _staff),
  _Scene('/admin', ['Doğrulamalar (33)', 'Belgeyi Aç'], 'Bağlantı 30 dakika geçerlidir', server: _staff),
  _Scene('/admin', ['Doğrulamalar (33)', '#Onayla'], 'Belge onaylansın mı?', server: _staff),
  _Scene('/admin', ['Doğrulamalar (33)', '#Reddet'], 'Gerekçe üyeye gönderilir', server: _staff),
  _Scene('/admin', ['Şikâyetler (9)', 'Kaldır'], 'İlan Kaldırılsın mı?', server: _staff),
  _Scene('/admin', ['Uyuşmazlıklar (7)'], 'Kayıt #77', server: _staff),
  _Scene('/admin', ['Destek (21)', 'Yanıtla'], 'Listeye dön', server: _staff),
  _Scene('/admin', ['Üyeler', 'Ekip Yetkisi'], 'Moderatör kuyrukları yönetir', server: _staff),
  _Scene('/admin', ['Üyeler', 'Rozeti Geri Al'], 'isterse yeni belge yükleyebilir', server: _staff),
  _Scene('/admin', ['Piyasa fiyatı'], 'Fiyatları Kaydet', server: _staff),
  _Scene('/admin', ['İçerik', 'Yeni Soru'], 'Küçük olan önce görünür', server: _staff),
  _Scene('/admin', ['İçerik', 'Hibe ve sigorta', '#Düzenle'], 'Bilgi Kartı Düzenle', server: _staff),
  _Scene('/admin', ['İçerik', 'Piyasa notları', '#Düzenle'], '20.12.2026', server: _staff),
  _Scene('/admin', ['İçerik', 'Canlı seminerler', 'Yeni Seminer'], 'Gün ve saat seç', server: _staff),
  _Scene('/admin', ['İçerik', 'Dersler', '#Düzenle'], 'Kapak görseli', server: _staff),
  _Scene('/admin', ['İçerik', 'Dersler', 'Bölümler', 'Yeni Bölüm'], 'Video bağlantısı', server: _staff),
  _Scene('/admin', ['İçerik', 'Piyasa ürünleri', '#Sil'], 'Ürün silinsin mi?', server: _staff),
  _Scene('/admin', ['İçerik', 'Vitrin'], 'Vitrinden Çıkar', server: _staff),
  _Scene('/admin', ['Ayarlar', 'Daha Eski'], 'Son işlemler', server: _staff),
  _Scene('/admin', ['Ayarlar', '#Değiştir'], 'Yeni değer', hides: 'Diğer', server: _staff),
  _Scene('/admin', ['Ayarlar', _escrowSwitch], 'Emanet ödeme bu sürümde açılamaz', server: _staff),

  // Diploması onaylı olmayan hekim
  _Scene('/veteriner-hizmetleri', [], 'Diplomamı Yükle', server: _vet),
  _Scene('/veteriner-hizmetleri', [], 'Diploman inceleniyor', hides: 'Diplomamı Yükle', server: _waitingVet),
];

final _states = <_Scene>[
  _Scene('/veteriner-hizmetleri', const [], 'Hekim hesabın açık', hides: 'Acil çağrılar sana gelmiyor', server: () => FakeServer(account: veri.account(role: UserRole.vet, diploma: true))),

  // Artık kabul edilemeyen teklif
  _Scene('/mesajlar?sohbet=c1', const [], 'Bu ilan artık satışta değil.', hides: 'Kabul Et', server: () => _offerIn(listing: ListingStatus.sold)),
  _Scene('/mesajlar?sohbet=c1', const [], 'Engellenmiş üyeyle anlaşma yapılamaz.', hides: 'Kabul Et', server: () => _offerIn(blocked: true)),

  // Otomatik görevler; yeni kurulan sitede henüz çalışmamış olmaları arıza değildir.
  const _Scene('/admin', [], 'Otomatik görevler: 1 hata verdi', server: _staff),
  _Scene('/admin', const [], '14 otomatik görevin hepsi sorunsuz çalıştı', server: () => _jobs(14)),
  _Scene('/admin', const [], 'Otomatik görevler: 14 durdu', server: () => _jobs(14, hours: 30)),
  _Scene('/admin', const [], 'Otomatik görevler: 9 hiç çalışmadı', server: () => _jobs(5)),
  _Scene('/admin', const [], 'Otomatik görevler: hiçbiri çalışmadı', server: () => _jobs(0)),
  _Scene('/admin', const [], 'Şimdiye kadar çalışan 5 otomatik görev sorunsuz', hides: 'Görevler durunca', server: () => _jobs(5, newSite: true)),
  _Scene('/admin', const [], 'Otomatik görevler henüz çalışmadı', hides: 'Görevler durunca', server: () => _jobs(0, newSite: true)),
];

void main() {
  for (final scene in [..._scenes, ..._states]) {
    testWidgets(scene.name, (t) async {
      final problems = <String>[];
      for (final size in scene.sizes) {
        final errors = await collectErrors(() async {
          final app = await openApp(t, scene.path, server: scene.server?.call() ?? FakeServer(), size: size);
          for (final step in scene.taps) {
            if (step is String) {
              await (step.startsWith('>') ? tap(t, find.text(step.substring(1)).last) : press(t, step));
            } else {
              await (step as _Step)(t, app);
            }
          }
          if (size == phone) {
            // Telefonda yazı alanına dokununca ekranın alt yarısını klavye kaplar.
            t.view.viewInsets = const FakeViewPadding(bottom: 336);
            await settle(t);
          }
        });
        final shown = scene.hides != null && find.textContaining(scene.hides!).evaluate().isNotEmpty;
        problems.addAll([for (final p in [...errors, ...pageProblems(scene.shows), if (shown) '"${scene.hides}" görünmemeliydi']) '${size.width.round()} px: $p']);
      }
      expect(problems, isEmpty);
    });
  }
}
