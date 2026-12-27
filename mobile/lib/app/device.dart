// Telefona özgü işler: kamera ve galeri, konum, dosya, paylaşma, arama.
import 'dart:isolate';
import 'dart:math' as math;

import 'package:core_domain/core_domain.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

export 'package:image_picker/image_picker.dart' show XFile;

// ───────────────────────────────────────────────────────────── Fotoğraf
/// Yüklenmeye hazır fotoğraf: detay için büyük, kartlar için küçük hâli.
typedef PreparedPhoto = ({Uint8List full, Uint8List thumb, int width, int height});

const _maxFull = 550 * 1024;

/// Kameradan bir fotoğraf; vazgeçilirse null.
Future<XFile?> takePhoto() =>
    _pick(() => ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1600, maxHeight: 1600, imageQuality: 90));

/// Galeriden en çok [limit] fotoğraf; vazgeçilirse boş liste.
Future<List<XFile>> pickPhotos({int limit = 1}) async {
  final picker = ImagePicker();
  if (limit < 2) {
    final one = await _pick(
      () => picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 90),
    );
    return [?one];
  }
  final many = await _pick(
    () => picker.pickMultiImage(maxWidth: 1600, maxHeight: 1600, imageQuality: 90, limit: limit),
  );
  // Eski telefonlarda galeri sınırı bilmez; fazlası burada kesilir.
  return [...?many?.take(limit)];
}

/// Kamera ya da galeri açıkken Android uygulamayı kapattıysa orada çekilen ya da seçilen fotoğraflar.
Future<List<XFile>> lostPhotos() async {
  if (defaultTargetPlatform != TargetPlatform.android) return [];
  try {
    return [...?(await ImagePicker().retrieveLostData()).files];
  } on Object {
    return []; // Uygulama fotoğraf yüzünden açılmamazlık etmesin.
  }
}

Future<T?> _pick<T>(Future<T?> Function() open) async {
  try {
    return await open();
  } on PlatformException catch (e) {
    throw ValidationFailure(
      message: e.code.contains('access_denied')
          ? 'Kamera ya da fotoğraf izni kapalı. Telefonun ayarlarından açabilirsin.'
          : 'Fotoğraf açılamadı. Yeniden dene.',
      cause: e,
    );
  }
}

/// Fotoğrafı yüklemeden önce küçültür: detay için en çok 1600 px, kartlar için 480 px.
/// Yeniden kodlama, fotoğrafın içindeki konum ve telefon bilgisini de siler.
Future<PreparedPhoto> preparePhoto(Uint8List bytes) async {
  try {
    return await Isolate.run(() => shrinkPhoto(bytes));
  } on Object catch (e) {
    throw ValidationFailure(message: 'Bu fotoğraf açılamadı. JPG, PNG veya WebP dosyası seç.', cause: e);
  }
}

/// [preparePhoto]'nun ayrı iş parçacığında koşan kısmı.
PreparedPhoto shrinkPhoto(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('Fotoğraf çözülemedi');
  // Yön bilgisi piksellere işlenir, sonra dosyanın içindeki bütün bilgiler atılır.
  var photo = img.bakeOrientation(decoded)..exif = img.ExifData();
  if (photo.hasAlpha) {
    // Saydam PNG siyah görünmesin.
    final white = img.Image(width: photo.width, height: photo.height)..clear(img.ColorRgb8(255, 255, 255));
    photo = img.compositeImage(white, photo);
  }
  img.Image fit(int longest) {
    final scale = longest / math.max(photo.width, photo.height);
    if (scale >= 1) return photo;
    return img.copyResize(
      photo,
      width: math.max(1, (photo.width * scale).round()),
      height: math.max(1, (photo.height * scale).round()),
      interpolation: img.Interpolation.average,
    );
  }

  var full = fit(1600);
  var data = img.encodeJpg(full, quality: 82);
  for (final (longest, quality) in const [(1600, 68), (1280, 68), (1280, 50)]) {
    if (data.length <= _maxFull) break;
    full = fit(longest);
    data = img.encodeJpg(full, quality: quality);
  }
  return (full: data, thumb: img.encodeJpg(fit(480), quality: 78), width: full.width, height: full.height);
}

// ───────────────────────────────────────────────────────────── Belge
typedef PickedDoc = ({Uint8List bytes, String extension, String contentType});

