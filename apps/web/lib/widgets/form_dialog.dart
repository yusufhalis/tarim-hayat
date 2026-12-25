import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/icons.dart';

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

/// Alanları gösterir; onaylanınca `key → değer` haritası, vazgeçilince null döner.
Future<Map<String, String>?> showFormDialog(BuildContext context, {required String title, required IconData icon, required String submit, required List<FieldSpec> fields, String? subtitle}) {
  return showDialog<Map<String, String>>(
    context: context,
    builder: (context) => _FormDialog(title: title, icon: icon, submit: submit, fields: fields, subtitle: subtitle),
  );
}

class _FormDialog extends StatefulWidget {
  const _FormDialog({required this.title, required this.icon, required this.submit, required this.fields, this.subtitle});

  final String title;
  final IconData icon;
  final String submit;
  final List<FieldSpec> fields;
  final String? subtitle;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _text = {
    for (final f in widget.fields)
      if (f.options == null) f.key: TextEditingController(text: f.initial),
  };
  late final Map<String, String> _choice = {
    for (final f in widget.fields)
      if (f.options != null) f.key: f.options!.contains(f.initial) ? f.initial : f.options!.first,
  };

  @override
  void dispose() {
    for (final t in _text.values) {
      t.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (_form.currentState!.validate()) {
      Navigator.of(context).pop({for (final f in widget.fields) f.key: _choice[f.key] ?? _text[f.key]!.text.trim()});
    }
  }

  Widget _field(BuildContext context, FieldSpec f) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Text(f.required ? f.label : '${f.label} (isteğe bağlı)', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.label.copyWith(color: c.text)),
        ),
        if (f.options != null)
          DropdownButtonFormField<String>(
            initialValue: _choice[f.key],
            isExpanded: true,
            items: [for (final o in f.options!) DropdownMenuItem<String>(value: o, child: Text(o, maxLines: 1, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => _choice[f.key] = v ?? _choice[f.key]!,
          )
        else
          TextFormField(
            controller: _text[f.key],
            maxLines: f.lines,
            keyboardType: f.keyboard,
            inputFormatters: f.formatters,
            decoration: InputDecoration(hintText: f.hint, suffixText: f.suffix),
            onFieldSubmitted: f.lines == 1 ? (_) => _submit() : null,
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty) {
                return f.required ? 'Bu alanı doldur' : null;
              }
              return f.validator?.call(s);
            },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final mobile = context.isMobile;
    final rows = <Widget>[];
    for (var i = 0; i < widget.fields.length; i++) {
      final f = widget.fields[i];
      final next = i + 1 < widget.fields.length ? widget.fields[i + 1] : null;
      if (rows.isNotEmpty) {
        rows.add(const SizedBox(height: 14));
      }
      if (!mobile && f.half && next != null && next.half) {
        rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: _field(context, f)), const SizedBox(width: 14), Expanded(child: _field(context, next))]));
        i++;
      } else {
        rows.add(_field(context, f));
      }
    }
    return AppDialog(
      title: widget.title,
      icon: widget.icon,
      subtitle: widget.subtitle,
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
        FilledButton(onPressed: _submit, child: Text(widget.submit)),
      ],
      child: Form(key: _form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: rows)),
    );
  }
}
