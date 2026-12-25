# phosphor_flutter (yamalı yerel kopya)

Bu klasör, [phosphor_flutter 2.1.0](https://pub.dev/packages/phosphor_flutter) paketinin (MIT lisansı, bkz. `LICENSE`)
yamalı bir kopyasıdır ve kök `pubspec.yaml` içindeki `dependency_overrides` ile kullanılır.
(Pub önbelleğindeki `phosphor_flutter-2.1.0` klasörü KULLANILMAZ.)

## Neden?

Flutter'ın güncel sürümlerinde `IconData` bir `final class` oldu. Özgün paket
`class PhosphorIconData extends IconData` tanımladığı için artık derlenmiyor:
`The class 'IconData' can't be extended outside of its library because it's a final class`.

## Kullanım — her şey `const`

```dart
import 'package:phosphor_flutter/phosphor_flutter.dart';

Icon(PhosphorIcons.cow)             // regular (PhosphorIcons == PhosphorIconsRegular)
Icon(PhosphorIconsRegular.cow)
Icon(PhosphorIconsFill.heart)       // dolu (etkin durumlar)
Icon(PhosphorIconsBold.plus)        // kalın
Icon(PhosphorIconsLight.cow) / Icon(PhosphorIconsThin.cow)
// Duotone: iki katman
PhosphorIcon(PhosphorIconsDuotone.cow, duotoneSecondary: PhosphorIconsDuotoneSecondary.cow)
// Duruma göre stil:
Icon(selected ? PhosphorIconsFill.heart : PhosphorIconsRegular.heart)
```

## Özgün pakete göre farklar

- Tüm ikon sabitleri düz `IconData` sabitleridir (aynı adlar, aynı kod noktaları, aynı fontlar).
  `PhosphorIconData`, `PhosphorFlatIconData`, `PhosphorDuotoneIconData` yalnızca `IconData` takma adlarıdır.
- **İşlev biçimli API yoktur:** `PhosphorIcons.cow()` / `PhosphorIcons.cow(PhosphorIconsStyle.fill)` ve
  `PhosphorIconsStyle` kaldırıldı. Yerine `PhosphorIcons.cow` (parantezsiz) ya da `PhosphorIconsFill.cow` yazın.
  Gerekçe: o API bütün stillerin bütün ikonlarına başvurduğu için font ağaç-budamasını (icon tree shaking)
  etkisiz bırakıyor ve web paketine ~2,8 MB ikon fontu ekliyordu.
- `PhosphorIcon`, duotone ikinci katmanını `duotoneSecondary` parametresiyle alır.

Üst paket sorunu giderdiğinde `dependency_overrides` kaldırılıp bu klasör silinebilir.
`lib/src/phosphor_icons_*.dart` dosyaları özgün kaynaktan otomatik dönüştürülmüştür; elle düzenlemeyin.
