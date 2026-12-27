import '../common/enum_contracts.dart';

/// Platformdaki kullanıcı rolü (kayıt sırasında seçilir).
///
/// Metinler ürün dokümanındaki "Ekosistem Paydaşları ve Kullanıcı Rolleri"
/// tablosundan alınmıştır.
enum UserRole implements DbEnum, Labeled, Sluggable {
  /// Bireysel üretici / çiftçi.
  producer(
    'producer',
    'Bireysel Üretici / Çiftçi',
    'Çiftçi',
    'ciftci',
    'tractor',
    'Hayvan/ürün satışı, sürü takibi, hibe ve veteriner erişimi',
    ['Kolay ilan yönetimi', 'Aşı ve gider tabloları', 'Ücretsiz eğitim'],
  ),

  /// Büyük çiftlik / kooperatif.
  enterprise(
    'enterprise',
    'Büyük Çiftlik / Kooperatif',
    'Kurumsal İşletme',
    'kurumsal',
    'buildings',
    'Ekip yönetimi, toplu alım-satım, personel bulma',
    [
      'Geniş ekranda toplu Excel/CSV veri aktarımı',
      'Finansal raporlar',
      'Ekip üyelerine alt yetkiler',
    ],
  ),

  /// Alıcı / tüccar / kasap.
  buyer(
    'buyer',
    'Alıcı / Tüccar / Kasap',
    'Alıcı',
    'alici',
    'handshake',
    'Bölgeye ve ırka göre hızlı, güvenilir hayvan tedariki',
    [
      'Harita tabanlı gelişmiş filtreleme',
      'Yan yana ilan karşılaştırma',
      'Doğrulanmış satıcılar',
    ],
  ),

  /// Çoban / tarım işçisi.
  shepherd(
    'shepherd',
    'Çoban / Tarım İşçisi',
    'Çoban',
    'coban',
    'shepherd',
    'Güvenilir işveren, şeffaf maaş ve konaklama şartları',
    ['Doğrulanmış işveren profilleri', 'Tek tıkla başvuru'],
  ),

  /// Veteriner hekim / klinik.
  vet(
    'vet',
    'Veteriner Hekim / Klinik',
    'Veteriner',
    'veteriner',
    'stethoscope',
    'Saha randevuları, toplu aşılama talepleri, acil müdahale',
    ['Bölgesel hizmet vitrini', 'Haftalık çalışma saatleri ve randevu takvimi'],
  ),

  /// Nakliyeci / lojistik firması.
  carrier(
    'carrier',
    'Nakliyeci / Lojistik',
    'Nakliyeci',
    'nakliyeci',
    'truck',
    'Boş dönüş yapmadan sürekli canlı hayvan/ürün yükü bulma',
    ['Güzergâh bazlı talep eşleştirme', 'Araç kapasite vitrini'],
  ),

  /// Makine / yem bayisi.
  dealer(
    'dealer',
    'Makine / Yem Bayisi',
    'Bayi',
    'bayi',
    'storefront',
    'Traktör, ekipman, kiralama ve toptan yem satışı',
    ['Bütün ilanlarını gösteren satıcı sayfası', 'Yüksek hacimli teklif yönetimi'],
  );

  const UserRole(
    this.dbValue,
    this.label,
    this.shortLabel,
    this.slug,
    this.iconKey,
    this.description,
    this.benefits,
  );

  @override
  final String dbValue;

  /// Tam ad; ör. `Veteriner Hekim / Klinik`.
  @override
  final String label;

  /// Rozet ve dar alanlar için kısa ad; ör. `Veteriner`.
  final String shortLabel;

  @override
  final String slug;

  /// Arayüz simge anahtarı.
  final String iconKey;

  /// Rolün platformdaki temel ihtiyacı (kayıt ekranındaki kısa açıklama).
  final String description;

  /// Platformun bu role sağladığı avantajlar (madde madde).
  final List<String> benefits;

  /// Avantajların tek satırı: `Kolay ilan yönetimi, Aşı ve gider tabloları …`.
  String get benefitText => benefits.join(', ');

  /// Mesleki belge doğrulaması gereken rol mü (veteriner, nakliyeci, bayi,
  /// kurumsal)?
  bool get isProfessional =>
      this == vet || this == carrier || this == dealer || this == enterprise;

  /// Kurum (organizasyon) hesabı açabilir mi?
  bool get canOwnOrganization => isProfessional;

  /// Sürü yönetimi modülünü kullanan rol mü?
  bool get managesHerd => this == producer || this == enterprise;

  /// Veritabanı değerinden; bilinmiyorsa [ArgumentError].
  static UserRole fromDb(String value) => values.byDb(value);

  /// Veritabanı değerinden; bilinmiyorsa `null`.
  static UserRole? tryFromDb(String? value) => values.tryByDb(value);

  /// URL parçasından (`/kayit?rol=veteriner`); bilinmiyorsa `null`.
  static UserRole? fromSlug(String? slug) => values.tryBySlug(slug);
}
