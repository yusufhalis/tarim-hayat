import '../common/enum_contracts.dart';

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
  owner('owner', 'Sahip', 'Tüm yetkiler; kurumu devredebilir ve kapatabilir.'),

  /// Yönetici — ekibi, kurum bilgilerini ve ilanları yönetir.
  admin('admin', 'Yönetici', 'Ekibi, kurum bilgilerini ve kurumun yayındaki ilanlarını yönetir.'),

  /// Editör — ilanları düzenler, toplu yükler (sürü kayıtları kurumla paylaşılmaz).
  editor('editor', 'Editör', 'Kurumun yayındaki ilanlarını düzenler, Excel dosyasından toplu ilan yükler.'),

  /// İzleyici — yalnızca görüntüler.
  viewer('viewer', 'İzleyici', 'Kurum panelindeki ekibi ve sayıları yalnızca görüntüler.');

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

