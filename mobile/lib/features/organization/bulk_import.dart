import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../profile/parts.dart';
import 'sheet_import.dart';

IconData _fileIcon(String name) => name.toLowerCase().endsWith('.csv') ? AppIcons.csv : AppIcons.xls;

/// Excel ya da CSV dosyasından toplu taslak ilan yükleme ve önceki yüklemeler.
class BulkImportTab extends StatelessWidget {
  const BulkImportTab(this.org, {super.key, required this.progress, required this.onPick});

  final OrganizationPanel org;

  /// Süren yüklemede gönderilen ve toplam satır.
  final (int, int)? progress;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: [
      if (org.myRole.canEdit) ...[
        _UploadCard(progress: progress, onTap: onPick),
        MenuGroup(
          children: [
            MenuTile(
              icon: AppIcons.rows,
              title: 'Hangi sütunlar tanınır?',
              subtitle: 'Sütun listesi ve boş şablon',
              onTap: () => showAppSheet<void>(context, (_) => _ColumnsSheet(context)),
            ),
          ],
        ),
      ] else
        const EmptyState(
          title: 'Yükleme yetkin yok',
          text: 'Toplu ilan yüklemek için en az Editör yetkisi gerekir.',
          icon: AppIcons.lock,
        ),
      if (org.imports.isNotEmpty)
        MenuGroup(
          title: 'Önceki yüklemeler',
          children: [
            for (final job in org.imports)
              BadgeRow(
                key: ValueKey(job.id),
                lead: IconBox(_fileIcon(job.fileName), tone: Tone.neutral),
                title: job.fileName,
                text: [
                  '${fmtInt(job.importedCount)} ilan aktarıldı',
                  if (job.failedCount > 0) '${fmtInt(job.failedCount)} satır alınamadı',
                  Fmt.date(job.createdAt),
                ].join(' • '),
                badges: [
                  if (!job.done)
                    const AppBadge('Yarım kaldı', tone: Tone.warning, icon: AppIcons.warning)
                  else if (job.failedCount > 0)
                    const AppBadge('Kontrol et', tone: Tone.warning, icon: AppIcons.warning)
                  else
                    const AppBadge('Tamamlandı', tone: Tone.success, icon: AppIcons.checkCircle),
                ],
                onTap: () => showImportResult(context, job),
              ),
          ],
        ),
    ],
  );
}

class _UploadCard extends StatelessWidget {
  const _UploadCard({required this.progress, required this.onTap});

