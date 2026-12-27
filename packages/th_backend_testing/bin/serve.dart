/// Yerel backend'i sabit bir portta açık tutar; web uygulaması buna bağlanıp
/// gerçek projeye dokunmadan denenir.
///
///     dart run th_backend_testing:serve [--port=54400] [--db=th_yerel] [--ayar=yerel] [--sms]
///
/// Açılışta `apps/web/config/yerel.json` yazılır (adı `--ayar` ile değişir). Uygulama onunla derlenir:
///
///     flutter run -d chrome --dart-define-from-file=config/yerel.json
///
/// Veritabanı kapanınca silinmez. Migration'lar değiştiyse `--db` ile yeni bir
/// ad verilir. Yüklenen dosyalar bellekte tutulur, kapanınca kaybolur.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:th_backend_testing/th_backend_testing.dart';

Future<void> main(List<String> args) async {
  String option(String name, String orElse) => args.firstWhere((a) => a.startsWith('--$name='), orElse: () => '--$name=$orElse').split('=').last;

  final backend = await LocalBackend.start(database: option('db', 'th_yerel'), port: int.parse(option('port', '54400')), sms: args.contains('--sms'));
  final config = File(p.join(LocalBackend.repoRoot(), 'apps', 'web', 'config', '${option('ayar', 'yerel')}.json'));
  await config.writeAsString('${const JsonEncoder.withIndent('  ').convert({'SUPABASE_URL': backend.url, 'SUPABASE_KEY': backend.anonKey})}\n');
  stdout.writeln('Yerel backend açık: ${backend.url}  (veritabanı ${backend.database}, ayarlar ${config.path})');

  await ProcessSignal.sigint.watch().first;
  await backend.dispose();
  exit(0);
}
