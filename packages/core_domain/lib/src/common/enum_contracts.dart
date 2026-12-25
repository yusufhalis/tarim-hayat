/// Veritabanında (İngilizce, snake_case) karşılığı olan enum'ların sözleşmesi.
///
/// Her enum ayrıca `fromDb` / `tryFromDb` statik yardımcılarını sunar.
abstract interface class DbEnum {
  /// Veritabanındaki değer; ör. `large_ruminant`.
  String get dbValue;
}

/// Kullanıcıya gösterilecek Türkçe etiketi olan değerler.
abstract interface class Labeled {
  /// Türkçe arayüz etiketi; ör. `Büyükbaş`.
  String get label;
}

/// URL'de görünen Türkçe (ASCII) kısa adı olan değerler.
abstract interface class Sluggable {
  /// URL parçası; ör. `buyukbas`.
  String get slug;
}

/// `dbValue` üzerinden enum arama yardımcıları.
extension DbEnumLookup<T extends DbEnum> on Iterable<T> {
  /// [value] ile eşleşen değeri döndürür; yoksa `null`.
  T? tryByDb(String? value) {
    if (value == null) return null;
    for (final item in this) {
      if (item.dbValue == value) return item;
    }
    return null;
  }

  /// [value] ile eşleşen değeri döndürür; yoksa [orElse], o da yoksa
  /// [ArgumentError] fırlatır.
  T byDb(String? value, {T? orElse}) {
    final found = tryByDb(value);
    if (found != null) return found;
    if (orElse != null) return orElse;
    throw ArgumentError.value(value, 'value', 'Bilinmeyen $T değeri');
  }
}

/// `slug` üzerinden enum arama yardımcıları.
extension SlugLookup<T extends Sluggable> on Iterable<T> {
  /// [slug] ile eşleşen değeri döndürür; yoksa `null`.
  T? tryBySlug(String? slug) {
    if (slug == null) return null;
    for (final item in this) {
      if (item.slug == slug) return item;
    }
    return null;
  }
}
