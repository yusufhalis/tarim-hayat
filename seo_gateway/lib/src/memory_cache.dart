/// Kısa ömürlü bellek önbelleği.
///
/// Aynı anahtar aynı anda bir kez üretilir; yer dolunca en uzun süredir istenmeyen atılır.
class MemoryCache<T> {
  /// En çok [maxEntries] kayıt tutar. [isWeak] kayıtlar (bulunamayan ilan gibi) ayrı yerde,
  /// aynı sınırla durur: uydurma adresleri sıralayan biri gerçek sayfaları önbellekten atamaz.
  MemoryCache({required this.maxEntries, required this.now, bool Function(T value)? isWeak}) : _isWeak = isWeak ?? ((_) => false);

  /// Kayıt sınırı.
  final int maxEntries;

  /// Saat.
  final DateTime Function() now;

  final bool Function(T value) _isWeak;
  final _strong = <String, ({T value, DateTime expires})>{};
  final _weak = <String, ({T value, DateTime expires})>{};
  final _loading = <String, Future<T>>{};
  var _generation = 0;

  /// Saklanan değer ya da [load] sonucu. [load], süresi dolmuş eski değeri de alır; yenisi
  /// üretilemezse onu geri verebilir.
  Future<T> get(String key, Future<(T, Duration)> Function(T? stale) load) {
    final entries = _strong.containsKey(key) ? _strong : _weak;
    final entry = entries.remove(key);
    if (entry != null) {
      entries[key] = entry;
      if (now().isBefore(entry.expires)) return Future.value(entry.value);
    }
    return _loading[key] ??= _load(key, () => load(entry?.value));
  }

  Future<T> _load(String key, Future<(T, Duration)> Function() load) async {
    final generation = _generation;
    try {
      final (value, ttl) = await load();
      if (generation == _generation) {
        _strong.remove(key);
        _weak.remove(key);
        final entries = _isWeak(value) ? _weak : _strong;
        entries[key] = (value: value, expires: now().add(ttl));
        if (entries.length > maxEntries) entries.remove(entries.keys.first);
      }
      return value;
    } finally {
      if (generation == _generation) _loading.remove(key)?.ignore();
    }
  }

  /// Her şeyi unutur; sürmekte olan üretimlerin sonucu da saklanmaz.
  void clear() {
    _generation++;
    _strong.clear();
    _weak.clear();
    _loading.clear();
  }
}
