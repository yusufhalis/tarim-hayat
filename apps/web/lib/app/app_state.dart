import 'dart:async';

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
    final choice = Uri.base.queryParameters['tema'] ?? ref.watch(prefsProvider).getString(_key);
    return choice == 'acik' ? ThemeMode.light : ThemeMode.dark;
  }

  void toggle() {
    state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    unawaited(ref.read(prefsProvider).setString(_key, state == ThemeMode.light ? 'acik' : 'koyu'));
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

/// Favori ilanlar.
class FavoritesNotifier extends Notifier<Set<String>> {
  static const _key = 'th_favoriler';

  @override
  Set<String> build() => <String>{...?ref.watch(prefsProvider).getStringList(_key)};

  void toggle(String id) {
    final next = <String>{...state};
    if (!next.remove(id)) {
      next.add(id);
    }
    state = next;
    unawaited(ref.read(prefsProvider).setStringList(_key, next.toList()));
  }
}

final favoritesProvider = NotifierProvider<FavoritesNotifier, Set<String>>(FavoritesNotifier.new);

/// Kullanıcının profil bilgileri (bu oturum için).
class UserProfile {
  const UserProfile({required this.name, required this.role, required this.place, this.about = ''});

  final String name;
  final String role;
  final String place;
  final String about;

  String get firstName => name.split(' ').first;
}

class ProfileNotifier extends Notifier<UserProfile> {
  @override
  UserProfile build() => const UserProfile(name: 'Mehmet Yılmaz', role: 'Bireysel Üretici', place: 'Erzurum / Oltu');

  void save(UserProfile value) => state = value;
}

final profileProvider = NotifierProvider<ProfileNotifier, UserProfile>(ProfileNotifier.new);

/// Seçili konum (üst bardaki konum seçici).
class LocationNotifier extends Notifier<String> {
  @override
  String build() => 'Erzurum / Oltu';

  void select(String value) => state = value;
}

final locationProvider = NotifierProvider<LocationNotifier, String>(LocationNotifier.new);

/// Karşılaştırma listesi (en fazla 4 ilan).
class CompareNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => const <String>[];

  bool toggle(String id) {
    if (state.contains(id)) {
      state = state.where((e) => e != id).toList();
      return true;
    }
    if (state.length >= 4) {
      return false;
    }
    state = <String>[...state, id];
    return true;
  }

  void clear() => state = const <String>[];
}

final compareProvider = NotifierProvider<CompareNotifier, List<String>>(CompareNotifier.new);
