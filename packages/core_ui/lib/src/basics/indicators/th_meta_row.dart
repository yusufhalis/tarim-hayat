import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

/// [ThMetaRow.rich] için tek bir öğe: metin + isteğe bağlı baştaki ikon.
@immutable
class ThMeta {
  const ThMeta(this.text, {this.icon, this.color});

  final String text;
  final IconData? icon;

  /// Bu öğeye özel renk (ör. "Acil" için `context.c.danger`).
  final Color? color;
}

/// Ortalanmış nokta ile birleştirilen meta bilgiler: "2 yaşında • 450 kg".
///
/// Varsayılan tek satırdır ve sığmazsa "…" ile kesilir; [wrap] ile alt satıra iner.
///
/// ```dart
/// const ThMetaRow(['2 yaşında', '450 kg'])
/// const ThMetaRow.rich([ThMeta('Erzurum / Oltu', icon: ThIcons.location), ThMeta('12 km')])
/// ```
class ThMetaRow extends StatelessWidget {
  const ThMetaRow(
    List<String> this._items, {
    super.key,
    this.wrap = false,
    this.style,
    this.color,
    this.textAlign = TextAlign.start,
  }) : _entries = null;

  const ThMetaRow.rich(
    List<ThMeta> this._entries, {
    super.key,
    this.wrap = false,
    this.style,
    this.color,
    this.textAlign = TextAlign.start,
  }) : _items = null;

  final List<String>? _items;
  final List<ThMeta>? _entries;

  /// Sığmayınca alt satıra in (varsayılan: tek satır + "…").
  final bool wrap;

  /// Temel stil (varsayılan `context.tt.bodySm`, ikincil renkte).
  final TextStyle? style;
  final Color? color;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final base = (style ?? context.tt.bodySm)
        .copyWith(color: color ?? c.textSecondary);
    final entries =
        _entries ?? [for (final item in _items!) ThMeta(item)];
    final iconSize = (base.fontSize ?? 13.5) + 2.5;
    final dotColor = (color ?? c.textMuted).withValues(alpha: 0.9);

    final spans = <InlineSpan>[];
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      if (entry.text.isEmpty) continue;
      if (spans.isNotEmpty) {
        spans.add(
          TextSpan(text: '  •  ', style: TextStyle(color: dotColor)),
        );
      }
      if (entry.icon != null) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(right: 5),
              child: Icon(
                entry.icon,
                size: iconSize,
                color: entry.color ?? base.color,
              ),
            ),
          ),
        );
      }
      spans.add(
        TextSpan(
          text: entry.text,
          style: entry.color != null ? TextStyle(color: entry.color) : null,
        ),
      );
    }
    return Text.rich(
      TextSpan(children: spans),
      style: base,
      maxLines: wrap ? null : 1,
      overflow: wrap ? TextOverflow.clip : TextOverflow.ellipsis,
      softWrap: wrap,
      textAlign: textAlign,
    );
  }
}

/// İkon + metin çifti (konum iğnesi + "Erzurum / Oltu").
///
/// ```dart
/// const ThIconText(ThIcons.location, 'Erzurum / Oltu')
/// ```
class ThIconText extends StatelessWidget {
  const ThIconText(
    this.icon,
    this.text, {
    super.key,
    this.style,
    this.color,
    this.iconColor,
    this.iconSize,
    this.gap = 6,
    this.maxLines = 1,
  });

  final IconData icon;
  final String text;

  /// Varsayılan `context.tt.bodySm` (ikincil renkte).
  final TextStyle? style;

  /// Metin ve (ayrıca [iconColor] verilmediyse) ikon rengi.
  final Color? color;
  final Color? iconColor;
  final double? iconSize;
  final double gap;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final base = (style ?? context.tt.bodySm)
        .copyWith(color: color ?? context.c.textSecondary);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: maxLines > 1
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Icon(
          icon,
          size: iconSize ?? (base.fontSize ?? 13.5) + 3,
          color: iconColor ?? base.color,
        ),
        SizedBox(width: gap),
        Flexible(
          child: Text(
            text,
            style: base,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
