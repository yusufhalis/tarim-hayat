import 'dart:typed_data';

import 'package:supabase/supabase.dart';
import 'package:uuid/uuid.dart';

import 'errors.dart';

/// Depolama kovaları.
enum FileBucket {
  /// İlan fotoğrafları (herkese açık).
  listingPhotos('listing-photos'),

  /// Profil fotoğrafları (herkese açık).
  avatars('avatars'),

  /// Kurum logoları (herkese açık).
  orgMedia('org-media'),

  /// Eğitim ve içerik görselleri (herkese açık; personel yükler).
  contentMedia('content-media'),

  /// Doğrulama belgeleri (özel).
  verificationDocs('verification-docs'),

  /// Sohbet ekleri (özel).
  chatMedia('chat-media'),

  /// Sürü fotoğraf ve belgeleri (özel).
  herdDocs('herd-docs'),

  /// Destek talebi ekleri (özel).
  supportFiles('support-files'),

  /// Uyuşmazlık kanıtları (özel).
  escrowDocs('escrow-docs');

  const FileBucket(this.id);

  /// Supabase Storage'daki kova adı.
  final String id;
}

/// Dosya deposu. Yollar `<kullanıcı kimliği>/<rastgele ad>.<uzantı>` biçimindedir.
class FileStore {
  /// [SupabaseClient] üzerinden çalışır.
  FileStore(this._client);

  final SupabaseClient _client;

  /// Dosyayı oturum sahibinin klasörüne yükler ve yolunu döndürür.
  ///
  /// [name] verilirse rastgele ad yerine o kullanılır (küçük resim için
  /// `<ad>_k` gibi). [name] uzantı içermez.
  Future<String> upload(
    FileBucket bucket,
    Uint8List bytes, {
    required String extension,
    required String contentType,
    String? name,
  }) =>
      guard(() async {
        final uid = _client.auth.currentUser?.id;
        if (uid == null) throw const AuthException('Oturum yok', statusCode: '401');
        final path = '$uid/${name ?? const Uuid().v4()}.$extension';
        await _client.storage.from(bucket.id).uploadBinary(
              path,
              bytes,
              fileOptions: FileOptions(contentType: contentType, cacheControl: '31536000'),
            );
        return path;
      });

  /// Herkese açık kovadaki dosyanın adresi.
  String publicUrl(FileBucket bucket, String path) => _client.storage.from(bucket.id).getPublicUrl(path);

  /// Özel dosya için süreli adres.
  Future<String> signedUrl(FileBucket bucket, String path, {Duration expiresIn = const Duration(minutes: 30)}) =>
      guard(() => _client.storage.from(bucket.id).createSignedUrl(path, expiresIn.inSeconds));

  /// Dosyaları siler.
  Future<void> remove(FileBucket bucket, List<String> paths) => guard(() async {
        if (paths.isNotEmpty) await _client.storage.from(bucket.id).remove(paths);
      });

  /// Kullanıcının [bucket] içindeki bütün dosyalarını siler (hesap kapatma).
  Future<void> removeAllMine(FileBucket bucket) => guard(() async {
        final uid = _client.auth.currentUser?.id;
        if (uid == null) return;
        // Silinemeyen dosya (süren uyuşmazlığın belgesi gibi) atlanır; döngü her durumda ilerler.
        var skip = 0;
        while (true) {
          final files = await _client.storage.from(bucket.id).list(path: uid, searchOptions: SearchOptions(limit: 100, offset: skip));
          if (files.isEmpty) return;
          final gone = await _client.storage.from(bucket.id).remove([for (final f in files) '$uid/${f.name}']);
          if (files.length < 100) return;
          skip += files.length - gone.length;
        }
      });
}

/// Fotoğraf yolunun küçük hâli: `a/b.jpg` → `a/b_k.jpg`.
String thumbPath(String path) {
  final dot = path.lastIndexOf('.');
  return dot < 0 ? '${path}_k' : '${path.substring(0, dot)}_k${path.substring(dot)}';
}
