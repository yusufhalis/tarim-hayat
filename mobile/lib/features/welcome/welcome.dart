import 'dart:async';

import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../app/icons.dart';
import '../../app/photos.dart';
import '../../app/theme.dart';
import '../../kit/kit.dart';
import '../auth/parts.dart';

/// Uygulamanın ilk açılışında bir kez görülen karşılama: giriş, kayıt ya da üye olmadan devam.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  /// Fotoğraf iki temada da aynıdır; üstündekiler de hep açık temanın renkleriyle çizilir.
  static const _c = ThColors.light;

  static const _ground = Color(0xFF0A140D);

  @override
  void initState() {
    super.initState();
    // Gösterildiği an görülmüş sayılır: geri tuşuyla ya da uygulama kapatılarak da bırakılabilir.
    WelcomeSeen.save(ref);
  }

  void _open(String page) => unawaited(context.push(authAddress(page, '/ana-sayfa')));

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final size = MediaQuery.sizeOf(context);
    final emblem = (size.height * 0.135).clamp(88.0, 124.0);
    const pill = StadiumBorder();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Üstteki gökyüzü açık, alttaki çayır koyudur.
      value: systemBars(dark: false).copyWith(systemNavigationBarIconBrightness: Brightness.light),
      child: Scaffold(
        backgroundColor: _ground,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Fotoğraf yukarı alınır ki düğmeler hayvanın yüzünü örtmesin.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: size.height * 0.11,
              child: const AssetPhoto(Photos.welcome, alignment: Alignment.bottomCenter),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x000A140D), Color(0x000A140D), Color(0xB30A140D), _ground, _ground],
                  stops: [0, 0.52, 0.76, 0.885, 1],
                ),
              ),
            ),
            CustomScrollView(
              physics: const ClampingScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: SafeArea(
                    minimum: const EdgeInsets.fromLTRB(28, 24, 28, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(height: size.height * 0.03),
                        _Rise(
                          child: Column(
                            children: [
                              Container(
                                width: emblem,
                                height: emblem,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: _c.brandGradient,
                                  ),
                                  boxShadow: _c.shadowLg,
                                ),
                                child: TarimLogoMark(size: emblem * 0.62, color: Colors.white),
                              ),
                              const SizedBox(height: 18),
                              ExcludeSemantics(child: TarimWordmark(fontSize: 36, color: _c.textStrong)),
                              const SizedBox(height: 12),
                              Text(
                                'Hayvancılık ve Tarımın\nDijital Buluşma Noktası',
                                textAlign: TextAlign.center,
                                style: tt.bodyLg.copyWith(
                                  color: _c.textStrong,
                                  fontWeight: FontWeight.w600,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        const SizedBox(height: 24),
                        _Rise(
                          delay: 0.3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              FilledButton(
                                onPressed: () => _open('/giris'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _c.brand,
                                  foregroundColor: _c.onBrand,
                                  minimumSize: const Size.fromHeight(56),
                                  shape: pill,
                                ),
                                child: const Text('Giriş Yap'),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: () => _open('/kayit'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: _c.brandText,
                                  minimumSize: const Size.fromHeight(56),
                                  shape: pill,
                                ),
                                child: const Text('Hesap Oluştur'),
                              ),
                              const SizedBox(height: 6),
                              TextButton(
                                onPressed: () => context.go('/ana-sayfa'),
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size.fromHeight(50),
                                  shape: pill,
                                  textStyle: tt.label.copyWith(fontSize: 15.5),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 8,
                                  children: [
                                    Flexible(child: Text('Üye olmadan göz at')),
                                    Icon(AppIcons.arrowRight, size: 18),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Tarım, hayvancılık, gelecek...',
                                textAlign: TextAlign.center,
                                style: tt.bodySm.copyWith(color: Colors.white.withValues(alpha: 0.78)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Ekran açılırken bir kez, belirerek yerine oturur.
class _Rise extends StatelessWidget {
  const _Rise({required this.child, this.delay = 0});

  final Widget child;

  /// Sürenin ne kadarı geçince başlayacağı (0…1).
  final double delay;

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: ThMotion.reveal,
          curve: Interval(delay, 1, curve: ThMotion.standard),
          builder: (context, v, child) => Opacity(
            opacity: v,
            child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: child),
          ),
          child: child,
        );
}
