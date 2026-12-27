import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:http/http.dart' as http;
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';

import '../backend/config.dart';
import '../backend/errors.dart';
import '../backend/json.dart';
import '../backend/providers.dart';

/// Sunucuda açık olan giriş yolları.
typedef AuthOptions = ({bool phone, bool email, bool signupOpen, bool emailAutoConfirm});

/// Kayıt formu.
class SignUpForm {
  /// Form oluşturur.
  const SignUpForm({required this.fullName, required this.role, this.phone, this.email, this.password, this.place, this.kvkkConsent = false, this.marketingConsent = false});

  /// Ad soyad.
  final String fullName;

  /// Seçilen rol.
  final UserRole role;

  /// Telefon.
  final String? phone;

  /// E-posta.
  final String? email;

  /// Şifre (e-posta ile kayıtta).
  final String? password;

  /// Konum.
  final PlaceRef? place;

  /// KVKK aydınlatma metni onayı.
  final bool kvkkConsent;

  /// Ticari ileti izni.
  final bool marketingConsent;

  /// Kayıt tetikleyicisinin okuduğu bilgiler.
  JsonMap get metadata => compact({
        'full_name': fullName,
        'role': role.dbValue,
        'phone': phone,
        'province_id': place?.provinceId,
        'district_id': place?.districtId,
        'kvkk_consent': kvkkConsent,
        'kvkk_version': '1',
        'marketing_consent': marketingConsent,
      });
}

/// Üyelik ve oturum.
class AuthRepository {
  /// Depoyu oluşturur.
  AuthRepository(this._db, this._config);

  final SupabaseClient _db;
  final BackendConfig _config;

  /// Hangi giriş yolları açık (SMS sağlayıcısı kurulmuş mu)?
  Future<AuthOptions> options() => guard(() async {
        final res = await http.get(Uri.parse('${_config.url}/auth/v1/settings'), headers: {'apikey': _config.key});
        if (res.statusCode != 200) throw http.ClientException('auth/v1/settings ${res.statusCode}');
        final j = (jsonDecode(utf8.decode(res.bodyBytes)) as Map).cast<String, dynamic>();
        final external = j.mapOrNull('external') ?? const {};
        return (
          phone: external.boolean('phone'),
          email: external.boolean('email', orElse: true),
          signupOpen: !j.boolean('disable_signup'),
          emailAutoConfirm: j.boolean('mailer_autoconfirm'),
        );
      });

  /// E-posta + şifre ile giriş. Hesap henüz onaylanmamışsa yeni bir onay
  /// bağlantısı gönderir ve bunu söyleyen hatayı verir.
  Future<void> signInWithPassword(String email, String password) => guard(() async {
        try {
          await _db.auth.signInWithPassword(email: email.trim(), password: password);
        } on AuthException catch (e) {
          if (e.code != 'email_not_confirmed') rethrow;
          try {
            await _db.auth.resend(type: OtpType.signup, email: email.trim());
          } on AuthException {
            throw e; // Az önce gönderilmiş: "e-postana gönderdiğimiz bağlantı" iletisi geçerli.
          }
          throw ValidationFailure(message: 'Hesabın henüz onaylanmamış. E-postana yeni bir onay bağlantısı gönderdik.', cause: e);
        }
      });

  /// Telefona giriş kodu gönderir (hesap yoksa hata verir).
  Future<void> sendLoginCode(String phone) => guard(() => _db.auth.signInWithOtp(phone: phone, shouldCreateUser: false));

  /// Telefonla kayıt: kod gönderir; bilgiler hesap açılınca işlenir.
  Future<void> signUpWithPhone(SignUpForm form) => guard(() => _db.auth.signInWithOtp(phone: form.phone, data: form.metadata));

  /// SMS kodunu doğrular ve oturumu açar.
  Future<void> verifyCode(String phone, String code) => guard(() => _db.auth.verifyOTP(phone: phone, token: code, type: OtpType.sms));

  /// E-posta + şifre ile kayıt. Oturum hemen açıldıysa `true`; e-posta onayı
  /// gerekiyorsa `false`.
  Future<bool> signUpWithEmail(SignUpForm form, {String? redirectTo}) => guard(() async {
        final res = await _db.auth.signUp(email: form.email!.trim(), password: form.password!, data: form.metadata, emailRedirectTo: redirectTo);
        // Kayıtlı e-postada Supabase hata yerine kimliksiz kullanıcı döndürür.
        if (res.session == null && (res.user?.identities?.isEmpty ?? false)) {
          throw const AuthException('Kayıtlı', code: 'user_already_exists', statusCode: '422');
        }
        return res.session != null;
      });

  /// Hesap onayı bağlantısını yeniden gönderir.
  Future<void> resendConfirmation(String email) => guard(() => _db.auth.resend(type: OtpType.signup, email: email.trim()));

  /// Şifre yenileme bağlantısı gönderir.
  Future<void> sendPasswordReset(String email, {String? redirectTo}) => guard(() => _db.auth.resetPasswordForEmail(email.trim(), redirectTo: redirectTo));

  /// E-postadaki bağlantının tek kullanımlık kodunu kullanır ve oturumu açar
  /// (şablonlar: `supabase/eposta`).
  ///
  /// Sayfa açılınca değil üye düğmeye basınca çağrılır: bazı e-posta
  /// sağlayıcıları bağlantıları önceden açar ve kodu tüketirdi.
  Future<void> verifyEmailLink(String code, {bool recovery = false}) =>
      guard(() => _db.auth.verifyOTP(tokenHash: code, type: recovery ? OtpType.recovery : OtpType.email));

  /// Yeni şifre belirler (oturum açıkken).
  Future<void> changePassword(String password) => guard(() => _db.auth.updateUser(UserAttributes(password: password)));

  /// Doğrulanacak telefonu hesaba ekler; SMS kodu gider.
  Future<void> addPhone(String phone) => guard(() => _db.auth.updateUser(UserAttributes(phone: phone)));

  /// Hesaba eklenen telefonun kodunu doğrular.
  Future<void> verifyAddedPhone(String phone, String code) => guard(() => _db.auth.verifyOTP(phone: phone, token: code, type: OtpType.phoneChange));

  /// Oturumu kapatır.
  Future<void> signOut() => guard(() => _db.auth.signOut());

  /// Şifre yenileme bağlantısıyla gelindi mi?
  Stream<void> get passwordRecovery => _db.auth.onAuthStateChange.where((e) => e.event == AuthChangeEvent.passwordRecovery);
}

/// Bağlantı ayarları.
final backendConfigProvider = Provider<BackendConfig>((ref) => const BackendConfig.fromEnvironment());

/// Üyelik deposu.
final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepository(ref.watch(supabaseClientProvider), ref.watch(backendConfigProvider)));

/// Açık giriş yolları.
final authOptionsProvider = FutureProvider<AuthOptions>((ref) => ref.watch(authRepositoryProvider).options());
