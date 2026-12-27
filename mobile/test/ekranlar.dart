// Ekran görüntüsü aracı (bkz. ../ekran.sh). Adı _test ile bitmediği için testlerle birlikte koşmaz.
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../apps/web/test/support/veri.dart' as veri;
import 'support/uygulama.dart';

const _paths = String.fromEnvironment('yol');
const _states = String.fromEnvironment('hal', defaultValue: 'uye koyu kucuk');
const _press = String.fromEnvironment('bas');
const _pages = int.fromEnvironment('sayfa', defaultValue: 3);

void main() {
  for (final (i, path) in _paths.split(' ').where((p) => p.isNotEmpty).indexed) {
    for (final state in _states.split(' ').where((s) => s.isNotEmpty)) {
      testWidgets('$path $state', (t) async {
        final member = veri.account(admin: true, orgRole: OrgRole.owner);
        final server = switch (state) {
          'ziyaretci' => FakeServer.visitor(),
          'bos' => FakeServer(empty: true),
          'bosziyaretci' => FakeServer.visitor(empty: true),
          'hata' => FakeServer(account: member),
          _ => FakeServer(account: member)..organization = veri.organization(OrgRole.owner),
        };
        if (state == 'hata') server.failure = const NetworkFailure();
        final errors = await collectErrors(() async {
          await openApp(
            t,
            path,
            server: server,
            size: state == 'kucuk' ? smallPhone : phone,
            textScale: state == 'kucuk' ? 1.35 : 1,
            dark: state == 'koyu',
          );
          for (final label in _press.split('|').where((l) => l.isNotEmpty)) {
            await press(t, label);
          }
          await shootPage(t, '${i}_$state', pages: _pages);
          await scrollThrough(t);
          if (find.byType(ErrorWidget).evaluate().isNotEmpty) debugPrint('HATA KUTUSU: $path $state');
        });
        for (final e in errors) {
          debugPrint('HATA [$path $state] $e');
        }
      });
    }
  }
}
