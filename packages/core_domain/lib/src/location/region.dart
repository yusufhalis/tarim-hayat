import '../common/enum_contracts.dart';

/// Türkiye'nin yedi coğrafi bölgesi.
enum Region implements DbEnum, Labeled, Sluggable {
  /// Marmara Bölgesi.
  marmara('marmara', 'Marmara', 'marmara'),

  /// Ege Bölgesi.
  ege('ege', 'Ege', 'ege'),

  /// Akdeniz Bölgesi.
  akdeniz('akdeniz', 'Akdeniz', 'akdeniz'),

  /// İç Anadolu Bölgesi.
  icAnadolu('ic_anadolu', 'İç Anadolu', 'ic-anadolu'),

  /// Karadeniz Bölgesi.
  karadeniz('karadeniz', 'Karadeniz', 'karadeniz'),

  /// Doğu Anadolu Bölgesi.
  doguAnadolu('dogu_anadolu', 'Doğu Anadolu', 'dogu-anadolu'),

  /// Güneydoğu Anadolu Bölgesi.
  guneydoguAnadolu(
    'guneydogu_anadolu',
    'Güneydoğu Anadolu',
    'guneydogu-anadolu',
  );

  const Region(this.dbValue, this.label, this.slug);

  @override
  final String dbValue;

  @override
  final String label;

  @override
  final String slug;

  /// Uzun ad: `Doğu Anadolu Bölgesi`.
  String get fullLabel => '$label Bölgesi';

  /// Veritabanı değerinden; bilinmiyorsa [ArgumentError].
  static Region fromDb(String value) => values.byDb(value);

  /// Veritabanı değerinden; bilinmiyorsa `null`.
  static Region? tryFromDb(String? value) => values.tryByDb(value);

  /// URL parçasından; bilinmiyorsa `null`.
  static Region? fromSlug(String? slug) => values.tryBySlug(slug);
}
