import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/data.dart';
import '../pages/account.dart';
import '../pages/admin.dart';
import '../pages/auth.dart';
import '../pages/create_listing.dart';
import '../pages/dashboard.dart';
import '../pages/education.dart';
import '../pages/finance.dart';
import '../pages/herd.dart';
import '../pages/landing.dart';
import '../pages/listing_detail.dart';
import '../pages/markets.dart';
import '../pages/messages.dart';
import '../pages/reports.dart';
import '../pages/services.dart';
import '../pages/trust.dart';
import 'shell.dart';

CustomTransitionPage<void> _fade(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 220),
    reverseTransitionDuration: const Duration(milliseconds: 120),
    transitionsBuilder: (context, animation, secondary, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: child,
    ),
  );
}

GoRoute _page(String path, Widget Function(GoRouterState s) build) {
  return GoRoute(path: path, pageBuilder: (context, state) => _fade(state, build(state)));
}

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      _page('/', (s) => const LandingPage()),
      _page('/giris', (s) => const LoginPage()),
      _page('/kayit', (s) => const RegisterPage()),
      ShellRoute(
        builder: (context, state, child) => AppShell(location: state.uri.path, child: child),
        routes: [
          _page('/ana-sayfa', (s) => const DashboardPage()),
          GoRoute(path: '/ilanlar', redirect: (_, _) => '/ilanlar/hayvan'),
          _page('/ilanlar/hayvan', (s) => AnimalMarketPage(key: ValueKey(s.uri.toString()), query: s.uri.queryParameters['q'], category: s.uri.queryParameters['kategori'])),
          _page('/ilan/:slug', (s) => ListingDetailPage(slug: s.pathParameters['slug']!)),
          _page('/karsilastir', (s) => const ComparePage()),
          _page('/makine-pazari', (s) => const MachineryMarketPage(key: ValueKey('makine'))),
          _page('/kiralama', (s) => const MachineryMarketPage(key: ValueKey('kiralama'), rentalOnly: true)),
          _page('/yem-ve-urunler', (s) => const FeedMarketPage()),
          _page('/coban-ilanlari', (s) => const JobsPage()),
          _page('/veteriner-hizmetleri', (s) => const VetPage()),
          _page('/nakliye-agi', (s) => const TransportPage()),
          _page('/ilan-ver', (s) => const CreateListingPage()),
          _page('/suru-yonetimi', (s) => const HerdPage()),
          _page('/finansman', (s) => const FinancePage()),
          _page('/piyasa-raporlari', (s) => const MarketReportsPage()),
          _page('/mesajlar', (s) => const MessagesPage()),
          _page('/egitim-danismanlik', (s) => const EducationPage()),
          _page('/guven-sistemi', (s) => const TrustPage()),
          _page('/profil', (s) => const ProfilePage()),
          _page('/kurumsal', (s) => const OrganizationPage()),
          _page('/yardim', (s) => const HelpPage()),
          _page('/admin', (s) => const AdminPage()),
        ],
      ),
    ],
    errorPageBuilder: (context, state) => _fade(state, const NotFoundPage()),
  );
});

/// Kategori → pazar sayfası.
String marketPathOf(ListingKind kind) => switch (kind) {
      ListingKind.animal => '/ilanlar/hayvan',
      ListingKind.machinery => '/makine-pazari',
      ListingKind.rental => '/kiralama',
      ListingKind.feed => '/yem-ve-urunler',
      ListingKind.job => '/coban-ilanlari',
      ListingKind.vet => '/veteriner-hizmetleri',
      ListingKind.transport => '/nakliye-agi',
    };
