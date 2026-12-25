import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../_internal/pressable.dart';
import '../indicators/th_progress.dart';

/// [ThButton] görünüm çeşitleri.
enum ThButtonVariant {
  /// Dolu marka butonu — sayfadaki ana eylem ("Mesaj Gönder", "Devam Et").
  primary,

  /// Marka tonlu yumuşak buton — ikincil vurgu.
  tonal,

  /// Çerçeveli buton — ikincil eylem ("Ara").
  outline,

  /// Zeminsiz buton — üçüncül eylem ("Vazgeç").
  ghost,

  /// Geri alınamaz eylem ("İlanı Sil").
  danger,

  /// Altın — premium / öne çıkarma eylemi ("Öne Çıkar").
  gold,

  /// `bgDeep` ya da fotoğraf üzerinde açık renkli dolu buton.
  inverse,

  /// `bgDeep` ya da fotoğraf üzerinde yarı saydam (cam) ikincil buton.
  glass,
}

/// [ThButton] yükseklikleri: sm 36, md 46, lg 54 px.
enum ThButtonSize {
  sm(36, 14, 10, 16),
  md(46, 20, 12, 18),
  lg(54, 26, 14, 20);

  const ThButtonSize(this.height, this.paddingX, this.radius, this.iconSize);

  final double height;
  final double paddingX;
  final double radius;
  final double iconSize;
}

