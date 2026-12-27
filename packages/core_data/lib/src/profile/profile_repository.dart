import 'dart:typed_data';

import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';

import '../backend/errors.dart';
import '../backend/files.dart';
import '../backend/json.dart';
import '../backend/providers.dart';
import '../backend/rpc.dart';
import 'profile_mappers.dart';

/// Profil, hesap ayarları, engelleme ve doğrulama başvuruları.
class ProfileRepository {
  /// Depoyu oluşturur.
  ProfileRepository(this._db, this._files);

  final SupabaseClient _db;
  final FileStore _files;

  /// Oturum sahibinin hesabı.
  Future<AppUser> myAccount() async => appUserFromJson(await _db.callMap('my_account'));

  /// Profili günceller; verilmeyen alanlar değişmez.
  Future<AppUser> update({String? fullName, String? displayName, UserRole? role, String? bio, String? phone, PlaceRef? place, String? avatarPath}) async =>
      appUserFromJson(await _db.callMap('update_my_profile', {
        'p': {
          ...compact({'full_name': fullName, 'display_name': displayName, 'role': role?.dbValue, 'bio': bio, 'phone': phone, 'avatar_path': avatarPath}),
          if (place != null) ...{'province_id': place.provinceId, 'district_id': place.districtId},
        },
      }));

  /// Profil fotoğrafını yükler ve profile bağlar.
  Future<AppUser> setAvatar(Uint8List bytes, {String extension = 'jpg', String contentType = 'image/jpeg'}) async =>
      update(avatarPath: await _files.upload(FileBucket.avatars, bytes, extension: extension, contentType: contentType));

  /// Bir bildirim kategorisini açar / kapatır.
  Future<AppUser> setNotification(NotificationTopic topic, {required bool on}) => _settings({'notify_${topic.dbValue}': on});

  /// İlanlarda telefon gösterimini açar / kapatır.
  Future<AppUser> setShowPhone({required bool on}) => _settings({'show_phone_on_listings': on});

  /// Kampanya iletisi iznini verir / geri alır.
  Future<AppUser> setMarketing({required bool on}) => _settings({'marketing_consent': on});

  Future<AppUser> _settings(JsonMap p) async => appUserFromJson(await _db.callMap('update_my_settings', {'p': p}));

  /// KVKK onayını kaydeder (kayıt sırasında verilmediyse).
  Future<void> recordKvkkConsent({String version = '1', bool? marketing}) =>
      _db.call<void>('record_kvkk_consent', {'p_version': version, 'p_marketing': marketing});

  /// "Son görülme" damgasını yeniler.
  Future<void> touch() => _db.call<void>('touch_last_seen');

  /// Herkese açık üye profili.
  Future<Profile> publicProfile(String userId) async => profileFromJson(await _db.callMap('get_public_profile', {'p_user_id': userId}));

  /// Üyeyi engeller / engelini kaldırır.
  Future<void> block(String userId, {bool blocked = true}) => _db.call<void>('block_user', {'p_user_id': userId, 'p_blocked': blocked});

  /// Engellenen üyeler.
  Future<List<SellerSummary>> blockedUsers() async => (await _db.callList('my_blocked_users')).map(sellerFromJson).toList();

  /// Doğrulama türlerinin durumu.
  Future<List<VerificationEntry>> verifications() async => [
        for (final j in await _db.callList('my_verifications'))
          (
            type: VerificationType.fromDb(j.str('type')),
            status: VerificationStatus.fromDb(j.str('status')),
            rejectReason: j.strOrNull('reject_reason'),
            documentPath: j.strOrNull('document_path'),
          ),
      ];

  /// Belge yükleyip doğrulama başvurusu yapar.
  Future<void> submitVerification(VerificationType type, Uint8List bytes, {required String extension, required String contentType}) async {
    final path = await _files.upload(FileBucket.verificationDocs, bytes, extension: extension, contentType: contentType);
    try {
      await _db.call<void>('submit_verification', {
        'p': {'type': type.dbValue, 'document_path': path},
      });
    } on AppFailure catch (e) {
      // Kesin ret: başvuruya bağlanmayan kimlik fotoğrafı depoda kalmasın. Bağlantı koptuysa
      // başvuru alınmış olabilir, dosyaya dokunulmaz.
      if (e is ConflictFailure || e is RateLimitFailure || e is ValidationFailure || e is ForbiddenFailure) {
        await _files.remove(FileBucket.verificationDocs, [path]).onError<AppFailure>((_, _) {});
      }
      rethrow;
    }
  }

