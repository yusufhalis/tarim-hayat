import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';

import '../backend/json.dart';
import '../backend/providers.dart';
import '../backend/rpc.dart';
import '../herd/herd_repository.dart';
import '../messaging/messaging_mappers.dart';

/// Ana sayfa özeti; ziyaretçide boş.
final dashboardProvider = FutureProvider.autoDispose<DashboardData>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return const DashboardData();
  ref.watch(herdRevisionProvider);
  ref.refreshOn(const ['message.new', 'offer.updated']);
  final j = await ref.watch(supabaseClientProvider).callMap('my_dashboard');
  return DashboardData(
    offersToday: j.intOrNull('offers_today') ?? 0,
    pendingOffers: j.intOrNull('pending_offers') ?? 0,
    tasksSoon: j.intOrNull('tasks_soon') ?? 0,
    vaccinesSoon: j.intOrNull('vaccines_soon') ?? 0,
    herd: herdOverviewFromJson(j.mapOrNull('herd') ?? const {}),
    conversations: j.listOf('conversations', conversationFromJson),
  );
});

/// Profil sayıları; ziyaretçide sıfır.
final profileStatsProvider = FutureProvider.autoDispose<ProfileStats>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return const ProfileStats();
  final j = await ref.watch(supabaseClientProvider).callMap('my_profile_stats');
  return ProfileStats(
    liveListings: j.intOrNull('live_listings') ?? 0,
    views30d: j.intOrNull('views_30d') ?? 0,
    viewsDeltaPct: j.dblOrNull('views_delta_pct'),
    pendingOffers: j.intOrNull('pending_offers') ?? 0,
    favoriteCount: j.intOrNull('favorite_count') ?? 0,
  );
});
