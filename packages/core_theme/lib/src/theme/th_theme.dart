import 'package:flutter/material.dart';

import '../tokens/th_colors.dart';
import '../tokens/th_metrics.dart';
import '../tokens/th_palette.dart';
import '../tokens/th_type.dart';

/// TarımHayat temaları.
///
/// ```dart
/// MaterialApp.router(
///   theme: ThTheme.light(),
///   darkTheme: ThTheme.dark(),
///   themeMode: mode,
/// );
/// ```
abstract final class ThTheme {
  static ThemeData light() => _build(ThColors.light);
  static ThemeData dark() => _build(ThColors.dark);

  static ThemeData _build(ThColors c) {
    final t = ThType.fromColors(c);
    final isDark = c.isDark;

    final scheme = ColorScheme.fromSeed(
      seedColor: ThPalette.forest600,
      brightness: c.brightness,
    ).copyWith(
      primary: c.brand,
      onPrimary: c.onBrand,
      primaryContainer: c.brandSoft,
      onPrimaryContainer: c.brandText,
      secondary: c.gold,
      onSecondary: c.onGold,
      secondaryContainer: c.goldSoft,
      onSecondaryContainer: c.goldText,
      tertiary: c.sky,
      onTertiary: isDark ? ThPalette.forest950 : ThPalette.white,
      tertiaryContainer: c.skySoft,
      onTertiaryContainer: c.sky,
      error: c.danger,
      onError: isDark ? ThPalette.forest950 : ThPalette.white,
      errorContainer: c.dangerSoft,
      onErrorContainer: c.danger,
      surface: c.surface,
      onSurface: c.text,
      onSurfaceVariant: c.textSecondary,
      surfaceContainerLowest: c.bg,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surfaceRaised,
      surfaceContainerHigh: c.surfaceRaised,
      surfaceContainerHighest: c.fill,
      surfaceTint: Colors.transparent,
      outline: c.borderStrong,
      outlineVariant: c.border,
      shadow: Colors.black,
      scrim: c.scrim,
      inverseSurface: isDark ? ThPalette.sage100 : ThPalette.forest900,
      onInverseSurface: isDark ? ThPalette.ink900 : ThPalette.sage100,
      inversePrimary: isDark ? ThPalette.forest600 : ThPalette.emerald300,
    );

    final hover = c.brandText.withValues(alpha: isDark ? 0.08 : 0.06);
    final pressed = c.brandText.withValues(alpha: isDark ? 0.14 : 0.10);

    OutlineInputBorder inputBorder(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 14);
    const buttonMinSize = Size(48, 46);

    return ThemeData(
      useMaterial3: true,
      brightness: c.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.bg,
      canvasColor: c.bg,
      fontFamily: kThFontFamily,
      package: kThFontPackage,
      textTheme: t.toTextTheme(),
      primaryTextTheme: t.toTextTheme(),
      extensions: <ThemeExtension<dynamic>>[c, t],
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      splashFactory: InkRipple.splashFactory,
      hoverColor: hover,
      highlightColor: pressed,
      splashColor: pressed,
      focusColor: c.focusRing.withValues(alpha: 0.18),
      dividerColor: c.border,
      disabledColor: c.textMuted,
      iconTheme: IconThemeData(color: c.textSecondary, size: 20),
      primaryIconTheme: IconThemeData(color: c.brandText, size: 20),
      // ── Uygulama çubuğu ────────────────────────────────────────────────
      appBarTheme: AppBarTheme(
        backgroundColor: c.surface,
        foregroundColor: c.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: t.title,
        iconTheme: IconThemeData(color: c.text, size: 22),
      ),
      // ── Butonlar ───────────────────────────────────────────────────────
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(buttonMinSize),
          padding: const WidgetStatePropertyAll(buttonPadding),
          shape: WidgetStatePropertyAll(buttonShape),
          textStyle: WidgetStatePropertyAll(t.label),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return c.fill;
            if (s.contains(WidgetState.pressed)) return c.brandPressed;
            if (s.contains(WidgetState.hovered)) return c.brandHover;
            return c.brand;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return c.textMuted;
            return c.onBrand;
          }),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(buttonMinSize),
          padding: const WidgetStatePropertyAll(buttonPadding),
          shape: WidgetStatePropertyAll(buttonShape),
          textStyle: WidgetStatePropertyAll(t.label),
          elevation: const WidgetStatePropertyAll(0),
          shadowColor: const WidgetStatePropertyAll(Colors.transparent),
          backgroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return c.fill;
            if (s.contains(WidgetState.pressed)) return c.brandPressed;
            if (s.contains(WidgetState.hovered)) return c.brandHover;
            return c.brand;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return c.textMuted;
            return c.onBrand;
          }),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(buttonMinSize),
          padding: const WidgetStatePropertyAll(buttonPadding),
          shape: WidgetStatePropertyAll(buttonShape),
          textStyle: WidgetStatePropertyAll(t.label),
          foregroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return c.textMuted;
            return c.brandText;
          }),
          backgroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.hovered)) return c.brandSoft;
            return Colors.transparent;
          }),
          side: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) {
              return BorderSide(color: c.border);
            }
            if (s.contains(WidgetState.hovered)) {
              return BorderSide(color: c.brandText, width: 1.2);
            }
            return BorderSide(color: c.brandSoftBorder, width: 1.2);
          }),
          overlayColor: WidgetStatePropertyAll(pressed),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(40, 40)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          textStyle: WidgetStatePropertyAll(t.label),
          foregroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return c.textMuted;
            return c.brandText;
          }),
          overlayColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.pressed)) return pressed;
            if (s.contains(WidgetState.hovered)) return hover;
            return Colors.transparent;
          }),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return c.textMuted;
            if (s.contains(WidgetState.selected)) return c.brandText;
            return c.textSecondary;
          }),
          overlayColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.pressed)) return pressed;
            if (s.contains(WidgetState.hovered)) return hover;
            return Colors.transparent;
          }),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ),
      // ── Form ───────────────────────────────────────────────────────────
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: c.fill,
        hoverColor: c.fillHover,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: t.body.copyWith(color: c.textMuted),
        labelStyle: t.bodySm.copyWith(color: c.textSecondary),
        floatingLabelStyle: t.bodySm.copyWith(color: c.brandText),
        helperStyle: t.caption,
        errorStyle: t.caption.copyWith(color: c.danger),
        prefixIconColor: c.textSecondary,
        suffixIconColor: c.textSecondary,
        border: inputBorder(isDark ? c.border : Colors.transparent),
        enabledBorder: inputBorder(isDark ? c.border : Colors.transparent),
        disabledBorder: inputBorder(Colors.transparent),
        focusedBorder: inputBorder(c.brandText, 1.6),
        errorBorder: inputBorder(c.danger),
        focusedErrorBorder: inputBorder(c.danger, 1.6),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.brandText,
        selectionColor: c.brandText.withValues(alpha: 0.26),
        selectionHandleColor: c.brandText,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        side: BorderSide(color: c.borderStrong, width: 1.6),
        fillColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.selected)) return c.brand;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(c.onBrand),
        overlayColor: WidgetStatePropertyAll(hover),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.selected)) return c.brand;
          return c.borderStrong;
        }),
        overlayColor: WidgetStatePropertyAll(hover),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.selected)) return c.onBrand;
          return c.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.selected)) return c.brand;
          return c.fill;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.selected)) return Colors.transparent;
          return c.borderStrong;
        }),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: c.brand,
        inactiveTrackColor: c.fill,
        thumbColor: c.brand,
        overlayColor: c.brandGlow,
        trackHeight: 5,
        valueIndicatorColor: c.bgDeep,
        valueIndicatorTextStyle: t.labelSm.copyWith(color: c.onDeep),
      ),
      // ── Yüzeyler ───────────────────────────────────────────────────────
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: ThRadius.brMd,
          side: BorderSide(color: c.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        elevation: 24,
        shadowColor: Colors.black,
        barrierColor: c.scrim,
        titleTextStyle: t.h3,
        contentTextStyle: t.body.copyWith(color: c.textSecondary),
        shape: RoundedRectangleBorder(
          borderRadius: ThRadius.brXl,
          side: BorderSide(color: isDark ? c.border : Colors.transparent),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: c.scrim,
        elevation: 0,
        showDragHandle: true,
        dragHandleColor: c.borderStrong,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        scrimColor: c.scrim,
        elevation: 0,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        elevation: 14,
        shadowColor: Colors.black.withValues(alpha: isDark ? 0.9 : 0.35),
        textStyle: t.body,
        shape: RoundedRectangleBorder(
          borderRadius: ThRadius.brMd,
          side: BorderSide(color: c.border),
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(c.surfaceRaised),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(14),
          shadowColor: WidgetStatePropertyAll(
            Colors.black.withValues(alpha: isDark ? 0.9 : 0.35),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: ThRadius.brMd,
              side: BorderSide(color: c.border),
            ),
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 450),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        textStyle: t.labelSm.copyWith(
          color: isDark ? c.text : ThPalette.sage100,
          fontWeight: FontWeight.w600,
        ),
        decoration: BoxDecoration(
          color: isDark ? ThPalette.obsidian600 : ThPalette.ink900,
          borderRadius: BorderRadius.circular(8),
          border: isDark ? Border.all(color: c.borderStrong) : null,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? ThPalette.obsidian600 : ThPalette.ink900,
        contentTextStyle: t.bodySm.copyWith(
          color: ThPalette.sage100,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: ThPalette.emerald300,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      // ── Seçim / gezinme ────────────────────────────────────────────────
      chipTheme: ChipThemeData(
        backgroundColor: c.fill,
        selectedColor: c.brandSoft,
        disabledColor: c.fill,
        side: BorderSide(color: isDark ? c.border : Colors.transparent),
        labelStyle: t.labelSm.copyWith(color: c.text),
        secondaryLabelStyle: t.labelSm.copyWith(color: c.brandText),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        showCheckmark: false,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: c.brandText,
        unselectedLabelColor: c.textSecondary,
        labelStyle: t.label,
        unselectedLabelStyle: t.label.copyWith(fontWeight: FontWeight.w600),
        indicatorColor: c.brandText,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: c.border,
        overlayColor: WidgetStatePropertyAll(hover),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.textSecondary,
        textColor: c.text,
        titleTextStyle: t.subtitle,
        subtitleTextStyle: t.caption,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        iconColor: c.brandText,
        collapsedIconColor: c.textSecondary,
        textColor: c.text,
        collapsedTextColor: c.text,
        shape: const Border(),
        collapsedShape: const Border(),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.brand,
        linearTrackColor: c.fill,
        circularTrackColor: Colors.transparent,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll(8),
        radius: const Radius.circular(8),
        interactive: true,
        crossAxisMargin: 3,
        mainAxisMargin: 3,
        thumbColor: WidgetStateProperty.resolveWith((s) {
          final strong = s.contains(WidgetState.hovered) ||
              s.contains(WidgetState.dragged);
          return c.textMuted.withValues(alpha: strong ? 0.75 : 0.38);
        }),
        trackColor: const WidgetStatePropertyAll(Colors.transparent),
        trackBorderColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: c.danger,
        textColor: isDark ? ThPalette.forest950 : ThPalette.white,
        textStyle: t.labelSm.copyWith(fontSize: 10.5),
      ),
      dataTableTheme: DataTableThemeData(
        headingTextStyle: t.labelSm.copyWith(color: c.textSecondary),
        dataTextStyle: t.bodySm,
        dividerThickness: 1,
        headingRowColor: WidgetStatePropertyAll(c.bgAlt),
        dataRowColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.selected)) return c.brandSoft;
          if (s.contains(WidgetState.hovered)) return c.surfaceHover;
          return Colors.transparent;
        }),
        horizontalMargin: 16,
        columnSpacing: 24,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: c.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: c.brandSoft,
        headerForegroundColor: c.brandText,
        dividerColor: c.border,
        shape: RoundedRectangleBorder(
          borderRadius: ThRadius.brXl,
          side: BorderSide(color: isDark ? c.border : Colors.transparent),
        ),
      ),
    );
  }
}
