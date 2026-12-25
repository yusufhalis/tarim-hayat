import 'dart:ui';

/// Ham renk paleti — "Orman & Obsidyen".
///
/// Mobil uygulamadaki `AppColors` değerleriyle birebir uyumludur
/// (ör. [forest600] = mobil aydınlık `primary`, [obsidian900] = mobil karanlık
/// `background`). Bileşenlerde bu sabitleri doğrudan kullanmayın;
/// temaya duyarlı anlamsal renkler için `context.c` (ThColors) kullanın.
abstract final class ThPalette {
  // ── Orman yeşilleri (marka) ────────────────────────────────────────────
  static const forest950 = Color(0xFF041009);
  static const forest900 = Color(0xFF07190F);
  static const forest800 = Color(0xFF0B2416);
  static const forest700 = Color(0xFF0E4529);
  static const forest600 = Color(0xFF145E38); // ana marka (aydınlık)
  static const forest500 = Color(0xFF1B7A49);
  static const forest400 = Color(0xFF2F9461);

  // ── Zümrüt / nane (karanlık modda marka) ───────────────────────────────
  static const emerald600 = Color(0xFF1B8F52);
  static const emerald500 = Color(0xFF22A861); // mobil karanlık primary
  static const emerald400 = Color(0xFF2BC47A);
  static const emerald300 = Color(0xFF4ADE80); // mobil karanlık vurgu
  static const mint300 = Color(0xFF34D399); // logo zümrüdü
  static const mint200 = Color(0xFF86EFAC);
  static const mint100 = Color(0xFFCFE9D9);
  static const mint50 = Color(0xFFE9F4EE); // mobil primarySoft

  // ── Hasat altını (vurgu) ───────────────────────────────────────────────
  static const gold800 = Color(0xFF7A4F0A);
  static const gold700 = Color(0xFF96630F);
  static const gold600 = Color(0xFFB47A14);
  static const gold500 = Color(0xFFE2A32B);
  static const gold400 = Color(0xFFF5B942);
  static const gold300 = Color(0xFFF9CF73);
  static const gold100 = Color(0xFFFCF1D8);
  static const gold950 = Color(0xFF2E230B);

  // ── Obsidyen nötrler (yeşil alt tonlu koyu) ────────────────────────────
  static const obsidian950 = Color(0xFF060A08);
  static const obsidian900 = Color(0xFF0C120E); // mobil karanlık background
  static const obsidian850 = Color(0xFF101812);
  static const obsidian800 = Color(0xFF141E18); // mobil karanlık surface
  static const obsidian750 = Color(0xFF18251D);
  static const obsidian700 = Color(0xFF1C2A22); // mobil karanlık inputFill
  static const obsidian600 = Color(0xFF25372C); // mobil karanlık border
  static const obsidian500 = Color(0xFF33493B);
  static const obsidian400 = Color(0xFF4B6052);
  static const sage400 = Color(0xFF6F8277);
  static const sage300 = Color(0xFF93A69A); // mobil karanlık textSecondary
  static const sage200 = Color(0xFFC3D0C8);
  static const sage100 = Color(0xFFEEF4F0); // mobil karanlık textPrimary

  // ── Kâğıt nötrler (aydınlık) ───────────────────────────────────────────
  static const white = Color(0xFFFFFFFF);
  static const paper = Color(0xFFF6F7F5); // mobil aydınlık background
  static const paperAlt = Color(0xFFEEF2EE);
  static const mist200 = Color(0xFFEFF2EF); // mobil aydınlık inputFill
  static const mist300 = Color(0xFFE2E7E3); // mobil aydınlık border
  static const mist400 = Color(0xFFCBD5CE);
  static const ink400 = Color(0xFF87948C);
  static const ink500 = Color(0xFF637068); // mobil aydınlık textSecondary
  static const ink800 = Color(0xFF1A241E); // mobil aydınlık textPrimary
  static const ink900 = Color(0xFF0F1A14);

  // ── Durum renkleri ─────────────────────────────────────────────────────
  static const red600 = Color(0xFFDC2626);
  static const red400 = Color(0xFFF87171);
  static const red50 = Color(0xFFFDECEC);
  static const red950 = Color(0xFF3A1616);
  static const amber600 = Color(0xFFD97706);
  static const amber400 = Color(0xFFF59E0B);
  static const amber50 = Color(0xFFFDF1DF);
  static const amber950 = Color(0xFF35260B);
  static const sky700 = Color(0xFF1D6FB8);
  static const sky400 = Color(0xFF60A5FA);
  static const sky50 = Color(0xFFE6F0FA);
  static const sky950 = Color(0xFF13243A);
  static const heart = Color(0xFFE5484D);
}
