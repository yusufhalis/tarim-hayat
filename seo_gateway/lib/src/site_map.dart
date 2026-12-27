import 'package:core_domain/core_domain.dart';

import 'seo_page.dart';

/// Uygulamayla gelen bir fotoğraf (`packages/core_ui/assets/images/`).
SeoImage _photo(String file, String alt, {int width = 1400, int height = 933}) => (url: '/assets/packages/core_ui/assets/images/$file', width: width, height: height, alt: alt);

final _hero = _photo('hero/pasture_sunrise_01.jpg', 'Güneşin ilk ışıklarında merada otlayan sığırlar', width: 2400, height: 1600);

/// Sitenin sabit adreslerinden biri. Adresler ve başlıklar uygulamanın yönlendiricisiyle
/// (`apps/web/lib/app/router.dart`) aynıdır; `test/site_map_test.dart` bunu denetler.
class SiteSection {
  /// Bölümü tanımlar.
  SiteSection(this.path, this.title, this.description, {SeoImage? image, this.kinds = const [], this.points = const [], this.isPrivate = false}) : image = image ?? _hero;

  /// Adres.
  final String path;

  /// Uygulamadaki sayfa başlığı.
  final String title;

  /// Arama sonucu açıklaması.
  final String description;

  /// Paylaşım görseli.
  final SeoImage image;

  /// Pazar sayfasında listelenen ilan türleri.
  final List<ListingKind> kinds;

  /// Sayfanın sunucudan bağımsız metni.
  final List<String> points;

  /// Kişiye özel sayfa: arama sonuçlarında görünmez.
  final bool isPrivate;

  /// `?il=` ile süzülebilen pazar mı? Nakliyede il yerine güzergâh seçilir.
  bool get hasProvinces => kinds.isNotEmpty && !kinds.contains(ListingKind.transport);
}

/// Bir ilin pazar sayfası en az bu kadar ilanla ayrı adres sayılır. Daha azı pazarın neredeyse
/// kopyasıdır; arama motorları boş sayfalardan oluşan siteyi geriye atar.
const minProvinceListings = 3;

/// Sitenin adı ve sloganı.
const siteTitle = 'TarımHayat • Hayvancılık ve Tarımın Dijital Buluşma Noktası';

/// Ana sayfa.
final homeSection = SiteSection(
  '/',
  'Hayvancılık ve Tarımın Dijital Buluşma Noktası',
  'Hayvan alım-satımı, tarım makineleri, yem, çoban ilanları, veteriner ve nakliye hizmetleri ile dijital sürü yönetimi tek platformda.',
  points: const ['Hayvanını sat, yemini bul, çobanını ve veterinerini seç, sürünü tek ekrandan yönet. Çiftliğin ihtiyacı olan her şey tek çatı altında.'],
);

