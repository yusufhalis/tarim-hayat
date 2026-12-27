import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/browser.dart';
import '../app/icons.dart';
import 'feedback.dart';
import 'form_dialog.dart';

/// Belge seçerken kabul edilen dosyalar.
const docGroup = XTypeGroup(label: 'Belge', extensions: ['jpg', 'jpeg', 'png', 'pdf'], mimeTypes: ['image/jpeg', 'image/png', 'application/pdf']);

/// Belge kovalarının dosya sınırı.
const _maxBytes = 10 * 1024 * 1024;

typedef PickedDoc = ({Uint8List bytes, String extension, String contentType});

/// Seçilen dosyayı yüklemeye hazırlar. [shrink] açıkken fotoğraf yeniden kodlanır; böylece
/// içindeki konum bilgisi karşı tarafa gitmez.
Future<PickedDoc> readDoc(XFile file, {bool shrink = false}) async {
  final ext = file.name.split('.').last.toLowerCase();
  if (!docGroup.extensions!.contains(ext)) throw const ValidationFailure(message: 'Yalnızca JPG, PNG ya da PDF yükleyebilirsin.');
  final tooBig = await file.length() > _maxBytes;
  if (ext == 'pdf') {
    if (tooBig) throw const ValidationFailure(message: 'Dosya en fazla 10 MB olabilir.');
    return (bytes: await file.readAsBytes(), extension: 'pdf', contentType: 'application/pdf');
  }
  final bytes = await file.readAsBytes();
  if (shrink || tooBig) return (bytes: (await preparePhoto(bytes)).full, extension: 'jpg', contentType: 'image/jpeg');
  return ext == 'png' ? (bytes: bytes, extension: 'png', contentType: 'image/png') : (bytes: bytes, extension: 'jpg', contentType: 'image/jpeg');
}

/// Özel depodaki belgeyi süreli bağlantıyla gösterir: fotoğraf pencerede, PDF yeni sekmede açılır.
Future<void> showStoredDoc(BuildContext context, {required FileBucket bucket, required String path, required String title}) =>
    showDialog<void>(context: context, builder: (context) => _DocDialog(bucket: bucket, path: path, title: title));

class _DocDialog extends ConsumerStatefulWidget {
  const _DocDialog({required this.bucket, required this.path, required this.title});

  final FileBucket bucket;
  final String path;
  final String title;

  @override
  ConsumerState<_DocDialog> createState() => _DocDialogState();
}

class _DocDialogState extends ConsumerState<_DocDialog> {
  String? _url;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final url = await ref.read(fileStoreProvider).signedUrl(widget.bucket, widget.path);
      if (mounted) setState(() => _url = url);
    } on Object catch (e) {
      if (mounted) setState(() => _error = AppFailure.from(e).message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPdf = widget.path.toLowerCase().endsWith('.pdf');
    final url = _url;
    return AppDialog(
      title: widget.title,
      subtitle: 'Bağlantı 30 dakika geçerlidir',
      icon: isPdf ? AppIcons.pdf : AppIcons.image,
      width: 720,
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Kapat')),
        FilledButton.icon(
          onPressed: url == null ? null : () => launchUrl(Uri.parse(url), webOnlyWindowName: '_blank'),
          icon: const Icon(AppIcons.arrowUpRight, size: 17),
          label: Text(isPdf ? 'PDF\'i Aç' : 'Yeni Sekmede Aç'),
        ),
      ],
      child: _error != null
          ? EmptyState(title: 'Belge açılamadı', text: _error!, icon: AppIcons.warning, compact: true)
          : url == null
              ? const LoadingBox()
              : isPdf
                  ? const EmptyState(title: 'PDF belgesi', text: 'Belgeyi yeni sekmede görüntüleyebilirsin.', icon: AppIcons.pdf, compact: true)
                  : SizedBox(
                      height: 460,
                      child: InteractiveViewer(
                        maxScale: 6,
                        child: Image.network(
                          url,
                          fit: BoxFit.contain,
                          loadingBuilder: (context, child, progress) => progress == null ? child : const LoadingBox(),
                          errorBuilder: (context, _, _) => const EmptyState(title: 'Görsel gösterilemedi', text: 'Belgeyi yeni sekmede açmayı dene.', icon: AppIcons.image, compact: true),
                        ),
                      ),
                    ),
    );
  }
}