/// Tasarım sisteminin butonu.
///
/// `md` + `primary` hâli, temalı Material `FilledButton` ile aynı ölçülerdedir
/// (yükseklik 46, köşe 12, `context.tt.label`).
///
/// - [onPressed] `null` ise devre dışı görünür.
/// - [loading] iken tıklanamaz; ikon yerine (ikon yoksa metnin yerine)
///   dönen gösterge çizilir ve genişlik DEĞİŞMEZ.
///
/// ```dart
/// ThButton(label: 'Mesaj Gönder', icon: ThIcons.messages, onPressed: send)
/// ThButton(label: 'Ara', variant: ThButtonVariant.outline, onPressed: call)
/// ```
class ThButton extends StatelessWidget {
  const ThButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.variant = ThButtonVariant.primary,
    this.size = ThButtonSize.md,
    this.loading = false,
    this.expand = false,
    this.pill = false,
    this.tooltip,
    this.autofocus = false,
    this.focusNode,
  });

  final String label;

  /// `null` ise buton devre dışıdır.
  final VoidCallback? onPressed;

  /// Metnin solundaki ikon.
  final IconData? icon;

  /// Metnin sağındaki ikon (ok, dış bağlantı…).
  final IconData? trailingIcon;
  final ThButtonVariant variant;
  final ThButtonSize size;

  /// İşlem sürüyor: tıklama kapalı, dönen gösterge görünür.
  final bool loading;

  /// Ebeveyn genişliğini doldurur.
  final bool expand;

  /// Tam yuvarlak (hap) köşeler.
  final bool pill;
  final String? tooltip;
  final bool autofocus;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null && !loading;
    Widget button = ThPressable(
      onTap: loading ? null : onPressed,
      autofocus: autofocus,
      focusNode: focusNode,
      semanticLabel: loading ? '$label, yükleniyor' : null,
      builder: (context, s) => _build(context, s, disabled),
    );
    if (tooltip != null) button = Tooltip(message: tooltip, child: button);
    return button;
  }

  Widget _build(BuildContext context, ThPressState s, bool disabled) {
    final c = context.c;
    final tt = context.tt;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final style = _resolve(c, s, disabled);
    final radius =
        BorderRadius.circular(pill ? ThRadius.pill : size.radius);

    final textStyle = switch (size) {
      ThButtonSize.sm => tt.labelSm.copyWith(fontSize: 13),
      ThButtonSize.md => tt.label,
      ThButtonSize.lg => tt.label.copyWith(fontSize: 15.5),
    }
        .copyWith(color: style.fg);

    final spinner = ThSpinner(
      size: size.iconSize,
      strokeWidth: 2,
      color: style.fg,
    );
    final gap = size == ThButtonSize.sm ? 6.0 : 8.0;

    Widget row = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          SizedBox.square(
            dimension: size.iconSize,
            child: loading
                ? spinner
                : Icon(icon, size: size.iconSize, color: style.fg),
          ),
          SizedBox(width: gap),
        ],
        Flexible(
          child: Text(
            label,
            style: textStyle,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (trailingIcon != null) ...[
          SizedBox(width: gap),
          Icon(trailingIcon, size: size.iconSize, color: style.fg),
        ],
      ],
    );
    if (loading && icon == null) {
      row = Stack(
        alignment: Alignment.center,
        children: [
          Opacity(opacity: 0, child: row),
          spinner,
        ],
      );
    }

    final shadows = <BoxShadow>[
      ...style.shadows,
      if (s.focused) ...thFocusRing(c),
    ];

    Widget body = AnimatedContainer(
      duration: reduceMotion ? Duration.zero : ThMotion.fast,
      curve: ThMotion.standard,
      height: size.height,
      width: expand ? double.infinity : null,
      constraints: BoxConstraints(minWidth: size.height + 2),
      padding: EdgeInsets.symmetric(horizontal: size.paddingX),
      alignment: expand ? Alignment.center : null,
      decoration: BoxDecoration(
        color: style.gradient == null ? style.bg : null,
        gradient: style.gradient,
        borderRadius: radius,
        border: Border.all(
          color: style.border ?? Colors.transparent,
          width: 1.2,
        ),
        boxShadow: shadows,
      ),
      child: expand ? row : Center(widthFactor: 1, child: row),
    );

    // Mobilde küçük butonun dokunma alanını 40 px'e tamamla.
    if (size == ThButtonSize.sm && context.isMobile) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: body,
      );
    }
    return body;
  }

  _ButtonStyle _resolve(ThColors c, ThPressState s, bool disabled) {
    final onDeepVariant =
        variant == ThButtonVariant.inverse || variant == ThButtonVariant.glass;
    if (disabled) {
      if (onDeepVariant) {
        return _ButtonStyle(
          bg: Colors.white.withValues(alpha: 0.10),
          fg: Colors.white.withValues(alpha: 0.45),
        );
      }
      return switch (variant) {
        ThButtonVariant.outline =>
          _ButtonStyle(bg: Colors.transparent, fg: c.textMuted, border: c.border),
        ThButtonVariant.ghost =>
          _ButtonStyle(bg: Colors.transparent, fg: c.textMuted),
        _ => _ButtonStyle(bg: c.fill, fg: c.textMuted),
      };
    }

    final hover = s.hovered;
    final press = s.pressed;
    switch (variant) {
      case ThButtonVariant.primary:
        // Çok hafif degrade: marka renginin yarım ton üstü → yarım ton altı.
        final top = Color.lerp(c.brandGradient.first, c.brand, 0.55)!;
        final bottom = Color.lerp(c.brandGradient.last, c.brand, 0.55)!;
        final List<Color> colors;
        if (press) {
          colors = [c.brandPressed, c.brandPressed];
        } else if (hover) {
          colors = [
            Color.lerp(top, c.brandHover, 0.7)!,
            Color.lerp(bottom, c.brandHover, 0.7)!,
          ];
        } else {
          colors = [top, bottom];
        }
        return _ButtonStyle(
          bg: c.brand,
          fg: c.onBrand,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
          ),
          shadows: hover && !press ? c.glow : const [],
        );
      case ThButtonVariant.tonal:
        final bg = press
            ? Color.alphaBlend(c.brandText.withValues(alpha: 0.18), c.brandSoft)
            : hover
                ? Color.alphaBlend(
                    c.brandText.withValues(alpha: 0.10),
                    c.brandSoft,
                  )
                : c.brandSoft;
        return _ButtonStyle(
          bg: bg,
          fg: c.brandText,
          border: hover || press
              ? Color.lerp(c.brandSoftBorder, c.brandText, 0.4)
              : c.brandSoftBorder,
        );
      case ThButtonVariant.outline:
        return _ButtonStyle(
          bg: press
              ? Color.alphaBlend(
                  c.brandText.withValues(alpha: 0.10),
                  c.brandSoft,
                )
              : hover
                  ? c.brandSoft
                  : Colors.transparent,
          fg: c.brandText,
          border: hover || press ? c.brandText : c.brandSoftBorder,
        );
      case ThButtonVariant.ghost:
        return _ButtonStyle(
          bg: press
              ? c.fillHover
              : hover
                  ? c.fill
                  : Colors.transparent,
          fg: c.text,
        );
      case ThButtonVariant.danger:
        final base = c.danger;
        final shade = c.isDark ? Colors.white : Colors.black;
        return _ButtonStyle(
          bg: press
              ? Color.alphaBlend(shade.withValues(alpha: 0.22), base)
              : hover
                  ? Color.alphaBlend(shade.withValues(alpha: 0.12), base)
                  : base,
          fg: c.onBrand,
        );
      case ThButtonVariant.gold:
        return _ButtonStyle(
          bg: press
              ? Color.alphaBlend(Colors.black.withValues(alpha: 0.14), c.gold)
              : hover
                  ? Color.alphaBlend(
                      Colors.white.withValues(alpha: 0.22),
                      c.gold,
                    )
                  : c.gold,
          fg: c.onGold,
          shadows: hover && !press
              ? [
                  BoxShadow(
                    color: c.gold.withValues(alpha: 0.32),
                    blurRadius: 28,
                    spreadRadius: -8,
                    offset: const Offset(0, 10),
                  ),
                ]
              : const [],
        );
      case ThButtonVariant.inverse:
        return _ButtonStyle(
          bg: press
              ? Colors.white.withValues(alpha: 0.80)
              : hover
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.94),
          fg: c.bgDeep,
          shadows: hover && !press
              ? [
                  BoxShadow(
                    color: Colors.white.withValues(alpha: 0.22),
                    blurRadius: 26,
                    spreadRadius: -6,
                    offset: const Offset(0, 8),
                  ),
                ]
              : const [],
        );
      case ThButtonVariant.glass:
        return _ButtonStyle(
          bg: Colors.white
              .withValues(alpha: press ? 0.26 : (hover ? 0.20 : 0.12)),
          fg: Colors.white,
          border: Colors.white.withValues(alpha: hover ? 0.48 : 0.26),
        );
    }
  }
}

class _ButtonStyle {
  const _ButtonStyle({
    required this.bg,
    required this.fg,
    this.border,
    this.gradient,
    this.shadows = const [],
  });

  final Color bg;
  final Color fg;
  final Color? border;
  final Gradient? gradient;
  final List<BoxShadow> shadows;
}
