import '../common/geo_point.dart';
import '../common/tr_text.dart';
import 'province.dart';
import 'region.dart';

/// Türkiye'nin 81 ili (plaka koduna göre sıralı) ve arama yardımcıları.
///
/// ```dart
/// TurkeyProvinces.byId(25)!.name; // Erzurum
/// TurkeyProvinces.bySlug('sanliurfa')!.id; // 63
/// TurkeyProvinces.byName('istanbul')!.id; // 34 (aksan/büyük-küçük duyarsız)
/// ```
abstract final class TurkeyProvinces {
  /// Plaka koduna göre sıralı 81 il (`all[i].id == i + 1`).
  static const List<Province> all = [
    Province(id: 1, name: 'Adana', slug: 'adana', region: Region.akdeniz, lat: 37.00, lng: 35.32),
    Province(id: 2, name: 'Adıyaman', slug: 'adiyaman', region: Region.guneydoguAnadolu, lat: 37.76, lng: 38.28),
    Province(id: 3, name: 'Afyonkarahisar', slug: 'afyonkarahisar', region: Region.ege, lat: 38.76, lng: 30.54),
    Province(id: 4, name: 'Ağrı', slug: 'agri', region: Region.doguAnadolu, lat: 39.72, lng: 43.05),
    Province(id: 5, name: 'Amasya', slug: 'amasya', region: Region.karadeniz, lat: 40.65, lng: 35.83),
    Province(id: 6, name: 'Ankara', slug: 'ankara', region: Region.icAnadolu, lat: 39.93, lng: 32.86),
    Province(id: 7, name: 'Antalya', slug: 'antalya', region: Region.akdeniz, lat: 36.90, lng: 30.70),
    Province(id: 8, name: 'Artvin', slug: 'artvin', region: Region.karadeniz, lat: 41.18, lng: 41.82),
    Province(id: 9, name: 'Aydın', slug: 'aydin', region: Region.ege, lat: 37.85, lng: 27.84),
    Province(id: 10, name: 'Balıkesir', slug: 'balikesir', region: Region.marmara, lat: 39.65, lng: 27.89),
    Province(id: 11, name: 'Bilecik', slug: 'bilecik', region: Region.marmara, lat: 40.14, lng: 29.98),
    Province(id: 12, name: 'Bingöl', slug: 'bingol', region: Region.doguAnadolu, lat: 38.88, lng: 40.50),
    Province(id: 13, name: 'Bitlis', slug: 'bitlis', region: Region.doguAnadolu, lat: 38.40, lng: 42.11),
    Province(id: 14, name: 'Bolu', slug: 'bolu', region: Region.karadeniz, lat: 40.73, lng: 31.61),
    Province(id: 15, name: 'Burdur', slug: 'burdur', region: Region.akdeniz, lat: 37.72, lng: 30.29),
    Province(id: 16, name: 'Bursa', slug: 'bursa', region: Region.marmara, lat: 40.19, lng: 29.06),
    Province(id: 17, name: 'Çanakkale', slug: 'canakkale', region: Region.marmara, lat: 40.15, lng: 26.41),
    Province(id: 18, name: 'Çankırı', slug: 'cankiri', region: Region.icAnadolu, lat: 40.60, lng: 33.62),
    Province(id: 19, name: 'Çorum', slug: 'corum', region: Region.karadeniz, lat: 40.55, lng: 34.95),
    Province(id: 20, name: 'Denizli', slug: 'denizli', region: Region.ege, lat: 37.78, lng: 29.09),
    Province(id: 21, name: 'Diyarbakır', slug: 'diyarbakir', region: Region.guneydoguAnadolu, lat: 37.91, lng: 40.24),
    Province(id: 22, name: 'Edirne', slug: 'edirne', region: Region.marmara, lat: 41.68, lng: 26.56),
    Province(id: 23, name: 'Elazığ', slug: 'elazig', region: Region.doguAnadolu, lat: 38.67, lng: 39.22),
    Province(id: 24, name: 'Erzincan', slug: 'erzincan', region: Region.doguAnadolu, lat: 39.75, lng: 39.49),
    Province(id: 25, name: 'Erzurum', slug: 'erzurum', region: Region.doguAnadolu, lat: 39.90, lng: 41.27),
    Province(id: 26, name: 'Eskişehir', slug: 'eskisehir', region: Region.icAnadolu, lat: 39.78, lng: 30.52),
    Province(id: 27, name: 'Gaziantep', slug: 'gaziantep', region: Region.guneydoguAnadolu, lat: 37.07, lng: 37.38),
    Province(id: 28, name: 'Giresun', slug: 'giresun', region: Region.karadeniz, lat: 40.91, lng: 38.39),
    Province(id: 29, name: 'Gümüşhane', slug: 'gumushane', region: Region.karadeniz, lat: 40.46, lng: 39.48),
    Province(id: 30, name: 'Hakkâri', slug: 'hakkari', region: Region.doguAnadolu, lat: 37.57, lng: 43.74),
    Province(id: 31, name: 'Hatay', slug: 'hatay', region: Region.akdeniz, lat: 36.20, lng: 36.16),
    Province(id: 32, name: 'Isparta', slug: 'isparta', region: Region.akdeniz, lat: 37.76, lng: 30.55),
    Province(id: 33, name: 'Mersin', slug: 'mersin', region: Region.akdeniz, lat: 36.80, lng: 34.63),
    Province(id: 34, name: 'İstanbul', slug: 'istanbul', region: Region.marmara, lat: 41.01, lng: 28.98),
    Province(id: 35, name: 'İzmir', slug: 'izmir', region: Region.ege, lat: 38.42, lng: 27.14),
    Province(id: 36, name: 'Kars', slug: 'kars', region: Region.doguAnadolu, lat: 40.60, lng: 43.10),
    Province(id: 37, name: 'Kastamonu', slug: 'kastamonu', region: Region.karadeniz, lat: 41.38, lng: 33.78),
    Province(id: 38, name: 'Kayseri', slug: 'kayseri', region: Region.icAnadolu, lat: 38.72, lng: 35.49),
    Province(id: 39, name: 'Kırklareli', slug: 'kirklareli', region: Region.marmara, lat: 41.73, lng: 27.22),
    Province(id: 40, name: 'Kırşehir', slug: 'kirsehir', region: Region.icAnadolu, lat: 39.15, lng: 34.16),
    Province(id: 41, name: 'Kocaeli', slug: 'kocaeli', region: Region.marmara, lat: 40.77, lng: 29.92),
    Province(id: 42, name: 'Konya', slug: 'konya', region: Region.icAnadolu, lat: 37.87, lng: 32.48),
    Province(id: 43, name: 'Kütahya', slug: 'kutahya', region: Region.ege, lat: 39.42, lng: 29.98),
    Province(id: 44, name: 'Malatya', slug: 'malatya', region: Region.doguAnadolu, lat: 38.35, lng: 38.31),
    Province(id: 45, name: 'Manisa', slug: 'manisa', region: Region.ege, lat: 38.61, lng: 27.43),
    Province(id: 46, name: 'Kahramanmaraş', slug: 'kahramanmaras', region: Region.akdeniz, lat: 37.58, lng: 36.93),
    Province(id: 47, name: 'Mardin', slug: 'mardin', region: Region.guneydoguAnadolu, lat: 37.31, lng: 40.74),
    Province(id: 48, name: 'Muğla', slug: 'mugla', region: Region.ege, lat: 37.22, lng: 28.36),
    Province(id: 49, name: 'Muş', slug: 'mus', region: Region.doguAnadolu, lat: 38.73, lng: 41.49),
    Province(id: 50, name: 'Nevşehir', slug: 'nevsehir', region: Region.icAnadolu, lat: 38.62, lng: 34.71),
    Province(id: 51, name: 'Niğde', slug: 'nigde', region: Region.icAnadolu, lat: 37.97, lng: 34.68),
    Province(id: 52, name: 'Ordu', slug: 'ordu', region: Region.karadeniz, lat: 40.98, lng: 37.88),
    Province(id: 53, name: 'Rize', slug: 'rize', region: Region.karadeniz, lat: 41.02, lng: 40.52),
    Province(id: 54, name: 'Sakarya', slug: 'sakarya', region: Region.marmara, lat: 40.77, lng: 30.40),
    Province(id: 55, name: 'Samsun', slug: 'samsun', region: Region.karadeniz, lat: 41.29, lng: 36.33),
    Province(id: 56, name: 'Siirt', slug: 'siirt', region: Region.guneydoguAnadolu, lat: 37.93, lng: 41.94),
    Province(id: 57, name: 'Sinop', slug: 'sinop', region: Region.karadeniz, lat: 42.03, lng: 35.15),
    Province(id: 58, name: 'Sivas', slug: 'sivas', region: Region.icAnadolu, lat: 39.75, lng: 37.02),
    Province(id: 59, name: 'Tekirdağ', slug: 'tekirdag', region: Region.marmara, lat: 40.98, lng: 27.51),
    Province(id: 60, name: 'Tokat', slug: 'tokat', region: Region.karadeniz, lat: 40.31, lng: 36.55),
    Province(id: 61, name: 'Trabzon', slug: 'trabzon', region: Region.karadeniz, lat: 41.00, lng: 39.72),
    Province(id: 62, name: 'Tunceli', slug: 'tunceli', region: Region.doguAnadolu, lat: 39.11, lng: 39.55),
    Province(id: 63, name: 'Şanlıurfa', slug: 'sanliurfa', region: Region.guneydoguAnadolu, lat: 37.16, lng: 38.80),
    Province(id: 64, name: 'Uşak', slug: 'usak', region: Region.ege, lat: 38.68, lng: 29.41),
    Province(id: 65, name: 'Van', slug: 'van', region: Region.doguAnadolu, lat: 38.49, lng: 43.38),
    Province(id: 66, name: 'Yozgat', slug: 'yozgat', region: Region.icAnadolu, lat: 39.82, lng: 34.81),
    Province(id: 67, name: 'Zonguldak', slug: 'zonguldak', region: Region.karadeniz, lat: 41.46, lng: 31.80),
    Province(id: 68, name: 'Aksaray', slug: 'aksaray', region: Region.icAnadolu, lat: 38.37, lng: 34.03),
    Province(id: 69, name: 'Bayburt', slug: 'bayburt', region: Region.karadeniz, lat: 40.26, lng: 40.22),
    Province(id: 70, name: 'Karaman', slug: 'karaman', region: Region.icAnadolu, lat: 37.18, lng: 33.22),
    Province(id: 71, name: 'Kırıkkale', slug: 'kirikkale', region: Region.icAnadolu, lat: 39.85, lng: 33.51),
    Province(id: 72, name: 'Batman', slug: 'batman', region: Region.guneydoguAnadolu, lat: 37.88, lng: 41.13),
    Province(id: 73, name: 'Şırnak', slug: 'sirnak', region: Region.guneydoguAnadolu, lat: 37.52, lng: 42.46),
    Province(id: 74, name: 'Bartın', slug: 'bartin', region: Region.karadeniz, lat: 41.64, lng: 32.34),
    Province(id: 75, name: 'Ardahan', slug: 'ardahan', region: Region.doguAnadolu, lat: 41.11, lng: 42.70),
    Province(id: 76, name: 'Iğdır', slug: 'igdir', region: Region.doguAnadolu, lat: 39.92, lng: 44.05),
    Province(id: 77, name: 'Yalova', slug: 'yalova', region: Region.marmara, lat: 40.65, lng: 29.27),
    Province(id: 78, name: 'Karabük', slug: 'karabuk', region: Region.karadeniz, lat: 41.20, lng: 32.62),
    Province(id: 79, name: 'Kilis', slug: 'kilis', region: Region.guneydoguAnadolu, lat: 36.72, lng: 37.12),
    Province(id: 80, name: 'Osmaniye', slug: 'osmaniye', region: Region.akdeniz, lat: 37.07, lng: 36.25),
    Province(id: 81, name: 'Düzce', slug: 'duzce', region: Region.karadeniz, lat: 40.84, lng: 31.16),
  ];

