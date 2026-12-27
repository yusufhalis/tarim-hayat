import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';

import '../backend/errors.dart';
import '../backend/json.dart';
import '../backend/providers.dart';
import '../backend/rpc.dart';
import '../listing/listing_mappers.dart';
import '../profile/profile_mappers.dart';
import '../support/support_repository.dart';
import '../trust/trust_repository.dart';

/// Yönetim paneli (yalnızca personel).
class AdminRepository {
  /// Depoyu oluşturur.
  AdminRepository(this._db);

  final SupabaseClient _db;

  /// Panel sayıları.
  Future<AdminOverview> overview() async {
    final j = await _db.callMap('admin_overview');
    return AdminOverview(
      listingsToday: j.intOrNull('listings_today') ?? 0,
      listingsDeltaPct: j.dblOrNull('listings_delta_pct'),
      membersToday: j.intOrNull('members_today') ?? 0,
      membersDeltaPct: j.dblOrNull('members_delta_pct'),
      memberCount: j.intOrNull('member_count') ?? 0,
      liveListings: j.intOrNull('live_listings') ?? 0,
      escrowTotal: j.dblOrNull('escrow_total') ?? 0,
      openDisputes: j.intOrNull('open_disputes') ?? 0,
      pendingListings: j.intOrNull('pending_listings') ?? 0,
      pendingVerifications: j.intOrNull('pending_verifications') ?? 0,
      openReports: j.intOrNull('open_reports') ?? 0,
      openTickets: j.intOrNull('open_tickets') ?? 0,
      dailyListings: j.listOf('daily_listings', (d) => (day: d.time('day'), count: d.integer('count'))),
      isAdmin: j.boolean('is_admin'),
    );
  }

  /// Sistem sağlığı.
  Future<AdminHealth> health() async {
    final j = await _db.callMap('admin_health');
    return AdminHealth(
      avgApiMs: j.dblOrNull('avg_api_ms'),
      cacheHitPct: j.dblOrNull('cache_hit_pct'),
      connections: j.intOrNull('connections') ?? 0,
      maxConnections: j.intOrNull('max_connections') ?? 0,
      databaseMb: j.dblOrNull('database_mb') ?? 0,
      databaseLimitMb: j.dblOrNull('database_limit_mb') ?? 500,
      jobs: j.listOf('jobs', (r) => (job: r.str('job'), lastRunAt: r.timeOrNull('last_run_at'), error: r.strOrNull('error'))),
    );
  }

  /// Onay bekleyen ilanlar.
  Future<Paged<ListingDetail>> listingQueue({int page = 1}) async => pagedFromJson(await _db.callMap('admin_listing_queue', {'p_page': page}), listingDetailFromJson);

  /// Bekleyen doğrulama başvuruları.
  Future<Paged<VerificationRequest>> verifications({int page = 1}) async => pagedFromJson(
        await _db.callMap('list_verification_requests', {'p_page': page}),
        (j) => VerificationRequest(
          id: j.str('id'),
          type: VerificationType.fromDb(j.str('type')),
          documentPath: j.str('document_path'),
          fullName: j.strOrNull('full_name'),
          user: sellerOrNull(j.mapOrNull('user')),
          note: j.strOrNull('note'),
          createdAt: j.time('created_at'),
        ),
      );

  /// Başvuruyu sonuçlandırır.
  Future<void> reviewVerification(String id, {required bool approve, String? reason}) =>
      _db.call<void>('review_verification', {'p_request_id': id, 'p_approve': approve, 'p_reason': reason});

  /// Onaylı doğrulamayı ve rozetini geri alır (yalnızca yönetici); [reason] üyeye gönderilir.
  Future<void> revokeVerification(String userId, VerificationType type, String reason) =>
      _db.call<void>('revoke_verification', {'p_user_id': userId, 'p_type': type.dbValue, 'p_reason': reason});

