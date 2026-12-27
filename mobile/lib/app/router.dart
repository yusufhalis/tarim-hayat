import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/admin/admin.dart';
import '../features/auth/confirm_email.dart';
import '../features/auth/login.dart';
import '../features/auth/new_password.dart';
import '../features/auth/register.dart';
import '../features/create/create_listing.dart';
import '../features/create/my_listings.dart';
import '../features/education/course.dart';
import '../features/education/education.dart';
import '../features/education/question.dart';
import '../features/finance/finance.dart';
import '../features/help/help.dart';
import '../features/help/ticket.dart';
import '../features/herd/animal.dart';
import '../features/herd/animal_form.dart';
import '../features/herd/herd.dart';
import '../features/home/home.dart';
import '../features/legal/privacy.dart';
import '../features/listing/compare.dart';
import '../features/listing/listing.dart';
import '../features/listing/member.dart';
import '../features/market_index/market_index.dart';
import '../features/markets/animals.dart';
import '../features/markets/feed.dart';
import '../features/markets/jobs.dart';
import '../features/markets/machinery.dart';
import '../features/markets/transport.dart';
import '../features/markets/vet.dart';
import '../features/messages/chat.dart';
import '../features/messages/inbox.dart';
import '../features/notifications/notifications.dart';
import '../features/organization/organization.dart';
import '../features/profile/edit_profile.dart';
import '../features/profile/favorites.dart';
import '../features/profile/profile.dart';
import '../features/profile/saved_searches.dart';
import '../features/profile/settings.dart';
import '../features/search/search.dart';
import '../features/trust/dispute.dart';
import '../features/trust/trust.dart';
import '../features/welcome/welcome.dart';
import '../kit/kit.dart';
import 'app_state.dart';
import 'icons.dart';
import 'links.dart';
import 'shell.dart';

GoRoute _page(String path, Widget Function(GoRouterState s, Map<String, String> q) build) =>
    GoRoute(path: path, builder: (context, state) => build(state, state.uri.queryParameters));

/// Kayarak değil belirerek açılan sayfalar (karşılama, arama).
GoRoute _fade(String path, Widget Function(GoRouterState s) build) => GoRoute(
  path: path,
  pageBuilder: (context, state) => CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 200),
    reverseTransitionDuration: const Duration(milliseconds: 140),
    transitionsBuilder: (context, animation, _, child) => FadeTransition(opacity: animation, child: child),
    child: build(state),
  ),
);

StatefulShellBranch _tab(String path, Widget Function(Map<String, String> q) build) => StatefulShellBranch(
  routes: [GoRoute(path: path, builder: (context, state) => build(state.uri.queryParameters))],
);

