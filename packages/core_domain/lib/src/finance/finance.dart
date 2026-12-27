/// Finansman: kayıtlı hesaplar, hibe ve sigorta kartları.
library;

/// Karışımdaki yem: bir hayvana günde kaç kilo verildiği, kilogram fiyatı (TL) ve ham protein yüzdesi.
typedef RationFeed = ({String name, double kg, double price, double? protein});

/// Bir hayvana günde verilen yem karışımı.
class Ration {
  /// Karışım oluşturur.
  const Ration(this.feeds);

  /// Yemler.
  final List<RationFeed> feeds;

  /// Hayvan başına günlük yem (kg).
  double get kg => feeds.fold(0, (sum, f) => sum + f.kg);

  /// Hayvan başına günlük maliyet (TL).
  double get cost => feeds.fold(0, (sum, f) => sum + f.kg * f.price);

  /// Protein oranı yazılmamış yemler.
  List<String> get withoutProtein => [for (final f in feeds) if (f.kg > 0 && f.protein == null) f.name];

  /// Karışımın ham protein yüzdesi (ağırlıklı ortalama); bir yemin oranı bile eksikse `null`.
  double? get protein => kg > 0 && withoutProtein.isEmpty ? feeds.fold(0.0, (sum, f) => sum + f.kg * (f.protein ?? 0)) / kg : null;
}

/// Kaydedilmiş hesap (kredi, besi ya da yem karışımı).
class SavedCalculation {
  /// Hesap oluşturur.
  const SavedCalculation({required this.id, required this.kind, required this.input, required this.result, required this.createdAt, this.title, this.feeds = const []});

  /// Kimlik.
  final String id;

  /// `loan`, `fattening` ya da `ration`.
  final String kind;

  /// Kullanıcının verdiği ad.
  final String? title;

  /// Girdi değerleri.
  final Map<String, Object?> input;

  /// Yem karışımının yemleri; diğer hesaplarda boş.
  final List<RationFeed> feeds;

  /// Sonuç değerleri.
  final Map<String, Object?> result;

  /// Kayıt zamanı.
  final DateTime createdAt;

  /// Sayısal girdi.
  double inputOf(String key) => (input[key] as num?)?.toDouble() ?? 0;

  /// Sayısal sonuç.
  double resultOf(String key) => (result[key] as num?)?.toDouble() ?? 0;
}

/// Hibe / sigorta bilgi kartı.
class InfoCard {
  /// Kart oluşturur.
  const InfoCard({required this.id, required this.title, this.body, this.items = const [], this.tag, this.icon, this.url});

  /// Kimlik.
  final String id;

  /// Başlık.
  final String title;

  /// Açıklama.
  final String? body;

  /// Maddeler.
  final List<String> items;

  /// Etiket.
  final String? tag;

  /// Simge anahtarı.
  final String? icon;

  /// Resmî kaynak bağlantısı.
  final String? url;
}

/// Finansman sayfasının içerik kartları.
typedef FinanceContent = ({List<InfoCard> grants, List<InfoCard> insurance});