  /// Açık şikâyetler.
  Future<Paged<ReportEntry>> reports({int page = 1}) async => pagedFromJson(await _db.callMap('list_reports', {'p_page': page}), (j) {
        final target = j.mapOrNull('target');
        final slug = target?.strOrNull('slug');
        final type = j.str('target_type');
        return ReportEntry(
          id: j.str('id'),
          targetType: type,
          targetId: j.str('target_id'),
          reason: ReportReason.fromDb(j.strOrNull('reason')),
          detail: j.strOrNull('detail'),
          reporter: sellerOrNull(j.mapOrNull('reporter')),
          openCount: j.intOrNull('open_count') ?? 1,
          targetTitle: target?.strOrNull('title') ?? target?.strOrNull('body') ?? target?.strOrNull('comment') ?? target?.strOrNull('display_name'),
          targetRoute: slug != null
              ? '/ilan/$slug'
              : switch (type) {
                  'user' => '/uye/${j.str('target_id')}',
                  'question' => '/egitim-danismanlik?soru=${j.str('target_id')}',
                  _ => null,
                },
          createdAt: j.time('created_at'),
        );
      });

  /// Şikâyeti sonuçlandırır; [action]: `dismiss`, `resolve`, `remove`.
  Future<void> resolveReport(String id, String action, {String? note}) => _db.call<void>('resolve_report', {'p_id': id, 'p_action': action, 'p_note': note});

  /// Uyuşmazlıklar: açık olanlar ya da ([open] kapalıysa) sonuçlananlar.
  Future<Paged<Dispute>> disputes({bool open = true, int page = 1}) async => pagedFromJson(await _db.callMap('list_disputes', {'p_open': open, 'p_page': page}), disputeFromJson);

  /// Destek talepleri.
  Future<Paged<SupportTicket>> tickets({TicketStatus status = TicketStatus.open, int page = 1}) async =>
      pagedFromJson(await _db.callMap('list_tickets', {'p_status': status.dbValue, 'p_page': page}), ticketFromJson);

  /// Üye arama.
  Future<Paged<AdminUser>> users({String? query, int page = 1}) async => pagedFromJson(
        await _db.callMap('admin_users', {'p_query': query, 'p_page': page}),
        (j) => AdminUser(
          user: sellerFromJson(j),
          fullName: j.strOrNull('full_name'),
          email: j.strOrNull('email'),
          phone: j.strOrNull('phone'),
          isSuspended: j.boolean('is_suspended'),
          staffRole: j.strOrNull('staff_role'),
          verified: j['verified_types'] == null ? null : [for (final t in j.strList('verified_types')) ?VerificationType.tryFromDb(t)],
        ),
      );

  /// Üyeyi askıya alır / açar.
  Future<void> setSuspended(String userId, {required bool suspended, String? reason}) =>
      _db.call<void>('admin_set_suspended', {'p_user_id': userId, 'p_suspended': suspended, 'p_reason': reason});

  /// Personel yetkisi verir (`moderator`, `admin`) ya da kaldırır (`null`).
  Future<void> setStaff(String userId, String? role) => _db.call<void>('admin_set_staff', {'p_user_id': userId, 'p_role': role});

  /// Yayındaki ilanı vitrine alır ([until] verilmezse 7 gün) ya da vitrinden çıkarır.
  Future<void> setFeatured(String listingId, {required bool featured, DateTime? until}) =>
      _db.call<void>('set_listing_featured', {'p_id': listingId, 'p_featured': featured, 'p_until': until?.toUtc().toIso8601String()});

  /// Sunucu ayarları.
  Future<List<AppSetting>> settings() async => [for (final j in await _db.callList('admin_settings')) AppSetting(key: j.str('key'), value: j['value'], description: j.strOrNull('description'))];

  /// Ayar değiştirir.
  Future<void> setSetting(String key, Object value) => _db.call<void>('admin_set_setting', {'p_key': key, 'p_value': value});

  /// Ekibin son işlemleri (yalnızca yönetici).
  Future<CursorPage<AuditEntry>> audit({String? before}) async => cursorPageFromJson(
        await _db.callMap('admin_audit', {'p_before': before == null ? null : int.parse(before)}),
        (j) => AuditEntry(id: j.integer('id'), action: j.str('action'), entity: j.str('entity'), entityId: j.strOrNull('entity_id'), actor: j.strOrNull('actor'), createdAt: j.time('created_at')),
      );

  /// İçerik tablosunun satırları (`faqs`, `info_cards`, `market_bulletins`, `market_products`, `webinars`, `courses`, `course_lessons`).
  /// [match] verilirse yalnızca o alanları eşleşenler (ör. bir dersin bölümleri).
  Future<List<JsonMap>> content(String table, {required String orderBy, bool ascending = true, Map<String, Object> match = const {}}) =>
      guard(() async => await _db.from(table).select().match(match).order(orderBy, ascending: ascending).limit(200));

