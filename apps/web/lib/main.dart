import 'package:core_data/core_data.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthFlowType, FlutterAuthClientOptions, Supabase;

import 'app/app_state.dart';
import 'app/icons.dart';
import 'app/router.dart';
import 'widgets/feedback.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  const backend = BackendConfig.fromEnvironment();
  if (!backend.isConfigured) {
    runApp(const _NotConnectedApp());
    return;
  }
  final prefs = await SharedPreferences.getInstance();
  final supabase = await Supabase.initialize(
    url: backend.url,
    publishableKey: backend.key,
    debug: false,
    // Şifre yenileme ve hesap onayı bağlantısı, istenen cihazdan başkasında da
    // (ör. telefonda) açılabilsin; PKCE bağlantıyı isteyen tarayıcıya kilitler.
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.implicit,
    ),
  );
  runApp(
    ProviderScope(
      retry: backendRetry,
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        supabaseClientProvider.overrideWithValue(supabase.client),
        guestFavoritesProvider.overrideWithValue(BrowserFavorites(prefs)),
      ],
      child: const TarimHayatApp(),
    ),
  );
}

const _delegates = <LocalizationsDelegate<Object>>[
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

/// TarımHayat web uygulaması.
class TarimHayatApp extends ConsumerWidget {
  const TarimHayatApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    // Şifre yenileme bağlantısı hangi sayfada açılırsa açılsın yeni şifre ekranına götürür.
    // Oturum akışına sonradan düşen hata eski değeri taşır (hasValue): o sayılmaz.
    ref.listen(passwordRecoveryProvider, (_, next) {
      if (next is AsyncData<void>) router.go('/sifre-yenile');
    });
    return MaterialApp.router(
      title: 'TarımHayat',
      debugShowCheckedModeBanner: false,
      theme: ThTheme.light(),
      darkTheme: ThTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: router,
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: _delegates,
      // Masaüstünde yatay listeler fareyle de sürüklenebilsin.
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
          PointerDeviceKind.stylus,
        },
      ),
    );
  }
}

/// Veritabanı adresi verilmeden derlenmiş uygulama: sahte veri göstermek yerine durumu söyler.
class _NotConnectedApp extends StatelessWidget {
  const _NotConnectedApp();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'TarımHayat',
    debugShowCheckedModeBanner: false,
    theme: ThTheme.dark(),
    locale: const Locale('tr', 'TR'),
    supportedLocales: const [Locale('tr', 'TR')],
    localizationsDelegates: _delegates,
    home: const Scaffold(
      body: Center(
        child: SizedBox(
          width: 560,
          child: EmptyState(
            title: 'Veritabanı bağlantısı ayarlanmamış',
            text: 'Site, Supabase proje adresi ve anahtarı olmadan derlenmiş. Kurulum adımları docs/backend/kurulum.md dosyasında.',
            icon: AppIcons.gear,
          ),
        ),
      ),
    ),
  );
}
