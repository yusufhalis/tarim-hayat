/// Uygulama genelinde kullanılan hata türleri.
///
/// Depolar (repository) altyapı hatalarını bu türlere çevirir; arayüz
/// [message] metnini doğrudan gösterebilir.
///
/// ```dart
/// try { … } on AppFailure catch (f) { showToast(f.message); }
/// ```
sealed class AppFailure implements Exception {
  const AppFailure(this.message, {this.cause});

  /// Kullanıcıya gösterilebilir Türkçe ileti.
  final String message;

  /// Varsa alttaki özgün hata (günlükleme için).
  final Object? cause;

  /// Günlükleme ve analiz için kısa kod; ör. `not_found`.
  String get code;

  /// Yeniden denemek anlamlı mı?
  bool get isRetryable => false;

  /// Herhangi bir hatayı [AppFailure]'a çevirir.
  static AppFailure from(Object error) =>
      error is AppFailure ? error : UnknownFailure(cause: error);

  @override
  String toString() => '$runtimeType($code): $message';
}

/// İstenen kayıt bulunamadı.
final class NotFoundFailure extends AppFailure {
  /// [message] verilmezse genel ileti kullanılır.
  const NotFoundFailure([
    super.message = 'Aradığın içerik bulunamadı.',
    Object? cause,
  ]) : super(cause: cause);

  @override
  String get code => 'not_found';
}

/// Oturum açılmamış ya da oturum süresi dolmuş.
final class UnauthorizedFailure extends AppFailure {
  /// [message] verilmezse genel ileti kullanılır.
  const UnauthorizedFailure([
    super.message = 'Bunun için giriş yapman gerekiyor.',
    Object? cause,
  ]) : super(cause: cause);

  @override
  String get code => 'unauthorized';
}

/// Oturum açık ama bu işlem için yetki yok.
final class ForbiddenFailure extends AppFailure {
  /// [message] verilmezse genel ileti kullanılır.
  const ForbiddenFailure([
    super.message = 'Bunun için yetkin yok.',
    Object? cause,
  ]) : super(cause: cause);

  @override
  String get code => 'forbidden';
}

/// Girilen bilgiler geçersiz.
final class ValidationFailure extends AppFailure {
  /// [message] verilmezse genel ileti kullanılır.
  const ValidationFailure({
    String message = 'Girdiğin bilgilerden biri geçerli değil. Kontrol edip yeniden dene.',
    super.cause,
  }) : super(message);

  @override
  String get code => 'validation';
}

/// Çok sık istek gönderildi.
final class RateLimitFailure extends AppFailure {
  /// [retryAfter]: yeniden denemeden önce beklenecek süre (biliniyorsa).
  const RateLimitFailure({
    String message =
        'Çok fazla deneme yaptın. Biraz bekleyip yeniden dene.',
    this.retryAfter,
    super.cause,
  }) : super(message);

  /// Yeniden denemeden önce beklenecek süre.
  final Duration? retryAfter;

  @override
  String get code => 'rate_limit';

  @override
  bool get isRetryable => true;
}

/// İşlem mevcut durumla çakışıyor (ör. ilan zaten satılmış).
final class ConflictFailure extends AppFailure {
  /// [message] verilmezse genel ileti kullanılır.
  const ConflictFailure([
    super.message = 'Bu işlem şu anki durumla çakışıyor. Sayfayı yenileyip yeniden dene.',
    Object? cause,
  ]) : super(cause: cause);

  @override
  String get code => 'conflict';
}

/// Ağ bağlantısı ya da sunucuya erişim sorunu.
final class NetworkFailure extends AppFailure {
  /// [message] verilmezse genel ileti kullanılır.
  const NetworkFailure([
    super.message =
        'Bağlantı kurulamadı. İnternet bağlantını kontrol edip yeniden dene.',
    Object? cause,
  ]) : super(cause: cause);

  @override
  String get code => 'network';

  @override
  bool get isRetryable => true;
}

/// Sınıflandırılamayan hata.
final class UnknownFailure extends AppFailure {
  /// [message] verilmezse genel ileti kullanılır.
  const UnknownFailure({
    String message = 'Beklenmeyen bir hata oluştu. Yeniden dene.',
    super.cause,
  }) : super(message);

  @override
  String get code => 'unknown';

  @override
  bool get isRetryable => true;

  /// Günlükte asıl neden görünsün; arayüz yalnızca [message] gösterir.
  @override
  String toString() => cause == null ? super.toString() : '${super.toString()} ← $cause';
}