  /// İçerik satırını ekler ya da günceller. Kimliği elle verilen tabloda (`market_products`)
  /// yeni satır için [isNew] kullanılır.
  Future<void> saveContent(String table, JsonMap row, {bool isNew = false}) => guard(() async {
        final id = row['id'];
        if (id == null || isNew) {
          await _db.from(table).insert(row);
        } else {
          await _db.from(table).update({...row}..remove('id')).eq('id', id as Object);
        }
      });

  /// İçerik satırını siler.
  Future<void> deleteContent(String table, String id) => guard(() => _db.from(table).delete().eq('id', id));
}

/// Yönetim deposu.
final adminRepositoryProvider = Provider<AdminRepository>((ref) => AdminRepository(ref.watch(supabaseClientProvider)));

/// Panel sayıları.
final adminOverviewProvider = FutureProvider.autoDispose<AdminOverview>((ref) => ref.watch(adminRepositoryProvider).overview());

/// Sistem sağlığı.
final adminHealthProvider = FutureProvider.autoDispose<AdminHealth>((ref) => ref.watch(adminRepositoryProvider).health());

/// Onay bekleyen ilanlar.
final adminListingQueueProvider = FutureProvider.autoDispose<Paged<ListingDetail>>((ref) => ref.watch(adminRepositoryProvider).listingQueue());

/// Bekleyen belgeler.
final adminVerificationsProvider = FutureProvider.autoDispose<Paged<VerificationRequest>>((ref) => ref.watch(adminRepositoryProvider).verifications());

/// Açık şikâyetler.
final adminReportsProvider = FutureProvider.autoDispose<Paged<ReportEntry>>((ref) => ref.watch(adminRepositoryProvider).reports());

/// Açık uyuşmazlıklar.
final adminDisputesProvider = FutureProvider.autoDispose<Paged<Dispute>>((ref) => ref.watch(adminRepositoryProvider).disputes());

/// Yanıt bekleyen destek talepleri.
final adminTicketsProvider = FutureProvider.autoDispose<Paged<SupportTicket>>((ref) => ref.watch(adminRepositoryProvider).tickets());

/// Uyuşmazlık kuyruğunun istenen sayfası (açık ya da sonuçlanmış).
final adminDisputePageProvider = FutureProvider.autoDispose.family<Paged<Dispute>, ({bool open, int page})>(
  (ref, q) => ref.watch(adminRepositoryProvider).disputes(open: q.open, page: q.page),
);

/// Destek taleplerinin istenen sayfası.
final adminTicketPageProvider = FutureProvider.autoDispose.family<Paged<SupportTicket>, ({TicketStatus status, int page})>(
  (ref, q) => ref.watch(adminRepositoryProvider).tickets(status: q.status, page: q.page),
);

/// Üye aramasının istenen sayfası.
final adminUserPageProvider = FutureProvider.autoDispose.family<Paged<AdminUser>, ({String query, int page})>(
  (ref, q) => ref.watch(adminRepositoryProvider).users(query: q.query.isEmpty ? null : q.query, page: q.page),
);

/// Bir dersin bölümleri; parametre dersin kimliği.
final adminLessonsProvider = FutureProvider.autoDispose.family<List<JsonMap>, String>(
  (ref, courseId) => ref.watch(adminRepositoryProvider).content('course_lessons', orderBy: 'position', match: {'course_id': courseId}),
);

/// Ekibin son işlemleri.
final adminAuditProvider = FutureProvider.autoDispose<CursorPage<AuditEntry>>((ref) => ref.watch(adminRepositoryProvider).audit());

/// Üyeler; parametre arama metni.
final adminUsersProvider = FutureProvider.autoDispose.family<Paged<AdminUser>, String>((ref, query) => ref.watch(adminRepositoryProvider).users(query: query.isEmpty ? null : query));

/// Sunucu ayarları.
final adminSettingsProvider = FutureProvider.autoDispose<List<AppSetting>>((ref) => ref.watch(adminRepositoryProvider).settings());

/// İçerik tablosu.
final adminContentProvider = FutureProvider.autoDispose.family<List<JsonMap>, ({String table, String orderBy, bool ascending})>(
  (ref, q) => ref.watch(adminRepositoryProvider).content(q.table, orderBy: q.orderBy, ascending: q.ascending),
);
