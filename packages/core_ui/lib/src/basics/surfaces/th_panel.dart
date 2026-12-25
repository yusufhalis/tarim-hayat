import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../indicators/th_tone.dart';
import 'th_card.dart';

/// Başlık satırı (ikon, başlık, alt başlık, eylemler) ve gövdesi olan kart.
///
/// ```dart
/// ThPanel(
///   icon: ThIcons.herdHealth,
///   title: 'Sürü Sağlık Özeti',
///   subtitle: 'Son 30 gün',
///   actions: [ThLink('Tümü', onTap: openAll)],
///   child: const HealthSummary(),
/// )
/// ```
class ThPanel extends StatelessWidget {
  const ThPanel({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.iconTone = ThTone.brand,
    this.subtitle,
    this.actions = const <Widget>[],
    this.footer,
    this.padding = const EdgeInsets.all(ThSpace.x5),
    this.divided = true,
    this.variant = ThCardVariant.surface,
  });

  final String title;
  final Widget child;

  /// Başlığın solunda, tonlu kutu içinde ikon.
  final IconData? icon;
  final ThTone iconTone;
  final String? subtitle;

  /// Başlığın sağındaki eylemler (bağlantı, ikon butonu…).
  final List<Widget> actions;

  /// Gövdenin altında, ayırıcı çizgiyle ayrılmış alan.
  final Widget? footer;

  /// GÖVDE iç boşluğu. Tablo / liste için `EdgeInsets.zero` verin.
  final EdgeInsetsGeometry padding;

  /// Başlık ile gövde arasında çizgi.
  final bool divided;
  final ThCardVariant variant;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return ThCard(
      variant: variant,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              ThSpace.x5,
              ThSpace.x4,
              ThSpace.x4,
              divided ? ThSpace.x4 : 0,
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: iconTone.soft(c),
                      borderRadius: ThRadius.brSm,
                      border: Border.all(color: iconTone.softBorder(c)),
                    ),
                    child: Icon(icon, size: 20, color: iconTone.fg(c)),
                  ),
                  const SizedBox(width: ThSpace.x3),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: tt.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (subtitle != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Text(
                            subtitle!,
                            style: tt.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ),
                for (final action in actions) ...[
                  const SizedBox(width: ThSpace.x2),
                  action,
                ],
              ],
            ),
          ),
          if (divided)
            SizedBox(height: 1, child: ColoredBox(color: c.border)),
          Padding(padding: padding, child: child),
          if (footer != null) ...[
            SizedBox(height: 1, child: ColoredBox(color: c.border)),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ThSpace.x5,
                vertical: ThSpace.x3,
              ),
              child: footer,
            ),
          ],
        ],
      ),
    );
  }
}
