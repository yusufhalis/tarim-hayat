// Telefon uygulamasının tamamını sahte sunucuyla açan test yardımcıları.
// Sahte sunucu ile örnek veri web sitesinin testleriyle ortaktır.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:core_data/core_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/app/app.dart';
import 'package:mobile/app/app_state.dart';
import 'package:mobile/app/device.dart';
import 'package:mobile/app/links.dart';
import 'package:mobile/app/photos.dart';
import 'package:mobile/app/router.dart';
import 'package:mobile/features/create/unfinished.dart';
import 'package:mobile/kit/kit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:th_testing/th_testing.dart';

import '../../../apps/web/test/support/sunucu.dart';

export '../../../apps/web/test/support/sunucu.dart';

/// Yaygın telefon, küçük telefon.
const phone = Size(411, 891);
const smallPhone = Size(360, 640);

/// Açılmış uygulama.
class App {
  App(this._tester, this.server, this.log);

  final WidgetTester _tester;
  final FakeServer server;

  /// Telefonun yaptığı işler: `ara tel:+90…`, `paylaş …`.
  final List<String> log;

  ProviderContainer get container => ProviderScope.containerOf(_tester.element(find.byType(TarimHayatApp)));
  GoRouter get router => container.read(routerProvider);

  /// En üstteki sayfanın adresi.
  String get location => '${router.state.uri}';

  /// Telefonun geri tuşu.
  Future<void> back() async {
    await _tester.binding.handlePopRoute();
    await settle(_tester);
  }
}

const _box = [
  Photos.animals,
  Photos.herd,
  Photos.feed,
  Photos.machinery,
  Photos.shepherd,
  Photos.transport,
  Photos.vet,
];

/// Uygulamayı ana sayfada açar, ardından [path] sayfasına gider (sekme değilse üstüne açar)
/// ve yerleşmesini bekler. [lost]: uygulama kapanınca kamerada kalan fotoğraflar.
Future<App> openApp(
  WidgetTester t,
  String path, {
  FakeServer? server,
  Size size = phone,
  bool dark = false,
  double textScale = 1,
  Map<String, Object> prefs = const {},
  bool animations = false,
  List<XFile> lost = const [],
}) async {
  final backend = server ?? FakeServer();
  // Telefonun durum çubuğu ve alttaki gezinme çizgisi kadar boşluk.
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = const FakeViewPadding(top: 40, bottom: 20)
    ..viewPadding = const FakeViewPadding(top: 40, bottom: 20)
    ..resetViewInsets();
  t.platformDispatcher
    ..textScaleFactorTestValue = textScale
    ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: !animations);
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);

  final log = <String>[];
  final messenger = t.binding.defaultBinaryMessenger;
  messenger
    ..setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), (m) async {
      if (m.method == 'launch') log.add('aç ${(m.arguments as Map)['url']}');
      return true;
    })
    ..setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/share'), (m) async {
      log.add('paylaş ${m.arguments}');
      return 'dev.fluttercommunity.plus/share/unavailable';
    })
    // Harita, karo önbelleği için klasör ister; yanıt gelmeyince ağa da çıkmaz.
    ..setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) => Completer<Object?>().future,
    );

  SharedPreferences.setMockInitialValues({'th_tema': dark ? 'koyu' : 'acik', 'th_karsilandi': true, ...prefs});
  final stored = await SharedPreferences.getInstance();
  await t.pumpWidget(
    RepaintBoundary(
      key: _shot,
      child: ProviderScope(
        key: UniqueKey(),
        retry: backendRetry,
        overrides: [
          prefsProvider.overrideWithValue(stored),
          guestFavoritesProvider.overrideWithValue(DeviceFavorites(stored)),
          lostPhotosProvider.overrideWithValue([...lost]),
          // Testte internet yoktur: ilan fotoğrafı yerine uygulamanın kendi fotoğrafları çizilir.
          remoteImageProvider.overrideWithValue((url) => AssetImage(_box[url.hashCode % _box.length])),
          ...backend.overrides,
        ],
        child: const TarimHayatApp(),
      ),
    ),
  );
  await settle(t);
  final app = App(t, backend, log);
  if (path != '/ana-sayfa' && app.location != path) {
    if (path == '/karsilama' || tabPaths.contains(Uri.parse(phoneAddress(path)).path)) {
      app.router.go(path);
    } else {
      unawaited(app.router.push<void>(phoneAddress(path)));
    }
    await settle(t);
  }
  return app;
}

