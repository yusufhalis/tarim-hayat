import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';

/// Uyuşmazlık kaydı açma sayfası; açılan kaydı döndürür. [escrow] verilirse ilan numarası sorulmaz.
Future<Dispute?> openDisputeSheet(BuildContext context, {Escrow? escrow}) =>
    showAppSheet<Dispute>(context, (_) => _DisputeSheet(escrow));

/// Eklenen kanıt. Yüklenince depodaki yolu yazılır; yeniden denemede ikinci kez yüklenmez.
class _Evidence {
  _Evidence(this.doc);

  final PickedDoc doc;
  String? path;
}

class _DisputeSheet extends ConsumerStatefulWidget {
  const _DisputeSheet(this.escrow);

  final Escrow? escrow;

  @override
  ConsumerState<_DisputeSheet> createState() => _DisputeSheetState();
}

class _DisputeSheetState extends ConsumerState<_DisputeSheet> {
  static const _maxFiles = 6;

  final _form = GlobalKey<FormState>();
  final _no = TextEditingController();
  final _text = TextEditingController();
  final _files = <_Evidence>[];

  /// Yanıtı yolda kaybolan istek yeniden gönderilirse ikinci kayıt açılmaz.
  final _requestId = const Uuid().v4();
  DisputeReason _reason = DisputeReason.notAsDescribed;
  bool _picking = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _no.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _addFiles() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _picking = true);
    final docs = await pickDocuments(
      context,
      limit: _maxFiles - _files.length,
      title: 'Kanıt ekle',
      // Karşı taraf da göreceği için fotoğrafın içindeki konum bilgisi silinir.
      shrink: true,
    );
    if (!mounted) return;
    setState(() {
      _picking = false;
      _files.addAll(docs.map(_Evidence.new));
    });
  }

  Future<void> _submit() async {
    if (!checkForm(_form)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(trustRepositoryProvider);
    try {
      for (final f in _files) {
        f.path ??= await repo.uploadEvidence(f.doc.bytes, extension: f.doc.extension, contentType: f.doc.contentType);
        if (!mounted) return;
      }
      final dispute = await repo.openDispute(
        listingRef: widget.escrow == null ? _no.text.trim() : null,
        escrowId: widget.escrow?.id,
        reason: _reason,
        description: _text.text.trim(),
        attachmentPaths: [for (final f in _files) f.path!],
        clientId: _requestId,
      );
      if (mounted) Navigator.of(context).pop(dispute);
    } on Object catch (e, st) {
      if (e is! AppFailure) FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st));
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = AppFailure.from(e).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Kayıt sürerken sayfa yanlışlıkla kapanmasın; sonuç görünmeden kaybolurdu.
    canPop: !_busy,
    child: AppSheet(
      title: 'Uyuşmazlık Kaydı',
      subtitle: 'Sorunu anlat, destek ekibimiz incelesin',
      actions: [
        FilledButton(onPressed: _busy || _picking ? null : _submit, child: Text(_busy ? 'Bekle…' : 'Kaydı Oluştur')),
      ],
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.escrow case final e?)
              Text(
                'Emanet #${e.publicNo}  •  ${e.listing?.title ?? Fmt.price(e.amount)}',
                style: context.tt.label.copyWith(color: context.c.textStrong),
              )
            else
              LabeledField(
                'İlan No',
                child: TextFormField(
                  controller: _no,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(hintText: 'İlan sayfasında yazar'),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Bu alanı doldur' : null,
                ),
              ),
            const SizedBox(height: 14),
            LabeledField(
              'Sorun',
              child: OptionField<DisputeReason>(
                title: 'Sorun',
                options: {for (final r in DisputeReason.values) r: r.label},
                value: _reason,
                onChanged: (v) => setState(() => _reason = v ?? _reason),
              ),
            ),
            const SizedBox(height: 14),
            LabeledField(
              'Açıklama',
              child: TextFormField(
                controller: _text,
                minLines: 4,
                maxLines: 8,
                maxLength: 3000,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Ne oldu, ne zaman fark ettin?'),
                validator: (v) => (v ?? '').trim().length < 10 ? 'Biraz daha ayrıntı yaz' : null,
              ),
            ),
            const SizedBox(height: 6),
            const FieldLabel('Kanıt (isteğe bağlı)'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final f in _files)
                  _EvidenceTile(
                    f.doc,
                    key: ObjectKey(f),
                    onRemove: _busy ? null : () => setState(() => _files.remove(f)),
                  ),
                if (_files.length < _maxFiles) _AddTile(busy: _picking, onTap: _busy || _picking ? null : _addFiles),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Fotoğraf, rapor veya fatura: en fazla $_maxFiles dosya (JPG, PNG, PDF). '
              'Karşı taraf ve destek ekibi görebilir.',
              style: context.tt.caption.copyWith(color: context.c.textMuted),
            ),
            if (_error case final error?) SheetError(error),
          ],
        ),
      ),
    ),
  );
}

const _tile = 88.0;

/// Eklenen fotoğrafın küçüğü ya da PDF simgesi; köşesinden kaldırılır.
class _EvidenceTile extends StatelessWidget {
  const _EvidenceTile(this.doc, {super.key, required this.onRemove});

  final PickedDoc doc;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final isPdf = doc.extension == 'pdf';
    return SizedBox.square(
      dimension: _tile,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: ThRadius.brMd,
            child: isPdf
                ? ColoredBox(
                    color: c.fill,
                    child: Icon(AppIcons.pdf, size: 32, color: c.danger, semanticLabel: 'PDF belgesi'),
                  )
                : Image.memory(
                    doc.bytes,
                    fit: BoxFit.cover,
                    cacheWidth: 264,
                    gaplessPlayback: true,
                    semanticLabel: 'Kanıt fotoğrafı',
                    errorBuilder: (_, _, _) => ColoredBox(
                      color: c.fill,
                      child: Icon(AppIcons.image, size: 30, color: c.textMuted),
                    ),
                  ),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: IconButton(
              tooltip: 'Kaldır',
              onPressed: onRemove,
              icon: Container(
                padding: const EdgeInsets.all(5),
                decoration: const BoxDecoration(color: Color(0xB3000000), shape: BoxShape.circle),
                child: const Icon(AppIcons.close, size: 13, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.busy, required this.onTap});

  /// Seçilen fotoğraflar hazırlanırken döner.
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: ThRadius.brMd,
        side: BorderSide(color: c.borderStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: _tile, minHeight: _tile),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              if (busy)
                SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.6, color: c.brandText))
              else
                Icon(AppIcons.camera, size: 24, color: c.brandText),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text('Dosya Ekle', style: context.tt.labelSm.copyWith(color: c.brandText)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
