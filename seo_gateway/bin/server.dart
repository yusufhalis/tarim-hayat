import 'dart:async';
import 'dart:io';

import 'package:seo_gateway/seo_gateway.dart';

Future<void> main(List<String> args) async {
  if (args.contains('--help') || args.contains('-h')) {
    stdout.writeln(GatewayConfig.usage);
    return;
  }
  final Gateway gateway;
  try {
    gateway = Gateway(GatewayConfig.parse(args, env: Platform.environment, readFile: (path) => File(path).readAsStringSync()));
  } on ConfigException catch (e) {
    stderr.writeln(e.message);
    exitCode = 64;
    return;
  }
  final config = gateway.config;

  final GatewayServer server;
  try {
    server = await GatewayServer.start(gateway);
  } on SocketException catch (e) {
    stderr.writeln('${config.host}:${config.port} dinlenemedi (port kullanımda olabilir): ${e.osError?.message ?? e.message}');
    await gateway.close();
    exitCode = 69;
    return;
  }
  stdout.writeln('TarımHayat: ${config.webRoot} → http://localhost:${server.port}  (site adresi ${config.siteUrl})');
  if (!config.backend.isConfigured) stdout.writeln('Uyarı: SUPABASE_URL / SUPABASE_KEY verilmedi; sayfalarda yalnızca sabit metinler var.');
  unawaited(gateway.warmUp());

  final stop = Completer<void>();
  void onSignal(ProcessSignal signal) {
    // İkinci istek beklemeyi keser.
    if (stop.isCompleted) exit(1);
    stop.complete();
  }

  ProcessSignal.sigint.watch().listen(onSignal);
  if (!Platform.isWindows) ProcessSignal.sigterm.watch().listen(onSignal);
  await stop.future;

  stdout.writeln('Kapanıyor…');
  await server.close();
  await gateway.close();
  exit(0);
}
