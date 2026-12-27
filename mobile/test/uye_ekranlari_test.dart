import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/sayfalar.dart';
import 'support/uygulama.dart';

void main() {
  testAllScreens(signedIn: true);

  testWidgets('yönlendiricideki her ekran denenir', (t) async {
    final app = await openApp(t, '/kvkk');
    final tried = {for (final path in screens.keys) app.router.configuration.findMatch(Uri.parse(path)).fullPath};
    Iterable<String> paths(List<RouteBase> routes) sync* {
      for (final r in routes) {
        if (r is GoRoute) yield r.path;
        yield* paths(r.routes);
      }
    }

    expect(
      paths(app.router.configuration.routes).where((p) => !tried.contains(p) && p != '/ilanlar/hayvan'),
      isEmpty,
      reason: 'yeni ekranı support/sayfalar.dart listesine ekle',
    );
  });
}
