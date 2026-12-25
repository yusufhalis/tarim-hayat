import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../_internal/th_form_tap.dart';
import 'th_segmented.dart';

/// Çip boyutu.
enum ThChipSize { sm, md }

/// Tekli seçim çipi: seçiliyken marka renginde dolu hap olur.
///
/// `ThChoiceChip(label: 'Büyükbaş', selected: true, onSelected: (v) {})`
class ThChoiceChip extends StatelessWidget {
  const ThChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    this.onSelected,
    this.icon,
    this.count,
    this.size = ThChipSize.md,
    this.enabled = true,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final IconData? icon;
  final int? count;
  final ThChipSize size;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return _ChipBody(
      label: label,
      selected: selected,
      filled: true,
      icon: icon,
      count: count,
      size: size,
      enabled: enabled,
      onTap: onSelected == null ? null : () => onSelected!(!selected),
    );
  }
}

/// Çoklu seçim / filtre çipi: seçiliyken yumuşak marka zemini ve onay işareti.
///
/// [onRemove] verilirse "etkin filtre" görünümüne geçer (sağda × düğmesi).
///
/// `ThFilterChip(label: 'Aşılı', selected: on, onSelected: (v) => setState(() => on = v))`
class ThFilterChip extends StatelessWidget {
  const ThFilterChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onSelected,
    this.onRemove,
    this.icon,
    this.count,
    this.showCheck = true,
    this.size = ThChipSize.md,
    this.enabled = true,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;

  /// Verilirse çip kaldırılabilir olur ve seçili görünür.
  final VoidCallback? onRemove;
  final IconData? icon;
  final int? count;

  /// Seçiliyken ikon yerine onay işareti göster.
  final bool showCheck;
  final ThChipSize size;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final removable = onRemove != null;
    final isSelected = selected || removable;
    return _ChipBody(
      label: label,
      selected: isSelected,
      filled: false,
      icon: isSelected && showCheck && !removable
          ? PhosphorIconsBold.check
          : icon,
      count: count,
      size: size,
      enabled: enabled,
      onRemove: onRemove,
      onTap: onSelected == null ? null : () => onSelected!(!selected),
    );
  }
}

class _ChipBody extends StatelessWidget {
  const _ChipBody({
    required this.label,
    required this.selected,
    required this.filled,
    required this.size,
    required this.enabled,
    this.icon,
    this.count,
    this.onTap,
    this.onRemove,
  });

