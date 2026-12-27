// Sunucu ayarlarının ekrandaki adları, bölümleri ve sınırları.
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';

import '../../app/icons.dart';

/// Bir ayarın ekrandaki adı. [min] ve [max] sayılarda kabul edilen aralıktır.
class SettingInfo {
  const SettingInfo(this.key, this.label, {this.show = '#', this.note, this.min = 1, this.max = 1000});

  final String key;
  final String label;

  /// Değerin yazılışı; `#` yerine sayı gelir.
  final String show;

  /// Açıklama; verilmezse sunucudaki açıklama gösterilir.
  final String? note;
  final int min;
  final int max;
}

const settingGroups = <(String, IconData, List<SettingInfo>)>[
  (
    'Ödeme ve iletişim',
    AppIcons.gear,
    [
      SettingInfo(
        'escrow_enabled',
        'Emanet ödeme',
        note: 'Bu sürümde kapalı kalmalı: emanet başlatma ekranı ve ödeme kuruluşu bağlantısı yok.',
      ),
      SettingInfo('support_email', 'Destek e-postası', note: 'Yardım Merkezi’nde görünür. Boşsa gösterilmez.'),
      SettingInfo('support_phone', 'Destek telefonu', note: 'Yardım Merkezi’nde görünür. Boşsa gösterilmez.'),
      SettingInfo(
        'support_hours',
        'Öncelikli destek saatleri',
        note: 'Hangi saatlerde hemen yanıt verebiliyorsan onu yaz (örn. Hafta içi 09:00 – 18:00). Boşsa “Öncelikli destek” kutusu görünmez.',
      ),
    ],
  ),
  (
    'İlanlar',
    AppIcons.listings,
    [
      SettingInfo('auto_approve_max_risk', 'Kendiliğinden onaylanan en yüksek risk puanı', min: -1, max: 100),
      SettingInfo('auto_publish_daily_limit', 'Kendiliğinden yayına giren ilan', show: 'günde #', min: 0),
      SettingInfo('listing_daily_limit', 'Bir üyenin verebileceği ilan', show: 'günde #'),
      SettingInfo('listing_daily_limit_enterprise', 'Kurumsal üyenin verebileceği ilan', show: 'günde #'),
      SettingInfo('listing_publish_daily_limit', 'Yayına gönderilebilecek taslak', show: 'günde #', max: 10000),
      SettingInfo('import_daily_rows', 'Excel dosyasından yüklenebilecek satır', show: 'günde #', max: 100000),
      SettingInfo('listing_lifetime_days', 'İlanın yayında kalma süresi', show: '# gün', max: 365),
      SettingInfo(
        'listing_max_photos',
        'Bir ilandaki en fazla fotoğraf',
        note: 'İlan formu en fazla 6 fotoğraf alır; bunun altına inilemez.',
        min: 6,
        max: 30,
      ),
      SettingInfo('report_auto_hold_count', 'İlanı incelemeye aldıran şikâyet sayısı'),
      SettingInfo(
        'view_events_keep_months',
        'Görüntülenme kayıtlarının saklanması',
        show: '# ay',
        note: 'Kimin hangi ilana baktığı bu süreden sonra silinir. KVKK metni en çok 3 ay dediği için 2 aydan uzun seçilemez.',
        max: 2,
      ),
    ],
  ),
  (
    'Mesaj, teklif ve telefon',
    AppIcons.messages,
    [
      SettingInfo('message_minute_limit', 'Gönderilebilecek mesaj', show: 'dakikada #'),
      SettingInfo('conversation_daily_limit', 'Başlatılabilecek yeni sohbet', show: 'günde #'),
      SettingInfo('offer_hourly_limit', 'Verilebilecek teklif', show: 'saatte #'),
      SettingInfo('offer_lifetime_hours', 'Yanıtlanmayan teklifin geçerliliği', show: '# saat', max: 720),
      SettingInfo('offer_min_ratio_pct', 'En düşük teklif (ilan fiyatının yüzdesi)', show: '%#', max: 100),
      SettingInfo('phone_reveal_hourly_limit', 'Görülebilecek telefon numarası (saatlik)', show: 'saatte #'),
      SettingInfo('phone_reveal_daily_limit', 'Görülebilecek telefon numarası (günlük)', show: 'günde #'),
    ],
  ),
  (
    'Hizmetler ve piyasa',
    AppIcons.vet,
    [
      SettingInfo(
        'vet_default_slots',
        'Hazır randevu saatleri',
        note: 'Kendi saatlerini ayarlamamış hekimler için geçerlidir (pazar hariç).',
      ),
      SettingInfo('emergency_daily_limit', 'Açılabilecek acil hekim çağrısı', show: 'günde #', max: 100),
      SettingInfo('emergency_max_vets', 'Bir acil çağrının gittiği en fazla hekim', max: 100),
      SettingInfo(
        'road_factor_pct',
        'Yol uzunluğu payı',
        show: '%#',
        note: 'Kuş uçuşu uzaklık bu yüzdeyle çarpılıp yaklaşık yol bulunur.',
        min: 100,
        max: 300,
      ),
      SettingInfo('transport_min_samples', 'Nakliye ücreti göstermek için en az ilan', max: 100),
      SettingInfo('market_min_samples', 'Ortalama fiyat göstermek için en az ilan', max: 100),
    ],
  ),
  (
    'Sürü defteri',
    AppIcons.herd,
    [
      SettingInfo('herd_max_animals', 'Bir üyenin en fazla hayvanı', max: 50000),
      SettingInfo(
        'herd_reminder_days',
        'Hatırlatma kaç gün önce gitsin',
        show: '# gün',
        note: 'İşin yapılacağı gün ayrıca hatırlatılır.',
        min: 0,
        max: 30,
      ),
      SettingInfo('herd_write_hourly_limit', 'Yapılabilecek sürü kaydı', show: 'saatte #', max: 100000),
      SettingInfo('herd_events_daily_limit', 'Sürü geçmişine yazılabilecek satır', show: 'günde #', max: 1000000),
    ],
  ),
  (
    'Güven, dosya ve sistem',
    AppIcons.shield,
    [
      SettingInfo('dispute_daily_limit', 'Açılabilecek uyuşmazlık kaydı', show: 'günde #', max: 100),
      SettingInfo('escrow_inspection_hours', 'Emanette teslimattan sonraki itiraz süresi', show: '# saat', max: 720),
      SettingInfo('org_invite_daily_limit', 'Gönderilebilecek ekip daveti', show: 'günde #'),
      SettingInfo('upload_daily_limit', 'Yüklenebilecek dosya', show: 'günde #', max: 10000),
      SettingInfo('upload_daily_mb', 'Yüklenebilecek toplam boyut', show: 'günde # MB', max: 10000),
      SettingInfo(
        'database_limit_mb',
        'Veritabanı boyutu sınırı',
        show: '# MB',
        note: 'Supabase planının verdiği alan (ücretsiz planda 500 MB). Yalnızca sağlık kutusundaki göstergeyi değiştirir.',
        min: 100,
        max: 1000000,
      ),
    ],
  ),
];

