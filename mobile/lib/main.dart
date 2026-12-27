import 'package:core_data/core_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthFlowType, FlutterAuthClientOptions, Supabase;

import 'app/app.dart';
import 'app/app_state.dart';
import 'app/device.dart';
import 'features/create/unfinished.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  const backend = BackendConfig.fromEnvironment();
  if (!backend.isConfigured) {
    runApp(const NotConnectedApp());
    return;
  }
  final prefs = await SharedPreferences.getInstance();
  final lost = await lostPhotos();
  final supabase = await Supabase.initialize(
    url: backend.url,
    publishableKey: backend.key,
    debug: false,
    // E-postadaki şifre bağlantısı bilgisayarda da açılabilsin; PKCE onu isteyen cihaza kilitler.
    authOptions: const FlutterAuthClientOptions(authFlowType: AuthFlowType.implicit),
  );
  runApp(
    ProviderScope(
      retry: backendRetry,
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        supabaseClientProvider.overrideWithValue(supabase.client),
        guestFavoritesProvider.overrideWithValue(DeviceFavorites(prefs)),
        lostPhotosProvider.overrideWithValue(lost),
      ],
      child: const TarimHayatApp(),
    ),
  );
}
