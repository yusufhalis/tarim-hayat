import 'dart:async';
import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';

import 'files.dart';
import 'realtime.dart';

/// Supabase istemcisi; uygulama açılışında verilir.
final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => throw StateError('supabaseClientProvider uygulama açılışında verilmeli'),
);

/// Oturum açmış kullanıcının kimliği; ziyaretçide `null`.
///
/// Kullanıcıya bağlı bütün sağlayıcılar bunu izler; oturum değişince yenilenirler.
class CurrentUserIdNotifier extends Notifier<String?> {
  @override
  String? build() {
    final auth = ref.watch(supabaseClientProvider).auth;
    final sub = auth.onAuthStateChange.listen(
      (event) => state = event.session?.user.id,
      // Oturum yenilenemedi (ör. ağ yok): son bilinen durum korunur.
      onError: (Object _) {},
    );
    ref.onDispose(sub.cancel);
    return auth.currentSession?.user.id;
  }
}

/// Bkz. [CurrentUserIdNotifier].
final currentUserIdProvider = NotifierProvider<CurrentUserIdNotifier, String?>(CurrentUserIdNotifier.new);

/// Oturum açık mı?
final isSignedInProvider = Provider<bool>((ref) => ref.watch(currentUserIdProvider) != null);

/// Kullanıcının gerçek zamanlı kanalı; ziyaretçide `null`.
final realtimeHubProvider = Provider<RealtimeHub?>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return null;
  final hub = RealtimeHub(ref.watch(supabaseClientProvider), userId);
  ref.onDispose(() => unawaited(hub.dispose()));
  return hub;
});

/// Dosya deposu.
final fileStoreProvider = Provider<FileStore>((ref) => FileStore(ref.watch(supabaseClientProvider)));

/// Şimdiki zaman (testlerde sabitlenebilir).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Riverpod yeniden deneme kuralı: yalnızca ağ sorunlarında, en çok 3 kez.
///
/// `ProviderScope(retry: backendRetry)` ile verilir. İş kuralı hataları
/// (yetki, doğrulama …) yeniden denenmez; arayüz hemen gösterir.
Duration? backendRetry(int retryCount, Object error) =>
    error is NetworkFailure && retryCount < 3 ? Duration(milliseconds: 600 * math.pow(2, retryCount).toInt()) : null;

/// Gerçek zamanlı olay gelince sağlayıcıyı yeniler.
extension RealtimeRefresh on Ref {
  /// [names] olaylarından biri geldiğinde ya da kopan bağlantı yeniden
  /// kurulduğunda [onEvent] çalışır (verilmezse sağlayıcı yeniden hesaplanır).
  void refreshOn(List<String> names, {void Function()? onEvent}) {
    final hub = watch(realtimeHubProvider);
    if (hub == null) return;
    void run() => onEvent == null ? invalidateSelf() : onEvent();
    final events = hub.events.where((e) => names.contains(e.name)).listen((_) => run());
    final again = hub.reconnected.listen((_) => run());
    onDispose(() {
      unawaited(events.cancel());
      unawaited(again.cancel());
    });
  }
}
