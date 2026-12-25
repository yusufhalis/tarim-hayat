import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

/// Değer eşitliği sağlayan küçük karışım (Equatable benzeri).
///
/// Sınıf yalnızca [props] listesini verir; `==`, `hashCode` ve `toString`
/// buradan gelir. Liste, küme ve eşlemeler içerikleriyle karşılaştırılır
/// (kümelerde sıra önemsizdir), bu yüzden modeller Riverpod `family`
/// anahtarı olarak güvenle kullanılabilir.
mixin ValueEquality {
  static const DeepCollectionEquality _equality = DeepCollectionEquality();

  /// Eşitliğe katılan alanlar (bildirim sırasıyla).
  @protected
  List<Object?> get props;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ValueEquality &&
          other.runtimeType == runtimeType &&
          _equality.equals(props, other.props);

  @override
  int get hashCode => Object.hash(runtimeType, _equality.hash(props));

  @override
  String toString() => '$runtimeType(${props.join(', ')})';
}
