// Görsel doğrulama yardımcıları.
//
// `flutter test` içinde bir widget ağacını gerçek yazı tipleri ve görsellerle
// çizip PNG olarak `build/shots/<ad>.png` dosyasına yazar. Böylece bir sayfanın
// nasıl göründüğü tarayıcı açmadan, saniyeler içinde kontrol edilebilir.
//
// Örnek:
//   testWidgets('landing', (tester) async {
//     await capture(tester, const MyPage(), name: 'landing_dark_desktop',
//         size: ShotSize.desktop);
//   });
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sık kullanılan görüntü alanı boyutları.
abstract final class ShotSize {
  static const Size desktop = Size(1440, 900);
  static const Size wide = Size(1920, 1080);
  static const Size tablet = Size(900, 1100);
  static const Size mobile = Size(390, 844);
}

bool _fontsLoaded = false;

/// pubspec'lerde tanımlı tüm yazı tiplerini (Plus Jakarta Sans, Material Icons,
/// Phosphor…) test ortamına yükler. Yüklenmezse metinler kare kutu görünür.
Future<void> loadAppFonts() async {
  if (_fontsLoaded) return;
  TestWidgetsFlutterBinding.ensureInitialized();
  final manifestRaw = await rootBundle.loadString('FontManifest.json');
  final manifest = json.decode(manifestRaw) as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    final loader = FontLoader(family);
    final fonts = (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>();
    for (final font in fonts) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
  _fontsLoaded = true;
}

/// Ağaçtaki görsellerin (Image, DecorationImage, SVG) yüklenmesini bekler.
Future<void> settleImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate().toList()) {
      final widget = element.widget as Image;
      try {
        await precacheImage(widget.image, element);
      } catch (_) {
        // Yüklenemeyen görsel: errorBuilder devreye girer, akışı kesme.
      }
    }
    for (final element in find.byType(DecoratedBox).evaluate().toList()) {
      final decoration = (element.widget as DecoratedBox).decoration;
      if (decoration is BoxDecoration && decoration.image != null) {
        try {
          await precacheImage(decoration.image!.image, element);
        } catch (_) {}
      }
    }
    // SVG / vektör grafik çözümlemesi ve diğer gerçek-zamanlı işler için pay.
    await Future<void>.delayed(const Duration(milliseconds: 80));
  });
  await tester.pump();
}

/// Sahte zamanı [total] kadar, [step] adımlarla ilerletir (sonsuz animasyon
/// olsa bile güvenlidir; `pumpAndSettle` KULLANMAYIN).
Future<void> pumpFor(
  WidgetTester tester,
  Duration total, {
  Duration step = const Duration(milliseconds: 100),
}) async {
  var elapsed = Duration.zero;
  while (elapsed < total) {
    await tester.pump(step);
    elapsed += step;
  }
}

final GlobalKey _shotKey = GlobalKey(debugLabel: 'shot-boundary');

/// [widget]'ı [size] boyutunda çizer ve `build/shots/<name>.png` yazar.
///
/// - [settle]: ilk çizimden sonra beklenen sahte süre (veri gecikmeleri,
///   giriş animasyonları için).
/// - [scrollPages]: > 1 ise ekrandaki en büyük dikey kaydırılabilir alan
///   sayfa sayfa aşağı kaydırılır ve `<name>_p2.png`, `<name>_p3.png`…
///   olarak ek görüntüler alınır (uzun sayfaların tamamını görmek için).
/// - [beforeShot]: görüntü almadan önce etkileşim (dokunma, yazma) yapmak için.
Future<List<File>> capture(
  WidgetTester tester,
  Widget widget, {
  required String name,
  Size size = ShotSize.desktop,
  Duration settle = const Duration(milliseconds: 1600),
  int scrollPages = 1,
  Future<void> Function(WidgetTester tester)? beforeShot,
}) async {
  await loadAppFonts();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final files = <File>[];
  final previousShadows = debugDisableShadows;
  debugDisableShadows = false;
  try {
    await tester.pumpWidget(RepaintBoundary(key: _shotKey, child: widget));
    await pumpFor(tester, const Duration(milliseconds: 400));
    await settleImages(tester);
    await pumpFor(tester, settle);
    await settleImages(tester);
    if (beforeShot != null) {
      await beforeShot(tester);
      await pumpFor(tester, const Duration(milliseconds: 600));
      await settleImages(tester);
    }
    files.add(await _write(tester, name));

    if (scrollPages > 1) {
      final position = _largestVerticalScrollable(tester);
      if (position != null) {
        for (var page = 2; page <= scrollPages; page++) {
          final target = position.pixels + position.viewportDimension * 0.9;
          if (position.pixels >= position.maxScrollExtent - 1) break;
          position.jumpTo(target.clamp(0.0, position.maxScrollExtent));
          await pumpFor(tester, const Duration(milliseconds: 900));
          await settleImages(tester);
          await pumpFor(tester, const Duration(milliseconds: 700));
          files.add(await _write(tester, '${name}_p$page'));
        }
      }
    }

    // Ağacı sök ve bekleyen zamanlayıcıları boşalt.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
  } finally {
    debugDisableShadows = previousShadows;
  }
  return files;
}

ScrollPosition? _largestVerticalScrollable(WidgetTester tester) {
  ScrollPosition? best;
  double bestArea = 0;
  for (final element in find.byType(Scrollable).evaluate()) {
    final state = (element as StatefulElement).state as ScrollableState;
    final position = state.position;
    if (position.axis != Axis.vertical) continue;
    if (!position.hasContentDimensions || position.maxScrollExtent <= 0) {
      continue;
    }
    final box = element.renderObject;
    if (box is! RenderBox || !box.hasSize) continue;
    final area = box.size.width * box.size.height;
    if (area > bestArea) {
      bestArea = area;
      best = position;
    }
  }
  return best;
}

Future<File> _write(WidgetTester tester, String name) async {
  final boundary =
      _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  final file = File('build/shots/$name.png');
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes!);
  // ignore: avoid_print
  print('SHOT ${file.absolute.path}');
  return file;
}
