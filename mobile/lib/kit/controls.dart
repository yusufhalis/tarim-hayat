import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/icons.dart';
import 'sheets.dart';

// ───────────────────────────────────────────────────────────── Alan başlıkları
/// Form alanı başlığı.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7, left: 2),
    child: Text(text, style: context.tt.label.copyWith(color: context.c.text)),
  );
}

/// Başlıklı form alanı. Başlık ekran okuyucuda da alanın adıdır; ipucu yazı girilince
/// kaybolsa da alanın ne olduğu okunur.
class LabeledField extends StatelessWidget {
  const LabeledField(this.label, {super.key, required this.child, this.help});

  final String label;
  final Widget child;

  /// Alanın altındaki kısa açıklama.
  final String? help;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      ExcludeSemantics(child: FieldLabel(label)),
      Semantics(label: label, child: child),
      if (help != null)
        Padding(
          padding: const EdgeInsets.only(top: 6, left: 2),
          child: Text(help!, style: context.tt.caption.copyWith(color: context.c.textMuted)),
        ),
    ],
  );
}

// ───────────────────────────────────────────────────────────── Sekmeler
/// Seçili ögeyi yatay kaydırmada görünür yere getiren ortak parça.
mixin _RevealSelected<T extends StatefulWidget> on State<T> {
  List<GlobalKey> keys = const [];

  int get selectedIndex;
  int get count;

  void syncKeys() {
    if (keys.length != count) keys = [for (var i = 0; i < count; i++) GlobalKey()];
  }

  void reveal(Duration duration) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || selectedIndex < 0 || selectedIndex >= keys.length) return;
    final item = keys[selectedIndex].currentContext;
    if (item == null || Scrollable.maybeOf(item, axis: Axis.horizontal) == null) return;
    final box = item.findRenderObject();
    final position = Scrollable.of(item, axis: Axis.horizontal).position;
    if (box != null) {
      unawaited(position.ensureVisible(box, alignment: 0.5, duration: duration, curve: ThMotion.standard));
    }
  });
}

