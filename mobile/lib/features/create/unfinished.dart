import 'dart:async';
import 'dart:convert';

import 'package:core_data/core_data.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_state.dart';
import '../../app/device.dart';

/// Bu üyenin yarım kalan ilan formu; yoksa null.
///
/// Android, kamera açıkken ya da uygulama arka plandayken bellek açmak için uygulamayı kapatabilir. Form bu yüzden
/// uygulama ekrandan giderken telefona yazılır; ilan verilince ya da formdan vazgeçilince silinir.
class UnfinishedListing extends Notifier<JsonMap?> {
  static const _key = 'th_yarim_ilan';

  @override
  JsonMap? build() {
    final user = ref.watch(currentUserIdProvider);
    try {
      final saved = jsonDecode(ref.watch(prefsProvider).getString(_key) ?? 'null') as JsonMap?;
      return user != null && saved?['user'] == user ? saved : null;
    } on Object {
      return null; // Bozuk kayıt: yarım ilan yok say.
    }
  }

  Future<void> keep(JsonMap form) async {
    final user = ref.read(currentUserIdProvider);
    if (user == null) return;
    state = {...form, 'user': user};
    await ref.read(prefsProvider).setString(_key, jsonEncode(state));
  }

  void clear() {
    state = null;
    unawaited(ref.read(prefsProvider).remove(_key));
  }
}

final unfinishedListingProvider = NotifierProvider<UnfinishedListing, JsonMap?>(UnfinishedListing.new);

/// Kamera ya da galeri açıkken uygulama kapandıysa orada çekilen ya da seçilen fotoğraflar. Açılışta `main` içinde
/// okunur; formu geri getiren sayfa bir kez kullanıp boşaltır.
final lostPhotosProvider = Provider<List<XFile>>((ref) => []);

/// Yarım kalan formda yüklenmiş fotoğrafların kayıtları.
List<JsonMap> photosOf(JsonMap unfinished) => [...(unfinished['photos'] as List).cast<JsonMap>()];