/// Sabit adresler.
final siteSections = <SiteSection>[
  homeSection,
  SiteSection(
    '/ilanlar/hayvan',
    'Hayvan Pazarı',
    'Türkiye genelindeki canlı hayvan ilanları: büyükbaş, küçükbaş, damızlık ve kurbanlık. Irk, yaş, ağırlık, fiyat ve konuma göre ara, yan yana karşılaştır.',
    image: _photo('cattle/simental_05.jpg', 'Merada bir Simental ineği'),
    kinds: const [ListingKind.animal],
  ),
  SiteSection(
    '/makine-pazari',
    'Tarım Makinesi Pazarı',
    'Satılık traktör, biçerdöver, römork ve tarım ekipmanı ilanları. İlanları incele, fiyatları karşılaştır, satıcıyla doğrudan mesajlaş.',
    image: _photo('machinery/tractor_field_01.jpg', 'Tarlada çalışan traktör'),
    kinds: const [ListingKind.machinery],
  ),
  SiteSection(
    '/kiralama',
    'Makine Kiralama',
    'Günlük, haftalık, sezonluk ve operatörlü kiralık traktör, biçerdöver ve tarım makineleri. Uygun tarihi seç, kiralama talebini gönder.',
    image: _photo('machinery/tractor_field_01.jpg', 'Tarlada çalışan traktör'),
    kinds: const [ListingKind.rental],
  ),
  SiteSection(
    '/yem-ve-urunler',
    'Yem ve Ürün Pazarı',
    'Fabrikadan ve üreticiden toptan, perakende yem ve tarım ürünü ilanları: süt yemi, arpa, yonca, saman, silaj. Kilogram fiyatlarını karşılaştır.',
    image: _photo('feed/hay_bales_01.jpg', 'Tarlada saman balyaları'),
    kinds: const [ListingKind.feed, ListingKind.other],
  ),
  SiteSection(
    '/coban-ilanlari',
    'Çoban İlanları',
    'Çoban, sağımcı ve tarım işçisi arayan sürü sahipleri ile iş arayanlar burada buluşur. Maaş, sigorta ve konaklama koşullarını karşılaştır, başvurunu gönder.',
    image: _photo('farm/shepherd_03.jpg', 'Yaylada sürüsünün başında duran bir çoban'),
    kinds: const [ListingKind.job],
  ),
  SiteSection(
    '/veteriner-hizmetleri',
    'Veteriner Hizmetleri',
    'Yakınındaki veteriner hekim ve klinikler. Muayene, aşı, ultrason ve suni tohumlama için randevu iste; acil durumda bölgendeki, diploması onaylı hekimlere çağrı gönder.',
    image: _photo('vet/cattle_exam_01.jpg', 'Ahırda ineklerle ilgilenen bir yetiştirici', height: 934),
    kinds: const [ListingKind.vet],
  ),
  SiteSection(
    '/nakliye-agi',
    'Nakliye Ağı',
    'Hayvan ve ürün taşıyan nakliyecilerin ilanları. Güzergâhını ve aracını seç, boş dönüş ilanlarına bak, taşıma talebini gönder.',
    image: _photo('transport/livestock_truck_01.jpg', 'Canlı hayvan taşıyan tır', height: 927),
    kinds: const [ListingKind.transport],
  ),
  SiteSection(
    '/suru-yonetimi',
    'Sürü Yönetimi',
    'Hayvanlarını, aşı takvimini, günlük sütü ve gelir-giderini tek yerde tut. Küpe numarasıyla dijital kayıt, soy ağacı ve verim grafikleri.',
    points: const [
      'Her hayvanın küpe numarasıyla dijital kaydı: aşı, doğum, süt verimi, soy ve gider bilgisi tek yerde.',
      '• Aşı takvimi ve hatırlatmalar: yaklaşan aşıları kaçırma, toplu kayıt gir.\n'
          '• Süt verimi ve kârlılık grafikleri: hayvan bazında verim eğrisi, aylık gelir-gider.\n'
          '• Soy ağacı: anne, baba ve yavruları kaydet.',
    ],
  ),
  SiteSection(
    '/finansman',
    'Finansman',
    'Kredi taksitini hesapla, hibe ve destekleri keşfet, besinin kârlılığını yatırım yapmadan gör.',
    points: const ['Kredi ve besi kârlılığı hesaplayıcıları, tarımsal hibe ve destek programları, hayvan ve ürün sigortaları.'],
  ),
  SiteSection(
    '/piyasa-raporlari',
    'Piyasa Endeksi',
    'Karkas, çiğ süt, yem ve canlı hayvan fiyatlarının seyri, bölgelere göre fiyatlar ve piyasa notları.',
  ),
  SiteSection(
    '/egitim-danismanlik',
    'Eğitim ve Danışmanlık',
    'Modern hayvancılık, sürü besleme ve dijital çiftçilik: kısa, uygulanabilir ücretsiz dersler, seminer duyuruları ve uzmana soru.',
    image: _photo('education/tablet_field_01.jpg', 'Arazide tablet kullanan bir kişi', height: 934),
  ),
  SiteSection(
    '/guven-sistemi',
    'Güven Sistemi',
    'Belgesi incelenmiş üyeler, güvenli ticaret kontrol listesi ve uyuşmazlık desteğiyle daha güvenli alım satım.',
    points: const [
      'Üyeler kimliğini, ÇKS kaydını ve mesleki belgelerini yükler; ekibimiz inceler, uygun olana rozet verilir.',
      'Alım-satım öncesi kontrol listesi:',
      '• Satıcının rozetlerine ve değerlendirmelerine bak\n'
          '• Hayvanın küpe numarasını ve pasaportunu iste\n'
          '• Veteriner sağlık raporunu gör\n'
          '• Mümkünse hayvanı yerinde incele\n'
          '• Görmeden kapora ya da ön ödeme gönderme\n'
          '• Nakliyecinin yetki belgesini doğrula',
      'Bir sorun yaşarsan uyuşmazlık kaydı aç; destek ekibimiz iki tarafı da dinleyerek inceler.',
    ],
  ),
  SiteSection('/yardim', 'Yardım Merkezi', 'İlan verme, mesajlaşma, doğrulama, sürü yönetimi ve hesabınla ilgili sık sorulan sorular ve destek.'),
  SiteSection(
    '/kvkk',
    'KVKK Aydınlatma Metni',
    'Kişisel verilerini neden, nasıl ve ne kadar süre işlediğimiz, kimlere aktardığımız ve KVKK kapsamındaki hakların.',
    points: const [
      'Bu metin, kişisel verilerinin 6698 sayılı Kişisel Verilerin Korunması Kanunu uyarınca nasıl işlendiğini anlatır. Metnin içinde şunları bulursun:',
      '• Hangi verilerini işliyoruz?\n'
          '• Neden işliyoruz?\n'
          '• Kimler görür, kimlere aktarılır?\n'
          '• Ne kadar süre saklıyoruz?\n'
          '• Hesabını kapatınca ne olur?\n'
          '• Tarayıcında ne saklanır?\n'
          '• Hakların ve nasıl başvuracağın',
    ],
  ),
  SiteSection('/giris', 'Giriş', 'TarımHayat hesabına giriş yap.', isPrivate: true),
  SiteSection('/kayit', 'Hesap Oluştur', 'Ücretsiz TarımHayat hesabı oluştur.', isPrivate: true),
  SiteSection('/sifre-yenile', 'Yeni Şifre', 'TarımHayat hesabın için yeni şifre belirle.', isPrivate: true),
  SiteSection('/onay', 'E-posta Onayı', 'TarımHayat üyeliğini onayla.', isPrivate: true),
  SiteSection('/karsilastir', 'İlan Karşılaştırma', 'Seçtiğin ilanları yan yana incele.', isPrivate: true),
  SiteSection('/ilan-ver', 'İlan Ver', 'Hayvan, makine, yem, iş, veteriner ve nakliye ilanını üç adımda hazırla.', isPrivate: true),
  SiteSection('/mesajlar', 'Mesajlar', 'TarımHayat mesajların.', isPrivate: true),
  SiteSection('/profil', 'Profil', 'TarımHayat profilin ve hesap ayarların.', isPrivate: true),
  SiteSection('/kurumsal', 'Kurumsal Hesap', 'Çiftlik, kooperatif ve bayi hesapları.', isPrivate: true),
  SiteSection('/admin', 'Yönetim Paneli', 'TarımHayat yönetim paneli.', isPrivate: true),
];