/// Hap biçimli iki ya da üç sekme ("İş Arayan | İş Veren"); bütün genişliği paylaşır.
class PillTabs extends StatelessWidget {
  const PillTabs({super.key, required this.labels, required this.index, required this.onChanged});

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.fill, borderRadius: ThRadius.brPill),
      child: Row(
        children: [
          for (final (i, label) in labels.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == index,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (i == index) return;
                    unawaited(HapticFeedback.selectionClick());
                    onChanged(i);
                  },
                  child: AnimatedContainer(
                    duration: ThMotion.base,
                    curve: ThMotion.standard,
                    constraints: const BoxConstraints(minHeight: 42),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                    decoration: BoxDecoration(
                      color: i == index ? c.brand : c.brand.withValues(alpha: 0),
                      borderRadius: ThRadius.brPill,
                      boxShadow: i == index ? c.shadowSm : null,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: context.tt.label.copyWith(color: i == index ? c.onBrand : c.textSecondary),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Altı çizgili, yana kayan sekmeler (üçten çok bölümü olan sayfalar).
class LineTabs extends StatefulWidget {
  const LineTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.badges = const {},
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  /// Sekme sırası → yanında görünen sayı (0 ise görünmez).
  final Map<int, int> badges;

  @override
  State<LineTabs> createState() => _LineTabsState();
}

class _LineTabsState extends State<LineTabs> with _RevealSelected {
  @override
  int get selectedIndex => widget.index;
  @override
  int get count => widget.labels.length;

  @override
  void initState() {
    super.initState();
    syncKeys();
    reveal(Duration.zero);
  }

  @override
  void didUpdateWidget(LineTabs old) {
    super.didUpdateWidget(old);
    syncKeys();
    if (old.index != widget.index) reveal(ThMotion.base);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          for (final (i, label) in widget.labels.indexed)
            Semantics(
              key: keys[i],
              button: true,
              selected: i == widget.index,
              child: InkWell(
                onTap: () => widget.onChanged(i),
                borderRadius: ThRadius.brSm,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: IntrinsicWidth(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: 45,
                          alignment: Alignment.center,
                          child: Row(
                            children: [
                              Text(
                                label,
                                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                                style: context.tt.label.copyWith(
                                  color: i == widget.index ? c.brandText : c.textSecondary,
                                  fontWeight: i == widget.index ? FontWeight.w700 : FontWeight.w600,
                                ),
                              ),
                              if ((widget.badges[i] ?? 0) > 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brPill),
                                  child: Text(
                                    '${widget.badges[i]}',
                                    style: context.tt.caption.copyWith(
                                      color: c.brandText,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        AnimatedContainer(
                          duration: ThMotion.base,
                          height: 3,
                          decoration: BoxDecoration(
                            color: i == widget.index ? c.brandText : c.brandText.withValues(alpha: 0),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Seçim düğmeleri
/// Seçilebilir çip (kategori, süzgeç, saat).
class ChoicePill extends StatelessWidget {
  const ChoicePill({super.key, required this.label, required this.selected, required this.onTap, this.icon});

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: ThMotion.fast,
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? c.brandSoft : c.surface,
            borderRadius: ThRadius.brPill,
            border: Border.all(color: selected ? c.brandText : c.border, width: selected ? 1.4 : 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 17, color: selected ? c.brandText : c.textSecondary),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.label.copyWith(color: selected ? c.brandText : c.text, fontSize: 13.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Yana kayan tek satır çip; satır ekranın kenarlarına kadar uzanır.
class PillRow extends StatelessWidget {
  const PillRow({super.key, required this.children, this.padding = const EdgeInsets.symmetric(horizontal: 16)});

  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: padding,
    child: Row(spacing: 8, children: children),
  );
}

/// Başlık, açıklama ve anahtardan oluşan satır; satırın her yerine dokunulabilir.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.icon,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return MergeSemantics(
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        borderRadius: ThRadius.brMd,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              if (icon != null) ...[Icon(icon, size: 21, color: c.textSecondary), const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.tt.body.copyWith(color: c.text, fontWeight: FontWeight.w600),
                    ),
                    if (subtitle != null) Text(subtitle!, style: context.tt.caption.copyWith(color: c.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Dokununca açılan alanlar
/// Metin alanı görünümünde, dokununca seçim açan alan.
class TapField extends StatelessWidget {
  const TapField({
    super.key,
    required this.text,
    required this.onTap,
    this.hint = 'Seç',
    this.icon,
    this.trailing = AppIcons.down,
    this.onClear,
    this.errorText,
  });

  /// Seçili değer; seçim yoksa null.
  final String? text;
  final VoidCallback? onTap;
  final String hint;
  final IconData? icon;
  final IconData trailing;

  /// Verilirse seçim alanın içinden kaldırılabilir.
  final VoidCallback? onClear;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      borderRadius: ThRadius.brMd,
      onTap: onTap == null
          ? null
          : () {
              FocusManager.instance.primaryFocus?.unfocus();
              onTap!();
            },
      child: InputDecorator(
        isEmpty: text == null,
        decoration: InputDecoration(
          hintText: hint,
          errorText: errorText,
          enabled: onTap != null,
          prefixIcon: icon == null ? null : Icon(icon, size: 20, color: c.textMuted),
          suffixIcon: text == null || onClear == null
              ? Icon(trailing, size: 16, color: c.textMuted)
              : IconButton(
                  tooltip: 'Seçimi kaldır',
                  onPressed: onClear,
                  icon: Icon(AppIcons.close, size: 18, color: c.textMuted),
                ),
        ),
        child: text == null
            ? null
            : Text(
                text!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.tt.body.copyWith(color: c.text),
              ),
      ),
    );
  }
}

/// Seçim listesini alttan açan form alanı.
class OptionField<T extends Object> extends StatelessWidget {
  const OptionField({
    super.key,
    required this.title,
    required this.options,
    required this.value,
    required this.onChanged,
    this.hint = 'Seç',
    this.icon,
    this.icons = const {},
    this.clearable = false,
    this.validator,
  });

  /// Açılan listenin başlığı.
  final String title;
  final Map<T, String> options;
  final T? value;

  /// [clearable] açıkken seçim kaldırılınca null gelir.
  final ValueChanged<T?> onChanged;
  final String hint;
  final IconData? icon;
  final Map<T, IconData> icons;
  final bool clearable;
  final String? Function(T? value)? validator;

  @override
  Widget build(BuildContext context) => FormField<T>(
    key: ValueKey((title, value)),
    initialValue: value,
    validator: validator,
    builder: (field) => TapField(
      text: options[value],
      hint: hint,
      icon: icon,
      errorText: field.errorText,
      onClear: clearable ? () => onChanged(null) : null,
      onTap: options.isEmpty
          ? null
          : () async {
              final picked = await pickOption<T>(
                context,
                title: title,
                options: options,
                selected: value,
                icons: icons,
              );
              if (picked != null) onChanged(picked);
            },
    ),
  );
}

/// Takvimden gün seçtirir; vazgeçilirse null.
Future<DateTime?> pickDate(BuildContext context, {DateTime? initial, required DateTime first, required DateTime last}) {
  final start = initial ?? DateTime.now();
  return showDatePicker(
    context: context,
    firstDate: first,
    lastDate: last,
    initialDate: start.isBefore(first) ? first : (start.isAfter(last) ? last : start),
    initialEntryMode: DatePickerEntryMode.calendarOnly,
  );
}

/// Takvim açan form alanı.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.first,
    required this.last,
    this.hint = 'Tarih seç',
    this.clearable = false,
    this.validator,
  });

  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime first;
  final DateTime last;
  final String hint;
  final bool clearable;
  final String? Function(DateTime? value)? validator;

  @override
  Widget build(BuildContext context) => FormField<DateTime>(
    key: ValueKey(value),
    initialValue: value,
    validator: validator,
    builder: (field) => TapField(
      text: value == null ? null : Fmt.dateLong(value!),
      hint: hint,
      icon: AppIcons.calendar,
      errorText: field.errorText,
      onClear: clearable ? () => onChanged(null) : null,
      onTap: () async {
        final picked = await pickDate(context, initial: value, first: first, last: last);
        if (picked != null) onChanged(picked);
      },
    ),
  );
}

/// Arama kutusu: yazı varken silme düğmesi çıkar.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (context, value, _) => TextField(
      controller: controller,
      autofocus: autofocus,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        fillColor: context.c.fill,
        prefixIcon: Icon(AppIcons.search, size: 20, color: context.c.textMuted),
        suffixIcon: value.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Yazıyı sil',
                onPressed: () {
                  controller.clear();
                  onChanged?.call('');
                },
                icon: Icon(AppIcons.close, size: 18, color: context.c.textMuted),
              ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: ThRadius.brMd,
          borderSide: BorderSide(color: Colors.transparent),
        ),
      ),
    ),
  );
}
