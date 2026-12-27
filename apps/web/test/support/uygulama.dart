// Uygulamanın tamamını sahte sunucu ve sahte tarayıcıyla açan test yardımcıları.
import 'dart:async';
import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tarimhayat_web/app/app_state.dart';
import 'package:tarimhayat_web/app/router.dart';
import 'package:tarimhayat_web/main.dart';
import 'package:tarimhayat_web/widgets/ui.dart';

import 'sunucu.dart';

const phone = Size(390, 844);
const desktop = Size(1440, 900);

/// Tarayıcının geçmişi ve adres çubuğu: uygulamanın yolladığı gezinme iletilerini
/// Flutter'ın web motoru gibi işler (yeni kayıt ekler ya da olanı değiştirir).
class FakeBrowser {
  FakeBrowser(this._messenger, String url) : _entries = [(url: url, state: null)] {
    _messenger
      ..setMockMethodCallHandler(SystemChannels.navigation, (m) async {
        if (m.method != 'routeInformationUpdated') return null;
        final args = (m.arguments as Map).cast<String, Object?>();
        final entry = (url: '${args['uri']}', state: args['state']);
        if (args['replace'] == true) {
          _entries[_at] = entry;
        } else {
          _entries
            ..removeRange(_at + 1, _entries.length)
            ..add(entry);
          _at++;
        }
        return null;
      })
      ..setMockMethodCallHandler(SystemChannels.platform, (m) async {
        final args = m.arguments;
        if (m.method == 'Clipboard.setData') clipboard = '${(args as Map)['text']}';
        if (m.method == 'SystemChrome.setApplicationSwitcherDescription') title = '${(args as Map)['label']}';
        return null;
      })
      ..setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), (m) async {
        if (m.method == 'launch') opened.add('${(m.arguments as Map)['url']}');
        return true;
      })
      // Harita, karo önbelleği için klasör ister; yanıt gelmeyince ağa da çıkmaz.
      ..setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) => Completer<Object?>().future);
  }

  final TestDefaultBinaryMessenger _messenger;
  final List<({String url, Object? state})> _entries;
  int _at = 0;

  String get url => _entries[_at].url;

  /// Geçmişteki adresler (eskiden yeniye).
  List<String> get history => [for (final e in _entries) e.url];

  /// Sekme başlığı.
  String title = '';
  String? clipboard;

  /// Site dışına açılan adresler (`tel:`, `mailto:`, yeni sekme).
  final opened = <String>[];

  Future<void> back() => _go(-1);
  Future<void> forward() => _go(1);

  Future<void> _go(int step) async {
    _at += step;
    final entry = _entries[_at];
    final message = const JSONMethodCodec().encodeMethodCall(MethodCall('pushRouteInformation', {'location': entry.url, 'state': entry.state}));
    await _messenger.handlePlatformMessage(SystemChannels.navigation.name, message, (_) {});
  }
}

/// Açılmış uygulama.
class App {
  App(this._tester, this.server, this.browser);

  final WidgetTester _tester;
  final FakeServer server;
  final FakeBrowser browser;

  ProviderContainer get container => ProviderScope.containerOf(_tester.element(find.byType(TarimHayatApp)));
  GoRouter get router => container.read(routerProvider);
}

/// Uygulamayı [path] adresiyle açar (tarayıcıya adres yazılmış gibi) ve sayfanın yerleşmesini bekler.
Future<App> openApp(WidgetTester t, String path, {FakeServer? server, Size size = desktop, bool dark = true, Map<String, Object> prefs = const {}, bool animations = false}) async {
  final backend = server ?? FakeServer();
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..resetViewInsets();
  t.platformDispatcher
    ..defaultRouteNameTestValue = path
    ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: !animations);
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  SharedPreferences.setMockInitialValues({'th_tema': dark ? 'koyu' : 'acik', ...prefs});
  final stored = await SharedPreferences.getInstance();
  final browser = FakeBrowser(t.binding.defaultBinaryMessenger, path);
  await t.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      retry: backendRetry,
      overrides: [
        prefsProvider.overrideWithValue(stored),
        guestFavoritesProvider.overrideWithValue(BrowserFavorites(stored)),
        ...backend.overrides,
      ],
      child: const TarimHayatApp(),
    ),
  );
  await settle(t);
  return App(t, backend, browser);
}

/// Yanıtları, sayfa geçişini ve sayaç / grafik animasyonlarını bekler. Durmayan
/// animasyonlar (harita, bant) yüzünden `pumpAndSettle` kullanılmaz.
Future<void> settle(WidgetTester t) async {
  // Birbirine bağlı istekler art arda birkaç karede tamamlanır.
  for (var i = 0; i < 3; i++) {
    await t.pump();
  }
  await t.pump(const Duration(milliseconds: 300));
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

/// Yalnızca görünen satırlarını çizen listeleri sonuna kadar kaydırır ki her satır denensin.
Future<void> scrollLists(WidgetTester t) async {
  for (final list in find.byType(ListView).evaluate().toList()) {
    if (!list.mounted) continue;
    final scroll = find.descendant(of: find.byWidget(list.widget), matching: find.byType(Scrollable)).evaluate().firstOrNull;
    if (scroll == null) continue;
    final position = (scroll as StatefulElement).state as ScrollableState;
    while (position.position.extentAfter > 0) {
      position.position.jumpTo(math.min(position.position.maxScrollExtent, position.position.pixels + position.position.viewportDimension * 0.8));
      await t.pump();
    }
  }
}

/// Görünür yere getirip dokunur ve sonucu bekler.
Future<void> tap(WidgetTester t, Finder f) async {
  // Yazı yazılan alan kendini görünür yere kaydırırken dokunulursa dokunuş boşa gider.
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 100));
  await t.tap(f);
  await settle(t);
}

/// Yazısı [label] olan ilk öğeye dokunur; `#` ile başlıyorsa ipucu metnine bakar.
Future<void> press(WidgetTester t, String label) => tap(t, (label.startsWith('#') ? find.byTooltip(label.substring(1)) : find.text(label)).first);

/// Başlığı [label] olan form alanının içi.
Finder inField(String label, Finder matching) => find.descendant(of: find.byWidgetPredicate((w) => w is LabeledField && w.label == label, description: '"$label" alanı'), matching: matching);

/// Başlığı [label] olan alanın yazı kutusu.
Finder field(String label) => inField(label, find.byType(EditableText));

/// Açılır listeden [option] seçer.
Future<void> choose(WidgetTester t, String label, String option) async {
  await tap(t, inField(label, find.byWidgetPredicate((w) => w is DropdownButton)));
  await tap(t, find.text(option).last);
}

/// Alttaki bilgi balonunun metni.
Finder toast(String text) => find.descendant(of: find.byType(SnackBar), matching: find.textContaining(text));

/// [body] boyunca oluşan çizim, yerleşim (taşma) ve çerçeve hatalarını, hangi dosyadan geldikleriyle toplar.
Future<List<String>> collectErrors(Future<void> Function() body) async {
  final found = <String>[];
  final before = FlutterError.onError;
  FlutterError.onError = (details) {
    final text = '$details';
    final where = RegExp(r'[\w/]+\.dart:\d+').allMatches(text).map((m) => m[0]!).where((w) => w.contains('lib/')).toSet().take(3);
    found.add('${details.exceptionAsString().split('\n').first} ← ${where.join(', ')}');
  };
  try {
    await body();
  } finally {
    FlutterError.onError = before;
  }
  return found;
}
