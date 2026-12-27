import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';

/// İlana eklenen tek fotoğraf: hazırlanıyor, yükleniyor, yüklendi ya da yüklenemedi.
class TrayPhoto {
  TrayPhoto._(XFile this._file);
  TrayPhoto._saved(ListingPhoto photo)
    : _file = null,
      _record = {'path': photo.path, 'width': photo.width, 'height': photo.height};
  TrayPhoto._uploaded(JsonMap this._record) : _file = null;

  final XFile? _file;

  /// Küçültülmüş hâli; yükleme yeniden denenirse bir daha küçültülmez.
  PreparedPhoto? _ready;
  Uint8List? _preview;
  JsonMap? _record;
  AppFailure? _problem;

  /// Depodaki yolu; yüklenmediyse null.
  String? get path => _record?['path'] as String?;
  bool get isUploading => _record == null && _problem == null;
  bool get isFailed => _problem != null;

  /// Bozuk ya da çok büyük dosya yeniden denenmez.
  bool get canRetry => _problem != null && _problem is! ValidationFailure;
}

/// İlanın fotoğrafları. Seçilen fotoğraf küçültülüp hemen yüklenir; yüklenemeyen yerinde kalır ki
/// yeniden denensin.
class PhotoTray extends ChangeNotifier {
  /// [saved]: düzenlenen ilanın fotoğrafları; [uploaded]: yarım kalan formda yüklenmiş olanlar.
  PhotoTray(this._repository, this._files, {List<ListingPhoto> saved = const [], List<JsonMap> uploaded = const []})
    : photos = [for (final p in saved) TrayPhoto._saved(p), for (final p in uploaded) TrayPhoto._uploaded(p)],
      _saved = [for (final p in saved) p.path],
      _uploaded = {for (final p in uploaded) p['path'] as String};

  static const limit = 6;
  static const _maxBytes = 10 * 1024 * 1024;

  final ListingRepository _repository;
  final FileStore _files;

  /// İlki kapaktır.
  final List<TrayPhoto> photos;

  /// Düzenlenen ilanın eski fotoğrafları.
  final List<String> _saved;

  /// Bu formda yüklenen dosyalar; ilana girmeyenler silinir.
  final Set<String> _uploaded;

  Future<void> _turn = Future.value();
  bool _closed = false;

  /// Tablodan yüklenen ilanda sınırdan çok fotoğraf olabilir.
  int get room => math.max(0, limit - photos.length);
  int get uploading => photos.where((p) => p.isUploading).length;
  int get failed => photos.where((p) => p.isFailed).length;
  String? get cover => photos.firstOrNull?.path;

  /// Son yüklenemeyen fotoğrafın nedeni.
  String? get problem => photos.where((p) => p.isFailed).lastOrNull?._problem?.message;

  /// `create_listing` gövdesindeki kayıtlar.
  List<JsonMap> get records => [for (final p in photos) ?p._record];

  bool get isChanged {
    if (photos.length != _saved.length) return true;
    return photos.indexed.any((e) => e.$2.path != _saved[e.$1]);
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }

  void _changed() {
    if (!_closed) notifyListeners();
  }

  void add(List<XFile> files) {
    for (final photo in files.take(room).map(TrayPhoto._).toList()) {
      photos.add(photo);
      unawaited(_upload(photo));
    }
    _changed();
  }

  void retry(TrayPhoto photo) {
    photo._problem = null;
    unawaited(_upload(photo));
    _changed();
  }

  void remove(TrayPhoto photo) {
    photos.remove(photo);
    _changed();
  }

  /// [photo]'yu listede [target]'ın yerine koyar; aradakiler kayar.
  void move(TrayPhoto photo, TrayPhoto target) {
    final to = photos.indexOf(target);
    if (photo == target || to < 0 || !photos.remove(photo)) return;
    photos.insert(to, photo);
    _changed();
  }

  Future<void> _upload(TrayPhoto photo) async {
    try {
      // Küçültme çok bellek ister: fotoğraflar sırayla küçülür, yüklemeler birbirini beklemez.
      final turn = _turn.then((_) => _prepare(photo));
      _turn = turn.then((_) {}, onError: (_) {});
      await turn;
      final ready = photo._ready;
      if (ready == null || !_has(photo)) return;
      final record = await _repository.uploadPhoto(
        full: ready.full,
        thumb: ready.thumb,
        width: ready.width,
        height: ready.height,
      );
      final path = record['path'] as String;
      // Yüklenirken fotoğraf kaldırıldıysa ya da sayfadan çıkıldıysa dosyası ortada kalmasın.
      if (!_has(photo)) return _delete({path});
      _uploaded.add(path);
      photo
        .._record = record
        .._ready = null;
    } on Object catch (e) {
      photo._problem = AppFailure.from(e);
    }
    _changed();
  }

