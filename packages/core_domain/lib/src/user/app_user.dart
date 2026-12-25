import 'package:meta/meta.dart';

import '../common/value_equality.dart';
import '../location/place_ref.dart';
import 'account_details.dart';
import 'profile.dart';
import 'user_role.dart';
import 'verification.dart';

/// Oturum açmış kullanıcı: herkese açık profil + özel hesap bilgileri.
@immutable
class AppUser with ValueEquality {
  /// Kullanıcı oluşturur.
  const AppUser({
    required this.profile,
    required this.account,
    this.isStaff = false,
  });

  /// Herkese açık profil.
  final Profile profile;

  /// Özel hesap bilgileri.
  final AccountDetails account;

  /// Yönetim / moderasyon ekibinden mi (`/admin` erişimi)?
  final bool isStaff;

  /// Kullanıcı kimliği.
  String get id => profile.id;

  /// Rol.
  UserRole get role => profile.role;

  /// Görünen ad.
  String get displayName => profile.displayName;

  /// Profil fotoğrafı.
  String? get avatarUrl => profile.avatarUrl;

  /// Konum.
  PlaceRef get place => profile.place;

  /// Onaylı rozetler.
  VerificationBadges get badges => profile.badges;

  /// Bir kuruma bağlı mı?
  bool get hasOrganization => profile.organizationId != null;

  /// Değiştirilmiş kopya.
  AppUser copyWith({Profile? profile, AccountDetails? account, bool? isStaff}) =>
      AppUser(
        profile: profile ?? this.profile,
        account: account ?? this.account,
        isStaff: isStaff ?? this.isStaff,
      );

  @override
  List<Object?> get props => [profile, account, isStaff];
}