/// Adres → bölüm.
final sectionByPath = {for (final s in siteSections) s.path: s};

/// Arama sonuçlarında görünebilen bölümler.
final publicSections = [for (final s in siteSections) if (!s.isPrivate) s];

/// Sayfanın içeriğini belirleyen adres.
///
/// Aynı içeriğe giden adresler aynı [key] değerini alır: süzgeç, sayfa numarası ve kampanya
/// etiketi atılır, ilanda yalnızca numaraya bakılır. Böylece `/ilan/uydurma-10001` gibi
/// adresler ne sunucuya yeniden sorulur ne de önbellekte yer açtırır.
class PageAddress {
  const PageAddress._(this.key, {this.section, this.province, this.listing, this.member, this.course});

  /// Uygulamanın tanıdığı adres; tanımıyorsa `null`.
  static PageAddress? tryParse(List<String> segments, Map<String, String> query) {
    if (segments case ['ilan', final slug]) {
      final ref = _listingRef(slug);
      return PageAddress._('/ilan/$ref', listing: ref);
    }
    if (segments case ['uye', final text]) {
      final id = _uuid.hasMatch(text) ? text.toLowerCase() : '';
      return PageAddress._('/uye/$id', member: id);
    }
    // Pano, ziyaretçiye karşılama sayfasının kısa hâlidir; asıl adres `/` sayılır.
    final section = segments.length == 1 && segments.first == 'ana-sayfa' ? homeSection : sectionByPath['/${segments.join('/')}'];
    if (section == null) return null;
    if (section.path == '/egitim-danismanlik') {
      final course = query['kurs'] ?? '';
      if (RegExp(r'^[a-z0-9-]{1,120}$').hasMatch(course)) return PageAddress._('${section.path}?kurs=$course', course: course);
    }
    final province = section.hasProvinces ? TurkeyProvinces.byId(int.tryParse(query['il'] ?? '')) : null;
    return PageAddress._(province == null ? section.path : '${section.path}?il=${province.id}', section: section, province: province);
  }

  static final _uuid = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$', caseSensitive: false);

  /// Sunucu da ilanı böyle bulur (`private.find_listing`): kimlik ya da sondaki ilan numarası.
  static String _listingRef(String slug) {
    if (_uuid.hasMatch(slug)) return slug.toLowerCase();
    final no = RegExp(r'\d{5,12}$').firstMatch(slug)?[0];
    return no == null ? '' : '${int.parse(no)}';
  }

  /// Önbellek anahtarı; ör. `/ilanlar/hayvan?il=25`, `/ilan/10001`.
  final String key;

  /// Sabit sayfalarda bölüm.
  final SiteSection? section;

  /// Seçili il (pazar sayfaları).
  final Province? province;

  /// İlan sayfasında ilanın numarası ya da kimliği; adres hiçbir ilana ait olamazsa boş.
  final String? listing;

  /// Üye sayfasında üyenin kimliği; adres hiçbir üyeye ait olamazsa boş.
  final String? member;

  /// Seçili kurs (eğitim sayfası).
  final String? course;

  /// Asıl adresi sunucudaki kayıttan öğrenilen sayfa mı?
  bool get isRecord => listing != null || member != null;
}