  static final Map<String, Province> _bySlug = {
    for (final province in all) province.slug: province,
  };

  static final List<Province> _alphabetical =
      List.unmodifiable(TrText.sortedBy<Province>(all, (p) => p.name));

  /// Türk alfabesine göre sıralı iller (Adana … Zonguldak; `Çanakkale`
  /// `Bursa`dan, `İstanbul` `Isparta`dan sonra gelir).
  static List<Province> get alphabetical => _alphabetical;

  /// Plaka kodundan il; aralık dışındaysa `null`.
  static Province? byId(int? id) =>
      id == null || id < 1 || id > all.length ? null : all[id - 1];

  /// URL parçasından il (`sanliurfa`); yoksa `null`.
  static Province? bySlug(String? slug) => slug == null ? null : _bySlug[slug];

  /// Addan il; büyük/küçük harf ve Türkçe karakter farkı gözetmez
  /// (`ISTANBUL`, `istanbul`, `İstanbul`, `Hakkari` hepsi bulunur). Yalnızca
  /// resmî il adları tanınır.
  static Province? byName(String? name) =>
      name == null ? null : _bySlug[TrText.slugify(name)];

  /// İl adı; bilinmeyen kodda `null`.
  static String? nameOf(int? id) => byId(id)?.name;

  /// [region] bölgesindeki iller (plaka sırasıyla).
  static List<Province> inRegion(Region region) =>
      [for (final province in all) if (province.region == region) province];

  /// [point] noktasına en yakın il merkezi.
  static Province nearest(GeoPoint point) {
    var best = all.first;
    var bestDistance = double.infinity;
    for (final province in all) {
      final distance = point.distanceKm(province.center);
      if (distance < bestDistance) {
        bestDistance = distance;
        best = province;
      }
    }
    return best;
  }

  /// Ad araması (il seçici için): önce adı [query] ile başlayanlar, sonra
  /// içerenler; Türkçe karakterler katlanır. Boş sorgu tüm illeri
  /// alfabetik döndürür.
  static List<Province> search(String query) {
    final needle = TrText.trNormalize(query);
    if (needle.isEmpty) return alphabetical;
    final starts = <Province>[];
    final contains = <Province>[];
    for (final province in alphabetical) {
      final hay = TrText.trNormalize(province.name);
      if (hay.startsWith(needle)) {
        starts.add(province);
      } else if (hay.contains(needle)) {
        contains.add(province);
      }
    }
    return [...starts, ...contains];
  }
}
