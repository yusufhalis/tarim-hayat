import 'package:flutter/widgets.dart';

/// [ThSpace] ölçeğine oturan sabit boşluklar (`const SizedBox`).
///
/// `h` dikey (yükseklik), `w` yatay (genişlik) boşluktur:
/// ```dart
/// Column(children: [title, ThGap.h8, subtitle]);
/// Row(children: [icon, ThGap.w12, label]);
/// ```
abstract final class ThGap {
  static const SizedBox h2 = SizedBox(height: 2);
  static const SizedBox h4 = SizedBox(height: 4);
  static const SizedBox h6 = SizedBox(height: 6);
  static const SizedBox h8 = SizedBox(height: 8);
  static const SizedBox h12 = SizedBox(height: 12);
  static const SizedBox h16 = SizedBox(height: 16);
  static const SizedBox h20 = SizedBox(height: 20);
  static const SizedBox h24 = SizedBox(height: 24);
  static const SizedBox h32 = SizedBox(height: 32);
  static const SizedBox h40 = SizedBox(height: 40);
  static const SizedBox h48 = SizedBox(height: 48);
  static const SizedBox h64 = SizedBox(height: 64);
  static const SizedBox h80 = SizedBox(height: 80);
  static const SizedBox h96 = SizedBox(height: 96);

  static const SizedBox w2 = SizedBox(width: 2);
  static const SizedBox w4 = SizedBox(width: 4);
  static const SizedBox w6 = SizedBox(width: 6);
  static const SizedBox w8 = SizedBox(width: 8);
  static const SizedBox w12 = SizedBox(width: 12);
  static const SizedBox w16 = SizedBox(width: 16);
  static const SizedBox w20 = SizedBox(width: 20);
  static const SizedBox w24 = SizedBox(width: 24);
  static const SizedBox w32 = SizedBox(width: 32);
  static const SizedBox w40 = SizedBox(width: 40);
  static const SizedBox w48 = SizedBox(width: 48);
  static const SizedBox w64 = SizedBox(width: 64);

  /// Sliver listelerinde dikey boşluk.
  static Widget sliver(double height) =>
      SliverToBoxAdapter(child: SizedBox(height: height));
}
