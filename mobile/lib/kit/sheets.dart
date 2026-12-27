import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/icons.dart';
import 'controls.dart';
import 'layout.dart';
import 'basics.dart';
import 'place_picker.dart';

/// Alttan açılan sayfa; içeriği genellikle [AppSheet]'tir.
Future<T?> showAppSheet<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  useRootNavigator: true,
  builder: (context) => _DragLock(
    child: _ToastLayer(child: Builder(builder: builder)),
  ),
);

/// Bilgi balonunun alt sayfadaki yeri; yoksa balon, açık duran alt sayfanın arkasında kalırdı.
/// İçerik kendi boyunda kalır, balonun üstündeki boş katman dokunuşları geçirir.
class _ToastLayer extends StatelessWidget {
  const _ToastLayer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ScaffoldMessenger(
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        const Positioned.fill(
          child: IgnorePointer(
            child: Scaffold(backgroundColor: Colors.transparent, body: SizedBox.shrink()),
          ),
        ),
      ],
    ),
  );
}

/// Aşağı çekme hareketi [PopScope]'a sormadan kapatır; sayfa kapanmaya izin vermiyorken (kayıt sürerken)
/// hareket burada yutulur. Yoksa kayıt bitince alttaki ekran da kapanırdı.
class _DragLock extends StatelessWidget {
  const _DragLock({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    return RawGestureDetector(
      gestures: {
        _LockedDrag: GestureRecognizerFactoryWithHandlers<_LockedDrag>(
          () => _LockedDrag(() => route?.popDisposition == RoutePopDisposition.doNotPop),
          (r) => r.onUpdate = (_) {},
        ),
      },
      child: child,
    );
  }
}

class _LockedDrag extends VerticalDragGestureRecognizer {
  _LockedDrag(this.locked);

  final bool Function() locked;

  @override
  bool isPointerAllowed(PointerEvent event) => locked() && super.isPointerAllowed(event);
}

/// Alt sayfanın düzeni: başlık, kaydırılan içerik ve altta sabit düğmeler.
/// Klavye açılınca içerik klavyenin üstünde kalır.
class AppSheet extends StatelessWidget {
  const AppSheet({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const [],
    this.scroll = true,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  /// Yan yana eşit genişlikte düğmeler.
  final List<Widget> actions;

  /// İçerik kendi kendine kayıyorsa (uzun liste) false verilir.
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final safe = MediaQuery.paddingOf(context).bottom;
    final end = actions.isEmpty ? 20 + safe : 16.0;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              decoration: BoxDecoration(color: c.borderStrong, borderRadius: ThRadius.brPill),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 10, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: context.tt.h3),
                      if (subtitle != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(subtitle!, style: context.tt.bodySm.copyWith(color: c.textSecondary)),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Kapat',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(AppIcons.close, size: 21, color: c.textMuted),
                ),
              ],
            ),
          ),
          Flexible(
            child: scroll
                ? SingleChildScrollView(padding: EdgeInsets.fromLTRB(20, 6, 20, end), child: child)
                : Padding(padding: const EdgeInsets.fromLTRB(20, 6, 20, 0), child: child),
          ),
          if (actions.isNotEmpty)
            Container(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + safe),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.borderSoft)),
              ),
              child: Row(spacing: 10, children: [for (final a in actions) Expanded(child: a)]),
            ),
        ],
      ),
    );
  }
}

/// Alt sayfada gösterilen hata; uzun formda ya da klavye açıkken de görünsün diye
/// çıkınca kendini ekrana kaydırır.
class SheetError extends StatefulWidget {
  const SheetError(this.text, {super.key, this.title});

  final String text;

  /// Verilirse hata, başlıklı kutuda gösterilir.
  final String? title;

  @override
  State<SheetError> createState() => _SheetErrorState();
}

class _SheetErrorState extends State<SheetError> {
  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(SheetError old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _reveal();
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    unawaited(
      Scrollable.ensureVisible(
        context,
        duration: ThMotion.fast,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ),
    );
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: switch (widget.title) {
      final title? => Callout(title: title, text: widget.text, icon: AppIcons.warning, tone: Tone.danger),
      null => Text(widget.text, style: context.tt.label.copyWith(color: context.c.danger)),
    },
  );
}

/// Formu denetler; eksik ya da hatalı ilk alanı uyarısıyla birlikte görünür yere kaydırır.
bool checkForm(GlobalKey<FormState> form) {
  final wrong = form.currentState!.validateGranularly();
  if (wrong.isEmpty) return true;
  // Uyarı yazısı bir sonraki karede yerini alır; hemen kaydırılırsa ekranın altında kalır.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (wrong.first.mounted) {
      unawaited(Scrollable.ensureVisible(wrong.first.context, duration: ThMotion.base, alignment: 0.3));
    }
  });
  return false;
}

