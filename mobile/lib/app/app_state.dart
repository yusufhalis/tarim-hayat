import 'dart:async';
import 'dart:convert';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Telefonda saklanan tercihler; açılışta `main` içinde yüklenir.
final prefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('prefsProvider main() içinde verilmeli'),
);

/// Tema modu (varsayılan: aydınlık). Seçim bir sonraki açılışta hatırlanır.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'th_tema';

  @override
  ThemeMode build() => ref.watch(prefsProvider).getString(_key) == 'koyu' ? ThemeMode.dark : ThemeMode.light;

  void toggle() {
    state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    unawaited(ref.read(prefsProvider).setString(_key, state == ThemeMode.light ? 'acik' : 'koyu'));
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

/// Karşılama ekranı yalnızca ilk açılışta gösterilir.
abstract final class WelcomeSeen {
  static const _key = 'th_karsilandi';

  static bool read(SharedPreferences prefs) => prefs.getBool(_key) ?? false;

  static void save(WidgetRef ref) => unawaited(ref.read(prefsProvider).setBool(_key, true));
}

final _uuid = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');

/// Giriş yapmamış ziyaretçinin favorileri telefonda durur; giriş yapınca hesaba taşınır.
class DeviceFavorites implements GuestFavoritesStore {
  DeviceFavorites(this._prefs);

  static const _key = 'th_favoriler';

  final SharedPreferences _prefs;

  @override
  Set<String> read() => {...?_prefs.getStringList(_key)?.where(_uuid.hasMatch)};

  @override
  Future<void> write(Set<String> ids) => _prefs.setStringList(_key, ids.toList());
}

/// Konumun telefona yazılan hâli; bkz. [placeFromText].
String placeToText(PlaceRef place) => jsonEncode({
  'il': place.provinceId,
  'ilce': place.districtId,
  'ad': place.districtName,
  'lat': place.point?.lat,
  'lng': place.point?.lng,
});

/// [placeToText] ile yazılan konum; yoksa, eski ya da bozuksa null.
PlaceRef? placeFromText(String? saved) {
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
    return null;
  }
}

/// Kullanıcının konumu: bu telefondaki seçimi, yoksa hesabındaki konum.
class PlaceNotifier extends Notifier<PlaceRef?> {
  static const _key = 'th_konum';

  @override
  PlaceRef? build() =>
      placeFromText(ref.watch(prefsProvider).getString(_key)) ??
      ref.watch(accountProvider.select((a) => a.value?.place));

  void select(PlaceRef place) {
    state = place;
    unawaited(ref.read(prefsProvider).setString(_key, placeToText(place)));
  }
}

final placeProvider = NotifierProvider<PlaceNotifier, PlaceRef?>(PlaceNotifier.new);

/// Son aranan kelimeler (en yenisi başta, en çok 6); yalnızca bu telefonda durur.
class RecentSearchesNotifier extends Notifier<List<String>> {
  static const _key = 'th_aramalar';

  @override
  List<String> build() => ref.watch(prefsProvider).getStringList(_key) ?? const [];

  void add(String text) {
    final word = text.trim();
    if (word.length < 2) return;
    _save([word, ...state.where((w) => w.trNormalized != word.trNormalized)].take(6).toList());
  }

  void clear() => _save(const []);

  void _save(List<String> words) {
    state = words;
    unawaited(ref.read(prefsProvider).setStringList(_key, words));
  }
}

final recentSearchesProvider = NotifierProvider<RecentSearchesNotifier, List<String>>(RecentSearchesNotifier.new);

/// E-postadaki şifre yenileme bağlantısıyla gelindiğinde bir kez haber verir.
final passwordRecoveryProvider = StreamProvider<void>((ref) => ref.watch(authRepositoryProvider).passwordRecovery);

/// Uygulama ekrandayken "çevrimiçi" bilgisini birkaç dakikada bir tazeler.
final presenceProvider = Provider<void>((ref) {
  if (ref.watch(currentUserIdProvider) == null) return;
  void touch() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    unawaited(ref.read(profileRepositoryProvider).touch().catchError((Object _) {}));
  }

  touch();
  final timer = Timer.periodic(const Duration(minutes: 4), (_) => touch());
  final lifecycle = AppLifecycleListener(onResume: touch);
  ref.onDispose(() {
    timer.cancel();
    lifecycle.dispose();
  });
});

/// Karşılaştırma listesi (en fazla 4 ilanın kimliği); uygulama kapanınca da durur.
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
    if (gone.isNotEmpty && ref.mounted) {
      _save([
        for (final id in state)
          if (!gone.contains(id)) id,
      ]);
    }
    return found;
  }

  void _save(List<String> ids) {
    state = ids;
    unawaited(ref.read(prefsProvider).setStringList(_key, ids));
  }

  /// Listeye ekler ya da çıkarır; dört ilan doluysa false döner.
  bool toggle(String id) {
    if (state.contains(id)) {
      _save(state.where((e) => e != id).toList());
      return true;
    }
    if (state.length >= 4) return false;
    _save([...state, id]);
    return true;
  }

  void clear() => _save(const []);
}

final compareProvider = NotifierProvider<CompareNotifier, List<String>>(CompareNotifier.new);

/// Karşılaştırılan ilanların kartları.
final comparedListingsProvider = FutureProvider.autoDispose<List<Listing>>((ref) {
  ref.watch(compareProvider);
  return ref.read(compareProvider.notifier).load();
});
