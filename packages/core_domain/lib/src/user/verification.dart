import 'package:meta/meta.dart';

import '../common/enum_contracts.dart';

/// Doğrulama türü (güven sistemi).
enum VerificationType implements DbEnum, Labeled {
  /// Telefon (SMS kodu).
  phone('phone', 'Telefon', 'Telefon Doğrulandı', 'phone',
      'SMS ile gönderilen kodla telefon numaranı doğrula.'),

  /// Kimlik (T.C. kimlik / e-Devlet).
  identity('identity', 'Kimlik', 'Kimlik Doğrulandı', 'identity',
      'T.C. kimlik kartınla kimliğini doğrula.'),

  /// ÇKS — Çiftçi Kayıt Sistemi.
  cks('cks', 'ÇKS', 'ÇKS Kayıtlı', 'cks',
      'Çiftçi Kayıt Sistemi belgenle üretici olduğunu kanıtla.'),

  /// Veteriner hekim diploması / oda kaydı.
  vetDiploma('vet_diploma', 'Veteriner Diploması', 'Diploma Onaylı',
      'diploma', 'Diplomanı ya da oda kayıt belgeni yükle.'),

  /// Şirket / vergi levhası.
  company('company', 'Şirket Belgesi', 'Kurumsal Onaylı', 'company',
      'Vergi levhanı ya da ticaret sicil belgeni yükle.'),

  /// Canlı hayvan taşıma yetki belgesi.
  vehiclePermit('vehicle_permit', 'Taşıma Yetki Belgesi', 'Belgeli Araç',
      'permit', 'Hayvan nakil yetki belgeni yükle.');

  const VerificationType(
    this.dbValue,
    this.label,
    this.badgeLabel,
    this.iconKey,
    this.description,
  );

  @override
  final String dbValue;

  @override
  final String label;

  /// Onaylandığında gösterilen rozet metni; ör. `Kimlik Doğrulandı`.
  final String badgeLabel;

  /// Arayüz simge anahtarı.
  final String iconKey;

  /// Doğrulama merkezindeki yönlendirme metni.
  final String description;

  /// Mesleki belge doğrulaması mı (diploma, şirket, araç belgesi)?
  bool get isProfessional =>
      this == vetDiploma || this == company || this == vehiclePermit;

  /// Veritabanı değerinden; bilinmiyorsa [ArgumentError].
  static VerificationType fromDb(String value) => values.byDb(value);

  /// Veritabanı değerinden; bilinmiyorsa `null`.
  static VerificationType? tryFromDb(String? value) => values.tryByDb(value);
}

/// Bir doğrulama başvurusunun durumu.
enum VerificationStatus implements DbEnum, Labeled {
  /// Başvuru yok.
  none('none', 'Doğrulanmadı'),

  /// İnceleniyor.
  pending('pending', 'İnceleniyor'),

  /// Onaylandı.
  approved('approved', 'Doğrulandı'),

  /// Reddedildi.
  rejected('rejected', 'Reddedildi');

  const VerificationStatus(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Onaylanmış mı?
  bool get isApproved => this == approved;

  /// Kullanıcı yeni başvuru yapabilir mi?
  bool get canApply => this == none || this == rejected;

  /// Veritabanı değerinden; bilinmiyorsa [ArgumentError].
  static VerificationStatus fromDb(String value) => values.byDb(value);

  /// Veritabanı değerinden; bilinmiyorsa `null`.
  static VerificationStatus? tryFromDb(String? value) =>
      values.tryByDb(value);
}

/// Profilde ve satıcı kartında gösterilen onaylı rozetler.
@immutable
class VerificationBadges {
  /// Rozet kümesi oluşturur.
  const VerificationBadges({
    this.phone = false,
    this.identity = false,
    this.cks = false,
    this.professional = false,
    this.vet = false,
  });

  /// Hiç rozeti olmayan kullanıcı.
  static const VerificationBadges none = VerificationBadges();

  /// Telefon doğrulandı.
  final bool phone;

  /// Kimlik doğrulandı.
  final bool identity;

  /// ÇKS kaydı doğrulandı.
  final bool cks;

  /// Mesleki belge (diploma / şirket / araç belgesi) doğrulandı.
  final bool professional;

  /// Veteriner diploması onaylandı.
  final bool vet;

  /// "Onaylı satıcı" sayılır mı? Kimlik, ÇKS ya da mesleki belge gerekir
  /// (yalnızca telefon yetmez).
  bool get isVerified => identity || cks || professional || vet;

  /// Onaylı rozet sayısı (0 … 4).
  int get count =>
      (phone ? 1 : 0) + (identity ? 1 : 0) + (cks ? 1 : 0) + (professional || vet ? 1 : 0);

  /// Hiç rozet yok mu?
  bool get isEmpty => count == 0;

  /// Rozet metinleri (gösterim sırasıyla): `Telefon Doğrulandı`,
  /// `Kimlik Doğrulandı`, `ÇKS Kayıtlı`, `Mesleki Belge Onaylı`.
  List<String> get labels => [
        if (phone) 'Telefon Doğrulandı',
        if (identity) 'Kimlik Doğrulandı',
        if (cks) 'ÇKS Kayıtlı',
        if (vet)
          'Diploma Onaylı'
        else if (professional)
          'Mesleki Belge Onaylı',
      ];

  /// Rozetler `(iconKey, label)` çiftleri olarak.
  List<({String iconKey, String label})> get items => [
        if (phone) (iconKey: 'phone', label: 'Telefon Doğrulandı'),
        if (identity) (iconKey: 'identity', label: 'Kimlik Doğrulandı'),
        if (cks) (iconKey: 'cks', label: 'ÇKS Kayıtlı'),
        if (vet)
          (iconKey: 'diploma', label: 'Diploma Onaylı')
        else if (professional)
          (iconKey: 'diploma', label: 'Mesleki Belge Onaylı'),
      ];

  /// Değiştirilmiş kopya.
  VerificationBadges copyWith({
    bool? phone,
    bool? identity,
    bool? cks,
    bool? professional,
    bool? vet,
  }) =>
      VerificationBadges(
        phone: phone ?? this.phone,
        identity: identity ?? this.identity,
        cks: cks ?? this.cks,
        professional: professional ?? this.professional,
        vet: vet ?? this.vet,
      );

  @override
  bool operator ==(Object other) =>
      other is VerificationBadges &&
      other.phone == phone &&
      other.identity == identity &&
      other.cks == cks &&
      other.professional == professional &&
      other.vet == vet;

  @override
  int get hashCode => Object.hash(phone, identity, cks, professional, vet);

  @override
  String toString() =>
      'VerificationBadges(phone: $phone, identity: $identity, cks: $cks, '
      'professional: $professional, vet: $vet)';
}
