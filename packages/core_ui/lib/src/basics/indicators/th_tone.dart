import 'package:core_theme/core_theme.dart';
import 'package:flutter/widgets.dart';

/// Anlamsal renk tonu — rozet, bilgi notu, ilerleme çubuğu ve istatistiklerde ortak.
///
/// ```dart
/// ThBadge('Öne Çıkan', tone: ThTone.gold)
/// ```
enum ThTone {
  /// Marka yeşili (varsayılan vurgu, "İşveren").
  brand,

  /// Hasat altını (öne çıkan, puan, premium).
  gold,

  /// Gök mavisi (bilgi, "Çoban").
  sky,

  /// Kırmızı (acil, hata, silme).
  danger,

  /// Kehribar (uyarı, bekleyen).
  warning,

  /// Yeşil (onaylı, tamamlandı).
  success,

  /// Nötr gri (pasif, taslak).
  neutral;

  /// Normal zemin üzerinde okunabilir ton rengi (metin / ikon).
  Color fg(ThColors c) => switch (this) {
        ThTone.brand => c.brandText,
        ThTone.gold => c.goldText,
        ThTone.sky => c.sky,
        ThTone.danger => c.danger,
        ThTone.warning => c.warning,
        ThTone.success => c.success,
        ThTone.neutral => c.textSecondary,
      };

  /// Yumuşak (tonlu) zemin.
  Color soft(ThColors c) => switch (this) {
        ThTone.brand => c.brandSoft,
        ThTone.gold => c.goldSoft,
        ThTone.sky => c.skySoft,
        ThTone.danger => c.dangerSoft,
        ThTone.warning => c.warningSoft,
        ThTone.success => c.successSoft,
        ThTone.neutral => c.fill,
      };

  /// Yumuşak zeminin ince kenarlığı.
  Color softBorder(ThColors c) => switch (this) {
        ThTone.brand => c.brandSoftBorder,
        ThTone.neutral => c.border,
        _ => fg(c).withValues(alpha: c.isDark ? 0.26 : 0.20),
      };

  /// Dolu zemin.
  Color solid(ThColors c) => switch (this) {
        ThTone.brand => c.brand,
        ThTone.gold => c.gold,
        ThTone.sky => c.sky,
        ThTone.danger => c.danger,
        ThTone.warning => c.warning,
        ThTone.success => c.success,
        ThTone.neutral => c.isDark ? c.borderStrong : c.textSecondary,
      };

  /// [solid] zemin üzerindeki metin / ikon.
  Color onSolid(ThColors c) => switch (this) {
        ThTone.gold => c.onGold,
        ThTone.neutral => c.isDark ? c.textStrong : c.surface,
        _ => c.onBrand,
      };
}
