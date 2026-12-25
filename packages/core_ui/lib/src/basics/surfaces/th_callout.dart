import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../_internal/pressable.dart';
import '../indicators/th_tone.dart';

/// Satır içi bilgi notu: ikon, başlık, metin ve isteğe bağlı eylem.
///
/// Ton → anlam: `sky` bilgi, `success` başarı, `warning` uyarı, `danger` hata,
/// `brand` öneri, `gold` premium ipucu.
///
/// ```dart
/// ThCallout(
///   tone: ThTone.warning,
///   title: 'Aşı zamanı yaklaşıyor',
///   message: 'Şap aşısı için 3 gün kaldı.',
///   action: ThLink('Takvime Ekle', onTap: addToCalendar),
/// )
/// ```
class ThCallout extends StatelessWidget {
  const ThCallout({
    super.key,
    this.title,
    this.message,
    this.tone = ThTone.sky,
    this.icon,
    this.action,
    this.onClose,
    this.dense = false,
  }) : assert(title != null || message != null);

  /// Bilgi notu (mavi).
  const ThCallout.info({
    super.key,
    this.title,
    this.message,
    this.icon,
    this.action,
    this.onClose,
    this.dense = false,
  })  : tone = ThTone.sky,
        assert(title != null || message != null);

  /// Başarı notu (yeşil).
  const ThCallout.success({
    super.key,
    this.title,
    this.message,
    this.icon,
    this.action,
    this.onClose,
    this.dense = false,
  })  : tone = ThTone.success,
        assert(title != null || message != null);

  /// Uyarı notu (kehribar).
  const ThCallout.warning({
    super.key,
    this.title,
    this.message,
    this.icon,
    this.action,
    this.onClose,
    this.dense = false,
  })  : tone = ThTone.warning,
        assert(title != null || message != null);

  /// Hata / tehlike notu (kırmızı).
  const ThCallout.danger({
    super.key,
    this.title,
    this.message,
    this.icon,
    this.action,
    this.onClose,
    this.dense = false,
  })  : tone = ThTone.danger,
        assert(title != null || message != null);

  final String? title;
  final String? message;
  final ThTone tone;

  /// Verilmezse tona uygun varsayılan ikon kullanılır.
  final IconData? icon;

  /// Metnin altındaki eylem (genellikle `ThLink` ya da küçük `ThButton`).
  final Widget? action;

  /// Verilirse sağ üstte kapatma düğmesi gösterilir.
  final VoidCallback? onClose;

  /// Daha sıkı iç boşluk (form içi notlar).
  final bool dense;

  IconData get _defaultIcon => switch (tone) {
        ThTone.sky || ThTone.neutral => PhosphorIconsFill.info,
        ThTone.success => PhosphorIconsFill.checkCircle,
        ThTone.warning => PhosphorIconsFill.warning,
        ThTone.danger => PhosphorIconsFill.warningCircle,
        ThTone.brand => PhosphorIconsFill.lightbulb,
        ThTone.gold => PhosphorIconsFill.crownSimple,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final fg = tone.fg(c);
    return Semantics(
      container: true,
      liveRegion: tone == ThTone.danger,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          dense ? ThSpace.x3 : ThSpace.x4,
          dense ? 10 : 14,
          onClose != null ? ThSpace.x2 : (dense ? ThSpace.x3 : ThSpace.x4),
          dense ? 10 : 14,
        ),
        decoration: BoxDecoration(
          color: tone.soft(c),
          borderRadius: ThRadius.brMd,
          border: Border.all(color: tone.softBorder(c)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon ?? _defaultIcon, size: 20, color: fg),
            ),
            const SizedBox(width: ThSpace.x3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (title != null)
                    Text(
                      title!,
                      style: tt.label.copyWith(
                        color: c.textStrong,
                        height: 1.5,
                      ),
                    ),
                  if (message != null)
                    Padding(
                      padding: EdgeInsets.only(top: title != null ? 2 : 0),
                      child: Text(
                        message!,
                        style: tt.bodySm.copyWith(
                          color: title != null ? c.textSecondary : c.text,
                        ),
                      ),
                    ),
                  if (action != null)
                    Padding(
                      padding: const EdgeInsets.only(top: ThSpace.x2),
                      child: action,
                    ),
                ],
              ),
            ),
            if (onClose != null) ...[
              const SizedBox(width: ThSpace.x1),
              Tooltip(
                message: 'Kapat',
                child: ThPressable(
                  onTap: onClose,
                  semanticLabel: 'Kapat',
                  builder: (context, s) => AnimatedContainer(
                    duration: ThMotion.fast,
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: s.hovered || s.pressed
                          ? fg.withValues(alpha: 0.12)
                          : Colors.transparent,
                      borderRadius: ThRadius.brXs,
                      boxShadow: s.focused ? thFocusRing(c) : null,
                    ),
                    child: Icon(
                      PhosphorIconsRegular.x,
                      size: 16,
                      color: c.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
