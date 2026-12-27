import 'package:core_domain/core_domain.dart';

import '../backend/json.dart';

/// `{province_id, province_name, district_id, district_name}` → konum.
PlaceRef? placeFromJson(JsonMap? j, {double? lat, double? lng}) {
  final provinceId = j?.intOrNull('province_id');
  if (j == null || provinceId == null) return null;
  return PlaceRef(
    provinceId: provinceId,
    provinceName: j.str('province_name'),
    districtId: j.intOrNull('district_id'),
    districtName: j.strOrNull('district_name'),
    point: lat == null || lng == null ? null : GeoPoint(lat, lng),
  );
}

/// Üye özeti belgesi (`private.profile_card_json`).
SellerSummary sellerFromJson(JsonMap j) => SellerSummary(
      id: j.str('id'),
      displayName: j.str('display_name'),
      avatarPath: j.strOrNull('avatar_path'),
      role: UserRole.tryFromDb(j.strOrNull('role')) ?? UserRole.producer,
      organizationName: j.strOrNull('organization_name'),
      organizationType: OrganizationType.tryFromDb(j.strOrNull('organization_type')),
      badges: VerificationBadges(
        phone: j.boolean('phone_verified'),
        identity: j.boolean('identity_verified'),
        cks: j.boolean('cks_verified'),
        professional: j.boolean('professional_verified'),
        vet: j.boolean('vet_verified'),
      ),
      ratingAvg: j.dblOrNull('rating_avg') ?? 0,
      ratingCount: j.intOrNull('rating_count') ?? 0,
      listingCount: j.intOrNull('listing_count') ?? 0,
      responseRate: switch (j.dblOrNull('response_rate')) { final r? => r / 100, _ => null },
      responseTimeMinutes: j.intOrNull('response_time_minutes'),
      lastSeenAt: j.timeOrNull('last_seen_at'),
      memberSince: j.time('member_since'),
    );

/// Üye özeti ya da `null`.
SellerSummary? sellerOrNull(JsonMap? j) => j == null ? null : sellerFromJson(j);

/// Herkese açık profil belgesi.
Profile profileFromJson(JsonMap j) => Profile(
      summary: sellerFromJson(j),
      bio: j.strOrNull('bio'),
      place: placeFromJson(j.mapOrNull('place'), lat: j.dblOrNull('lat'), lng: j.dblOrNull('lng')),
      organizationId: j.strOrNull('organization_id'),
      isSuspended: j.boolean('is_suspended'),
    );

/// `my_account()` belgesi.
AppUser appUserFromJson(JsonMap j) {
  final a = j.obj('account');
  return AppUser(
    profile: profileFromJson(j.obj('profile')),
    account: AccountDetails(
      fullName: a.strOrNull('full_name') ?? '',
      phone: a.strOrNull('phone'),
      email: a.strOrNull('email'),
      kvkkConsentAt: a.timeOrNull('kvkk_consent_at'),
      marketingConsent: a.boolean('marketing_consent'),
      showPhoneOnListings: a.boolean('show_phone_on_listings'),
      mutedTopics: {
        for (final t in NotificationTopic.values)
          if (!a.boolean('notify_${t.dbValue}', orElse: true)) t,
      },
    ),
    isStaff: j.boolean('is_staff'),
    isAdmin: j.boolean('is_admin'),
    organizationRole: OrgRole.tryFromDb(j.strOrNull('organization_role')),
  );
}
