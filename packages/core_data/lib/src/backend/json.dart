import 'package:core_domain/core_domain.dart';

/// Sunucudan gelen JSON nesnesi.
typedef JsonMap = Map<String, dynamic>;

/// JSON alanlarını tür güvenli okur.
///
/// `strOrNull` gibi `…OrNull` çeşitleri alan yoksa ya da `null` ise `null` döner;
/// diğerleri [FormatException] fırlatır (bozuk yanıt sessizce geçmesin).
extension JsonRead on JsonMap {
  Never _bad(String key, String type) =>
      throw FormatException('"$key" alanı $type olmalı', this[key]);

  /// Metin alanı.
  String str(String key) => strOrNull(key) ?? _bad(key, 'metin');

  /// Metin alanı ya da `null`.
  String? strOrNull(String key) => this[key]?.toString();

  /// Tam sayı alanı.
  int integer(String key) => intOrNull(key) ?? _bad(key, 'tam sayı');

  /// NaN ve sonsuz (`numeric` alanda metin olarak gelebilir) yok sayılır:
  /// yazıya çevrilemez, sayfayı çökertir.
  num? _finite(String key) {
    final n = switch (this[key]) { final num n => n, final String s => num.tryParse(s), _ => null };
    return n != null && n.isFinite ? n : null;
  }

  /// Tam sayı alanı ya da `null`.
  int? intOrNull(String key) => _finite(key)?.toInt();

  /// Sayı alanı (`numeric` → `double`).
  double dbl(String key) => dblOrNull(key) ?? _bad(key, 'sayı');

  /// Sayı alanı ya da `null`.
  double? dblOrNull(String key) => _finite(key)?.toDouble();

  /// Mantıksal alan; yoksa [orElse].
  bool boolean(String key, {bool orElse = false}) =>
      this[key] is bool ? this[key] as bool : orElse;

  /// Zaman damgası (yerel saate çevrilir) ya da tarih.
  DateTime time(String key) => timeOrNull(key) ?? _bad(key, 'tarih');

  /// Zaman damgası ya da `null`. `2026-12-25` gibi yalın tarihler o günün,
  /// `2026-12` gibi aylar ayın ilk gününün yerel gece yarısıdır; saat dilimi
  /// içeren değerler yerel saate çevrilir.
  DateTime? timeOrNull(String key) {
    final text = strOrNull(key) ?? '';
    return DateTime.tryParse(text.length == 7 ? '$text-01' : text)?.toLocal();
  }

  /// İç nesne (`Map.map` ile karışmasın diye adı `obj`).
  JsonMap obj(String key) => mapOrNull(key) ?? _bad(key, 'nesne');

  /// İç nesne ya da `null`.
  JsonMap? mapOrNull(String key) => switch (this[key]) {
        final Map<dynamic, dynamic> m => m.cast<String, dynamic>(),
        _ => null,
      };

  /// Nesne dizisi; alan yoksa boş liste.
  List<JsonMap> mapList(String key) => asMapList(this[key]);

  /// Metin dizisi; alan yoksa boş liste.
  List<String> strList(String key) => switch (this[key]) {
        final List<dynamic> l => [for (final e in l) e.toString()],
        _ => const [],
      };

  /// Sayı dizisi; alan yoksa boş liste.
  List<double> dblList(String key) => switch (this[key]) {
        final List<dynamic> l => [for (final e in l) (e as num).toDouble()],
        _ => const [],
      };

  /// [key] dizisini [item] ile modele çevirir.
  List<T> listOf<T>(String key, T Function(JsonMap json) item) =>
      List.unmodifiable(mapList(key).map(item));
}

/// JSON dizisini nesne listesine çevirir (dizi değilse boş liste).
List<JsonMap> asMapList(Object? json) => switch (json) {
      final List<dynamic> l => [
          for (final e in l) (e as Map<dynamic, dynamic>).cast<String, dynamic>(),
        ],
      _ => const [],
    };

/// `null` değerleri atar (gövdede yalnızca verilen alanlar gitsin).
JsonMap compact(JsonMap json) =>
    {for (final e in json.entries) if (e.value != null) e.key: e.value};

/// Tarihi `2026-12-25` biçiminde yazar (`date` sütunları için).
String? dateOnly(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// `{items, total, total_capped, page, page_size}` belgesini okur.
Paged<T> pagedFromJson<T>(JsonMap json, T Function(JsonMap json) item) => Paged<T>(
      items: json.listOf('items', item),
      total: json.intOrNull('total') ?? 0,
      totalCapped: json.boolean('total_capped'),
      page: json.intOrNull('page') ?? 1,
      pageSize: json.intOrNull('page_size') ?? 24,
    );

/// `{items, next_cursor}` belgesini okur.
CursorPage<T> cursorPageFromJson<T>(JsonMap json, T Function(JsonMap json) item) =>
    CursorPage<T>(
      items: json.listOf('items', item),
      nextCursor: json.strOrNull('next_cursor'),
    );
