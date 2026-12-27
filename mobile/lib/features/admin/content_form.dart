import 'dart:async';
import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'content_types.dart';
import 'cover.dart';
import 'shared.dart';

/// İçerik formu; kaydedildiyse true döndürerek kapanır.
class ContentFormPage extends ConsumerStatefulWidget {
  const ContentFormPage({super.key, required this.type, required this.nextOrder, required this.hidden, this.row});

  final ContentType type;

  /// Düzenlenen satır; yeni kayıtta null.
  final JsonMap? row;
  final int nextOrder;

  /// Yeni kayıtta formda sorulmayan alanlar (kısa ad, ait olduğu ders).
  final JsonMap Function(JsonMap values) hidden;

  @override
  ConsumerState<ContentFormPage> createState() => _ContentFormPageState();
}

class _ContentFormPageState extends ConsumerState<ContentFormPage> {
  final _form = GlobalKey<FormState>();
  final _text = <String, TextEditingController>{};
  final _value = <String, Object?>{};

  /// Form açıldığındaki hâl; geri tuşunda değişiklik olup olmadığı buna bakılarak anlaşılır.
  late final String _initial;
  bool _busy = false;
  bool _uploading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final row = widget.row;
    for (final f in widget.type.fields) {
      final isOrder = f.kind == FieldKind.number && f.key == widget.type.orderBy;
      final v = row == null ? (isOrder ? widget.nextOrder : f.initial) : row[f.key];
      switch (f.kind) {
        case FieldKind.text || FieldKind.number:
          _text[f.key] = TextEditingController(text: v == null ? '' : '$v');
        case FieldKind.lines:
          _text[f.key] = TextEditingController(text: v is List ? v.join('\n') : '');
        case FieldKind.date:
          _value[f.key] = v == null ? DateTime.now() : DateTime.parse('$v');
        case FieldKind.dateTime:
          _value[f.key] = v == null ? null : DateTime.parse('$v').toLocal();
        case FieldKind.choice || FieldKind.toggle || FieldKind.cover:
          _value[f.key] = v;
      }
    }
    _initial = _snapshot();
  }

  @override
  void dispose() {
    for (final t in _text.values) {
      t.dispose();
    }
    super.dispose();
  }

  String _snapshot() => '${[for (final t in _text.values) t.text]}$_value';

  Object? _read(ContentField f) {
    final text = _text[f.key]?.text.trim() ?? '';
    return switch (f.kind) {
      FieldKind.text => text.isEmpty ? null : text,
      FieldKind.number => int.parse(text),
      FieldKind.lines => [
        for (final line in text.split('\n'))
          if (line.trim().isNotEmpty) line.trim(),
      ],
      FieldKind.date => dateOnly(_value[f.key] as DateTime?),
      FieldKind.dateTime => (_value[f.key] as DateTime?)?.toUtc().toIso8601String(),
      _ => _value[f.key],
    };
  }

  Future<void> _save() async {
    if (_busy || !checkForm(_form)) return;
    final type = widget.type;
    final values = <String, dynamic>{for (final f in type.fields) f.key: _read(f)};
    final problem = switch (type.table) {
      'webinars' when values['starts_at'] == null => 'Seminerin gününü ve saatini seç.',
      'course_lessons' when values['body'] == null && values['video_url'] == null =>
        'Bölüme metin ya da video bağlantısı ekle.',
      _ => null,
    };
    setState(() {
      _error = problem;
      _busy = problem == null;
    });
    if (problem != null) return;
    final row = widget.row;
    try {
      await ref
          .read(adminRepositoryProvider)
          .saveContent(
            type.table,
            row == null ? {...widget.hidden(values), ...values} : {'id': row['id'], ...values},
            isNew: row == null,
          );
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
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _pickDateTime(ContentField f) async {
    final current = _value[f.key] as DateTime?;
    final day = await pickDate(context, initial: current, first: _firstDay, last: _lastDay);
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: current == null ? const TimeOfDay(hour: 20, minute: 0) : TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;
    setState(() => _value[f.key] = DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  Future<void> _pickCover(ContentField f) async {
    final file = (await choosePhotos(context, title: 'Kapak görseli')).firstOrNull;
    if (file == null || !mounted) return;
    setState(() => _uploading = true);
    await runAction(context, () async {
      final photo = await preparePhoto(await file.readAsBytes());
      final path = await ref
          .read(fileStoreProvider)
          .upload(FileBucket.contentMedia, photo.full, extension: 'jpg', contentType: 'image/jpeg');
      if (mounted) setState(() => _value[f.key] = path);
    });
    if (mounted) setState(() => _uploading = false);
  }

  DateTime get _firstDay => DateTime(2020);
  DateTime get _lastDay => DateTime(DateTime.now().year + 5);

  Widget _cover(ContentField f) {
    final cover = _value[f.key] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (cover != null)
          ClipRRect(
            borderRadius: ThRadius.brMd,
            child: AspectRatio(aspectRatio: 16 / 9, child: CourseCover(cover)),
          ),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: ActionButton(
                label: cover == null ? 'Görsel Seç' : 'Değiştir',
                icon: AppIcons.camera,
                outlined: true,
                onPressed: () => _pickCover(f),
              ),
            ),
            if (cover != null)
              Expanded(
                child: OutlinedButton(
                  onPressed: _uploading ? null : () => setState(() => _value[f.key] = null),
                  child: const Text('Kaldır'),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _input(ContentField f) => switch (f.kind) {
    FieldKind.toggle => Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: SwitchRow(
        title: f.label,
        subtitle: f.hint,
        value: _value[f.key] == true,
        onChanged: (v) => setState(() => _value[f.key] = v),
      ),
    ),
    FieldKind.choice => OptionField<String>(
      title: f.label,
      options: f.choices,
      icons: f.icons,
      icon: f.icons[_value[f.key]],
      value: _value[f.key] as String?,
      onChanged: (v) => setState(() => _value[f.key] = v ?? _value[f.key]),
    ),
    FieldKind.date => DateField(
      value: _value[f.key] as DateTime?,
      first: _firstDay,
      last: _lastDay,
      onChanged: (v) => setState(() => _value[f.key] = v ?? _value[f.key]),
    ),
    FieldKind.dateTime => TapField(
      text: switch (_value[f.key]) {
        final DateTime at => Fmt.dateTime(at),
        _ => null,
      },
      hint: 'Gün ve saat seç',
      icon: AppIcons.calendar,
      onTap: () => _pickDateTime(f),
    ),
    FieldKind.cover => _cover(f),
    FieldKind.text || FieldKind.number || FieldKind.lines => TextFormField(
      controller: _text[f.key],
      minLines: f.rows == 1 ? null : math.min(f.rows, 4),
      maxLines: f.rows,
      keyboardType: switch (f) {
        ContentField(kind: FieldKind.number) => TextInputType.number,
        ContentField(https: true) => TextInputType.url,
        ContentField(rows: > 1) => TextInputType.multiline,
        _ => TextInputType.text,
      },
      textCapitalization: f.https ? TextCapitalization.none : TextCapitalization.sentences,
      autocorrect: !f.https,
      textInputAction: f.rows > 1 ? null : TextInputAction.next,
      inputFormatters: f.kind == FieldKind.number ? [FilteringTextInputFormatter.digitsOnly] : null,
      decoration: InputDecoration(hintText: f.hint),
      validator: (v) => f.check((v ?? '').trim()),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    return LeaveGuard(
      busy: () => _busy,
      unsaved: () => _snapshot() != _initial,
      child: AppPage(
        title: widget.row == null ? 'Yeni ${type.heading}' : '${type.heading} Düzenle',
        bottom: FormActions(label: 'Kaydet', error: _error, onPressed: _uploading ? null : _save),
        children: [
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 18,
              children: [
                for (final f in type.fields)
                  if (f.kind == FieldKind.toggle)
                    _input(f)
                  else
                    LabeledField(f.isOptional ? '${f.label} (isteğe bağlı)' : f.label, child: _input(f)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
