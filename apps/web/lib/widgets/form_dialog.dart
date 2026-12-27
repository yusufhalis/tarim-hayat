import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/icons.dart';
import 'place_picker.dart';
import 'ui.dart';

/// Form penceresindeki tek bir alan.
class FieldSpec {
  const FieldSpec(this.key, this.label, {this.initial = '', this.hint, this.lines = 1, this.options, this.required = true, this.half = false, this.keyboard, this.suffix, this.formatters, this.validator});

  final String key;
  final String label;
  final String initial;
  final String? hint;
  final int lines;

  /// Doluysa alan açılır liste olur.
  final List<String>? options;
  final bool required;

  /// Geniş ekranda yan yana iki alan.
  final bool half;
  final TextInputType? keyboard;
  final String? suffix;
  final List<TextInputFormatter>? formatters;

  /// Boş olmayan değer için ek denetim; hata yoksa null döner.
  final String? Function(String value)? validator;
}

/// Sayı alanlarının ortak denetimi (`125.000`, `12,5` kabul edilir).
String? numberError(String value) => (Fmt.parse(value) ?? -1) < 0 ? 'Rakamla yaz' : null;

/// Başlık, açıklama ve kaydırılabilir gövdeden oluşan ortak pencere.
class AppDialog extends StatelessWidget {
  const AppDialog({super.key, required this.title, required this.icon, required this.child, required this.actions, this.subtitle, this.width = 520});

  final String title;
  final IconData icon;
  final String? subtitle;
  final Widget child;
  final List<Widget> actions;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return AlertDialog(
      insetPadding: EdgeInsets.symmetric(horizontal: context.isMobile ? 14 : 40, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(24, 22, 14, 0),
      contentPadding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
      actionsPadding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
      title: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brSm, border: Border.all(color: c.brandSoftBorder)),
            child: Icon(icon, size: 21, color: c.brandText),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: tt.h3),
                if (subtitle != null) Text(subtitle!, style: tt.bodySm.copyWith(color: c.textSecondary)),
              ],
            ),
          ),
          IconButton(tooltip: 'Kapat', onPressed: () => Navigator.of(context).pop(), icon: Icon(AppIcons.close, size: 19, color: c.textMuted)),
        ],
      ),
      content: SizedBox(width: width, child: SingleChildScrollView(child: child)),
      actions: actions,
    );
  }
}

/// Pencerede gösterilen hata; uzun formda ya da klavye açıkken de görünsün diye
/// çıkınca kendini ekrana kaydırır.
class DialogError extends StatefulWidget {
  const DialogError(this.text, {super.key, this.title});

  final String text;

  /// Verilirse hata, başlıklı kutuda gösterilir.
  final String? title;

  @override
  State<DialogError> createState() => _DialogErrorState();
}

class _DialogErrorState extends State<DialogError> {
  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(DialogError old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _reveal();
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(Scrollable.ensureVisible(context, duration: ThMotion.fast, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd));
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
    if (wrong.first.mounted) unawaited(Scrollable.ensureVisible(wrong.first.context, duration: ThMotion.fast, alignment: 0.3));
  });
  return false;
}

/// Alanları gösterir; onaylanınca `key → değer` haritası, vazgeçilince null döner.
Future<Map<String, String>?> showFormDialog(BuildContext context, {required String title, required IconData icon, required String submit, required List<FieldSpec> fields, String? subtitle}) {
  return showDialog<Map<String, String>>(
    context: context,
    builder: (context) => _FormDialog(title: title, icon: icon, submit: submit, fields: fields, subtitle: subtitle),
  );
}

/// [showFormDialog]'un sunucuya kaydeden hâli: iş bitene kadar açık kalır, hata
/// pencerede görünür ve yazılanlar kaybolmaz. Kaydedildiyse true döner.
///
/// `place` anahtarlı alan konum seçicidir; klavyesi [TextInputType.visiblePassword]
/// olan alan gizli yazılır.
Future<bool> saveDialog(
  BuildContext context, {
  required String title,
  required IconData icon,
  required String submit,
  required List<FieldSpec> fields,
  required Future<void> Function(Map<String, String> v, PlaceRef? place) onSave,
  String? subtitle,
  String? note,
  PlaceRef? place,
}) async =>
    await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => _FormDialog(title: title, icon: icon, submit: submit, fields: fields, onSave: onSave, subtitle: subtitle, note: note, place: place),
    ) !=
    null;

class _FormDialog extends StatefulWidget {
  const _FormDialog({required this.title, required this.icon, required this.submit, required this.fields, this.onSave, this.subtitle, this.note, this.place});

  final String title;
  final IconData icon;
  final String submit;
  final List<FieldSpec> fields;

  /// Verildiyse pencere, iş başarıyla bitince kapanır.
  final Future<void> Function(Map<String, String> v, PlaceRef? place)? onSave;
  final String? subtitle;

  /// Alanların üstündeki açıklama.
  final String? note;
  final PlaceRef? place;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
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

  Widget _input(FieldSpec f) {
    if (f.key == 'place') return PlaceField(value: _place, onChanged: (p) => setState(() => _place = p));
    if (f.options case final options?) {
      return DropdownButtonFormField<String>(
        initialValue: _choice[f.key],
        isExpanded: true,
        items: [for (final o in options) DropdownMenuItem<String>(value: o, child: Text(o, maxLines: 1, overflow: TextOverflow.ellipsis))],
        onChanged: (v) => _choice[f.key] = v ?? _choice[f.key]!,
      );
    }
    return TextFormField(
      controller: _text[f.key],
      maxLines: f.lines,
      obscureText: _hidden(f),
      keyboardType: f.keyboard,
      inputFormatters: f.formatters,
      decoration: InputDecoration(hintText: f.hint, suffixText: f.suffix, errorMaxLines: 3),
      onFieldSubmitted: f.lines == 1 ? (_) => _submit() : null,
      validator: (v) {
        final s = (v ?? '').trim();
        if (s.isEmpty) return f.required ? 'Bu alanı doldur' : null;
        return f.validator?.call(s);
      },
    );
  }

  Widget _field(FieldSpec f) => LabeledField(f.required ? f.label : '${f.label} (isteğe bağlı)', child: _input(f));

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[
      if (widget.note != null) Text(widget.note!, style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
    ];
    for (var i = 0; i < widget.fields.length; i++) {
      final f = widget.fields[i];
      final next = i + 1 < widget.fields.length ? widget.fields[i + 1] : null;
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 14));
      if (!context.isMobile && f.half && next != null && next.half) {
        rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: _field(f)), const SizedBox(width: 14), Expanded(child: _field(next))]));
        i++;
      } else {
        rows.add(_field(f));
      }
    }
    if (_error != null) rows.add(DialogError(_error!));
    return AppDialog(
      title: widget.title,
      icon: widget.icon,
      subtitle: widget.subtitle,
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
        FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Bekle…' : widget.submit)),
      ],
      child: Form(key: _form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: rows)),
    );
  }
}