  Future<void> _prepare(TrayPhoto photo) async {
    if (photo._ready != null || !_has(photo)) return;
    if (await photo._file!.length() > _maxBytes) {
      throw const ValidationFailure(message: 'Her fotoğraf en fazla 10 MB olabilir.');
    }
    final bytes = await photo._file.readAsBytes();
    // Küçültme sürerken de fotoğraf görünsün.
    photo._preview = bytes;
    _changed();
    final ready = await preparePhoto(bytes);
    photo
      .._ready = ready
      .._preview = ready.thumb;
    _changed();
  }

  bool _has(TrayPhoto photo) => !_closed && photos.contains(photo);

  /// İlan kaydedildi: ilana girmeyen dosyalar silinir.
  void deleteUnused() => _delete({..._uploaded, ..._saved}.difference({for (final p in photos) p.path}));

  /// Form kaydedilmeden kapandı: bu formda yüklenenler silinir.
  void deleteUploaded() => _delete(_uploaded);

  void _delete(Set<String> paths) {
    if (paths.isEmpty) return;
    unawaited(
      _files
          .remove(FileBucket.listingPhotos, [
            for (final p in paths) ...[p, thumbPath(p)],
          ])
          .catchError((Object _) {}),
    );
  }
}

/// 2. adım: kamera ve galeriden fotoğraf, sıralama, kapak seçimi.
class PhotoStep extends StatefulWidget {
  const PhotoStep(this.tray, {super.key, required this.pick});

  final PhotoTray tray;

  /// Verilen kamera ya da galeri açma işini çalıştırır.
  final Future<List<XFile>> Function(Future<List<XFile>> Function() open) pick;

  @override
  State<PhotoStep> createState() => _PhotoStepState();
}

class _PhotoStepState extends State<PhotoStep> {
  /// Kamera ya da galeri açıkken düğmeler ikinci kez çalışmaz.
  bool _open = false;

  Future<void> _add(Future<List<XFile>> Function() open) async {
    if (_open) return;
    _open = true;
    await runAction(context, () async => widget.tray.add(await widget.pick(open)));
    _open = false;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.tray,
    builder: (context, _) {
      final c = context.c;
      final tt = context.tt;
      final tray = widget.tray;
      final full = tray.room == 0;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Row(
            children: [
              Expanded(child: Text('Fotoğraf Ekle', style: tt.h3.copyWith(fontSize: 19))),
              AppBadge('${tray.photos.length}/${PhotoTray.limit}', tone: full ? Tone.brand : Tone.neutral),
            ],
          ),
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: _SourceButton(
                  'Fotoğraf Çek',
                  AppIcons.camera,
                  onTap: full ? null : () => _add(() async => [?await takePhoto()]),
                ),
              ),
              Expanded(
                child: _SourceButton(
                  'Galeriden Seç',
                  AppIcons.image,
                  onTap: full ? null : () => _add(() => pickPhotos(limit: tray.room)),
                ),
              ),
            ],
          ),
          Text(
            full ? 'Fotoğraf sınırına ulaştın.' : 'JPG veya PNG, en fazla ${PhotoTray.limit} adet, her biri 10 MB',
            textAlign: TextAlign.center,
            style: tt.bodySm.copyWith(color: c.textSecondary),
          ),
          if (tray.photos.isNotEmpty) _PhotoGrid(tray),
          if (tray.photos.length > 1)
            Text(
              'Sırayı değiştirmek için fotoğrafı basılı tutup sürükle.',
              textAlign: TextAlign.center,
              style: tt.bodySm.copyWith(color: c.textSecondary),
            ),
          if (tray.problem case final problem?)
            Callout(
              title: '${tray.failed} fotoğraf yüklenemedi',
              text: problem,
              icon: AppIcons.warning,
              tone: Tone.danger,
            ),
          const Callout(
            title: 'İpucu',
            text: 'Net, gündüz çekilmiş 4-6 fotoğraf ve doğru bilgiler ilanını öne çıkarır.',
            icon: AppIcons.sparkle,
            tone: Tone.gold,
          ),
        ],
      );
    },
  );
}

