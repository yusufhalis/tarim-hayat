import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_data/src/backend/rpc.dart';
import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:supabase/supabase.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  AppFailure pg(String? code, String message, [String? details]) => mapBackendError(PostgrestException(message: message, code: code, details: details));

  test('iş kuralları: kod türü, açıklama kullanıcıya gösterilen metni belirler', () {
    const detail = 'Bu ilana bekleyen teklifin var.';
    final cases = <(String, String), Type>{
      ('P0001', 'auth_required'): UnauthorizedFailure,
      ('42501', 'forbidden'): ForbiddenFailure,
      ('42501', 'account_suspended'): ForbiddenFailure,
      ('PT404', 'not_found'): NotFoundFailure,
      ('P0001', 'not_found'): NotFoundFailure,
      ('P0001', 'rate_limited'): RateLimitFailure,
      ('P0001', 'daily_listing_limit'): RateLimitFailure,
      ('P0001', 'already_pending'): ConflictFailure,
      ('P0001', 'conflict'): ConflictFailure,
      ('P0001', 'invalid_status_transition'): ConflictFailure,
      ('P0001', 'ear_tag_taken'): ConflictFailure,
      ('P0001', 'invalid_price'): ValidationFailure,
      ('P0001', 'missing_field'): ValidationFailure,
      ('P0001', 'own_listing'): ValidationFailure,
    };
    for (final MapEntry(key: (sqlstate, message), value: type) in cases.entries) {
      final f = pg(sqlstate, message, detail);
      expect((f.runtimeType, f.message), (type, detail), reason: message);
      expect(pg(sqlstate, message).message, isNot(contains('_')), reason: 'açıklama yoksa makine kodu değil genel ileti görünür: $message');
    }
  });

  test('veritabanının kendi iletisi kullanıcıya gösterilmez', () {
    for (final (code, type) in [('23505', ConflictFailure), ('23514', ValidationFailure), ('22P02', ValidationFailure), ('PGRST301', UnauthorizedFailure), ('XX000', UnknownFailure), (null, UnknownFailure)]) {
      final f = pg(code, 'duplicate key value violates unique constraint "x"', 'Key (id)=(1) already exists.');
      expect(f.runtimeType, type, reason: code);
      expect(f.message, isNot(anyOf(contains('constraint'), contains('Key'))), reason: code);
      expect(f.cause, isA<PostgrestException>(), reason: 'asıl neden günlük için saklanır');
    }
  });

  test('sunucu yanıt vermiyorsa bağlantı sorunudur', () {
    expect([pg('502', '<html>'), pg('504', ''), mapBackendError(TimeoutException('x')), mapBackendError(http.ClientException('x'))], everyElement(isA<NetworkFailure>()));
  });

  test('veritabanı yeniden başlarken gelen hata da bağlantı sorunudur', () {
    // PostgREST, veritabanına ulaşamazken 503 ile PGRST000–003 döndürür.
    expect([for (final code in ['PGRST000', 'PGRST001', 'PGRST002', 'PGRST003']) pg(code, 'Could not query the database')], everyElement(isA<NetworkFailure>()));
  });

  test('üyelik hataları', () {
    AppFailure auth(String code, [String status = '400']) => mapBackendError(AuthException('Invalid', code: code, statusCode: status));
    final cases = {
      'invalid_credentials': ValidationFailure, 'otp_expired': ValidationFailure, 'weak_password': ValidationFailure, 'email_not_confirmed': ValidationFailure, //
      'user_already_exists': ConflictFailure, 'phone_exists': ConflictFailure, 'user_not_found': NotFoundFailure, 'signup_disabled': ForbiddenFailure,
      'user_banned': ForbiddenFailure, 'over_email_send_rate_limit': RateLimitFailure, 'session_not_found': UnauthorizedFailure, 'yeni_kod': UnknownFailure,
    };
    for (final MapEntry(key: code, value: type) in cases.entries) {
      expect(auth(code).runtimeType, type, reason: code);
      expect(auth(code).message, isNot(contains('Invalid')), reason: code);
    }
    expect([auth('', '429').runtimeType, auth('', '401').runtimeType, auth('', '500').runtimeType], [RateLimitFailure, UnauthorizedFailure, UnknownFailure]);
    expect(mapBackendError(AuthRetryableFetchException()), isA<NetworkFailure>());
    expect(mapBackendError(AuthSessionMissingException()), isA<UnauthorizedFailure>());
  });

  test('dosya hataları', () {
    expect({for (final s in ['413', '415', '404', '403', '409', '429', '500']) s: mapBackendError(StorageException('x', statusCode: s)).runtimeType},
        {'413': ValidationFailure, '415': ValidationFailure, '404': NotFoundFailure, '403': ForbiddenFailure, '409': ConflictFailure, '429': RateLimitFailure, '500': UnknownFailure});
  });

  test('guard kendi hatamızı değiştirmez, yabancı hatayı sarar', () async {
    const ours = ValidationFailure(message: 'x');
    await expectLater(guard<void>(() async => throw ours), throwsA(same(ours)));
    await expectLater(guard<void>(() async => throw StateError('x')), failsWith<UnknownFailure>());
    expect(await guard(() async => 5), 5);
  });

  test('yalnızca bağlantı hatası yeniden denenir: üç kez, aralığı açılarak', () {
    expect([for (var i = 0; i < 4; i++) backendRetry(i, const NetworkFailure())?.inMilliseconds], [600, 1200, 2400, null]);
    for (final f in const [ValidationFailure(), UnauthorizedFailure(), RateLimitFailure(), NotFoundFailure(), UnknownFailure()]) {
      expect(backendRetry(0, f), isNull, reason: '$f');
    }
  });

  group('sunucu yanıtından ekrandaki iletiye', () {
    test('hata belgesi ve Türkçe harfler doğru okunur', () async {
      final t = FakeTransport()..replies['make_offer'] = failure(400, code: 'P0001', message: 'already_pending', details: 'Bu ilana bekleyen teklifin var; önce onu geri çek.');
      await expectLater(t.client.callMap('make_offer'), failsWith<ConflictFailure>('Bu ilana bekleyen teklifin var; önce onu geri çek.'));
      t.replies['make_offer'] = http.Response('<html>Bad gateway</html>', 502);
      await expectLater(t.client.callMap('make_offer'), failsWith<NetworkFailure>('Sunucu şu an yanıt vermiyor'));
      t.replies['make_offer'] = http.ClientException('Failed to fetch');
      await expectLater(t.client.callMap('make_offer'), failsWith<NetworkFailure>());
    });

    test('ziyaretçiye "yetkin yok" değil "giriş yap" denir', () async {
      final t = FakeTransport()..replies['my_account'] = failure(401, code: '42501', message: 'permission denied for function my_account');
      await expectLater(t.client.callMap('my_account'), failsWith<UnauthorizedFailure>('giriş yap'));
      await t.signIn();
      t.replies['my_account'] = failure(403, code: '42501', message: 'permission denied for function my_account');
      await expectLater(t.client.callMap('my_account'), failsWith<ForbiddenFailure>());
    });

    test('nesne beklenirken null gelirse uygulama çökmez, hata AppFailure olur', () async {
      final t = FakeTransport()..replies['get_listing'] = null;
      expect(await t.client.callMapOrNull('get_listing'), isNull);
      expect(await t.client.callList('get_listing'), isEmpty);
      await expectLater(t.client.callMap('get_listing'), failsWith<UnknownFailure>());
    });
  });
}
