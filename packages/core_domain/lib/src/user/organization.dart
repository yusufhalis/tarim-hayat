import 'package:meta/meta.dart';

import '../common/enum_contracts.dart';
import '../common/tr_text.dart';
import '../common/value_equality.dart';
import '../location/place_ref.dart';

/// Kurum türü.
enum OrganizationType implements DbEnum, Labeled {
  /// Çiftlik.
  farm('farm', 'Çiftlik'),

  /// Kooperatif.
  cooperative('cooperative', 'Kooperatif'),

  /// Makine / yem bayisi.
  dealer('dealer', 'Bayi'),

  /// Veteriner kliniği.
  clinic('clinic', 'Veteriner Kliniği'),

  /// Lojistik firması.
  logistics('logistics', 'Lojistik Firması');

  const OrganizationType(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Veritabanı değerinden; bilinmiyorsa [ArgumentError].
  static OrganizationType fromDb(String value) => values.byDb(value);

  /// Veritabanı değerinden; bilinmiyorsa `null`.
  static OrganizationType? tryFromDb(String? value) => values.tryByDb(value);
}

/// Kurum içi yetki düzeyi.
enum OrgRole implements DbEnum, Labeled {
  /// Kurucu / sahip — her şeye yetkili.
  owner('owner', 'Sahip', 'Tüm yetkiler; kurumu devredebilir ve silebilir.'),

  /// Yönetici — üyeleri ve ilanları yönetir.
  admin('admin', 'Yönetici', 'Üyeleri, ilanları ve raporları yönetir.'),

  /// Editör — ilan ve sürü kayıtlarını düzenler.
  editor('editor', 'Editör', 'İlan ve sürü kayıtlarını ekler, düzenler.'),

  /// İzleyici — yalnızca görüntüler.
  viewer('viewer', 'İzleyici', 'Kayıtları ve raporları yalnızca görüntüler.');

  const OrgRole(this.dbValue, this.label, this.description);

  @override
  final String dbValue;

  @override
  final String label;

  /// Yetki açıklaması.
  final String description;

  /// Üye davet edebilir / çıkarabilir / rol değiştirebilir mi?
  bool get canManageMembers => this == owner || this == admin;

  /// İlan ve kayıt ekleyip düzenleyebilir mi?
  bool get canEdit => this != viewer;

  /// Kurum bilgilerini (ad, logo, açıklama) düzenleyebilir mi?
  bool get canEditOrganization => this == owner || this == admin;

  /// Kurumu silebilir / devredebilir mi?
  bool get canDeleteOrganization => this == owner;

  /// Bu roldeki kişi [target] rolündeki üyenin rolünü değiştirebilir ya da
  /// onu çıkarabilir mi? (Sahibe dokunulamaz; yönetici yöneticiyi yönetemez.)
  bool canManage(OrgRole target) {
    if (target == owner) return false;
    if (this == owner) return true;
    return this == admin && target != admin;
  }

  /// Veritabanı değerinden; bilinmiyorsa [ArgumentError].
  static OrgRole fromDb(String value) => values.byDb(value);

  /// Veritabanı değerinden; bilinmiyorsa `null`.
  static OrgRole? tryFromDb(String? value) => values.tryByDb(value);
}

/// Kurum (çiftlik, kooperatif, bayi, klinik, lojistik firması).
@immutable
class Organization with ValueEquality {
  /// Kurum oluşturur.
  const Organization({
    required this.id,
    required this.name,
    required this.slug,
    required this.type,
    required this.place,
    required this.ownerId,
    this.logoUrl,
    this.description,
    this.verified = false,
    this.memberCount = 1,
    this.listingCount = 0,
    this.createdAt,
  });

  /// Kimlik (uuid).
  final String id;

  /// Ad.
  final String name;

  /// URL parçası.
  final String slug;

  /// Tür.
  final OrganizationType type;

  /// Logo.
  final String? logoUrl;

  /// Tanıtım yazısı.
  final String? description;

  /// Konum.
  final PlaceRef place;

  /// Şirket belgesi doğrulandı mı?
  final bool verified;

  /// Sahibin kullanıcı kimliği.
  final String ownerId;

  /// Üye sayısı.
  final int memberCount;

  /// Yayındaki ilan sayısı.
  final int listingCount;

  /// Kuruluş (kayıt) tarihi.
  final DateTime? createdAt;

  /// Logo yokken gösterilen baş harfler.
  String get initials => TrText.initials(name);

  /// Kurumsal mağaza sayfası yolu: `/kurumsal/<slug>`.
  String get routePath => '/kurumsal/$slug';

  /// Değiştirilmiş kopya (`null` verilen alanlar korunur).
  Organization copyWith({
    String? name,
    String? slug,
    OrganizationType? type,
    String? logoUrl,
    String? description,
    PlaceRef? place,
    bool? verified,
    int? memberCount,
    int? listingCount,
  }) =>
      Organization(
        id: id,
        name: name ?? this.name,
        slug: slug ?? this.slug,
        type: type ?? this.type,
        logoUrl: logoUrl ?? this.logoUrl,
        description: description ?? this.description,
        place: place ?? this.place,
        verified: verified ?? this.verified,
        ownerId: ownerId,
        memberCount: memberCount ?? this.memberCount,
        listingCount: listingCount ?? this.listingCount,
        createdAt: createdAt,
      );

  @override
  List<Object?> get props => [
        id,
        name,
        slug,
        type,
        logoUrl,
        description,
        place,
        verified,
        ownerId,
        memberCount,
        listingCount,
        createdAt,
      ];
}

/// Kurum üyesi.
@immutable
class OrgMember with ValueEquality {
  /// Üye oluşturur.
  const OrgMember({
    required this.organizationId,
    required this.userId,
    required this.displayName,
    required this.role,
    required this.joinedAt,
    this.avatarUrl,
  });

  /// Kurum kimliği.
  final String organizationId;

  /// Kullanıcı kimliği.
  final String userId;

  /// Görünen ad.
  final String displayName;

  /// Profil fotoğrafı.
  final String? avatarUrl;

  /// Kurum içi rol.
  final OrgRole role;

  /// Katılma tarihi.
  final DateTime joinedAt;

  /// Avatar yokken gösterilen baş harfler.
  String get initials => TrText.initials(displayName);

  /// Rolü değiştirilmiş kopya.
  OrgMember withRole(OrgRole role) => OrgMember(
        organizationId: organizationId,
        userId: userId,
        displayName: displayName,
        avatarUrl: avatarUrl,
        role: role,
        joinedAt: joinedAt,
      );

  @override
  List<Object?> get props =>
      [organizationId, userId, displayName, avatarUrl, role, joinedAt];
}
