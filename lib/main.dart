import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/theme/theme_provider.dart';
import 'package:mobile/core/widgets/main_shell.dart';
import 'package:mobile/features/auth/presentation/welcome_screen.dart';
import 'package:mobile/features/herd_book/presentation/herd_health_screen.dart';
import 'package:mobile/features/jobs/presentation/shepherd_jobs_screen.dart';
import 'package:mobile/features/listing_create/presentation/create_listing_screen.dart';
import 'package:mobile/features/marketplace/domain/listing_model.dart';
import 'package:mobile/features/marketplace/presentation/feed_market_screen.dart';
import 'package:mobile/features/marketplace/presentation/listing_detail_screen.dart';
import 'package:mobile/features/marketplace/presentation/livestock_list_screen.dart';
import 'package:mobile/features/marketplace/presentation/machinery_market_screen.dart';
import 'package:mobile/features/services/presentation/logistics_network_screen.dart';
import 'package:mobile/features/services/presentation/vet_services_screen.dart';

final _router = GoRouter(
  initialLocation: '/welcome',
  routes: [
    GoRoute(
      path: '/welcome',
      builder: (_, __) => const WelcomeScreen(),
    ),
    GoRoute(
      path: '/home',
      builder: (_, __) => const MainShell(),
    ),
    GoRoute(
      path: '/livestock',
      builder: (_, __) => const LivestockListScreen(),
    ),
    GoRoute(
      path: '/listing-detail',
      builder: (_, state) {
        final listing = state.extra as ListingModel;
        return ListingDetailScreen(listing: listing);
      },
    ),
    GoRoute(
      path: '/shepherd-jobs',
      builder: (_, __) => const ShepherdJobsScreen(),
    ),
    GoRoute(
      path: '/create-listing',
      builder: (_, __) => const CreateListingScreen(),
    ),
    GoRoute(
      path: '/herd-health',
      builder: (_, __) => const HerdHealthScreen(),
    ),
    GoRoute(
      path: '/machinery',
      builder: (_, __) => const MachineryMarketScreen(initialTab: 0),
    ),
    GoRoute(
      path: '/rentals',
      builder: (_, __) => const MachineryMarketScreen(initialTab: 1),
    ),
    GoRoute(
      path: '/feed-market',
      builder: (_, __) => const FeedMarketScreen(),
    ),
    GoRoute(
      path: '/vet-services',
      builder: (_, __) => const VetServicesScreen(),
    ),
    GoRoute(
      path: '/logistics',
      builder: (_, __) => const LogisticsNetworkScreen(),
    ),
  ],
);

void main() {
  runApp(const ProviderScope(child: TarimHayatApp()));
}

class TarimHayatApp extends ConsumerWidget {
  const TarimHayatApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == ThemeMode.dark;
    AppColors.isDark = isDark;

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: AppColors.surface,
        systemNavigationBarIconBrightness:
        isDark ? Brightness.light : Brightness.dark,
      ),
    );

    return MaterialApp.router(
      title: 'TarımHayat',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      themeAnimationDuration: const Duration(milliseconds: 240),
      themeAnimationCurve: Curves.easeOutCubic,
      routerConfig: _router,
    );
  }
}