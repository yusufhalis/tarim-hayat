import 'package:flutter/widgets.dart';

/// Flutter'da `IconData` artık `final`; alt sınıflar yerine takma adlar kullanılır.
typedef PhosphorIconData = IconData;

/// Düz (tek katmanlı) ikon verisi.
typedef PhosphorFlatIconData = IconData;

/// Duotone ikonun ön katmanı. İkinci katman için bkz. `kPhosphorDuotoneSecondary`.
typedef PhosphorDuotoneIconData = IconData;