/// Yanıtları, sayfa geçişini ve sayaç / grafik animasyonlarını bekler. Durmayan
/// animasyonlar yüzünden `pumpAndSettle` kullanılmaz.
Future<void> settle(WidgetTester t) async {
  // Birbirine bağlı istekler art arda birkaç karede tamamlanır.
  for (var i = 0; i < 3; i++) {
    await t.pump();
  }
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(seconds: 2));
}

/// Bağlantı hatasında uygulamanın kendiliğinden yaptığı üç denemenin bitmesini bekler.
Future<void> settleRetries(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 2500));
    await t.pump();
    await t.pump();
  }
}

/// Görünür yere getirip dokunur ve sonucu bekler.
Future<void> tap(WidgetTester t, Finder f) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 100));
  await t.tap(f);
  await settle(t);
}

/// Yazısı [label] olan ilk öğeye dokunur; `#` ile başlıyorsa ipucu metnine bakar.
Future<void> press(WidgetTester t, String label) =>
    tap(t, (label.startsWith('#') ? find.byTooltip(label.substring(1)) : find.text(label)).first);

/// Başlığı [label] olan form alanının içi.
Finder inField(String label, Finder matching) => find.descendant(
  of: find.byWidgetPredicate((w) => w is LabeledField && w.label == label, description: '"$label" alanı'),
  matching: matching,
);

/// Başlığı [label] olan alanın yazı kutusu.
Finder field(String label) => inField(label, find.byType(EditableText));

/// Alttaki bilgi balonunun metni.
Finder toast(String text) => find.descendant(of: find.byType(SnackBar), matching: find.textContaining(text));

/// [body] boyunca oluşan çizim, yerleşim (taşma) ve çerçeve hatalarını, hangi dosyadan geldikleriyle toplar.
Future<List<String>> collectErrors(Future<void> Function() body) async {
  final found = <String>[];
  final before = FlutterError.onError;
  FlutterError.onError = (details) {
    final text = '$details';
    final where = RegExp(r'[\w/]+\.dart:\d+')
        .allMatches(text)
        .map((m) => m[0]!)
        .where((w) => w.contains('lib/'))
        .toSet()
        .take(3);
    found.add('${details.exceptionAsString().split('\n').first} ← ${where.join(', ')}');
  };
  try {
    await body();
  } finally {
    FlutterError.onError = before;
  }
  return found;
}

final _shot = GlobalKey(debugLabel: 'ekran');

/// Ekranın o anki görüntüsünü `build/shots/<ad>.png` dosyasına yazar.
Future<void> shoot(WidgetTester t, String name) async {
  await settleImages(t);
  final boundary = _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File('build/shots/$name.png')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// En üstteki sayfayı baştan sona, ekran ekran kaydırarak görüntüler: `ad_1.png`, `ad_2.png`…
Future<void> shootPage(WidgetTester t, String name, {int pages = 4}) async {
  await shoot(t, '${name}_1');
  for (var i = 2; i <= pages; i++) {
    final scroll = _mainScroll();
    if (scroll == null || scroll.pixels >= scroll.maxScrollExtent - 1) return;
    scroll.jumpTo((scroll.pixels + scroll.viewportDimension * 0.85).clamp(0, scroll.maxScrollExtent));
    await settle(t);
    await shoot(t, '${name}_$i');
  }
}

/// Uzun listeler yalnızca görünen satırlarını çizer; hepsi denensin diye sayfayı sonuna kadar kaydırır.
Future<void> scrollThrough(WidgetTester t, {int limit = 30}) async {
  for (var i = 0; i < limit; i++) {
    final scroll = _mainScroll();
    if (scroll == null || scroll.pixels >= scroll.maxScrollExtent - 1) return;
    scroll.jumpTo((scroll.pixels + scroll.viewportDimension * 0.8).clamp(0, scroll.maxScrollExtent));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }
}

/// Görünen en büyük dikey kaydırma alanı.
ScrollPosition? _mainScroll() {
  ScrollPosition? best;
  var area = 0.0;
  for (final e in find.byType(Scrollable).hitTestable().evaluate()) {
    final p = ((e as StatefulElement).state as ScrollableState).position;
    final box = e.renderObject;
    if (p.axis != Axis.vertical ||
        !p.hasContentDimensions ||
        p.maxScrollExtent <= 0 ||
        box is! RenderBox ||
        !box.hasSize) {
      continue;
    }
    final size = box.size.width * box.size.height;
    if (size > area) {
      area = size;
      best = p;
    }
  }
  return best;
}
