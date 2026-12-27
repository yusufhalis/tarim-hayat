import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/device.dart';
import '../app/icons.dart';
import 'feedback.dart';
import 'sheets.dart';

/// Belgeyi kameradan, galeriden ya da dosyalardan aldırır; vazgeçilirse null döner.
/// Hata olursa nedenini gösterir. [shrink] için bkz. [readDoc].
Future<PickedDoc?> pickDocument(BuildContext context, {String title = 'Belge ekle', bool shrink = false}) async =>
    (await pickDocuments(context, limit: 1, title: title, shrink: shrink)).firstOrNull;

/// [pickDocument]'in galeriden tek seferde en çok [limit] fotoğraf alabilen hâli; vazgeçilirse boş liste.
Future<List<PickedDoc>> pickDocuments(
  BuildContext context, {
  required int limit,
  String title = 'Belge ekle',
  bool shrink = false,
}) async {
  final source = await pickOption<String>(
    context,
    title: title,
    subtitle: 'JPG, PNG ya da PDF; en fazla 10 MB',
    options: const {'kamera': 'Fotoğrafını çek', 'galeri': 'Galeriden seç', 'dosya': 'Dosyalardan seç'},
    icons: const {'kamera': AppIcons.camera, 'galeri': AppIcons.image, 'dosya': AppIcons.pdf},
  );
  if (source == null || !context.mounted) return const [];
  final docs = <PickedDoc>[];
  await runAction(context, () async {
    final files = switch (source) {
      'kamera' => [?await takePhoto()],
      'galeri' => await pickPhotos(limit: limit),
      _ => [?await pickDocumentFile()],
    };
    for (final file in files) {
      if (source == 'dosya') {
        docs.add(await readDoc(file, shrink: shrink));
      } else {
        // Galeri fotoğrafının adı .heic ya da .webp olabilir; türüne içeriğinden bakılır.
        final photo = await preparePhoto(await file.readAsBytes());
        docs.add((bytes: photo.full, extension: 'jpg', contentType: 'image/jpeg'));
      }
    }
  });
  return docs;
}

/// Fotoğraf kaynağını sorar ve en çok [limit] fotoğraf getirir; vazgeçilirse boş liste.
Future<List<XFile>> choosePhotos(BuildContext context, {int limit = 1, String title = 'Fotoğraf ekle'}) async {
  final source = await pickOption<String>(
    context,
    title: title,
    options: const {'kamera': 'Fotoğraf çek', 'galeri': 'Galeriden seç'},
    icons: const {'kamera': AppIcons.camera, 'galeri': AppIcons.image},
  );
  if (source == null || !context.mounted) return const [];
  var files = const <XFile>[];
  await runAction(
    context,
    () async => files = source == 'kamera' ? [?await takePhoto()] : await pickPhotos(limit: limit),
  );
  return files;
}

/// Özel depodaki belgeyi süreli bağlantıyla gösterir: fotoğraf uygulamada, PDF telefonun okuyucusunda açılır.
Future<void> showStoredDoc(
  BuildContext context, {
  required FileBucket bucket,
  required String path,
  required String title,
}) => showAppSheet<void>(context, (context) => _DocSheet(bucket: bucket, path: path, title: title));

class _DocSheet extends ConsumerStatefulWidget {
  const _DocSheet({required this.bucket, required this.path, required this.title});

  final FileBucket bucket;
  final String path;
  final String title;

  @override
  ConsumerState<_DocSheet> createState() => _DocSheetState();
}

class _DocSheetState extends ConsumerState<_DocSheet> {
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
    return AppSheet(
      title: widget.title,
      subtitle: 'Bağlantı 30 dakika geçerlidir',
      actions: [
        ActionButton(
          label: isPdf ? "PDF'i Aç" : 'Tarayıcıda Aç',
          icon: AppIcons.arrowUpRight,
          outlined: !isPdf,
          onPressed: url == null ? null : () => runAction(context, () => openLink(url)),
        ),
      ],
      child: _error != null
          ? EmptyState(title: 'Belge açılamadı', text: _error!, icon: AppIcons.warning, compact: true)
          : url == null
          ? const LoadingBox()
          : isPdf
          ? const EmptyState(
              title: 'PDF belgesi',
              text: 'Belgeyi telefonunun PDF okuyucusunda açabilirsin.',
              icon: AppIcons.pdf,
              compact: true,
            )
          : SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.55,
              child: ClipRRect(borderRadius: ThRadius.brMd, child: ZoomableImage(url)),
            ),
    );
  }
}

/// İki parmakla büyütülebilen internet görseli.
class ZoomableImage extends StatelessWidget {
  const ZoomableImage(this.url, {super.key});

  final String url;

  @override
  Widget build(BuildContext context) => InteractiveViewer(
    maxScale: 6,
    child: Image.network(
      url,
      fit: BoxFit.contain,
      loadingBuilder: (context, child, progress) => progress == null ? child : const LoadingBox(),
      errorBuilder: (context, _, _) => const EmptyState(
        title: 'Görsel gösterilemedi',
        text: 'Birazdan yeniden dene.',
        icon: AppIcons.image,
        compact: true,
      ),
    ),
  );
}
