// Stil sınıfları. İşlev biçimli `PhosphorIcons.x([stil])` API'si bilerek YOKTUR:
// sabit olmayan ikon seçimi, font ağaç-budamasını (icon tree shaking) bozar.

import 'phosphor_icons_regular.dart';

export 'phosphor_icons_bold.dart';
export 'phosphor_icons_duotone.dart';
export 'phosphor_icons_duotone_secondary.dart';
export 'phosphor_icons_fill.dart';
export 'phosphor_icons_light.dart';
export 'phosphor_icons_regular.dart';
export 'phosphor_icons_thin.dart';

/// `PhosphorIcons.cow` == `PhosphorIconsRegular.cow` (sabit; parantezsiz).
///
/// Başka stil için ilgili sınıfı kullanın: `PhosphorIconsFill.cow`, `PhosphorIconsBold.cow` …
typedef PhosphorIcons = PhosphorIconsRegular;
