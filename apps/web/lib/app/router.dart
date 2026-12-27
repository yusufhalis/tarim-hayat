import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../pages/account.dart';
import '../pages/admin.dart';
import '../pages/auth.dart';
import '../pages/create_listing.dart';
import '../pages/dashboard.dart';
import '../pages/education.dart';
import '../pages/finance.dart';
import '../pages/herd.dart';
import '../pages/landing.dart';
import '../pages/legal.dart';
import '../pages/listing_detail.dart';
import '../pages/markets.dart';
import '../pages/messages.dart';
import '../pages/reports.dart';
import '../pages/seller.dart';
import '../pages/services.dart';
import '../pages/trust.dart';
import '../widgets/ui.dart';
import 'back_button.dart';
import 'shell.dart';

CustomTransitionPage<void> _fade(GoRouterState state, Widget child, [String? title]) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: title == null ? child : PageTitle(title, child: child),
    transitionDuration: const Duration(milliseconds: 220),
    reverseTransitionDuration: const Duration(milliseconds: 120),
    transitionsBuilder: (context, animation, secondary, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: child,
    ),
  );
}

GoRoute _page(String path, String? title, Widget Function(GoRouterState s, Map<String, String> q) build) {
  return GoRoute(path: path, pageBuilder: (context, state) => _fade(state, build(state, state.uri.queryParameters), title));
}

/// Adres değişince sayfa baştan kurulur; menüden aynı adres yeniden seçilince de (`extra` farklıdır).
Key _visit(GoRouterState s) => ValueKey(('${s.uri}', s.extra));

/// Üyelik sunucusu kabul etmediği e-posta bağlantısını (süresi dolmuş, daha önce kullanılmış)
/// siteye nedeniyle geri yollar: `/sifre-yenile#error=access_denied&error_code=otp_expired`.
final _deadLink = RegExp('[?#&]error_code=');

/// Adresin okunamayan parçalarını ("?q=%E7oban": eski usulle kodlanmış harf) atar;
/// kalırlarsa hiçbir sayfa açılmaz. Yolun kendisi bozuksa "bulunamadı" sayfası çıkar.
String _readable(String address) {
  bool ok(String part) {
    try {
      Uri.decodeQueryComponent(part);
      return true;
    } on Object {
      return false;
    }
  }

  final uri = Uri.parse(address);
  if (ok(uri.path) && ok(uri.query)) return address;
  final query = uri.query.split('&').where(ok).join('&');
  return '${ok(uri.path) ? uri.path : uri.path.replaceAll('%', '')}${query.isEmpty ? '' : '?$query'}';
}

final routerProvider = Provider<GoRouter>((ref) {
  final back = BackButtonGuard();
  // Yönlendiriciden önce kaydolur ki geri tuşunu ilk o görsün.
  WidgetsBinding.instance.addObserver(back);
  ref.onDispose(() => WidgetsBinding.instance.removeObserver(back));
  // GoRouter adresin # bölümünü görmez ve siler; bu yüzden ondan önce bakılır.
  final deadLink = _deadLink.hasMatch('${Uri.base}');
  final opened = WidgetsBinding.instance.platformDispatcher.defaultRouteName;
  final start = _readable(opened);
  return back.router = GoRouter(
    initialLocation: deadLink ? '/giris?baglanti=gecersiz' : (start.isEmpty ? '/' : start),
    overridePlatformDefaultLocation: deadLink || start != opened,
    observers: [back.observer()],
    routes: [
      _page('/', 'Hayvancılık ve Tarımın Dijital Buluşma Noktası', (s, q) => const LandingPage()),
      _page('/giris', 'Giriş', (s, q) => LoginPage(next: q['donus'], deadLink: q['baglanti'] == 'gecersiz')),
      _page('/kayit', 'Hesap Oluştur', (s, q) => RegisterPage(next: q['donus'])),
      _page('/sifre-yenile', 'Yeni Şifre', (s, q) => NewPasswordPage(code: q['kod'])),
      _page('/onay', 'E-posta Onayı', (s, q) => ConfirmEmailPage(code: q['kod'])),
      ShellRoute(
        observers: [back.observer()],
        builder: (context, state, child) => AppShell(location: state.uri.path, child: child),
        routes: [
          _page('/ana-sayfa', 'Ana Sayfa', (s, q) => const DashboardPage()),
          GoRoute(path: '/ilanlar', redirect: (_, _) => '/ilanlar/hayvan'),
          _page('/ilanlar/hayvan', 'Hayvan Pazarı', (s, q) => AnimalMarketPage(params: q)),
          _page('/ilan/:slug', null, (s, q) => ListingDetailPage(key: ValueKey(s.uri.path), slug: s.pathParameters['slug']!)),
          _page('/uye/:id', null, (s, q) => SellerPage(key: ValueKey(s.uri.path), id: s.pathParameters['id']!, params: q)),
          _page('/karsilastir', 'İlan Karşılaştırma', (s, q) => const ComparePage()),
          _page('/makine-pazari', 'Tarım Makinesi Pazarı', (s, q) => MachineryMarketPage(params: q)),
          _page('/kiralama', 'Makine Kiralama', (s, q) => MachineryMarketPage(params: q, rentalOnly: true)),
          _page('/yem-ve-urunler', 'Yem ve Ürün Pazarı', (s, q) => FeedMarketPage(params: q)),
          _page('/coban-ilanlari', 'Çoban İlanları', (s, q) => JobsPage(params: q)),
          _page('/veteriner-hizmetleri', 'Veteriner Hizmetleri', (s, q) => VetPage(params: q)),
          _page('/nakliye-agi', 'Nakliye Ağı', (s, q) => TransportPage(params: q)),
          _page('/ilan-ver', 'İlan Ver', (s, q) => CreateListingPage(key: _visit(s), editSlug: q['duzenle'], kind: ListingKind.fromDb(q['tur'] ?? 'animal'), initial: q)),
          _page('/suru-yonetimi', 'Sürü Yönetimi', (s, q) => HerdPage(key: _visit(s), tab: q['sekme'])),
          _page('/finansman', 'Finansman', (s, q) => const FinancePage()),
          _page('/piyasa-raporlari', 'Piyasa Endeksi', (s, q) => const MarketReportsPage()),
          _page('/mesajlar', 'Mesajlar', (s, q) => MessagesPage(conversationId: q['sohbet'])),
          _page('/egitim-danismanlik', 'Eğitim ve Danışmanlık', (s, q) => EducationPage(key: _visit(s), questionId: q['soru'], courseSlug: q['kurs'])),
          _page('/guven-sistemi', 'Güven Sistemi', (s, q) => TrustPage(key: _visit(s), disputeId: q['kayit'])),
          _page('/profil', 'Profil', (s, q) => ProfilePage(key: _visit(s), tab: q['sekme'])),
          _page('/kurumsal', 'Kurumsal Hesap', (s, q) => OrganizationPage(key: _visit(s), inviteToken: q['davet'])),
          _page('/yardim', 'Yardım Merkezi', (s, q) => HelpPage(key: _visit(s), ticketId: q['talep'])),
          _page('/kvkk', 'KVKK Aydınlatma Metni', (s, q) => const PrivacyPage()),
          _page('/admin', 'Yönetim Paneli', (s, q) => const AdminPage()),
        ],
      ),
    ],
    errorPageBuilder: (context, state) => _fade(state, const NotFoundPage(), 'Sayfa bulunamadı'),
  );
});