/// Sayfa yolları web sitesiyle aynıdır; sunucunun yolladığı bağlantılar iki yerde de açılır.
///
/// Sekmeler `context.go`, diğer bütün sayfalar `context.push` ile açılır ki geri tuşu gelinen
/// yere dönsün. Sunucudan gelen adres için `openAddress` kullanılır.
final routerProvider = Provider<GoRouter>((ref) {
  final known = ref.read(currentUserIdProvider) != null || WelcomeSeen.read(ref.read(prefsProvider));
  final router = GoRouter(
    initialLocation: known ? '/ana-sayfa' : '/karsilama',
    redirect: (context, state) {
      final address = '${state.uri}';
      final to = phoneAddress(address);
      return to == address ? null : to;
    },
    errorBuilder: (context, state) => const NotFoundScreen(),
    routes: [
      _fade('/karsilama', (s) => const WelcomeScreen()),
      _page('/giris', (s, q) => LoginScreen(next: q['donus'])),
      _page('/kayit', (s, q) => RegisterScreen(next: q['donus'])),
      _page('/sifre-yenile', (s, q) => NewPasswordScreen(code: q['kod'])),
      _page('/onay', (s, q) => ConfirmEmailScreen(code: q['kod'])),
      StatefulShellRoute.indexedStack(
        builder: (context, state, tabs) => MainShell(tabs),
        branches: [
          _tab('/ana-sayfa', (q) => const HomeScreen()),
          _tab('/ilanlar', (q) => const AnimalMarketScreen()),
          _tab('/mesajlar', (q) => InboxScreen(tab: q['sekme'])),
          _tab('/profil', (q) => const ProfileScreen()),
        ],
      ),
      _fade('/ara', (s) => const SearchScreen()),
      _page('/bildirimler', (s, q) => const NotificationsScreen()),
      _page('/ilanlar/hayvan', (s, q) => AnimalMarketScreen(params: q)),
      _page('/makine-pazari', (s, q) => MachineryScreen(params: q)),
      _page('/kiralama', (s, q) => MachineryScreen(params: q, rentalOnly: true)),
      _page('/yem-ve-urunler', (s, q) => FeedScreen(params: q)),
      _page('/coban-ilanlari', (s, q) => JobsScreen(params: q)),
      _page('/veteriner-hizmetleri', (s, q) => VetScreen(params: q)),
      _page('/nakliye-agi', (s, q) => TransportScreen(params: q)),
      _page('/ilan/:slug', (s, q) => ListingScreen(slug: s.pathParameters['slug']!, atPanel: q['bolum'] == 'takvim')),
      // Üyenin kaydedilmiş ilan araması (`?sirala=…`) doğrudan bütün ilanlarını açar.
      _page(
        '/uye/:id',
        (s, q) => q.containsKey('gorunum') || q.containsKey('sirala')
            ? MemberListingsScreen(id: s.pathParameters['id']!, params: q)
            : MemberScreen(id: s.pathParameters['id']!),
      ),
      _page('/karsilastir', (s, q) => const CompareScreen()),
      _page(
        '/ilan-ver',
        (s, q) =>
            CreateListingScreen(kind: ListingKind.fromDb(q['tur'] ?? 'animal'), editSlug: q['duzenle'], initial: q),
      ),
      _page('/profil/duzenle', (s, q) => const EditProfileScreen()),
      _page('/ilanlarim', (s, q) => const MyListingsScreen()),
      _page('/favorilerim', (s, q) => const FavoritesScreen()),
      _page('/kayitli-aramalar', (s, q) => const SavedSearchesScreen()),
      _page('/ayarlar', (s, q) => const SettingsScreen()),
      _page('/sohbet/:id', (s, q) => ChatScreen(id: s.pathParameters['id']!)),
      _page('/suru-yonetimi', (s, q) => HerdScreen(tab: q['sekme'])),
      _page('/suru-yonetimi/hayvan-ekle', (s, q) => const HerdAnimalFormScreen()),
      _page('/suru-yonetimi/hayvan/:id', (s, q) => HerdAnimalScreen(id: s.pathParameters['id']!)),
      _page('/suru-yonetimi/hayvan/:id/duzenle', (s, q) => HerdAnimalFormScreen(id: s.pathParameters['id'])),
      _page('/finansman', (s, q) => FinanceScreen(tab: q['sekme'])),
      _page('/piyasa-raporlari', (s, q) => const MarketIndexScreen()),
      _page('/egitim-danismanlik', (s, q) => const EducationScreen()),
      _page('/egitim/kurs/:slug', (s, q) => CourseScreen(slug: s.pathParameters['slug']!)),
      _page('/egitim/soru/:id', (s, q) => QuestionScreen(id: s.pathParameters['id']!)),
      _page('/guven-sistemi', (s, q) => const TrustScreen()),
      _page('/uyusmazlik/:id', (s, q) => DisputeScreen(id: s.pathParameters['id']!)),
      _page('/kurumsal', (s, q) => OrganizationScreen(inviteToken: q['davet'])),
      _page('/yardim', (s, q) => const HelpScreen()),
      _page('/talep/:id', (s, q) => TicketScreen(id: s.pathParameters['id']!)),
      _page('/kvkk', (s, q) => const PrivacyScreen()),
      _page('/admin', (s, q) => const AdminScreen()),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Adresi olmayan sayfa.
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Sayfa bulunamadı',
    children: [
      EmptyState(
        title: 'Bu sayfa artık yok',
        text: 'Bağlantı eski olabilir ya da ilan yayından kalkmış olabilir.',
        icon: AppIcons.compass,
        action: FilledButton(onPressed: () => context.go('/ana-sayfa'), child: const Text('Ana Sayfaya Dön')),
      ),
    ],
  );
}
