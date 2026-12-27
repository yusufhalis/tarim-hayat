import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';

import '../backend/json.dart';
import '../backend/providers.dart';
import '../backend/rpc.dart';
import '../profile/profile_mappers.dart';
import '../profile/profile_repository.dart';

ImportJob _job(JsonMap j) => ImportJob(
      id: j.str('id'),
      fileName: j.str('file_name'),
      totalRows: j.integer('total_rows'),
      importedCount: j.intOrNull('imported_count') ?? 0,
      failedCount: j.intOrNull('failed_count') ?? 0,
      done: j.boolean('done', orElse: true),
      createdAt: j.time('created_at'),
      errors: j.listOf('errors', (e) => ImportError(row: e.intOrNull('row'), title: e.strOrNull('title'), message: e.strOrNull('message') ?? 'Satır okunamadı.')),
    );

OrgInvite _invite(JsonMap j) => OrgInvite(
      id: j.str('id'),
      token: j.str('token'),
      email: j.str('email'),
      name: j.strOrNull('name'),
      role: OrgRole.fromDb(j.str('role')),
      expiresAt: j.time('expires_at'),
      expired: j.boolean('expired'),
    );

OrganizationPanel _panel(JsonMap j) {
  final s = j.obj('stats');
  return OrganizationPanel(
    id: j.str('id'),
    name: j.str('name'),
    slug: j.str('slug'),
    type: OrganizationType.fromDb(j.str('type')),
    logoPath: j.strOrNull('logo_path'),
    description: j.strOrNull('description'),
    place: placeFromJson(j.mapOrNull('place')),
    verified: j.boolean('verified'),
    myRole: OrgRole.fromDb(j.str('my_role')),
    stats: OrganizationStats(
      liveListings: s.integer('live_listings'),
      liveDeltaPct: s.dblOrNull('live_delta_pct'),
      monthlySales: s.dbl('monthly_sales'),
      salesDeltaPct: s.dblOrNull('sales_delta_pct'),
      pendingOffers: s.integer('pending_offers'),
      memberCount: s.integer('member_count'),
      views30d: s.intOrNull('views_30d') ?? 0,
    ),
    members: j.listOf('members', (m) => OrgMember(user: sellerFromJson(m.obj('user')), role: OrgRole.fromDb(m.str('role')), joinedAt: m.time('joined_at'), isMe: m.boolean('is_me'))),
    invites: j.listOf('invites', _invite),
    imports: j.listOf('imports', _job),
  );
}

/// Kurumsal hesap.
class OrganizationRepository {
  /// Depoyu oluşturur.
  OrganizationRepository(this._db);

  final SupabaseClient _db;

  /// Kurumsal panel; kurumu yoksa `null`.
  Future<OrganizationPanel?> mine() async => switch (await _db.callMapOrNull('my_organization')) { final j? => _panel(j), _ => null };

  /// Kurum açar ya da bilgilerini günceller; [logoPath] `org-media` kovasındaki yoldur.
  Future<void> save({required String name, required OrganizationType type, PlaceRef? place, String? description, String? logoPath}) => _db.call<void>('save_organization', {
        'p': compact({
          'name': name,
          'type': type.dbValue,
          'province_id': place?.provinceId,
          'district_id': place?.districtId,
          'description': description,
          'logo_path': logoPath,
        }),
      });

  /// Üye davet eder; paylaşılacak bağlantıyı içeren daveti döndürür.
  Future<OrgInvite> invite({required String email, required OrgRole role, String? name}) async => _invite(await _db.callMap('invite_member', {
        'p': compact({'email': email, 'role': role.dbValue, 'name': name}),
      }));

  /// Davet bağlantısının özeti.
  Future<InvitePreview> invitePreview(String token) async {
    final j = await _db.callMap('get_invite', {'p_token': token});
    return InvitePreview(
      organizationName: j.str('organization_name'),
      organizationType: OrganizationType.fromDb(j.str('organization_type')),
      role: OrgRole.fromDb(j.str('role')),
      inviter: j.strOrNull('inviter'),
    );
  }

  /// Daveti yanıtlar.
  Future<void> respondInvite(String token, {required bool accept}) => _db.call<void>('respond_invite', {'p_token': token, 'p_accept': accept});

  /// Daveti iptal eder.
  Future<void> cancelInvite(String id) => _db.call<void>('cancel_invite', {'p_id': id});

  /// Üyenin rolünü değiştirir.
  Future<void> setRole(String userId, OrgRole role) => _db.call<void>('set_member_role', {'p_user_id': userId, 'p_role': role.dbValue});

  /// Üyeyi çıkarır (kendi kimliğiyle: kurumdan ayrılır). İlanları kendisinde kalır.
  Future<void> removeMember(String userId) => _db.call<void>('remove_member', {'p_user_id': userId});

  /// Kurumu bir ekip üyesine devreder; eski sahip yönetici olarak kalır.
  Future<void> transfer(String userId) => _db.call<void>('transfer_organization', {'p_user_id': userId});

  /// Kurumu kapatır; ilanlar sahiplerinde kalır.
  Future<void> close() => _db.call<void>('close_organization');

  /// Tablo satırlarını 100'erli parçalarla taslak ilan yapar.
  Future<ImportJob> import({required String fileName, required List<JsonMap> rows, ListingKind kind = ListingKind.animal, void Function(int done)? onProgress}) async {
    ImportJob? job;
    for (var i = 0; i < rows.length; i += 100) {
      final chunk = rows.sublist(i, i + 100 > rows.length ? rows.length : i + 100);
      job = _job(await _db.callMap('import_listings', {
        'p': compact({'job_id': job?.id, 'file_name': fileName, 'total_rows': rows.length, 'kind': kind.dbValue, 'rows': chunk}),
      }));
      onProgress?.call(i + chunk.length);
    }
    return job!;
  }
}

/// Kurum deposu.
final organizationRepositoryProvider = Provider<OrganizationRepository>((ref) => OrganizationRepository(ref.watch(supabaseClientProvider)));

/// Kurumsal panel; kurumu olmayanda ve ziyaretçide `null`.
final organizationProvider = FutureProvider.autoDispose<OrganizationPanel?>((ref) async {
  // Kuruma katılınca / ayrılınca hesap değişir.
  final account = await ref.watch(accountProvider.future);
  return account == null ? null : ref.watch(organizationRepositoryProvider).mine();
});

/// Davet bağlantısının özeti.
final invitePreviewProvider = FutureProvider.autoDispose.family<InvitePreview, String>((ref, token) => ref.watch(organizationRepositoryProvider).invitePreview(token));
