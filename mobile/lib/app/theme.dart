import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Ortak temanın telefon hâli: ortalı başlık, daha yüksek düğme ve alanlar, büyük köşeli alt sayfalar.
ThemeData phoneTheme(ThemeData base) {
  final c = base.extension<ThColors>()!;
  final t = base.extension<ThType>()!;
  final label = t.label.copyWith(fontSize: 15.5, fontWeight: FontWeight.w700);
  const shape = WidgetStatePropertyAll<OutlinedBorder>(RoundedRectangleBorder(borderRadius: ThRadius.brMd));
  ButtonStyle big(ButtonStyle? style) => (style ?? const ButtonStyle()).copyWith(
    minimumSize: const WidgetStatePropertyAll(Size(56, 50)),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
    textStyle: WidgetStatePropertyAll(label),
    shape: shape,
  );
  OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: ThRadius.brMd,
    borderSide: BorderSide(color: color, width: width),
  );

  return base.copyWith(
    materialTapTargetSize: MaterialTapTargetSize.padded,
    appBarTheme: base.appBarTheme.copyWith(
      centerTitle: true,
      toolbarHeight: 56,
      titleTextStyle: t.title.copyWith(color: c.textStrong),
      iconTheme: IconThemeData(color: c.textStrong, size: 23),
      actionsIconTheme: IconThemeData(color: c.brandText, size: 23),
      shape: Border(bottom: BorderSide(color: c.borderSoft)),
      systemOverlayStyle: systemBars(dark: c.isDark),
    ),
    filledButtonTheme: FilledButtonThemeData(style: big(base.filledButtonTheme.style)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: big(base.outlinedButtonTheme.style)),
    textButtonTheme: TextButtonThemeData(
      style: base.textButtonTheme.style?.copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)),
      ),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      fillColor: c.isDark ? c.fill : c.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: border(c.border),
      enabledBorder: border(c.border),
      disabledBorder: border(c.borderSoft),
      focusedBorder: border(c.brandText, 1.6),
      errorBorder: border(c.danger),
      focusedErrorBorder: border(c.danger, 1.6),
      errorMaxLines: 3,
    ),
    bottomSheetTheme: base.bottomSheetTheme.copyWith(
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      // Tutamağı AppSheet çizer; hazır olanı başlığın üstünde fazla boşluk bırakır.
      showDragHandle: false,
    ),
    sliderTheme: base.sliderTheme.copyWith(
      activeTickMarkColor: Colors.transparent,
      inactiveTickMarkColor: Colors.transparent,
    ),
    popupMenuTheme: base.popupMenuTheme.copyWith(menuPadding: const EdgeInsets.symmetric(vertical: 6)),
  );
}

/// Saat ve pil simgelerinin rengi; [dark] zemin koyuysa simgeler açık çizilir.
SystemUiOverlayStyle systemBars({required bool dark}) => SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
  statusBarBrightness: dark ? Brightness.dark : Brightness.light,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarDividerColor: Colors.transparent,
  systemNavigationBarContrastEnforced: false,
);

/// Fotoğraf üstündeki sayfalar için: üst simgeler her iki temada açık renktir,
/// alttaki gezinme çizgisi sayfanın temasına uyar.
SystemUiOverlayStyle barsOverPhoto(BuildContext context) =>
    systemBars(dark: true)
        .copyWith(systemNavigationBarIconBrightness: context.isDark ? Brightness.light : Brightness.dark);
