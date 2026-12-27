import 'package:core_data/core_data.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../../app/photos.dart';
import '../../kit/kit.dart';

/// Ders kapağı: seçilmemişse yeşil zemin, ekip yüklediyse o görsel.
class CourseCover extends StatelessWidget {
  const CourseCover(this.cover, {super.key});

  /// Hazır derslerin kapağı `asset:<klasör>/<dosya>` biçimindedir ve sitenin paketindedir;
  /// telefonda aynı konunun fotoğrafı gösterilir.
  final String? cover;

  @override
  Widget build(BuildContext context) => switch (cover) {
    null => DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: context.c.brandGradient),
      ),
      child: const SizedBox.expand(),
    ),
    final path when path.startsWith('asset:') => SizedBox.expand(
      child: AssetPhoto(switch (path.substring(6).split('/').first) {
        'vet' => Photos.vet,
        'cattle' => Photos.herd,
        'feed' => Photos.feed,
        'farm' => Photos.machinery,
        'sheep_goat' => Photos.shepherd,
        _ => Photos.education,
      }),
    ),
    final path => SizedBox.expand(child: StoredImage(path, bucket: FileBucket.contentMedia)),
  };
}
