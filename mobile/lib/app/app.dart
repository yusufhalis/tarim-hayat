import 'dart:async';

import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/create/unfinished.dart';
import '../kit/kit.dart';
import 'app_state.dart';
import 'icons.dart';
import 'router.dart';
import 'theme.dart';

const _delegates = <LocalizationsDelegate<Object>>[
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

final _light = phoneTheme(ThTheme.light());
final _dark = phoneTheme(ThTheme.dark());

/// TarımHayat telefon uygulaması.
class TarimHayatApp extends ConsumerStatefulWidget {
  const TarimHayatApp({super.key});

  @override
  ConsumerState<TarimHayatApp> createState() => _TarimHayatAppState();
}

class _TarimHayatAppState extends ConsumerState<TarimHayatApp> {
  @override
  void initState() {
    super.initState();
    // İlana fotoğraf eklenirken Android uygulamayı kapattıysa form, çekilen fotoğrafla kaldığı yerden açılır.
    if (ref.read(lostPhotosProvider).isNotEmpty && ref.read(unfinishedListingProvider)?['picking'] == true) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(ref.read(routerProvider).push('/ilan-ver?taslak=1')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    // Şifre yenileme bağlantısı uygulamada açılırsa yeni şifre ekranına götürür.
    // Oturum akışına sonradan düşen hata eski değeri taşır; o sayılmaz.
    ref.listen(passwordRecoveryProvider, (_, next) {
      if (next is AsyncData<void>) router.go('/sifre-yenile');
    });
    return MaterialApp.router(
      title: 'TarımHayat',
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _dark,
      themeMode: ref.watch(themeModeProvider),
      routerConfig: router,
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: _delegates,
      // Telefonun yazı boyutu ayarına uyar; ekranlar taşmasın diye bir üst sınırı vardır.
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.35,
        child: FocusTraversalGroup(policy: _FieldOrder(), child: child!),
      ),
    );
  }
}

/// Ekran klavyesindeki "ileri" tuşu sıradaki yazı kutusuna geçer, son kutuda klavyeyi kapatır. Olağan sırada araya giren
/// düğmeye (örneğin alttaki "Devam Et") geçilir ve klavye yarı yolda kapanırdı.
class _FieldOrder extends ReadingOrderTraversalPolicy {
  static bool _isField(FocusNode node) => node.context?.findAncestorWidgetOfExactType<EditableText>() != null;

  @override
  bool next(FocusNode currentNode) {
    // Takılı klavyenin sekme tuşu düğmelere de uğrar.
    final byTouch = FocusManager.instance.highlightMode == FocusHighlightMode.touch;
    if (!byTouch || !_isField(currentNode)) return super.next(currentNode);
    final fields = sortDescendants(currentNode.nearestScope!.traversalDescendants.where(_isField), currentNode);
    final next = fields.skipWhile((n) => n != currentNode).skip(1).firstOrNull;
    if (next == null) {
      currentNode.unfocus();
      return false;
    }
    requestFocusCallback(next, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    return true;
  }
}

/// Veritabanı adresi verilmeden derlenmiş uygulama: sahte veri göstermek yerine durumu söyler.
class NotConnectedApp extends StatelessWidget {
  const NotConnectedApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'TarımHayat',
    debugShowCheckedModeBanner: false,
    theme: _light,
    darkTheme: _dark,
    locale: const Locale('tr', 'TR'),
    supportedLocales: const [Locale('tr', 'TR')],
    localizationsDelegates: _delegates,
    home: const Scaffold(
      body: Center(
        child: EmptyState(
          title: 'Veritabanı bağlantısı ayarlanmamış',
          text: 'Uygulama, Supabase adresi ve anahtarı olmadan derlenmiş. Doğru komut mobile/README.md dosyasında.',
          icon: AppIcons.gear,
        ),
      ),
    ),
  );
}
