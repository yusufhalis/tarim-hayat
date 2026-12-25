import 'package:flutter/widgets.dart';

/// 4 pt ızgarasına oturan boşluk ölçeği.
abstract final class ThSpace {
  static const double x1 = 4;
  static const double x2 = 8;
  static const double x3 = 12;
  static const double x4 = 16;
  static const double x5 = 20;
  static const double x6 = 24;
  static const double x8 = 32;
  static const double x10 = 40;
  static const double x12 = 48;
  static const double x16 = 64;
  static const double x20 = 80;
  static const double x24 = 96;
  static const double x32 = 128;
}

/// Köşe yarıçapları. Kartlar mobil uygulamadaki gibi 14 px.
abstract final class ThRadius {
  static const double xs = 6;
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 18;
  static const double xl = 24;
  static const double xxl = 32;
  static const double pill = 999;

  static const BorderRadius brXs = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius brSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius brMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius brLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius brXl = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius brXxl = BorderRadius.all(Radius.circular(xxl));
  static const BorderRadius brPill = BorderRadius.all(Radius.circular(pill));
}

/// Kırılım noktaları — ürün dokümanındaki tanımla aynı:
/// mobil web < 600, tablet 600–1199, masaüstü ≥ 1200 (geniş ≥ 1536).
abstract final class ThBreakpoints {
  static const double tablet = 600;
  static const double desktop = 1200;
  static const double wide = 1536;

  /// Tanıtım (landing) sayfası içerik genişliği.
  static const double contentMax = 1240;

  /// Uygulama içi sayfaların en fazla içerik genişliği.
  static const double appMax = 1480;

  /// Okuma metni için ideal satır genişliği.
  static const double proseMax = 720;
}

/// Hareket süreleri.
abstract final class ThMotion {
  static const Duration instant = Duration(milliseconds: 90);
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration base = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 360);
  static const Duration reveal = Duration(milliseconds: 620);
  static const Duration ambient = Duration(seconds: 14);

  /// Arayüz geçişleri için varsayılan eğri.
  static const Curve standard = Curves.easeOutCubic;

  /// Büyük, dikkat çeken girişler için (Material "emphasized decelerate").
  static const Curve emphasized = Cubic(0.05, 0.7, 0.1, 1.0);

  /// Hafif yaylanma hissi.
  static const Curve spring = Cubic(0.34, 1.36, 0.64, 1.0);
}

/// Sabit katman ölçüleri.
abstract final class ThLayout {
  static const double topBarHeight = 68;
  static const double sidebarWidth = 264;
  static const double sidebarCollapsedWidth = 76;
  static const double bottomNavHeight = 64;
  static const double filterPanelWidth = 300;
}
