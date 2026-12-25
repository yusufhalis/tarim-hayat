import 'package:flutter/material.dart';

import '../tokens/th_colors.dart';
import '../tokens/th_metrics.dart';
import '../tokens/th_type.dart';

/// Ekran genişliği sınıfı (ürün dokümanındaki kırılımlar).
enum ThScreen {
  /// < 600 px — mobil web (alt navigasyon).
  mobile,

  /// 600–1199 px — tablet (dar kenar çubuğu).
  tablet,

  /// ≥ 1200 px — masaüstü (tam kenar çubuğu, çok sütun).
  desktop;

  static ThScreen of(double width) {
    if (width < ThBreakpoints.tablet) return ThScreen.mobile;
    if (width < ThBreakpoints.desktop) return ThScreen.tablet;
    return ThScreen.desktop;
  }
}

/// Tema token'larına kısa erişim.
///
/// ```dart
/// Container(color: context.c.surface, child: Text('Merhaba', style: context.tt.title));
/// final columns = context.responsive(mobile: 1, tablet: 2, desktop: 4);
/// ```
extension ThContext on BuildContext {
  /// Anlamsal renkler.
  ThColors get c => Theme.of(this).extension<ThColors>() ?? ThColors.light;

  /// Tipografi ölçeği.
  ThType get tt =>
      Theme.of(this).extension<ThType>() ?? ThType.fromColors(ThColors.light);

  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  double get screenWidth => MediaQuery.sizeOf(this).width;
  double get screenHeight => MediaQuery.sizeOf(this).height;

  ThScreen get screen => ThScreen.of(MediaQuery.sizeOf(this).width);
  bool get isMobile => screen == ThScreen.mobile;
  bool get isTablet => screen == ThScreen.tablet;
  bool get isDesktop => screen == ThScreen.desktop;
  bool get isWide => MediaQuery.sizeOf(this).width >= ThBreakpoints.wide;

  /// Ekran sınıfına göre değer seçer. [tablet] verilmezse [mobile],
  /// [desktop] verilmezse [tablet] (o da yoksa [mobile]) kullanılır.
  T responsive<T>({required T mobile, T? tablet, T? desktop}) {
    return switch (screen) {
      ThScreen.mobile => mobile,
      ThScreen.tablet => tablet ?? mobile,
      ThScreen.desktop => desktop ?? tablet ?? mobile,
    };
  }

  /// Sayfa kenar boşluğu: mobil 16, tablet 24, masaüstü 32.
  double get gutter =>
      responsive(mobile: ThSpace.x4, tablet: ThSpace.x6, desktop: ThSpace.x8);
}
