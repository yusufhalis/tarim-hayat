/// Kurumsal hesap: kurum, ekip, davet ve toplu yükleme.
library;

import 'package:meta/meta.dart';

import '../common/value_equality.dart';
import '../location/place_ref.dart';
import '../user/organization.dart';
import '../user/seller_summary.dart';

/// Kullanıcının kurumu ve paneli.
@immutable
class OrganizationPanel with ValueEquality {
  /// Panel oluşturur.
  const OrganizationPanel({
    required this.id,
    required this.name,
    required this.slug,
    required this.type,
    required this.myRole,
    required this.stats,
    this.logoPath,
    this.description,
    this.place,
    this.verified = false,
    this.members = const [],
    this.invites = const [],
    this.imports = const [],
  });

  /// Kurum kimliği.
  final String id;

  /// Kurum adı.
  final String name;

  /// Adres parçası.
  final String slug;

  /// Türü.
  final OrganizationType type;

  /// `org-media` kovasındaki logo yolu.
  final String? logoPath;

  /// Tanıtım yazısı.
  final String? description;

  /// Konum.
  final PlaceRef? place;

  /// İşletme belgesi onaylı mı?
  final bool verified;

  /// Kullanıcının bu kurumdaki rolü.
  final OrgRole myRole;

  /// Panel sayıları.
  final OrganizationStats stats;

  /// Ekip.
  final List<OrgMember> members;

  /// Bekleyen davetler (yalnızca yöneticiler görür).
  final List<OrgInvite> invites;

  /// Son toplu yüklemeler.
  final List<ImportJob> imports;

  @override
  List<Object?> get props => [id, name, slug, type, logoPath, description, place, verified, myRole, stats, members, invites, imports];
}

/// Kurumsal panel sayıları.
@immutable
class OrganizationStats with ValueEquality {
  /// Sayıları oluşturur.
  const OrganizationStats({
    this.liveListings = 0,
    this.liveDeltaPct,
    this.monthlySales = 0,
    this.salesDeltaPct,
    this.pendingOffers = 0,
    this.memberCount = 1,
    this.views30d = 0,
  });

  /// Yayındaki ilan.
  final int liveListings;

  /// 30 gün öncesine göre değişim (%); kıyas yoksa `null`.
  final double? liveDeltaPct;

  /// Bu ayki satış tutarı (TL).
  final double monthlySales;

  /// Geçen ayın aynı gününe göre değişim (%).
  final double? salesDeltaPct;

  /// Yanıt bekleyen teklif.
  final int pendingOffers;

  /// Ekip sayısı.
  final int memberCount;

  /// Son 30 günde ilan görüntülenmesi.
  final int views30d;

  @override
  List<Object?> get props => [liveListings, liveDeltaPct, monthlySales, salesDeltaPct, pendingOffers, memberCount, views30d];
}

/// Kurum üyesi.
@immutable
class OrgMember with ValueEquality {
  /// Üye oluşturur.
  const OrgMember({required this.user, required this.role, required this.joinedAt, this.isMe = false});

  /// Üye özeti.
  final SellerSummary user;

  /// Kurumdaki rolü.
  final OrgRole role;

  /// Katılma tarihi.
  final DateTime joinedAt;

  /// Bu satır oturum sahibinin kendisi mi?
  final bool isMe;

  @override
  List<Object?> get props => [user, role, joinedAt, isMe];
}

/// Bekleyen ekip daveti.
@immutable
class OrgInvite with ValueEquality {
  /// Davet oluşturur.
  const OrgInvite({required this.id, required this.token, required this.email, required this.role, required this.expiresAt, this.name, this.expired = false});

  /// Davet kimliği.
  final String id;

  /// Bağlantıdaki gizli anahtar (`/kurumsal?davet=<token>`).
  final String token;

  /// Davet edilen e-posta.
  final String email;

  /// Davet edilenin adı.
  final String? name;

  /// Verilecek rol.
  final OrgRole role;

  /// Son geçerlilik.
  final DateTime expiresAt;

  /// Süresi doldu mu?
  final bool expired;

  /// Davet bağlantısının uygulama içi yolu.
  String get routePath => '/kurumsal?davet=$token';

  @override
  List<Object?> get props => [id, token, email, name, role, expiresAt, expired];
}

/// Davet bağlantısını açan kişinin gördüğü özet.
@immutable
class InvitePreview with ValueEquality {
  /// Özet oluşturur.
  const InvitePreview({required this.organizationName, required this.organizationType, required this.role, this.inviter});

  /// Kurum adı.
  final String organizationName;

  /// Kurum türü.
  final OrganizationType organizationType;

  /// Verilecek rol.
  final OrgRole role;

  /// Davet eden kişinin görünen adı.
  final String? inviter;

  @override
  List<Object?> get props => [organizationName, organizationType, role, inviter];
}

/// Toplu ilan yükleme işi.
@immutable
class ImportJob with ValueEquality {
  /// İş oluşturur.
  const ImportJob({
    required this.id,
    required this.fileName,
    required this.totalRows,
    required this.importedCount,
    required this.failedCount,
    required this.createdAt,
    this.done = true,
    this.errors = const [],
  });

  /// İş kimliği.
  final String id;

  /// Yüklenen dosyanın adı.
  final String fileName;

  /// Toplam satır.
  final int totalRows;

  /// Taslak ilana dönüşen satır.
  final int importedCount;

  /// Hatalı satır.
  final int failedCount;

  /// Bütün satırlar işlendi mi?
  final bool done;

  /// Hatalı satırlar (en çok 100).
  final List<ImportError> errors;

  /// Yükleme zamanı.
  final DateTime createdAt;

  @override
  List<Object?> get props => [id, fileName, totalRows, importedCount, failedCount, done, errors, createdAt];
}

/// Toplu yüklemede okunamayan satır.
@immutable
class ImportError with ValueEquality {
  /// Hata oluşturur.
  const ImportError({required this.message, this.row, this.title});

  /// Dosyadaki satır numarası.
  final int? row;

  /// Satırdaki başlık.
  final String? title;

  /// Türkçe açıklama.
  final String message;

  @override
  List<Object?> get props => [row, title, message];
}
