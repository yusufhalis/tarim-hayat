import 'package:flutter/widgets.dart';

import 'phosphor_icons.dart';

/// Font ağaç-budaması çapası.
///
/// Flutter, yalnızca içinden en az bir `IconData` sabiti kullanılan ikon fontlarını budar;
/// hiç kullanılmayan bir stil fontu (ör. Thin) pakete TAM boyutuyla (~0,5 MB) girer.
/// Buradaki sabitler her font ailesinden bir glifi "kullanılmış" sayar; böylece altı fontun
/// tamamı budanır ve yalnızca uygulamada gerçekten kullanılan glifler kalır.
const List<IconData> kPhosphorFontAnchors = <IconData>[
  PhosphorIconsRegular.circle,
  PhosphorIconsBold.circle,
  PhosphorIconsFill.circle,
  PhosphorIconsLight.circle,
  PhosphorIconsThin.circle,
  PhosphorIconsDuotone.circle,
];
