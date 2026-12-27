import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';

import '../../app/icons.dart';

/// Aramada adıyla ya da işiyle bulunan uygulama sayfası.
class AppPageLink {
  const AppPageLink(this.title, this.text, this.icon, this.address, [this.words = '']);

  final String title;
  final String text;
  final IconData icon;
  final String address;

  /// Aynı işi arayanın yazabileceği öbür kelimeler.
  final String words;
}

/// Pazarlar; açıklaması o pazarda ne aranabileceğini gösterir.
const marketPages = [
  AppPageLink(
    'Hayvan Alım-Satım',
    'Simental düve, koç, kurbanlık',
    AppIcons.cow,
    '/ilanlar',
    'hayvan pazarı sığır inek',
  ),
  AppPageLink('Tarım Makineleri', 'Traktör, römork, biçerdöver', AppIcons.tractor, '/makine-pazari', 'makine pazarı'),
  AppPageLink(
    'Makine Kiralama',
    'Günlük ya da sezonluk kiralık makine',
    AppIcons.rental,
    '/kiralama',
    'kiralık kirala',
  ),
  AppPageLink('Yem ve Ürünler', 'Süt yemi, arpa, yonca balyası', AppIcons.feed, '/yem-ve-urunler', 'yem fiyatları'),
  AppPageLink(
    'Çoban İlanları',
    'Çoban, sağımcı, tarım işçisi',
    AppIcons.shepherd,
    '/coban-ilanlari',
    'iş ilanı eleman',
  ),
  AppPageLink(
    'Veteriner Hizmetleri',
    'Aşı, doğum, ultrason, klinik',
    AppIcons.vet,
    '/veteriner-hizmetleri',
    'acil veteriner çağır randevu hekim',
  ),
  AppPageLink(
    'Nakliye Ağı',
    'Güzergâh veya araç tipi',
    AppIcons.truck,
    '/nakliye-agi',
    'hayvan taşıma nakliyeci boş dönüş',
  ),
];

/// Arama yazılmadan önce kısayol olarak görünen sayfalar.
const toolPages = [
  AppPageLink(
    'Aşı Takvimi',
    'Yaklaşan aşı, muayene ve işler',
    AppIcons.syringe,
    '/suru-yonetimi?sekme=takvim',
    'hatırlatma ilaç gebelik doğum yapılacaklar',
  ),
  AppPageLink(
    'Gelir Gider',
    'Çiftliğinin para hareketleri',
    AppIcons.wallet,
    '/suru-yonetimi?sekme=gelir-gider',
    'masraf harcama kazanç kâr defter',
  ),
  AppPageLink(
    'Kredi Hesaplama',
    'Taksit ve faiz hesabı',
    AppIcons.calculator,
    '/finansman?sekme=kredi',
    'kredi hesapla banka faiz finansman',
  ),
  AppPageLink(
    'Hibe ve Destekler',
    'Çiftçiye verilen destekler',
    AppIcons.handCoins,
    '/finansman?sekme=hibe',
    'hibe teşvik devlet desteği ipard tkdk finansman',
  ),
  AppPageLink(
    'Piyasa Endeksi',
    'Hayvan, süt ve yem fiyatları',
    AppIcons.market,
    '/piyasa-raporlari',
    'fiyat grafik rapor karkas et borsa',
  ),
  AppPageLink(
    'Eğitim',
    'Kurslar, yazılar ve uzmana soru',
    AppIcons.education,
    '/egitim-danismanlik',
    'danışmanlık webinar video ders',
  ),
];

