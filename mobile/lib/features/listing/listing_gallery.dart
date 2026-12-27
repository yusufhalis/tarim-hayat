import 'dart:async';
import 'dart:math' as math;

import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../kit/kit.dart';

/// İlan sayfasının başlığı: ekranın kenarlarına uzanan görsel, altında içerik yaprağının yuvarlak
/// üst kenarı. Kaydırınca ilanın adını ve fiyatını gösteren düz çubuğa dönüşür.
class ListingHeader extends SliverPersistentHeaderDelegate {
  const ListingHeader({
    required this.title,
    required this.price,
    required this.visual,
    required this.hasPhoto,
    required this.top,
    required this.height,
    required this.onBack,
    required this.actions,
  });

  /// Yaprağın görselin üstüne bindiği pay.
  static const lip = 24.0;

  final String title;
  final String price;
  final Widget visual;

  /// Fotoğraf yoksa zemin açık renktir; düğmeler baştan düz çizilir.
  final bool hasPhoto;

  /// Durum çubuğunun yüksekliği.
  final double top;
  final double height;
  final VoidCallback onBack;

  /// Sağdaki düğmeler; verilen değer çubuğun ne kadar belirdiğidir (0–1).
  final List<Widget> Function(double solid) actions;

  @override
  double get maxExtent => math.max(height, minExtent);
  @override
  double get minExtent => top + kToolbarHeight;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final c = context.c;
    final tt = context.tt;
    final t = maxExtent == minExtent ? 1.0 : (shrink / (maxExtent - minExtent)).clamp(0.0, 1.0);
    // Çubuk, görsel kaybolmaya yaklaşınca belirir.
    final bar = Curves.easeIn.transform(((t - 0.6) / 0.4).clamp(0.0, 1.0));
    final solid = hasPhoto ? bar : 1.0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: solid > 0.5 && !context.isDark ? systemBars(dark: false) : barsOverPhoto(context),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: ClipRect(
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: -shrink * 0.35,
                      height: maxExtent,
                      child: IgnorePointer(ignoring: bar > 0.5, child: visual),
                    ),
                    if (hasPhoto)
                      const Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        height: 130,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0x8006100A), Color(0x0006100A)],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              // İçerikle arasında ince çizgi kalmasın diye bir piksel aşağı taşar.
              bottom: bar > 0 ? 0 : -1,
              height: lip,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(lip)),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.surface.withValues(alpha: bar),
                    border: Border(
                      bottom: BorderSide(color: c.borderSoft.withValues(alpha: bar * c.borderSoft.a)),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 10,
              right: 10,
              top: top,
              height: kToolbarHeight,
              child: Row(
                spacing: 8,
                children: [
                  GlassButton(icon: AppIcons.arrowLeft, tooltip: 'Geri', solid: solid, onTap: onBack),
                  Expanded(
                    child: ExcludeSemantics(
                      excluding: bar < 0.5,
                      child: Opacity(
                        opacity: bar,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.bodySm.copyWith(color: c.textSecondary, height: 1.25),
                            ),
                            FitText(price, style: tt.label.copyWith(color: c.brandText, fontSize: 15.5, height: 1.25)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  ...actions(solid),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(ListingHeader old) => true;
}

/// Fotoğrafın üstünde cam gibi duran yuvarlak düğme; [solid] büyüdükçe düz zeminli hâline döner.
class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.solid = 0,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double solid;

  /// Simgenin sabit rengi (dolu kalp gibi).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Color.lerp(const Color(0x57000000), c.fill, solid),
        shape: CircleBorder(side: BorderSide(color: Color.lerp(const Color(0x33FFFFFF), c.borderSoft, solid)!)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 44,
            child: AnimatedSwitcher(
              duration: ThMotion.base,
              switchInCurve: ThMotion.spring,
              transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
              child: Icon(
                icon,
                key: ValueKey(icon),
                size: 21,
                color: color ?? Color.lerp(Colors.white, c.textStrong, solid),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kartlardan bilinen küçük kopya görünürken büyük fotoğraf iner.
class _Photo extends StatelessWidget {
  const _Photo(this.path, {this.fit = BoxFit.cover});

  final String path;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      StoredImage(path, small: true, fit: fit, quiet: fit == BoxFit.contain),
      StoredImage(path, fit: fit, quiet: true),
    ],
  );
}

/// Yana kaydırılan fotoğraflar; dokununca tam ekran açılır.
class PhotoGallery extends StatefulWidget {
  const PhotoGallery(this.photos, {super.key});

  /// Fotoğrafların depodaki yolları (en az bir tane).
  final List<String> photos;

  @override
  State<PhotoGallery> createState() => _PhotoGalleryState();
}

class _PhotoGalleryState extends State<PhotoGallery> {
  final _pages = PageController();
  int _i = 0;

  @override
  void didUpdateWidget(PhotoGallery old) {
    super.didUpdateWidget(old);
    _i = math.min(_i, widget.photos.length - 1);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _open() => unawaited(
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        transitionDuration: ThMotion.base,
        reverseTransitionDuration: ThMotion.fast,
        transitionsBuilder: (context, animation, _, child) => FadeTransition(opacity: animation, child: child),
        pageBuilder: (context, _, _) => _Viewer(
          widget.photos,
          start: _i,
          // Tam ekrandan dönünce galeri son bakılan fotoğrafta kalır.
          onPage: (i) => _pages.hasClients ? _pages.jumpToPage(i) : null,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      PageView.builder(
        controller: _pages,
        itemCount: widget.photos.length,
        onPageChanged: (i) => setState(() => _i = i),
        itemBuilder: (context, i) => Semantics(
          button: true,
          label: '${i + 1}. fotoğrafı büyüt',
          child: GestureDetector(onTap: _open, child: _Photo(widget.photos[i])),
        ),
      ),
      if (widget.photos.length > 1)
        Positioned(
          right: 14,
          bottom: ListingHeader.lip + 12,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: ThRadius.brPill),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(AppIcons.image, size: 15, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(
                    '${_i + 1}/${widget.photos.length}',
                    style: context.tt.labelSm.copyWith(color: Colors.white, height: 1.1),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

/// Tam ekran fotoğraflar: yana kaydırınca sıradaki, iki parmakla ya da iki dokunuşla yakınlaşma,
/// aşağı çekince kapanma.
class _Viewer extends StatefulWidget {
  const _Viewer(this.photos, {required this.start, required this.onPage});

  final List<String> photos;
  final int start;
  final ValueChanged<int> onPage;

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  static const _thumb = 64.0;
  static const _gap = 8.0;

  late final _pages = PageController(initialPage: widget.start);
  final _strip = ScrollController();
  late int _i = widget.start;
  bool _zoomed = false;
  int _fingers = 0;

  /// Yakınlaştırılmış fotoğrafta ve iki parmakla dokunurken sayfa kaymaz.
  bool get _locked => _zoomed || _fingers > 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(jump: true));
  }

  @override
  void dispose() {
    _pages.dispose();
    _strip.dispose();
    super.dispose();
  }

  void _touch(int change) {
    final was = _locked;
    _fingers += change;
    if (_locked != was) setState(() {});
  }

  /// Seçili küçük resmi satırın ortasına getirir.
  void _reveal({bool jump = false}) {
    if (!_strip.hasClients) return;
    final at = _strip.position;
    final to = (_i * (_thumb + _gap) + _thumb / 2 + kGutter - at.viewportDimension / 2).clamp(0.0, at.maxScrollExtent);
    if (jump) {
      _strip.jumpTo(to);
    } else {
      unawaited(_strip.animateTo(to, duration: ThMotion.base, curve: ThMotion.standard));
    }
  }

  void _changed(int i) {
    setState(() => _i = i);
    _reveal();
    widget.onPage(i);
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    final safe = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBars(dark: true).copyWith(systemNavigationBarIconBrightness: Brightness.light),
      child: Material(
        color: Colors.black,
        child: Column(
          children: [
            SizedBox(height: safe.top),
            SizedBox(
              height: kToolbarHeight,
              child: Row(
                children: [
                  const SizedBox(width: 10),
                  GlassButton(icon: AppIcons.close, tooltip: 'Kapat', onTap: () => Navigator.of(context).pop()),
                  Expanded(
                    child: Text(
                      '${_i + 1} / ${photos.length}',
                      textAlign: TextAlign.center,
                      style: context.tt.label.copyWith(color: Colors.white, fontSize: 15),
                    ),
                  ),
                  // Sayaç, soldaki düğmeye rağmen ortada dursun.
                  const SizedBox(width: 54),
                ],
              ),
            ),
            Expanded(
              child: Listener(
                onPointerDown: (_) => _touch(1),
                onPointerUp: (_) => _touch(-1),
                onPointerCancel: (_) => _touch(-1),
                child: Dismissible(
                  key: const ValueKey('foto'),
                  direction: _locked ? DismissDirection.none : DismissDirection.vertical,
                  dismissThresholds: const {DismissDirection.down: 0.22, DismissDirection.up: 0.22},
                  resizeDuration: null,
                  onDismissed: (_) => Navigator.of(context).pop(),
                  child: PageView.builder(
                    controller: _pages,
                    physics: _locked ? const NeverScrollableScrollPhysics() : null,
                    itemCount: photos.length,
                    onPageChanged: _changed,
                    itemBuilder: (context, i) =>
                        _ZoomPhoto(photos[i], onZoom: (zoomed) => setState(() => _zoomed = zoomed)),
                  ),
                ),
              ),
            ),
            if (photos.length > 1)
              SizedBox(
                height: _thumb + 24,
                child: Center(
                  child: ListView.separated(
                    controller: _strip,
                    shrinkWrap: true,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: kGutter, vertical: 12),
                    itemCount: photos.length,
                    separatorBuilder: (_, _) => const SizedBox(width: _gap),
                    itemBuilder: (context, i) => Pressable(
                      label: '${i + 1}. fotoğraf',
                      onTap: () => _pages.animateToPage(i, duration: ThMotion.base, curve: ThMotion.standard),
                      child: AnimatedContainer(
                        duration: ThMotion.fast,
                        width: _thumb,
                        foregroundDecoration: BoxDecoration(
                          borderRadius: ThRadius.brSm,
                          border: Border.all(
                            color: i == _i ? Colors.white : const Color(0x33FFFFFF),
                            width: i == _i ? 2.4 : 1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: ThRadius.brSm,
                          child: AnimatedOpacity(
                            duration: ThMotion.fast,
                            opacity: i == _i ? 1 : 0.6,
                            child: StoredImage(photos[i], small: true),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            SizedBox(height: safe.bottom),
          ],
        ),
      ),
    );
  }
}

class _ZoomPhoto extends StatefulWidget {
  const _ZoomPhoto(this.path, {required this.onZoom});

  final String path;
  final ValueChanged<bool> onZoom;

  @override
  State<_ZoomPhoto> createState() => _ZoomPhotoState();
}

class _ZoomPhotoState extends State<_ZoomPhoto> with SingleTickerProviderStateMixin {
  static const _scale = 2.5;

  final _view = TransformationController();
  late final _motion = AnimationController(vsync: this, duration: ThMotion.base);
  Animation<Matrix4>? _move;
  Offset _at = Offset.zero;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _view.addListener(_check);
    _motion.addListener(() => _view.value = _move!.value);
  }

  @override
  void dispose() {
    _motion.dispose();
    _view.dispose();
    super.dispose();
  }

  void _check() {
    final zoomed = _view.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed == _zoomed) return;
    setState(() => _zoomed = zoomed);
    widget.onZoom(zoomed);
  }

  /// Dokunulan noktayı yakınlaştırır; yakınsa eski hâline döner.
  void _toggle() {
    final to = _zoomed
        ? Matrix4.identity()
        : (Matrix4.diagonal3Values(_scale, _scale, 1)
            ..setTranslationRaw(_at.dx * (1 - _scale), _at.dy * (1 - _scale), 0));
    _move = _motion.drive(Matrix4Tween(begin: _view.value, end: to).chain(CurveTween(curve: ThMotion.standard)));
    unawaited(_motion.forward(from: 0));
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onDoubleTapDown: (d) => _at = d.localPosition,
    onDoubleTap: _toggle,
    child: InteractiveViewer(
      transformationController: _view,
      maxScale: 5,
      minScale: 1,
      panEnabled: _zoomed,
      onInteractionStart: (_) => _motion.stop(),
      child: SizedBox.expand(child: _Photo(widget.path, fit: BoxFit.contain)),
    ),
  );
}