/// Geri alınamayan işlerden önce sorulan onay. [danger] açıkken düğme kırmızıdır.
Future<bool> confirmSheet(
  BuildContext context, {
  required String title,
  required String text,
  required String action,
  bool danger = false,
}) async =>
    await showAppSheet<bool>(
      context,
      (context) => AppSheet(
        title: title,
        actions: [
          OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: danger
                ? FilledButton.styleFrom(
                    backgroundColor: context.c.danger,
                    foregroundColor: context.isDark ? context.c.bg : Colors.white,
                  )
                : null,
            child: Text(action, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
        child: Text(text, style: context.tt.body.copyWith(color: context.c.textSecondary)),
      ),
    ) ??
    false;

/// Seçenek listesi; [icons] verilirse satır başında simge olur. Uzun listede arama kutusu çıkar.
/// Vazgeçilirse null döner.
Future<T?> pickOption<T extends Object>(
  BuildContext context, {
  required String title,
  required Map<T, String> options,
  String? subtitle,
  T? selected,
  Map<T, IconData> icons = const {},
}) => showAppSheet<T>(
  context,
  (context) => _OptionSheet<T>(title: title, subtitle: subtitle, options: options, selected: selected, icons: icons),
);

class _OptionSheet<T extends Object> extends StatefulWidget {
  const _OptionSheet({
    required this.title,
    required this.subtitle,
    required this.options,
    required this.selected,
    required this.icons,
  });

  final String title;
  final String? subtitle;
  final Map<T, String> options;
  final T? selected;
  final Map<T, IconData> icons;

  @override
  State<_OptionSheet<T>> createState() => _OptionSheetState<T>();
}

class _OptionSheetState<T extends Object> extends State<_OptionSheet<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final q = _query.trNormalized;
    final shown = [
      for (final e in widget.options.entries)
        if (q.isEmpty || e.value.trNormalized.contains(q)) e,
    ];
    return AppSheet(
      title: widget.title,
      subtitle: widget.subtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.options.length > 12) ...[
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Ara',
                prefixIcon: Icon(AppIcons.search, size: 19, color: c.textMuted),
              ),
            ),
            const SizedBox(height: 8),
          ],
          for (final MapEntry(:key, :value) in shown)
            OptionRow(
              value,
              icon: widget.icons[key],
              selected: key == widget.selected,
              onTap: () => Navigator.of(context).pop(key),
            ),
        ],
      ),
    );
  }
}

/// Alt sayfadaki tek seçenek satırı.
class OptionRow extends StatelessWidget {
  const OptionRow(
    this.label, {
    super.key,
    required this.onTap,
    this.icon,
    this.selected = false,
    this.detail,
    this.danger = false,
  });

  final String label;
  final String? detail;
  final IconData? icon;
  final bool selected;
  final bool danger;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final color = danger ? c.danger : (selected ? c.brandText : c.text);
    return InkWell(
      onTap: onTap,
      borderRadius: ThRadius.brMd,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: selected ? c.brandSoft : null, borderRadius: ThRadius.brMd),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 21, color: danger || selected ? color : c.textSecondary),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: context.tt.body.copyWith(
                      color: color,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  if (detail != null) Text(detail!, style: context.tt.caption.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            if (selected) Icon(AppIcons.check, size: 18, color: c.brandText),
          ],
        ),
      ),
    );
  }
}

/// Üç nokta menüsü: seçilen işi çalıştırır.
class SheetAction {
  const SheetAction(this.label, this.icon, this.onTap, {this.detail, this.danger = false});

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final String? detail;
  final bool danger;
}

/// Yapılabilecek işleri alttan açar; seçilince sayfa kapanır ve iş çalışır.
Future<void> showActions(
  BuildContext context, {
  required String title,
  required List<SheetAction> actions,
  String? subtitle,
}) async {
  final picked = await showAppSheet<SheetAction>(
    context,
    (context) => AppSheet(
      title: title,
      subtitle: subtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final a in actions)
            OptionRow(
              a.label,
              icon: a.icon,
              detail: a.detail,
              danger: a.danger,
              onTap: () => Navigator.of(context).pop(a),
            ),
        ],
      ),
    ),
  );
  picked?.onTap();
}

// ───────────────────────────────────────────────────────────── Form sayfası
/// Form sayfasındaki tek bir alan.
class FieldSpec {
  const FieldSpec(
    this.key,
    this.label, {
    this.initial = '',
    this.hint,
    this.lines = 1,
    this.options,
    this.required = true,
    this.keyboard,
    this.suffix,
    this.formatters,
    this.validator,
  });

  /// `place` anahtarlı alan konum seçicidir.
  final String key;
  final String label;
  final String initial;
  final String? hint;
  final int lines;

  /// Doluysa alan seçim listesi olur; ilk seçenek açılışta seçilidir.
  final List<String>? options;
  final bool required;

  /// [TextInputType.visiblePassword] olan alan gizli yazılır.
  final TextInputType? keyboard;
  final String? suffix;
  final List<TextInputFormatter>? formatters;

  /// Boş olmayan değer için ek denetim; hata yoksa null döner.
  final String? Function(String value)? validator;
}

/// Sayı alanlarının ortak denetimi (`125.000`, `12,5` kabul edilir).
String? numberError(String value) => (Fmt.parse(value) ?? -1) < 0 ? 'Rakamla yaz' : null;

