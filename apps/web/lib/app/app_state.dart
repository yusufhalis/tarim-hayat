import 'dart:async';
import 'dart:convert';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tarayıcıda saklanan tercihler; açılışta `main` içinde yüklenir.
final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('prefsProvider main() içinde verilmeli'));

/// Tema modu (varsayılan: gece modu). Seçim bir sonraki ziyarette hatırlanır;
/// adresteki `?tema=acik` / `?tema=koyu` seçimi geçersiz kılar.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'th_tema';

  @override
  ThemeMode build() {
    // queryParameters çözülemeyen adreste ("/?q=%E7oban") hata verir, site hiç açılmazdı.
    final choice = RegExp(r'(?:^|&)tema=(\w+)').firstMatch(Uri.base.query)?[1] ?? ref.watch(prefsProvider).getString(_key);
    return choice == 'acik' ? ThemeMode.light : ThemeMode.dark;
  }

  void toggle() {
    state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    unawaited(ref.read(prefsProvider).setString(_key, state == ThemeMode.light ? 'acik' : 'koyu'));
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

final _uuid = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');

/// Giriş yapmamış ziyaretçinin favorileri tarayıcıda durur; giriş yapınca hesaba taşınır.
class BrowserFavorites implements GuestFavoritesStore {
  BrowserFavorites(this._prefs);

  static const _key = 'th_favoriler';

  final SharedPreferences _prefs;

  @override
  Set<String> read() => {...?_prefs.getStringList(_key)?.where(_uuid.hasMatch)};

  @override
  Future<void> write(Set<String> ids) => _prefs.setStringList(_key, ids.toList());
}

/// Üst bardaki konum: kullanıcının bu tarayıcıdaki seçimi, yoksa hesabındaki konum.
class PlaceNotifier extends Notifier<PlaceRef?> {
  static const _key = 'th_konum';

  @override
  PlaceRef? build() => _read(ref.watch(prefsProvider).getString(_key)) ?? ref.watch(accountProvider.select((a) => a.value?.place));

  void select(PlaceRef place) {
    state = place;
    unawaited(
      ref.read(prefsProvider).setString(
            _key,
            jsonEncode({'il': place.provinceId, 'ilce': place.districtId, 'ad': place.districtName, 'lat': place.point?.lat, 'lng': place.point?.lng}),
          ),
    );
  }

  static PlaceRef? _read(String? saved) {
    try {
      final j = jsonDecode(saved ?? '{}');
      final province = TurkeyProvinces.byId(j is Map ? j['il'] as int? : null);
      if (province == null) return null;
      final lat = (j as Map)['lat'] as num?;
      final lng = j['lng'] as num?;
      return PlaceRef(
        provinceId: province.id,
        provinceName: province.name,
        districtId: j['ilce'] as int?,
        districtName: j['ad'] as String?,
        point: lat == null || lng == null ? province.center : GeoPoint(lat.toDouble(), lng.toDouble()),
      );
    } on Object {
      return null; // Eski ya da bozuk kayıt: seçim yapılmamış say.
    }
  }
}

final placeProvider = NotifierProvider<PlaceNotifier, PlaceRef?>(PlaceNotifier.new);

/// E-postadaki şifre yenileme bağlantısıyla gelindiğinde bir kez haber verir.
final passwordRecoveryProvider = StreamProvider<void>((ref) => ref.watch(authRepositoryProvider).passwordRecovery);

/// Oturum açıkken "çevrimiçi" bilgisini birkaç dakikada bir tazeler.
final presenceProvider = Provider<void>((ref) {
  if (ref.watch(currentUserIdProvider) == null) return;
  void touch() => unawaited(ref.read(profileRepositoryProvider).touch().catchError((Object _) {}));
  touch();
  final timer = Timer.periodic(const Duration(minutes: 4), (_) => touch());
  ref.onDispose(timer.cancel);
});

/// Karşılaştırma listesi (en fazla 4 ilanın kimliği); sayfa yenilenince de durur.
class CompareNotifier extends Notifier<List<String>> {
  static const _key = 'th_karsilastir';

  @override
  List<String> build() {
    final saved = [...?ref.watch(prefsProvider).getStringList(_key)?.where(_uuid.hasMatch).take(4)];
    // Bağlantı yoksa liste olduğu gibi kalır.
    if (saved.isNotEmpty) Future.microtask(load).ignore();
    return saved;
  }

  /// Listedeki ilanlar. Yayından kalkan ilan listeden düşer; yoksa dört yerden birini
  /// tutar, sayacı da şaşırtırdı.
  Future<List<Listing>> load() async {
    final ids = state;
    final found = await ref.read(listingRepositoryProvider).byRefs(ids);
    final gone = ids.toSet().difference({for (final l in found) l.id});
    if (gone.isNotEmpty && ref.mounted) _save([for (final id in state) if (!gone.contains(id)) id]);
    return found;
  }

  void _save(List<String> ids) {
    state = ids;
    unawaited(ref.read(prefsProvider).setStringList(_key, ids));
  }

  bool toggle(String id) {
    if (state.contains(id)) {
      _save(state.where((e) => e != id).toList());
      return true;
    }
    if (state.length >= 4) {
      return false;
    }
    _save(<String>[...state, id]);
    return true;
  }

  void clear() => _save(const <String>[]);
}

final compareProvider = NotifierProvider<CompareNotifier, List<String>>(CompareNotifier.new);

/// Karşılaştırılan ilanların kartları.
final comparedListingsProvider = FutureProvider.autoDispose<List<Listing>>((ref) {
  ref.watch(compareProvider);
  return ref.read(compareProvider.notifier).load();
});