/// `9.00, 10:30` gibi yazımları sunucunun beklediği `09:00,10:30` biçimine çevirir; okunamazsa null.
String? slotList(String text) {
  final slots = <String>{};
  for (final part in text.split(RegExp(r'[,;\s]+'))) {
    if (part.isEmpty) continue;
    final m = RegExp(r'^([01]?\d|2[0-3])[:.]([0-5]\d)$').firstMatch(part);
    if (m == null) return null;
    slots.add('${m[1]!.padLeft(2, '0')}:${m[2]}');
  }
  return slots.isEmpty ? null : (slots.toList()..sort()).join(',');
}

/// Bir bölümün ekranda gösterilen ayarları.
typedef SettingGroup = ({String title, IconData icon, List<(AppSetting, SettingInfo)> rows});

/// Sunucudan gelen ayarları bölümlerine dağıtır. Yukarıda adı olmayan yeni bir ayar da 'Diğer' bölümünde görünür kalır.
List<SettingGroup> groupSettings(List<AppSetting> settings) {
  final byKey = {for (final s in settings) s.key: s};
  return [
    for (final (title, icon, items) in settingGroups)
      (
        title: title,
        icon: icon,
        rows: [
          for (final info in items)
            if (byKey.remove(info.key) case final s?) (s, info),
        ],
      ),
    (
      title: 'Diğer',
      icon: AppIcons.gear,
      rows: [
        for (final s in byKey.values) (s, SettingInfo(s.key, s.description ?? s.key, min: -1000000, max: 1000000)),
      ],
    ),
  ].where((g) => g.rows.isNotEmpty).toList();
}

/// Ayarın ekrandaki adı; bilinmiyorsa null.
String? settingLabel(String? key) => settingGroups.expand((g) => g.$3).where((s) => s.key == key).firstOrNull?.label;
