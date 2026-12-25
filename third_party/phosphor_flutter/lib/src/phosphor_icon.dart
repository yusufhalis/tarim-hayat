import 'package:flutter/widgets.dart';

/// Phosphor ikonlarını çizer.
///
/// Duotone ikonlarda soluk ikinci katman için [duotoneSecondary] verin:
/// `PhosphorIcon(PhosphorIconsDuotone.cow, duotoneSecondary: PhosphorIconsDuotoneSecondary.cow)`.
class PhosphorIcon extends Icon {
  const PhosphorIcon(
    super.icon, {
    super.key,
    super.size,
    super.fill,
    super.weight,
    super.grade,
    super.opticalSize,
    super.color,
    super.shadows,
    super.semanticLabel,
    super.textDirection,
    this.duotoneSecondary,
    this.duotoneSecondaryOpacity = 0.20,
    this.duotoneSecondaryColor,
  });

  /// Duotone ikonun ikinci katmanı (`PhosphorIconsDuotoneSecondary.x`).
  final IconData? duotoneSecondary;
  final double duotoneSecondaryOpacity;
  final Color? duotoneSecondaryColor;

  @override
  Widget build(BuildContext context) {
    final IconData? secondary = duotoneSecondary;
    if (secondary == null) {
      return super.build(context);
    }
    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        Opacity(
          opacity: duotoneSecondaryOpacity,
          child: Icon(
            secondary,
            size: size,
            fill: fill,
            weight: weight,
            grade: grade,
            opticalSize: opticalSize,
            color: duotoneSecondaryColor ?? color,
            shadows: shadows,
            textDirection: textDirection,
          ),
        ),
        super.build(context),
      ],
    );
  }
}
