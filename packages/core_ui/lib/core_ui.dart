/// TarımHayat ortak arayüz bileşenleri.
///
/// Tek import yeterlidir: tema token'ları (core_theme) da buradan dışa aktarılır.
library;

export 'package:core_theme/core_theme.dart';
// Phosphor ikonları (yamalı yerel kopya — bkz. third_party/phosphor_flutter/README.md).
// Yalnızca sabit kullanım: PhosphorIcons.cow, PhosphorIconsFill.heart, PhosphorIconsBold.plus
export 'package:phosphor_flutter/phosphor_flutter.dart';

export 'src/basics/basics.dart';
export 'src/forms/forms.dart';
export 'src/effects/effects.dart';
export 'src/dataviz/dataviz.dart';
export 'src/domain/domain.dart';
