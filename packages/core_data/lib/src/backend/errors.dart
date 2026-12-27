import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase/supabase.dart';

/// [body] içindeki her hatayı [AppFailure]'a çevirir.
Future<T> guard<T>(Future<T> Function() body) async {
  try {
    return await body();
  } catch (e) {
    throw mapBackendError(e);
  }
}

/// Altyapı hatasını kullanıcıya gösterilebilir hataya çevirir.
///
/// Veritabanı kuralları `message` alanında makine kodu (`already_pending`),
/// `details` alanında Türkçe açıklama döndürür.
AppFailure mapBackendError(Object error) => switch (error) {
      final AppFailure f => f,
      final PostgrestException e => _fromPostgrest(e),
      final AuthException e => _fromAuth(e),
      final StorageException e => _fromStorage(e),
      TimeoutException() || ClientException() => NetworkFailure(const NetworkFailure().message, error),
      _ => UnknownFailure(cause: error),
    };

final _codeShape = RegExp(r'^[a-z][a-z0-9_]*$');

/// Sunucuya ulaşıldı ama yanıt veremedi: sorun üyenin internetinde değildir.
const _serverDown = 'Sunucu şu an yanıt vermiyor. Birazdan yeniden dene.';

AppFailure _fromPostgrest(PostgrestException e) {
  final isOurs = _codeShape.hasMatch(e.message);
  final code = isOurs ? e.message : '';
  final detail = isOurs ? e.details?.toString() ?? '' : '';
  String text(String fallback) => detail.isEmpty ? fallback : detail;

  if (code == 'auth_required' || e.code == 'PGRST301' || e.code == 'PGRST303') {
    return UnauthorizedFailure(text(const UnauthorizedFailure().message), e);
  }
  if (e.code == '42501') return ForbiddenFailure(text(const ForbiddenFailure().message), e);
  if (e.code == 'PT404' || code == 'not_found') {
    return NotFoundFailure(text(const NotFoundFailure().message), e);
  }
  if (code == 'rate_limited' || code.endsWith('_limit')) {
    return RateLimitFailure(message: text(const RateLimitFailure().message), cause: e);
  }
  if (code.startsWith('already_') || code == 'conflict' || code == 'invalid_status_transition' || code.endsWith('_taken') || e.code == '23505') {
    return ConflictFailure(text(const ConflictFailure().message), e);
  }
  // Kalan iş kuralları (P0001) ve tür / kısıt hataları: kullanıcı girdisini düzeltebilir.
  if (isOurs || const {'23514', '22P02', '23502', '22003', '22007', '22008'}.contains(e.code)) {
    return ValidationFailure(message: text(const ValidationFailure().message), cause: e);
  }
  // PGRST000-003: API ayakta ama veritabanına ulaşamıyor (ör. yeniden başlıyor).
  final status = int.tryParse(e.code ?? '');
  if ((status != null && status >= 502 && status <= 504) || const {'PGRST000', 'PGRST001', 'PGRST002', 'PGRST003'}.contains(e.code)) {
    return NetworkFailure(_serverDown, e);
  }
  return UnknownFailure(cause: e);
}

AppFailure _fromAuth(AuthException e) {
  // Durum kodu yalnızca sunucu yanıt verdiyse doludur (her 5xx bu türle gelir).
  if (e is AuthRetryableFetchException) return NetworkFailure(e.statusCode == null ? const NetworkFailure().message : _serverDown, e);
  if (e is AuthSessionMissingException) return UnauthorizedFailure(const UnauthorizedFailure().message, e);
  ValidationFailure invalid(String message) => ValidationFailure(message: message, cause: e);
  return switch (e.code) {
    'invalid_credentials' => invalid('E-posta ya da şifre hatalı.'),
    'email_not_confirmed' => invalid('E-postana gönderdiğimiz bağlantıya tıklayıp hesabını onayla.'),
    'phone_not_confirmed' => invalid('Telefonuna gelen kodla numaranı doğrula.'),
    'user_already_exists' || 'email_exists' => ConflictFailure('Bu e-postayla bir hesap var. Giriş yapmayı dene.', e),
    'phone_exists' => ConflictFailure('Bu telefonla bir hesap var. Giriş yapmayı dene.', e),
    'weak_password' => invalid('Daha güçlü bir şifre seç (en az 8 karakter; harf ve rakam).'),
    'same_password' => invalid('Yeni şifre eskisinden farklı olmalı.'),
    'otp_expired' => invalid('Kod hatalı ya da süresi dolmuş. Yeni kod iste.'),
    'otp_disabled' || 'user_not_found' => const NotFoundFailure('Bu bilgilerle kayıtlı bir hesap bulunamadı.'),
    'signup_disabled' => const ForbiddenFailure('Yeni üyelik alımı şu an kapalı.'),
    'email_address_invalid' || 'validation_failed' => invalid('Bilgileri kontrol edip yeniden dene.'),
    'email_address_not_authorized' => const ForbiddenFailure('Bu adrese e-posta gönderilemiyor. Yardım Merkezi’nden bize yaz.'),
    'phone_provider_disabled' || 'sms_send_failed' => const ForbiddenFailure('SMS şu an gönderilemiyor. E-posta ile devam edebilirsin.'),
    'email_provider_disabled' => const ForbiddenFailure('E-posta ile giriş şu an kapalı.'),
    'over_email_send_rate_limit' ||
    'over_sms_send_rate_limit' ||
    'over_request_rate_limit' =>
      RateLimitFailure(cause: e),
    'user_banned' => const ForbiddenFailure('Hesabın askıya alınmış. Yardım Merkezi’nden bize yaz.'),
    'session_not_found' || 'session_expired' || 'refresh_token_not_found' => UnauthorizedFailure('Oturumun sona ermiş. Yeniden giriş yap.', e),
    _ => switch (e.statusCode) {
        '429' => RateLimitFailure(cause: e),
        '401' || '403' => UnauthorizedFailure(const UnauthorizedFailure().message, e),
        _ => UnknownFailure(cause: e),
      },
  };
}

AppFailure _fromStorage(StorageException e) => switch (e.statusCode) {
      '413' => ValidationFailure(message: 'Dosya çok büyük.', cause: e),
      '415' => ValidationFailure(message: 'Bu dosya türü desteklenmiyor.', cause: e),
      '404' => NotFoundFailure('Dosya bulunamadı.', e),
      // Yükleme kuralı reddetti: günlük dosya sınırı dolmuş ya da hesap askıda.
      '403' when e.message.contains('row-level security') => ForbiddenFailure('Dosya yüklenemedi: bugünkü yükleme sınırın dolmuş ya da hesabın askıda olabilir. Sorun sürerse Yardım Merkezi’nden bize yaz.', e),
      '401' || '403' => ForbiddenFailure('Bu dosyaya erişim iznin yok.', e),
      '409' => ConflictFailure('Bu dosya zaten yüklenmiş.', e),
      '429' => RateLimitFailure(cause: e),
      _ => UnknownFailure(message: 'Dosya işlemi tamamlanamadı. Yeniden dene.', cause: e),
    };
