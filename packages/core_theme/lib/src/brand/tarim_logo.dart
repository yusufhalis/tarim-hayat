import 'package:flutter/material.dart';

import '../theme/th_context.dart';

/// Amblemin vektör çizimi: boğa başı ve hilal sırt, filiz ve sürülmüş tarla.
/// Yol verisi 100×100 birimlik alanda, yalnızca M/L/C/Z komutlarıyla yazılıdır.
const _emblem = <String>[
  'M26 11.6C31 6.4 40 6 45.2 10.8C46.8 13 47.3 15.4 47.1 18C46.6 24 43.6 28 38.8 30.6C36.4 32 35.4 34.6 33.6 36.3C30.4 38.8 25.2 38.1 22.6 35.2C20.3 32.6 20.5 29.6 21.6 27C22.8 23.8 22.4 20.6 22.8 17.4C23.2 15 24.3 13.1 26 11.6Z'
      'M35 21.2L40.2 17.9C40.6 19.6 39.4 21.6 37.4 21.9C36.4 22 35.6 21.8 35 21.2Z'
      'M24.2 31.6C24.4 30.2 25.6 29.5 27 29.8C27.4 31.2 26.8 32.6 25.6 33.1C24.8 32.9 24.3 32.4 24.2 31.6Z',
  'M24.8 10.4C18 10.6 15.2 5.2 19.4 0.6C19.7 5 22.4 7.6 27.6 8.1Z',
  'M45.2 8.4C49.6 7.8 51.2 4.4 49.8 0C55.4 4.4 54 11 47.4 11.8Z',
  'M21 14.2C17.8 12.2 14.6 12.7 12.4 15.3C15 18.5 18.4 19.3 21.2 17.8Z',
  'M49 14.2C51.2 12.1 54 11.7 57 12.7C55.4 16.4 52.4 18.1 49.2 17.7Z',
  'M59.6 12.4C75.4 13.2 89.4 23 95.8 38.4C87.6 30.2 76.6 26.6 66 29.4C55 32.2 48.4 41 47.2 50.6C46.9 53.2 46.6 56 45.8 58.2C41 52.6 41.4 45.6 37.2 39C43.8 36.2 50.8 29.2 51.4 20.2C55 19.4 58.2 16.6 59.6 12.4Z',
  'M10.8 26.6C19 35.6 27 49.8 31.4 63.8C34.4 73.4 37.4 83.8 39.4 93.8C25 90.4 12.6 81 7 67.6C2 54.4 3.6 39.4 10.8 26.6Z'
      'M12.2 45C13 61 18.6 76.6 29 90.4C22 76 16.2 61 12.2 45Z',
  'M30.6 50.6C36.4 52.2 41.8 56.6 45.8 63.4C41.6 65.6 38.2 68.4 35.8 71.8C34.8 64.6 33 57.6 30.6 50.6Z',
  'M37.6 76.8C49 61.6 70 50.4 97.8 47.2C97.9 48.6 97.9 49.8 97.8 51.2C74.6 55.2 54.6 66.2 40.4 85Z',
  'M42.4 90C54 72.4 73.4 59.6 97.3 55.6C82 63.2 65.8 75.6 55.6 95.9C51.4 96.2 47.4 95.8 43.6 94.9Z',
  'M60 95.2C67.6 79.6 80.2 67.6 96.6 60.4C92.2 79 78 92.2 60 95.2Z'
      'M72 88.6C75.2 82.4 80 77 86 73C81.4 78.4 76.8 83.6 72 88.6Z',
  'M59.6 45.6C56.4 41.6 58.8 37.2 64.8 37.4C66.4 42 64.2 45.4 59.6 45.6Z',
  'M66.6 40.6C66.8 35.8 70.4 33.2 75.8 34.6C75.2 39.4 71.4 41.8 66.6 40.6Z',
];

final RegExp _token = RegExp(r'[MLCZ]|-?\d+(?:\.\d+)?');

/// Amblemin tek parça [Path] karşılığı (ilk kullanımda bir kez üretilir).
final Path _emblemPath = _buildEmblem();

Path _buildEmblem() {
  final path = Path()..fillType = PathFillType.evenOdd;
  for (final data in _emblem) {
    final tokens = _token.allMatches(data).map((m) => m[0]!).toList();
    var i = 0;
    double next() => double.parse(tokens[i++]);
    while (i < tokens.length) {
      switch (tokens[i++]) {
        case 'M':
          path.moveTo(next(), next());
        case 'L':
          path.lineTo(next(), next());
        case 'C':
          path.cubicTo(next(), next(), next(), next(), next(), next());
        case 'Z':
          path.close();
      }
    }
  }
  return path;
}

class _EmblemPainter extends CustomPainter {
  const _EmblemPainter(this.colors);

  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 100;
    canvas
      ..save()
      ..scale(scale)
      ..translate(-0.5, 2);
    final paint = Paint()
      ..isAntiAlias = true
      ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors).createShader(const Rect.fromLTWH(0, 0, 100, 100));
    canvas
      ..drawPath(_emblemPath, paint)
      ..restore();
  }

  @override
  bool shouldRepaint(_EmblemPainter oldDelegate) => oldDelegate.colors != colors;
}

/// TarımHayat amblemi.
class TarimLogoMark extends StatelessWidget {
  const TarimLogoMark({super.key, this.size = 32, this.color, this.onDark});

  final double size;

  /// Tek renk çizim (verilmezse marka degradesi kullanılır).
  final Color? color;

  /// Koyu zemin üzerinde parlak degradeyi zorlar (varsayılan: temaya göre).
  final bool? onDark;

  @override
  Widget build(BuildContext context) {
    final bright = onDark ?? context.isDark;
    final colors = color != null
        ? <Color>[color!, color!]
        : (bright ? const <Color>[Color(0xFF7BF2B0), Color(0xFF25B86F)] : const <Color>[Color(0xFF15945A), Color(0xFF0A5A35)]);
    return Semantics(
      label: 'TarımHayat',
      image: true,
      child: SizedBox.square(dimension: size, child: CustomPaint(painter: _EmblemPainter(colors))),
    );
  }
}

/// "TarımHayat" yazı markası.
class TarimWordmark extends StatelessWidget {
  const TarimWordmark({super.key, this.fontSize = 20, this.color});

  final double fontSize;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      'TarımHayat',
      style: context.tt.title.copyWith(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: -fontSize * 0.028,
        height: 1,
        color: color ?? context.c.textStrong,
      ),
    );
  }
}

/// Amblem + yazı markası yan yana.
class TarimLogo extends StatelessWidget {
  const TarimLogo({super.key, this.height = 32, this.color, this.showWordmark = true});

  final double height;

  /// Yazı rengi. Açık renk verilirse amblem de parlak degradeyle çizilir.
  final Color? color;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final onDark = color == null ? null : color!.computeLuminance() > 0.5;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TarimLogoMark(size: height * 1.12, onDark: onDark),
        if (showWordmark) ...[
          SizedBox(width: height * 0.24),
          TarimWordmark(fontSize: height * 0.64, color: color),
        ],
      ],
    );
  }
}
