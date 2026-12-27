import 'package:meta/meta.dart';

import '../common/value_equality.dart';
import '../location/place_ref.dart';
import 'account_details.dart';
import 'organization.dart';
import 'profile.dart';
import 'user_role.dart';
import 'verification.dart';

/// Oturum açmış kullanıcı.
@immutable
class AppUser with ValueEquality {
  /// Kullanıcı oluşturur.
  const AppUser({required this.profile, required this.account, this.isStaff = false, this.isAdmin = false, this.organizationRole});

  /// Herkese açık profil.
  final Profile profile;

  /// Özel hesap bilgileri.
  final AccountDetails account;

  /// TarımHayat personeli mi (yönetim panelini görür)?
  final bool isStaff;

  /// Yönetici mi (ayar ve personel yetkisi)?
  final bool isAdmin;

  /// Kurumundaki rolü; kurumu yoksa `null`.
  final OrgRole? organizationRole;

  /// Üye kimliği.
  String get id => profile.summary.id;

  /// Rol.
  UserRole get role => profile.summary.role;

  /// Görünen ad.
  String get displayName => profile.summary.displayName;

  /// Yasal ad varsa o, yoksa görünen ad.
  String get name => account.fullName.isEmpty ? displayName : account.fullName;

  /// Selamlama için ilk ad.
  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  /// Konum; seçilmediyse `null`.
  PlaceRef? get place => profile.place;

  /// Rozetler.
  VerificationBadges get badges => profile.summary.badges;

  /// Bir kuruma bağlı mı?
  bool get hasOrganization => profile.organizationId != null;

  @override
  List<Object?> get props => [profile, account, isStaff, isAdmin, organizationRole];
}
