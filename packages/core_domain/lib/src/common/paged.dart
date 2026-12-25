import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

/// Sayfalanmış sonuç.
///
/// [page] 1'den başlar. `Paged.slice` bellekteki bir listeden sayfa keser.
@immutable
class Paged<T> {
  /// Sayfa oluşturur.
  const Paged({
    required this.items,
    required this.total,
    this.page = 1,
    this.pageSize = 24,
  });

  /// Boş sonuç.
  const Paged.empty({this.page = 1, this.pageSize = 24})
      : items = const [],
        total = 0;

  /// [all] listesinden [page]. sayfayı keser; `total = all.length`.
  factory Paged.slice(List<T> all, {int page = 1, int pageSize = 24}) {
    final safePage = page < 1 ? 1 : page;
    final safeSize = pageSize < 1 ? 1 : pageSize;
    final start = (safePage - 1) * safeSize;
    final items = start >= all.length
        ? <T>[]
        : all.sublist(start, (start + safeSize).clamp(0, all.length));
    return Paged(
      items: List.unmodifiable(items),
      total: all.length,
      page: safePage,
      pageSize: safeSize,
    );
  }

  /// Bu sayfadaki kayıtlar.
  final List<T> items;

  /// Tüm sayfalardaki toplam kayıt sayısı.
  final int total;

  /// Sayfa numarası (1'den başlar).
  final int page;

  /// Sayfa başına kayıt sayısı.
  final int pageSize;

  /// Toplam sayfa sayısı (kayıt yoksa `0`).
  int get totalPages => total <= 0 ? 0 : ((total - 1) ~/ pageSize) + 1;

  /// Sonraki sayfa var mı?
  bool get hasMore => page * pageSize < total;

  /// Önceki sayfa var mı?
  bool get hasPrevious => page > 1;

  /// Bu sayfa boş mu?
  bool get isEmpty => items.isEmpty;

  /// Bu sayfada kayıt var mı?
  bool get isNotEmpty => items.isNotEmpty;

  /// Sayfadaki ilk kaydın sıra numarası (1'den başlar; boşsa `0`).
  int get firstIndex => items.isEmpty ? 0 : (page - 1) * pageSize + 1;

  /// Sayfadaki son kaydın sıra numarası (boşsa `0`).
  int get lastIndex => items.isEmpty ? 0 : (page - 1) * pageSize + items.length;

  /// Kayıtları [convert] ile dönüştürür; sayfa bilgisi korunur.
  Paged<R> map<R>(R Function(T item) convert) => Paged<R>(
        items: List.unmodifiable(items.map(convert)),
        total: total,
        page: page,
        pageSize: pageSize,
      );

  /// "Daha fazla yükle" için: [next] sayfasının kayıtlarını bu sayfanın
  /// sonuna ekler.
  Paged<T> append(Paged<T> next) => Paged<T>(
        items: List.unmodifiable([...items, ...next.items]),
        total: next.total,
        page: next.page,
        pageSize: next.pageSize,
      );

  @override
  bool operator ==(Object other) =>
      other is Paged<T> &&
      other.total == total &&
      other.page == page &&
      other.pageSize == pageSize &&
      const ListEquality<Object?>().equals(other.items, items);

  @override
  int get hashCode => Object.hash(
        total,
        page,
        pageSize,
        const ListEquality<Object?>().hash(items),
      );

  @override
  String toString() =>
      'Paged<$T>(page: $page/$totalPages, items: ${items.length}, total: $total)';
}
