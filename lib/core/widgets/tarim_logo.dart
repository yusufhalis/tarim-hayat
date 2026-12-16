import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_theme.dart';

class TarimLogoMark extends StatelessWidget {
  final double size;
  final bool forceLight;

  const TarimLogoMark({
    super.key,
    this.size = 32,
    this.forceLight = false,
  });

  // Aydınlık modda beyaz arkaplanı şeffaflaştırıp orijinal koyu yeşili korur
  static const ColorFilter _lightFilter = ColorFilter.matrix(<double>[
    1, 0, 0, 0, 0,
    0, 1, 0, 0, 0,
    0, 0, 1, 0, 0,
    -0.55, -0.55, -0.55, 1.62, 0,
  ]);

  // Karanlık modda beyaz arkaplanı şeffaflaştırıp logoyu parlak zümrüt yeşiline çevirir
  static const ColorFilter _darkEmeraldFilter = ColorFilter.matrix(<double>[
    0, 0, 0, 0, 52,
    0, 0, 0, 0, 211,
    0, 0, 0, 0, 153,
    -0.55, -0.55, -0.55, 1.62, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final useDarkStyle = !forceLight && AppColors.isDark;

    return SizedBox(
      width: size,
      height: size,
      child: ColorFiltered(
        colorFilter: useDarkStyle ? _darkEmeraldFilter : _lightFilter,
        child: Image.asset(
          'assets/images/logo.png',
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.eco_rounded,
              color: Colors.white,
              size: size * 0.58,
            ),
          ),
        ),
      ),
    );
  }
}

class TarimWordmark extends StatelessWidget {
  final double fontSize;
  final bool forceLight;

  const TarimWordmark({
    super.key,
    this.fontSize = 20,
    this.forceLight = false,
  });

  @override
  Widget build(BuildContext context) {
    final textColor =
    forceLight ? const Color(0xFF111512) : AppColors.textPrimary;

    return Text(
      'TarımHayat',
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.9,
        color: textColor,
      ),
    );
  }
}