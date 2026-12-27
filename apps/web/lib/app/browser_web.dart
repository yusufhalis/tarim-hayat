import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:core_domain/core_domain.dart';
import 'package:web/web.dart' as web;

const _maxFull = 550 * 1024;

typedef PreparedPhoto = ({Uint8List full, Uint8List thumb, int width, int height});

/// Fotoğrafı yüklemeden önce tarayıcıda küçültür: detay için en çok 1600 px,
/// kartlar için 480 px. Yeniden kodlama, fotoğrafın içindeki konum bilgisini de siler.
/// WhatsApp 600 KB'tan büyük önizleme resmini göstermediğinden büyük hâli de hafif tutulur.
Future<PreparedPhoto> preparePhoto(Uint8List bytes) async {
  final web.ImageBitmap image;
  try {
    image = await web.window.createImageBitmap(web.Blob([bytes.toJS].toJS)).toDart;
  } on Object catch (e) {
    throw ValidationFailure(message: 'Bu fotoğraf açılamadı. JPG, PNG veya WebP dosyası seç.', cause: e);
  }
  try {
    var full = await _jpeg(image, 1600, 0.82);
    try {
      for (final (longest, quality) in const [(1600, 0.68), (1280, 0.68), (1280, 0.5)]) {
        if (full.bytes.length <= _maxFull) break;
        full = await _jpeg(image, longest, quality);
      }
    } on Object {
      // Daha hafifi hazırlanamadı; eldeki yüklenir.
    }
    final thumb = await _jpeg(image, 480, 0.78);
    return (full: full.bytes, thumb: thumb.bytes, width: full.width, height: full.height);
  } finally {
    image.close();
  }
}

Future<({Uint8List bytes, int width, int height})> _jpeg(web.ImageBitmap image, int longest, double quality) async {
  final scale = math.min(1.0, longest / math.max(image.width, image.height));
  final width = math.max(1, (image.width * scale).round());
  final height = math.max(1, (image.height * scale).round());
  final canvas = web.OffscreenCanvas(width, height);
  final ctx = canvas.getContext('2d')! as web.OffscreenCanvasRenderingContext2D
    ..imageSmoothingQuality = 'high'
    ..fillStyle = '#ffffff'.toJS // Saydam PNG siyah görünmesin.
    ..fillRect(0, 0, width, height);
  ctx.drawImage(image, 0, 0, width, height);
  final blob = await canvas.convertToBlob(web.ImageEncodeOptions(type: 'image/jpeg', quality: quality)).toDart;
  return (bytes: (await blob.arrayBuffer().toDart).toDart.asUint8List(), width: width, height: height);
}

/// Kullanıcı izin verirse bulunduğu nokta; izin yoksa ya da bulunamazsa null.
Future<GeoPoint?> currentPosition() {
  final done = Completer<GeoPoint?>();
  web.window.navigator.geolocation.getCurrentPosition(
    ((web.GeolocationPosition p) => done.complete(GeoPoint(p.coords.latitude, p.coords.longitude).rounded)).toJS,
    ((web.GeolocationPositionError _) => done.complete(null)).toJS,
    web.PositionOptions(timeout: 10000, maximumAge: 600000),
  );
  return done.future;
}