  /// [type] için yüklenmiş, incelemesi biten bütün belgeleri siler; rozet değişmez.
  /// [path] ekranda görünen belgedir; daha önce reddedilenlerin yolunu sunucu verir.
  Future<void> deleteVerificationDocument(VerificationType type, String path) async {
    final paths = {
      path,
      for (final j in await _db.callList('my_verifications'))
        if (j.strOrNull('type') == type.dbValue) ...j.strList('document_paths'),
    };
    await _files.remove(FileBucket.verificationDocs, paths.toList());
    await _db.call<void>('forget_verification_document', {'p_type': type.dbValue});
  }

  /// Kullanıcı tercihleri (`{anahtar: değer}`).
  Future<JsonMap> prefs() => _db.callMap('get_my_prefs');

  /// Tercih yazar; `null` siler.
  Future<void> setPref(String key, Object? value) => _db.call<void>('set_my_pref', {'p_key': key, 'p_value': value});

  /// Hesabı kapatır: dosyalar silinir, kişisel veriler temizlenir, oturum kapanır.
  ///
  /// Askıda olan, uyuşmazlığı ya da emaneti süren veya ekipli bir kurumun sahibi olan
  /// üye hesabını kapatamaz; nedenini sunucunun hatası söyler.
  Future<void> deleteAccount() async {
    // Dosyalardan önce sorulur: hesap kapanmayacaksa belgeler de yok olmasın.
    await _db.call<void>('check_account_closing');
    for (final bucket in FileBucket.values) {
      if (bucket == FileBucket.contentMedia) continue;
      await _files.removeAllMine(bucket);
    }
    await _db.call<void>('delete_my_account', {'p_confirm': 'Hesabımı sil'});
    // Hesap kapandı, bu tarayıcıdaki oturum da silindi; sunucuya haber gitmese de olur.
    await guard(_db.auth.signOut).onError<AppFailure>((_, _) {});
  }
}

/// Profil deposu.
final profileRepositoryProvider = Provider<ProfileRepository>((ref) => ProfileRepository(ref.watch(supabaseClientProvider), ref.watch(fileStoreProvider)));

/// Oturum sahibinin hesabı; ziyaretçide `null`.
class AccountNotifier extends AsyncNotifier<AppUser?> {
  @override
  Future<AppUser?> build() async {
    if (ref.watch(currentUserIdProvider) == null) return null;
    return ref.watch(profileRepositoryProvider).myAccount();
  }

  Future<void> _last = Future.value();

  /// [action] sonucunda dönen hesabı yerleştirir. Çağrılar sırayla gider ki geç
  /// gelen eski yanıt yenisini ezmesin.
  Future<void> apply(Future<AppUser> Function(ProfileRepository repo) action) {
    final run = _last.then((_) async {
      final uid = ref.read(currentUserIdProvider);
      final user = await action(ref.read(profileRepositoryProvider));
      if (ref.read(currentUserIdProvider) == uid) state = AsyncData(user);
    });
    _last = run.then((_) {}, onError: (Object _) {});
    return run;
  }
}

/// Bkz. [AccountNotifier].
final accountProvider = AsyncNotifierProvider<AccountNotifier, AppUser?>(AccountNotifier.new);

/// Herkese açık üye profili.
final publicProfileProvider = FutureProvider.autoDispose.family<Profile, String>((ref, id) => ref.watch(profileRepositoryProvider).publicProfile(id));

/// Doğrulama durumları; ziyaretçide boş.
final verificationsProvider = FutureProvider.autoDispose<List<VerificationEntry>>(
  (ref) async => ref.watch(currentUserIdProvider) == null ? const [] : ref.watch(profileRepositoryProvider).verifications(),
);

/// Engellenen üyeler.
final blockedUsersProvider = FutureProvider.autoDispose<List<SellerSummary>>(
  (ref) async => ref.watch(currentUserIdProvider) == null ? const [] : ref.watch(profileRepositoryProvider).blockedUsers(),
);

/// Kullanıcı tercihleri; ziyaretçide boş.
final userPrefsProvider = FutureProvider<JsonMap>(
  (ref) async => ref.watch(currentUserIdProvider) == null ? const {} : ref.watch(profileRepositoryProvider).prefs(),
);
