import '../../kit/kit.dart';

/// Bazı sekmelere özel süzgeçler: `sekme` değeri (ilk sekme null) → o sekmede anlamlı olanlar.
/// Hiçbir sekmede yazmayan süzgeç hepsinde geçerlidir.
typedef TabFilters = Map<String?, Set<String>>;

/// Adresle gelen süzgeçlerden, açılan sekmede anlamı olmayanları ayıklar. Bilinmeyen sekme ilk sekme sayılır.
Map<String, String> tabParams(Map<String, String> params, TabFilters only) {
  final tab = only.containsKey(params['sekme']) ? params['sekme'] : null;
  return {...params}..removeWhere((key, _) => _foreign(tab, only).contains(key));
}

/// Sekmeyi değiştirir; yeni sekmede anlamı olmayan süzgeçler kalkar.
void openTab(MarketFilters f, String? tab, TabFilters only) =>
    f.set({'sekme': tab, for (final key in _foreign(tab, only)) key: null});

Set<String> _foreign(String? tab, TabFilters only) =>
    {for (final keys in only.values) ...keys}.difference(only[tab] ?? const {});