/// Alanları gösterir; onaylanınca `key → değer` haritası, vazgeçilince null döner.
Future<Map<String, String>?> formSheet(
  BuildContext context, {
  required String title,
  required String submit,
  required List<FieldSpec> fields,
  String? subtitle,
}) => showAppSheet<Map<String, String>>(
  context,
  (context) => _FormSheet(title: title, submit: submit, fields: fields, subtitle: subtitle),
);

/// [formSheet]'in sunucuya kaydeden hâli: iş bitene kadar açık kalır, hata sayfada görünür
/// ve yazılanlar kaybolmaz. Kaydedildiyse true döner.
Future<bool> saveSheet(
  BuildContext context, {
  required String title,
  required String submit,
  required List<FieldSpec> fields,
  required Future<void> Function(Map<String, String> v, PlaceRef? place) onSave,
  String? subtitle,
  String? note,
  PlaceRef? place,
}) async =>
    await showAppSheet<Map<String, String>>(
      context,
      (context) => _FormSheet(
        title: title,
        submit: submit,
        fields: fields,
        onSave: onSave,
        subtitle: subtitle,
        note: note,
        place: place,
      ),
    ) !=
    null;

class _FormSheet extends StatefulWidget {
  const _FormSheet({
    required this.title,
    required this.submit,
    required this.fields,
    this.onSave,
    this.subtitle,
    this.note,
    this.place,
  });

  final String title;
  final String submit;
  final List<FieldSpec> fields;

  /// Verildiyse sayfa, iş başarıyla bitince kapanır.
  final Future<void> Function(Map<String, String> v, PlaceRef? place)? onSave;
  final String? subtitle;

  /// Alanların üstündeki açıklama.
  final String? note;
  final PlaceRef? place;

  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _text = {
    for (final f in widget.fields)
      if (f.options == null && f.key != 'place') f.key: TextEditingController(text: f.initial),
  };
  late final Map<String, String> _choice = {
    for (final f in widget.fields)
      if (f.options != null) f.key: f.options!.contains(f.initial) ? f.initial : f.options!.first,
  };
  late PlaceRef? _place = widget.place;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final t in _text.values) {
      t.dispose();
    }
    super.dispose();
  }

  bool _hidden(FieldSpec f) => f.keyboard == TextInputType.visiblePassword;

  Future<void> _submit() async {
    if (_busy || !checkForm(_form)) return;
    final values = {
      for (final f in widget.fields)
        if (f.key != 'place') f.key: _choice[f.key] ?? (_hidden(f) ? _text[f.key]!.text : _text[f.key]!.text.trim()),
    };
    if (widget.onSave case final save?) {
      setState(() {
        _busy = true;
        _error = null;
      });
      try {
        await save(values, _place);
      } on Object catch (e, st) {
        if (e is! AppFailure) FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st));
        if (mounted) {
          setState(() {
            _busy = false;
            _error = AppFailure.from(e).message;
          });
        }
        return;
      }
    }
    if (mounted) Navigator.of(context).pop(values);
  }

  Widget _input(FieldSpec f, {required bool last}) {
    if (f.key == 'place') return PlaceField(value: _place, onChanged: (p) => setState(() => _place = p));
    if (f.options case final options?) {
      return OptionField<String>(
        title: f.label,
        value: _choice[f.key],
        options: {for (final o in options) o: o},
        onChanged: (v) => setState(() => _choice[f.key] = v ?? _choice[f.key]!),
      );
    }
    return TextFormField(
      controller: _text[f.key],
      maxLines: f.lines,
      minLines: f.lines > 1 ? f.lines : null,
      obscureText: _hidden(f),
      keyboardType: f.keyboard,
      inputFormatters: f.formatters,
      textCapitalization: f.keyboard == null ? TextCapitalization.sentences : TextCapitalization.none,
      textInputAction: f.lines > 1 ? null : (last ? TextInputAction.done : TextInputAction.next),
      decoration: InputDecoration(hintText: f.hint, suffixText: f.suffix),
      onFieldSubmitted: f.lines == 1 && last ? (_) => _submit() : null,
      validator: (v) {
        final s = (v ?? '').trim();
        if (s.isEmpty) return f.required ? 'Bu alanı doldur' : null;
        return f.validator?.call(s);
      },
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Kayıt sürerken sayfa yanlışlıkla kapanmasın; sonuç görünmeden kaybolurdu.
    canPop: !_busy,
    child: AppSheet(
      title: widget.title,
      subtitle: widget.subtitle,
      actions: [FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Bekle…' : widget.submit))],
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.note != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(widget.note!, style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
              ),
            for (final (i, f) in widget.fields.indexed) ...[
              if (i > 0) const SizedBox(height: 14),
              LabeledField(
                f.required ? f.label : '${f.label} (isteğe bağlı)',
                child: _input(f, last: i == widget.fields.length - 1),
              ),
            ],
            if (_error != null) SheetError(_error!),
          ],
        ),
      ),
    ),
  );
}
