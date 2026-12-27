import 'dart:typed_data';

import 'package:core_domain/core_domain.dart';

typedef PreparedPhoto = ({Uint8List full, Uint8List thumb, int width, int height});

Future<PreparedPhoto> preparePhoto(Uint8List bytes) async => throw UnsupportedError('Fotoğraf küçültme yalnızca tarayıcıda çalışır');

Future<GeoPoint?> currentPosition() async => null;