const _docTypes = XTypeGroup(
  label: 'Belge',
  extensions: ['jpg', 'jpeg', 'png', 'pdf'],
  mimeTypes: ['image/jpeg', 'image/png', 'application/pdf'],
  uniformTypeIdentifiers: ['public.jpeg', 'public.png', 'com.adobe.pdf'],
);

/// Belge kovalarının dosya sınırı.
const _maxDoc = 10 * 1024 * 1024;

/// Dosyalardan bir belge (JPG, PNG, PDF) seçtirir; vazgeçilirse null.
Future<XFile?> pickDocumentFile() => openFile(acceptedTypeGroups: const [_docTypes]);

/// Seçilen dosyayı yüklemeye hazırlar. [shrink] açıkken fotoğraf yeniden kodlanır; böylece
/// içindeki konum bilgisi karşı tarafa gitmez.
Future<PickedDoc> readDoc(XFile file, {bool shrink = false}) async {
  final ext = file.name.split('.').last.toLowerCase();
  if (!_docTypes.extensions!.contains(ext)) {
    throw const ValidationFailure(message: 'Yalnızca JPG, PNG ya da PDF yükleyebilirsin.');
  }
  final tooBig = await file.length() > _maxDoc;
  if (ext == 'pdf') {
    if (tooBig) throw const ValidationFailure(message: 'Dosya en fazla 10 MB olabilir.');
    return (bytes: await file.readAsBytes(), extension: 'pdf', contentType: 'application/pdf');
  }
  final bytes = await file.readAsBytes();
  if (shrink || tooBig) {
    return (bytes: (await preparePhoto(bytes)).full, extension: 'jpg', contentType: 'image/jpeg');
  }
  return ext == 'png'
      ? (bytes: bytes, extension: 'png', contentType: 'image/png')
      : (bytes: bytes, extension: 'jpg', contentType: 'image/jpeg');
}

// ───────────────────────────────────────────────────────────── Konum
/// Kullanıcı izin verirse bulunduğu yaklaşık nokta; alınamazsa nedeni [problem] içindedir.
Future<({GeoPoint? point, String? problem})> currentPosition() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return (point: null, problem: 'Telefonunun konumu kapalı. Açıp yeniden dene ya da listeden seç.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      return (
        point: null,
        problem: 'Konum izni verilmedi. Telefonunun ayarlarından açabilir ya da listeden seçebilirsin.',
      );
    }
    final last = await Geolocator.getLastKnownPosition();
    final fresh = last != null && DateTime.now().difference(last.timestamp).inMinutes < 10;
    final p = fresh
        ? last
        : await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 12)),
          );
    return (point: GeoPoint(p.latitude, p.longitude).rounded, problem: null);
  } on Object {
    return (point: null, problem: 'Konumun alınamadı. Birazdan yeniden dene ya da listeden seç.');
  }
}

// ───────────────────────────────────────────────────────────── Paylaşma ve arama
/// Sitenin açık adresi (ör. `https://tarimhayat.com`); derlerken `SITE_URL` ile verilir.
/// Site yayına çıkana kadar boştur, o zaman yalnızca yazı paylaşılır.
const siteUrl = String.fromEnvironment('SITE_URL');

/// Uygulama içi yolun internetteki adresi; site yayında değilse null.
Uri? publicLink(String path) => siteUrl.isEmpty ? null : Uri.parse(siteUrl).resolve(path);

/// Telefonun paylaşma ekranını açar; site yayındaysa sayfanın bağlantısı da eklenir.
Future<void> shareText(String text, {String? path}) async {
  final link = path == null ? null : publicLink(path);
  await SharePlus.instance.share(ShareParams(text: link == null ? text : '$text\n$link'));
}

/// Hazırlanan dosyayı (PDF, Excel) paylaşma ekranına verir; oradan kaydedilebilir ya da gönderilebilir.
Future<void> shareFile(Uint8List bytes, {required String name, required String mimeType}) => SharePlus.instance.share(
  ShareParams(
    files: [XFile.fromData(bytes, mimeType: mimeType, name: name)],
    fileNameOverrides: [name],
  ),
);

/// Telefon uygulamasını numara yazılı açar.
Future<void> callPhone(String phone) => openLink(Fmt.phoneUri(phone));

/// Bağlantıyı telefonun kendi uygulamasında açar.
Future<void> openLink(String url) async {
  var opened = false;
  try {
    opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } on PlatformException {
    // Android, bağlantıyı açacak uygulama yoksa false yerine bu hatayı verir.
  }
  if (!opened) throw const ValidationFailure(message: 'Bunu açacak bir uygulama bulunamadı.');
}
