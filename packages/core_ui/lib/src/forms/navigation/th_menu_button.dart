import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../_internal/th_form_tap.dart';
import '../overlays/th_popover.dart';

/// Menü girdisi: [ThMenuItem], [ThMenuDivider] ya da [ThMenuHeader].
@immutable
sealed class ThMenuEntry<T> {
  const ThMenuEntry();
}

/// Seçilebilir menü satırı.
///
/// `ThMenuItem(value: 'delete', label: 'İlanı Sil', icon: PhosphorIcons.trash, destructive: true)`
final class ThMenuItem<T> extends ThMenuEntry<T> {
  const ThMenuItem({
    required this.value,
    required this.label,
    this.icon,
    this.hint,
    this.destructive = false,
    this.enabled = true,
    this.selected = false,
  });

  final T value;
  final String label;
  final IconData? icon;

  /// Sağda soluk yardımcı metin (kısayol, sayı).
  final String? hint;

  /// Geri alınamaz işlemler için kırmızı ton.
  final bool destructive;
  final bool enabled;

  /// Sağda onay işareti gösterir (sıralama menüleri).
  final bool selected;
}

/// Menü grupları arasındaki ince çizgi.
final class ThMenuDivider<T> extends ThMenuEntry<T> {
  const ThMenuDivider();
}

/// Menü grubu başlığı (küçük, büyük harfli).
final class ThMenuHeader<T> extends ThMenuEntry<T> {
  const ThMenuHeader(this.label);
  final String label;
}

/// Menü satırlarının listesi; [showThMenu] bunu bir açılır panelde gösterir.
/// Satır içi önizleme için doğrudan da kullanılabilir.
///
/// `ThMenuList<String>(entries: entries, onSelected: (v) {})`
class ThMenuList<T> extends StatelessWidget {
  const ThMenuList({
    super.key,
    required this.entries,
    required this.onSelected,
    this.autofocus = false,
  });

  final List<ThMenuEntry<T>> entries;
  final ValueChanged<T> onSelected;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    var first = true;
    final children = <Widget>[];
    for (final entry in entries) {
      switch (entry) {
        case ThMenuDivider<T>():
          children.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Container(height: 1, color: c.border),
            ),
          );
        case ThMenuHeader<T>(:final label):
          children.add(
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
              child: Text(
                label,
                style: context.tt.overline.copyWith(color: c.textMuted),
              ),
            ),
          );
        case final ThMenuItem<T> item:
          children.add(
            _MenuRow<T>(
              item: item,
              autofocus: autofocus && first && item.enabled,
              onTap: () => onSelected(item.value),
            ),
          );
          if (item.enabled) first = false;
      }
    }
    return FocusTraversalGroup(
      child: Shortcuts(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.arrowDown): NextFocusIntent(),
          SingleActivator(LogicalKeyboardKey.arrowUp): PreviousFocusIntent(),
        },
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }
}

class _MenuRow<T> extends StatelessWidget {
  const _MenuRow({
    required this.item,
    required this.onTap,
    required this.autofocus,
  });

