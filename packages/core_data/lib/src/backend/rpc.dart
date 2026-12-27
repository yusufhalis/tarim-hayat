import 'package:core_domain/core_domain.dart';
import 'package:supabase/supabase.dart';

import 'errors.dart';
import 'json.dart';

/// Veritabanı işlevlerini (RPC) çağırır; hatalar `AppFailure` olarak gelir.
extension RpcX on SupabaseClient {
  /// Tek değer ya da sonuçsuz işlev.
  Future<T> call<T>(String fn, [JsonMap params = const {}]) async {
    try {
      return await rpc<dynamic>(fn, params: params) as T;
    } catch (e) {
      final failure = mapBackendError(e);
      // Ziyaretçiye kapalı işlev: "yetkin yok" değil, "giriş yap" denir.
      throw failure is ForbiddenFailure && auth.currentSession == null ? UnauthorizedFailure(const UnauthorizedFailure().message, e) : failure;
    }
  }

  /// `jsonb` nesne dönen işlev.
  Future<JsonMap> callMap(String fn, [JsonMap params = const {}]) async =>
      (await call<Map<dynamic, dynamic>>(fn, params)).cast<String, dynamic>();

  /// `jsonb` nesne ya da `null` dönen işlev.
  Future<JsonMap?> callMapOrNull(String fn, [JsonMap params = const {}]) async =>
      (await call<Map<dynamic, dynamic>?>(fn, params))?.cast<String, dynamic>();

  /// `jsonb` dizi dönen işlev.
  Future<List<JsonMap>> callList(String fn, [JsonMap params = const {}]) async =>
      asMapList(await call<Object?>(fn, params));
}