const _others = [
  AppPageLink(
    'Sürü Yönetimi',
    'Hayvanların, sağlığı ve verimi',
    AppIcons.herd,
    '/suru-yonetimi',
    'çiftliğim süt verimi sağım küpe',
  ),
  AppPageLink(
    'Hayvanlarım',
    'Küpe numarasıyla kayıtlı hayvanlar',
    AppIcons.cow,
    '/suru-yonetimi?sekme=hayvanlar',
    'sürüm hayvan ekle küpe no',
  ),
  AppPageLink(
    'Tarım Sigortası',
    'Hayvan ve ürün sigortaları',
    AppIcons.shield,
    '/finansman?sekme=sigorta',
    'tarsim hayvan hayat sigortası',
  ),
  AppPageLink(
    'Besi Hesaplayıcı',
    'Besinin maliyeti ve kârı',
    AppIcons.chartBar,
    '/finansman?sekme=besi',
    'besi hesapla maliyet kâr',
  ),
  AppPageLink(
    'Yem Karışımı',
    'Karışımın maliyeti ve proteini',
    AppIcons.feed,
    '/finansman?sekme=yem',
    'rasyon hesapla',
  ),
  AppPageLink(
    'Güven Sistemi',
    'Doğrulama, rozetler ve uyuşmazlık',
    AppIcons.trust,
    '/guven-sistemi',
    'kimlik doğrula belge yükle emanet dolandırıcılık',
  ),
  AppPageLink(
    'İlan Ver',
    'Hayvan, makine, yem ya da hizmet',
    AppIcons.add,
    '/ilan-ver',
    'satmak istiyorum sat ilan ekle',
  ),
  AppPageLink('İlanlarım', 'Verdiğin ilanlar ve durumları', AppIcons.listings, '/ilanlarim'),
  AppPageLink('Favorilerim', 'Beğendiğin ilanlar', AppIcons.heart, '/favorilerim', 'beğendiklerim favori ilanlar'),
  AppPageLink('Kayıtlı Aramalar', 'Yeni ilan gelince haber verilenler', AppIcons.bookmark, '/kayitli-aramalar'),
  AppPageLink('Karşılaştırma', 'Yan yana baktığın ilanlar', AppIcons.swap, '/karsilastir', 'karşılaştır kıyasla'),
  AppPageLink('Mesajlar', 'Sohbetlerin', AppIcons.messages, '/mesajlar', 'sohbet yazışma'),
  AppPageLink(
    'Teklifler',
    'Gelen ve gönderdiğin teklifler',
    AppIcons.handshake,
    '/mesajlar?sekme=teklif',
    'talep randevu sipariş',
  ),
  AppPageLink('Bildirimler', 'Sana gelen haberler', AppIcons.bell, '/bildirimler'),
  AppPageLink('Profil', 'Hesabın ve menü', AppIcons.profile, '/profil', 'hesabım profilim'),
  AppPageLink(
    'Ayarlar',
    'Hesap, bildirim ve gizlilik',
    AppIcons.gear,
    '/ayarlar',
    'şifre değiştir telefon hesabımı sil bildirim ayarları engellenen',
  ),
  AppPageLink(
    'Kurumsal Panel',
    'Kooperatif, birlik ve işletmeler',
    AppIcons.buildings,
    '/kurumsal',
    'şirket ekip toplu ilan',
  ),
  AppPageLink('Yardım Merkezi', 'Sık sorulanlar ve destek', AppIcons.help, '/yardim', 'destek talebi iletişim şikâyet'),
  AppPageLink('KVKK Aydınlatma Metni', 'Kişisel verilerin', AppIcons.shield, '/kvkk', 'gizlilik kişisel veri'),
];

const _staff = AppPageLink('Yönetim Paneli', 'TarımHayat ekibi için', AppIcons.gauge, '/admin', 'admin onay');

/// [query] ile adı ya da işi eşleşen en çok 3 sayfa. Türkçe harf farkı ve küçük yazım hatası sayılmaz.
List<AppPageLink> findPages(String query, {required bool staff}) {
  // İki harf pek çok sayfaya uyar.
  if (query.trim().length < 3) return const [];
  final found = [
    for (final p in [...marketPages, ...toolPages, ..._others, if (staff) _staff])
      (score: TrSearch.scoreFields(query, [(p.title, 1), (p.words, 0.8)]), page: p),
  ].where((f) => f.score > 0).toList()..sort((a, b) => b.score.compareTo(a.score));
  return [for (final f in found.take(3)) f.page];
}