  final ThMenuItem<T> item;
  final VoidCallback onTap;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ThFormTap(
      onTap: onTap,
      enabled: item.enabled,
      autofocus: autofocus,
      borderRadius: ThRadius.brSm,
      ringOffset: -1,
      builder: (context, states) {
        final active = states.hovered || states.pressed || states.focused;
        final Color fg;
        if (!item.enabled) {
          fg = c.textMuted;
        } else if (item.destructive) {
          fg = c.danger;
        } else {
          fg = c.text;
        }
        return AnimatedContainer(
          duration: thMotion(context, ThMotion.instant),
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: ThRadius.brSm,
            color: active
                ? (item.destructive ? c.dangerSoft : c.fill)
                : c.fill.withValues(alpha: 0),
          ),
          child: Row(
            children: [
              if (item.icon != null) ...[
                Icon(
                  item.icon,
                  size: 18,
                  color: item.destructive || !item.enabled
                      ? fg
                      : c.textSecondary,
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.bodySm.copyWith(
                    fontSize: 14,
                    color: fg,
                    fontWeight:
                        item.selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (item.hint != null) ...[
                const SizedBox(width: 12),
                Text(
                  item.hint!,
                  style: context.tt.caption.copyWith(color: c.textMuted),
                ),
              ],
              if (item.selected) ...[
                const SizedBox(width: 10),
                Icon(PhosphorIconsBold.check, size: 15, color: c.brandText),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// [context]'e tutturulmuş bir menü açar ve seçilen değeri döndürür.
///
/// `final action = await showThMenu<String>(context: ctx, entries: entries);`
Future<T?> showThMenu<T>({
  required BuildContext context,
  required List<ThMenuEntry<T>> entries,
  ThPopoverPlacement placement = ThPopoverPlacement.bottomEnd,
  double minWidth = 200,
  double maxWidth = 300,
}) {
  return showThPopover<T>(
    context: context,
    placement: placement,
    minWidth: minWidth,
    maxWidth: maxWidth,
    builder: (ctx) => IntrinsicWidth(
      child: ThMenuList<T>(
        entries: entries,
        autofocus: true,
        onSelected: (value) => Navigator.of(ctx).pop(value),
      ),
    ),
  );
}

/// Tıklanınca çapalı bir menü açan düğme.
///
/// [builder] verilmezse üç noktalı ikon düğmesi çizilir.
///
/// ```dart
/// ThMenuButton<String>(
///   tooltip: 'İlan işlemleri',
///   entries: const [
///     ThMenuItem(value: 'edit', label: 'Düzenle', icon: PhosphorIcons.pencilSimple),
///     ThMenuDivider(),
///     ThMenuItem(value: 'delete', label: 'Sil', icon: PhosphorIcons.trash, destructive: true),
///   ],
///   onSelected: (action) => handle(action),
/// )
/// ```
class ThMenuButton<T> extends StatefulWidget {
  const ThMenuButton({
    super.key,
    required this.entries,
    required this.onSelected,
    this.icon = PhosphorIconsBold.dotsThree,
    this.tooltip = 'Seçenekler',
    this.builder,
    this.placement = ThPopoverPlacement.bottomEnd,
    this.enabled = true,
    this.minWidth = 200,
  });

  final List<ThMenuEntry<T>> entries;
  final ValueChanged<T> onSelected;
  final IconData icon;
  final String tooltip;

  /// Özel tetikleyici; `open` menüyü açar.
  final Widget Function(BuildContext context, VoidCallback open, bool isOpen)?
      builder;
  final ThPopoverPlacement placement;
  final bool enabled;
  final double minWidth;

  @override
  State<ThMenuButton<T>> createState() => _ThMenuButtonState<T>();
}

class _ThMenuButtonState<T> extends State<ThMenuButton<T>> {
  bool _open = false;

  Future<void> _show() async {
    if (_open || !widget.enabled) return;
    setState(() => _open = true);
    final result = await showThMenu<T>(
      context: context,
      entries: widget.entries,
      placement: widget.placement,
      minWidth: widget.minWidth,
    );
    if (!mounted) return;
    setState(() => _open = false);
    if (result != null) widget.onSelected(result);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.builder != null) return widget.builder!(context, _show, _open);
    final c = context.c;
    return ThFormTap(
      onTap: _show,
      enabled: widget.enabled,
      tooltip: widget.tooltip,
      semanticLabel: widget.tooltip,
      borderRadius: ThRadius.brSm,
      builder: (context, states) => AnimatedContainer(
        duration: thMotion(context, ThMotion.fast),
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          borderRadius: ThRadius.brSm,
          color: _open || states.hovered || states.pressed
              ? c.fill
              : c.fill.withValues(alpha: 0),
          border: Border.all(
            color: _open ? c.borderStrong : c.border.withValues(alpha: 0),
          ),
        ),
        child: Icon(
          widget.icon,
          size: 20,
          color: widget.enabled
              ? (_open || states.hovered ? c.text : c.textSecondary)
              : c.textMuted,
        ),
      ),
    );
  }
}