  final String label;
  final bool selected;
  final bool filled;
  final ThChipSize size;
  final bool enabled;
  final IconData? icon;
  final int? count;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (height, padH, iconSize) = switch (size) {
      ThChipSize.sm => (30.0, 11.0, 14.0),
      ThChipSize.md => (36.0, 14.0, 16.0),
    };
    final style = size == ThChipSize.sm
        ? context.tt.labelSm
        : context.tt.labelSm.copyWith(fontSize: 13.5);

    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: ThFormTap(
        onTap: onTap,
        enabled: enabled,
        selected: selected,
        borderRadius: ThRadius.brPill,
        minSize: context.isMobile ? Size(0, height < 40 ? 40 : height) : null,
        builder: (context, states) {
          final Color bg;
          final Color fg;
          final Color border;
          if (selected && filled) {
            bg = states.pressed
                ? c.brandPressed
                : (states.hovered ? c.brandHover : c.brand);
            fg = c.onBrand;
            border = bg;
          } else if (selected) {
            bg = c.brandSoft;
            fg = c.brandText;
            border = states.hovered ? c.brandText : c.brandSoftBorder;
          } else {
            bg = states.hovered || states.pressed ? c.surfaceHover : c.surface;
            fg = states.hovered ? c.textStrong : c.text;
            border = states.hovered ? c.borderStrong : c.border;
          }
          return AnimatedContainer(
            duration: thMotion(context, ThMotion.fast),
            curve: ThMotion.standard,
            height: height,
            padding: EdgeInsetsDirectional.only(
              start: padH,
              end: onRemove != null ? 4 : padH,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: ThRadius.brPill,
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: iconSize, color: fg),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style.copyWith(
                      color: fg,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  ThCountBadge(
                    count: count!,
                    tone: selected
                        ? (filled
                            ? ThCountBadgeTone.onBrand
                            : ThCountBadgeTone.brand)
                        : ThCountBadgeTone.neutral,
                  ),
                ],
                if (onRemove != null) ...[
                  const SizedBox(width: 4),
                  ThFormTap(
                    onTap: onRemove,
                    enabled: enabled,
                    borderRadius: ThRadius.brPill,
                    ringOffset: 0,
                    semanticLabel: '$label filtresini kaldır',
                    tooltip: 'Kaldır',
                    builder: (context, s) => AnimatedContainer(
                      duration: thMotion(context, ThMotion.fast),
                      width: height - 10,
                      height: height - 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: s.hovered || s.pressed
                            ? fg.withValues(alpha: 0.16)
                            : fg.withValues(alpha: 0),
                      ),
                      child: Icon(PhosphorIconsBold.x, size: 12, color: fg),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// [ThChipGroup] seçeneği.
///
/// `ThChipOption(value: 'simental', label: 'Simental', count: 312)`
@immutable
class ThChipOption<T> {
  const ThChipOption({
    required this.value,
    required this.label,
    this.icon,
    this.count,
    this.enabled = true,
  });

  final T value;
  final String label;
  final IconData? icon;
  final int? count;
  final bool enabled;
}

/// Tekli ya da çoklu seçimli çip grubu; satırlara sarar veya yatay kayar.
///
/// ```dart
/// ThChipGroup<String>(
///   options: const [ThChipOption(value: 'b', label: 'Büyükbaş'), ThChipOption(value: 'k', label: 'Küçükbaş')],
///   selected: selected,
///   multi: true,
///   onChanged: (s) => setState(() => selected = s),
/// )
/// ```
class ThChipGroup<T> extends StatelessWidget {
  const ThChipGroup({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.multi = false,
    this.allowEmpty = true,
    this.scrollable = false,
    this.size = ThChipSize.md,
    this.spacing = ThSpace.x2,
    this.padding = EdgeInsets.zero,
  });

  final List<ThChipOption<T>> options;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onChanged;

  /// true: çoklu seçim ([ThFilterChip]); false: tekli seçim ([ThChoiceChip]).
  final bool multi;

  /// Tekli seçimde seçili çipe tekrar basınca seçimin kalkmasına izin ver.
  final bool allowEmpty;

  /// true: tek satırda yatay kayar; false: alt satıra sarar.
  final bool scrollable;
  final ThChipSize size;
  final double spacing;

  /// Kaydırılabilir düzende kenar boşluğu (sayfa kenarına taşan şeritler için).
  final EdgeInsetsGeometry padding;

  /// Bir çipe basıldığında oluşacak yeni seçim kümesi.
  static Set<T> toggle<T>(
    Set<T> current,
    T value, {
    required bool multi,
    bool allowEmpty = true,
  }) {
    if (multi) {
      final next = {...current};
      if (!next.remove(value)) next.add(value);
      if (next.isEmpty && !allowEmpty) return current;
      return next;
    }
    if (current.contains(value)) return allowEmpty ? <T>{} : current;
    return {value};
  }

  @override
  Widget build(BuildContext context) {
    void tap(T value) => onChanged?.call(
          toggle(selected, value, multi: multi, allowEmpty: allowEmpty),
        );

    final chips = <Widget>[
      for (final option in options)
        multi
            ? ThFilterChip(
                label: option.label,
                icon: option.icon,
                count: option.count,
                size: size,
                enabled: option.enabled && onChanged != null,
                selected: selected.contains(option.value),
                onSelected: (_) => tap(option.value),
              )
            : ThChoiceChip(
                label: option.label,
                icon: option.icon,
                count: option.count,
                size: size,
                enabled: option.enabled && onChanged != null,
                selected: selected.contains(option.value),
                onSelected: (_) => tap(option.value),
              ),
    ];

    if (!scrollable) {
      return Wrap(spacing: spacing, runSpacing: spacing, children: chips);
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (var i = 0; i < chips.length; i++) ...[
            if (i > 0) SizedBox(width: spacing),
            chips[i],
          ],
        ],
      ),
    );
  }
}