class _SourceButton extends StatelessWidget {
  const _SourceButton(this.label, this.icon, {required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: Panel(
          color: c.brandSoft,
          borderColor: c.brandSoftBorder,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 20),
          onTap: onTap,
          child: Column(
            spacing: 8,
            children: [
              Icon(icon, size: 36, color: c.brandText),
              FitText(
                label,
                alignment: Alignment.center,
                style: context.tt.label.copyWith(color: c.brandText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// İki sütunlu fotoğraflar; basılı tutup sürükleyince sıra değişir.
class _PhotoGrid extends StatelessWidget {
  const _PhotoGrid(this.tray);

  final PhotoTray tray;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = 12.0;
      final width = (box.maxWidth - gap) / 2;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final (i, photo) in tray.photos.indexed)
            DragTarget<TrayPhoto>(
              key: ObjectKey(photo),
              onWillAcceptWithDetails: (drag) {
                tray.move(drag.data, photo);
                return true;
              },
              builder: (context, _, _) => LongPressDraggable<TrayPhoto>(
                data: photo,
                delay: const Duration(milliseconds: 300),
                feedback: SizedBox(
                  width: width,
                  child: Opacity(opacity: 0.9, child: _PhotoFrame(photo)),
                ),
                childWhenDragging: SizedBox(
                  width: width,
                  child: Opacity(opacity: 0.35, child: _PhotoFrame(photo)),
                ),
                child: SizedBox(
                  width: width,
                  child: _PhotoTile(tray, photo, isCover: i == 0),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _PhotoFrame extends StatelessWidget {
  const _PhotoFrame(this.photo);

  final TrayPhoto photo;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 4 / 3,
    child: ClipRRect(
      borderRadius: ThRadius.brMd,
      child: switch (photo) {
        TrayPhoto(:final _preview?) => Image.memory(
          _preview,
          fit: BoxFit.cover,
          cacheWidth: 480,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          errorBuilder: (context, _, _) => const _Blank(),
        ),
        TrayPhoto(:final path?) => StoredImage(path, small: true),
        _ => const _Blank(),
      },
    ),
  );
}

class _Blank extends StatelessWidget {
  const _Blank();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.c.fill,
    child: Center(child: Icon(AppIcons.image, size: 30, color: context.c.textMuted)),
  );
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile(this.tray, this.photo, {required this.isCover});

  final PhotoTray tray;
  final TrayPhoto photo;
  final bool isCover;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: isCover ? 'Kapak fotoğrafı' : 'Fotoğraf',
    child: Stack(
      children: [
        _PhotoFrame(photo),
        if (photo.isUploading || photo.isFailed)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: photo.isFailed ? 0.62 : 0.42),
                borderRadius: ThRadius.brMd,
              ),
              child: Center(
                child: photo.isUploading
                    ? const SizedBox.square(
                        dimension: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: Colors.white,
                          semanticsLabel: 'Fotoğraf yükleniyor',
                        ),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Yüklenemedi', style: context.tt.labelSm.copyWith(color: Colors.white)),
                          if (photo.canRetry)
                            _PhotoButton('Yeniden dene', onTap: () => tray.retry(photo), highlight: true),
                        ],
                      ),
              ),
            ),
          ),
        if (isCover)
          const Positioned(left: 8, bottom: 8, child: AppBadge('Kapak', solid: true))
        else if (!photo.isFailed)
          Positioned(
            left: 0,
            bottom: 0,
            child: _PhotoButton('Kapak yap', onTap: () => tray.move(photo, tray.photos.first)),
          ),
        Positioned(
          right: 0,
          top: 0,
          child: IconButton(
            tooltip: 'Kaldır',
            onPressed: () => tray.remove(photo),
            icon: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), shape: BoxShape.circle),
              child: const Icon(AppIcons.close, size: 16, color: Colors.white),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Fotoğraf üstündeki yazılı düğme; dokunma alanı görünenden büyüktür.
class _PhotoButton extends StatelessWidget {
  const _PhotoButton(this.label, {required this.onTap, this.highlight = false});

  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Container(
          constraints: const BoxConstraints(minHeight: 28),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            color: highlight ? Colors.white : Colors.black.withValues(alpha: 0.55),
            borderRadius: ThRadius.brPill,
          ),
          child: Text(
            label,
            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
            style: context.tt.labelSm.copyWith(color: highlight ? Colors.black87 : Colors.white),
          ),
        ),
      ),
    ),
  );
}