  final (int, int)? progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Panel(
      color: c.brandSoft,
      borderColor: c.brandSoftBorder,
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
      onTap: progress == null ? onTap : null,
      child: Column(
        children: [
          if (progress case (final sent, final total))
            SizedBox.square(
              dimension: 44,
              child: CircularProgressIndicator(
                value: sent == 0 ? null : sent / total,
                strokeWidth: 4.5,
                color: c.brandText,
              ),
            )
          else
            Icon(AppIcons.upload, size: 44, color: c.brandText),
          const SizedBox(height: 12),
          Text(
            switch (progress) {
              (final sent, final total) => 'Yükleniyor: ${fmtInt(sent)} / ${fmtInt(total)} satır',
              null => 'Excel veya CSV dosyanı seç',
            },
            textAlign: TextAlign.center,
            style: tt.title.copyWith(color: c.textStrong),
          ),
          const SizedBox(height: 4),
          Text(
            progress == null
                ? 'İlk satır sütun başlığı olmalı: Başlık, Fiyat, İl, İlçe'
                : 'Bitene kadar bu sayfayı kapatma',
            textAlign: TextAlign.center,
            style: tt.bodySm.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// İlan türüne göre tanınan sütunlar ve boş şablon.
class _ColumnsSheet extends StatefulWidget {
  const _ColumnsSheet(this.page);

  /// Sonuç yazısının görüneceği sayfa.
  final BuildContext page;

  @override
  State<_ColumnsSheet> createState() => _ColumnsSheetState();
}

class _ColumnsSheetState extends State<_ColumnsSheet> {
  ListingKind _kind = sheetKinds.first;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final names = {for (final x in sheetColumns(_kind)) x.key: x.label}.values;
    return AppSheet(
      title: 'Tanınan sütunlar',
      subtitle: 'Başlık ve İl zorunludur; sırası önemli değildir',
      actions: [
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop();
            unawaited(runAction(widget.page, () => shareTemplate(_kind)));
          },
          child: const Text('Boş Şablonu Al'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          _KindPills(value: _kind, onChanged: (k) => setState(() => _kind = k)),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final n in names) AppBadge(n, tone: n == 'Başlık' || n == 'İl' ? Tone.brand : Tone.neutral),
            ],
          ),
          Text(
            'Bir dosyada en çok ${fmtInt(maxSheetRows)} satır olabilir. '
            'Şablonu telefonuna kaydedebilir ya da doldurmak için bilgisayarına gönderebilirsin.',
            style: tt.bodySm.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _KindPills extends StatelessWidget {
  const _KindPills({required this.value, required this.onChanged});

  final ListingKind value;
  final ValueChanged<ListingKind> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [for (final k in sheetKinds) ChoicePill(label: k.label, selected: k == value, onTap: () => onChanged(k))],
  );
}

/// Seçilen dosyanın önizlemesi; onaylanınca ilan türünü ve gönderilecek satırları döndürür.
class ImportPreview extends StatefulWidget {
  const ImportPreview(this.sheet, {super.key});

  final SheetData sheet;

  @override
  State<ImportPreview> createState() => _ImportPreviewState();
}

class _ImportPreviewState extends State<ImportPreview> {
  static const _samples = 3;

  late ListingKind _kind = guessKind(widget.sheet);
  late SheetImport _data = SheetImport.of(widget.sheet, _kind);

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final sheet = widget.sheet;
    final tooMany = sheet.rows.length > maxSheetRows;
    final broken = {for (final p in _data.problems) p.row}.length;
    final small = tt.bodySm.copyWith(color: c.textSecondary);
    return AppSheet(
      title: 'Dosya Önizleme',
      subtitle: sheet.name,
      actions: [
        OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
        FilledButton(
          onPressed: sheet.rows.isEmpty || tooMany || _data.lacking.isNotEmpty
              ? null
              : () => Navigator.of(context).pop((_kind, _data.rows)),
          child: Text('${fmtInt(sheet.rows.length)} Satırı Al', textAlign: TextAlign.center),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FieldLabel('Bu dosyadaki ilanların türü'),
              _KindPills(
                value: _kind,
                onChanged: (k) => setState(() {
                  _kind = k;
                  _data = SheetImport.of(sheet, k);
                }),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              AppBadge('${fmtInt(sheet.rows.length)} satır', icon: AppIcons.rows),
              AppBadge('${sheet.header.length} sütun', tone: Tone.sky),
              if (broken > 0)
                AppBadge('${fmtInt(broken)} satırda sorun var', tone: Tone.warning, icon: AppIcons.warning),
            ],
          ),
          if (tooMany)
            Callout(
              title: 'Dosya çok büyük',
              text: 'Bir dosyada en çok ${fmtInt(maxSheetRows)} satır olabilir. Dosyanı bölüp ayrı ayrı yükle.',
              icon: AppIcons.warning,
              tone: Tone.danger,
            ),
          if (_data.lacking.isNotEmpty)
            Callout(
              title: 'Zorunlu sütun eksik',
              text:
                  'İlk satırda ${_data.lacking.map((x) => '"$x"').join(' ve ')} başlığı bulunamadı. '
                  'Dosyana ekleyip yeniden seç.',
              icon: AppIcons.warning,
              tone: Tone.danger,
            ),
          if (_data.problems.isNotEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                for (final p in _data.problems.take(5))
                  Text('Satır ${p.row}: ${p.text}', style: tt.bodySm.copyWith(color: c.warning)),
                if (_data.problems.length > 5) Text('+${fmtInt(_data.problems.length - 5)} uyarı daha', style: small),
              ],
            ),
          if (_data.unknown.isNotEmpty)
            Text('Tanınmadığı için alınmayacak sütunlar: ${_data.unknown.join(', ')}', style: small),
          for (final (i, cells) in sheet.rows.take(_samples).indexed)
            _SampleRow(line: sheet.lines[i], header: sheet.header, cells: cells),
          if (sheet.rows.length > _samples) Text('+${fmtInt(sheet.rows.length - _samples)} satır daha', style: small),
          Text('Satırlar taslak ilan olarak eklenir; sen yayınlayana kadar kimse görmez.', style: small),
        ],
      ),
    );
  }
}

/// Dosyadan örnek satır; boş hücreler kırmızı çizgiyle görünür.
class _SampleRow extends StatelessWidget {
  const _SampleRow({required this.line, required this.header, required this.cells});

  final int line;
  final List<String> header;
  final List<String> cells;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
      decoration: BoxDecoration(
        color: c.fill,
        borderRadius: ThRadius.brMd,
        border: Border.all(color: c.borderSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text('Satır $line', style: tt.caption.copyWith(color: c.textMuted)),
          Text.rich(
            TextSpan(
              children: [
                for (final (i, h) in header.indexed) ...[
                  if (i > 0)
                    TextSpan(
                      text: '   ',
                      style: TextStyle(color: c.textMuted),
                    ),
                  TextSpan(
                    text: '${h.replaceAll(' ', '\u00a0')}\u00a0',
                    style: TextStyle(color: c.textMuted),
                  ),
                  TextSpan(
                    text: cells[i].isEmpty ? Fmt.dash : cells[i],
                    style: TextStyle(color: cells[i].isEmpty ? c.danger : c.text, fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: tt.bodySm.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}

/// Yüklemenin sonucu; [mine] açıkken üye kendi eklediği taslaklara gidebilir.
Future<void> showImportResult(BuildContext context, ImportJob job, {bool mine = false}) =>
    showAppSheet<void>(context, (sheet) {
      final c = sheet.c;
      final tt = sheet.tt;
      return AppSheet(
        title: 'Yükleme Sonucu',
        subtitle: job.fileName,
        actions: [
          if (mine && job.importedCount > 0) ...[
            OutlinedButton(onPressed: () => Navigator.of(sheet).pop(), child: const Text('Kapat')),
            FilledButton(
              onPressed: () {
                Navigator.of(sheet).pop();
                unawaited(context.push('/ilanlarim'));
              },
              child: const Text('Taslakları Gör', textAlign: TextAlign.center),
            ),
          ] else
            FilledButton(onPressed: () => Navigator.of(sheet).pop(), child: const Text('Kapat')),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                AppBadge(
                  '${fmtInt(job.importedCount)} ilan taslaklara eklendi',
                  tone: Tone.success,
                  icon: AppIcons.checkCircle,
                ),
                if (job.failedCount > 0)
                  AppBadge('${fmtInt(job.failedCount)} satır alınamadı', tone: Tone.warning, icon: AppIcons.warning),
              ],
            ),
            Text(
              job.done
                  ? 'Taslaklara fotoğraf ekleyip İlanlarım bölümünden yayınlayabilirsin.'
                  : 'Yükleme yarım kaldı. Eklenmeyen satırları ayrı bir dosyayla yeniden yükleyebilirsin.',
              style: tt.body.copyWith(color: c.textSecondary),
            ),
            for (final e in job.errors)
              Text(
                [if (e.row != null) 'Satır ${e.row}', ?e.title, e.message].join(' • '),
                style: tt.bodySm.copyWith(color: c.text),
              ),
            if (job.failedCount > job.errors.length)
              Text(
                '+${fmtInt(job.failedCount - job.errors.length)} satır daha',
                style: tt.caption.copyWith(color: c.textMuted),
              ),
          ],
        ),
      );
    });
