import 'package:cached_network_image/cached_network_image.dart';
import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/icons.dart';

/// 12500 → "12.500"
String fmtInt(num v) => Fmt.count(v);

/// 12500 → "12.500 TL"
String fmtTl(num v) => '${Fmt.count(v)} TL';

/// Kuruşu varsa iki haneli: 25,5 → "25,50"; 9500 → "9.500"
String priceText(num v) => Fmt.number(v, decimals: v % 1 == 0 ? 0 : 2, trimZeros: false);

// ───────────────────────────────────────────────────────────── Tonlar
enum Tone { brand, gold, sky, danger, warning, success, neutral }

(Color bg, Color fg) toneColors(BuildContext context, Tone tone) {
  final c = context.c;
  return switch (tone) {
    Tone.brand => (c.brandSoft, c.brandText),
    Tone.gold => (c.goldSoft, c.goldText),
    Tone.sky => (c.skySoft, c.sky),
    Tone.danger => (c.dangerSoft, c.danger),
    Tone.warning => (c.warningSoft, c.warning),
    Tone.success => (c.successSoft, c.success),
    Tone.neutral => (c.fill, c.textSecondary),
  };
}

// ───────────────────────────────────────────────────────────── Dokunma
/// Basılınca hafifçe küçülen, dokunulabilir alan (fotoğraflı kartlar ve büyük karolar).
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, required this.onTap, this.label, this.onLongPress});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Ekran okuyucunun söylediği ad; verilmezse içerik okunur.
  final String? label;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down && widget.onTap != null) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: widget.onTap != null,
    label: widget.label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      child: AnimatedScale(
        scale: _down ? 0.975 : 1,
        duration: ThMotion.fast,
        curve: ThMotion.standard,
        child: widget.child,
      ),
    ),
  );
}

// ───────────────────────────────────────────────────────────── Küçük parçalar
/// Yumuşak zeminli simge kutusu.
class IconBox extends StatelessWidget {
  const IconBox(this.icon, {super.key, this.tone = Tone.brand, this.size = 44, this.round = false});

  final IconData icon;
  final Tone tone;
  final double size;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        shape: round ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: round ? null : BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, size: size * 0.5, color: fg),
    );
  }
}

class AppBadge extends StatelessWidget {
  const AppBadge(this.label, {super.key, this.tone = Tone.brand, this.icon, this.solid = false});

  final String label;
  final Tone tone;
  final IconData? icon;

  /// Fotoğraf üstünde okunaklı dolu hâl.
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = toneColors(context, tone);
    final (background, foreground) = switch ((solid, tone)) {
      (false, _) => (bg, fg),
      (true, Tone.gold) => (c.gold, c.onGold),
      (true, _) => (fg, context.isDark ? c.bg : Colors.white),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(color: background, borderRadius: ThRadius.brPill),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12.5, color: foreground), const SizedBox(width: 4)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tt.labelSm.copyWith(color: foreground, fontSize: 11.5, height: 1.1),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sayı balonu (okunmamış mesaj, yeni bildirim); sıfırken görünmez.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key, required this.child, this.offset = const Offset(9, -6)});

  final int count;
  final Widget child;

  /// Sayının sağ üst köşeye göre yeri (yuvarlak düğmelerde içeri alınır).
  final Offset offset;

  @override
  Widget build(BuildContext context) => Badge(
    isLabelVisible: count > 0,
    offset: offset,
    backgroundColor: context.c.danger,
    textColor: Colors.white,
    label: Text(count > 99 ? '99+' : '$count'),
    child: child,
  );
}

class IconLabel extends StatelessWidget {
  const IconLabel(this.icon, this.text, {super.key, this.color, this.size = 15, this.maxLines = 1});

  final IconData icon;
  final String text;
  final Color? color;
  final double size;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final col = color ?? context.c.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: size, color: col),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: context.tt.bodySm.copyWith(color: col),
          ),
        ),
      ],
    );
  }
}

/// Tek satırlık kısa yazı: sığmazsa kesilmek yerine biraz küçülür; [maxWidth] boyunu aşan yazının sonu kesilir.
class FitText extends StatelessWidget {
  const FitText(
    this.text, {
    super.key,
    required this.style,
    this.alignment = Alignment.centerLeft,
    this.maxWidth = 220,
  });

  final String text;
  final TextStyle style;
  final Alignment alignment;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
    ),
  );
}

/// Profil fotoğrafı; yoksa adın baş harfleri.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.name, {super.key, this.size = 44, this.verified = false, this.photo, this.online = false});

  final String name;
  final double size;
  final bool verified;
  final bool online;

  /// Profil fotoğrafının depodaki yolu.
  final String? photo;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final hue = c.chart[name.codeUnits.fold<int>(0, (a, b) => a + b) % c.chart.length];
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color.alphaBlend(hue.withValues(alpha: 0.16), c.surface),
              border: Border.all(color: hue.withValues(alpha: 0.4)),
            ),
            child: Text(
              TrText.initials(name.replaceAll('Vet. Hek. ', '')),
              textScaler: TextScaler.noScaling,
              style: context.tt.label.copyWith(color: hue, fontSize: size * 0.36, height: 1),
            ),
          ),
          if (photo != null)
            Positioned.fill(
              child: ClipOval(child: StoredImage(photo!, bucket: FileBucket.avatars, quiet: true)),
            ),
          if (verified)
            Positioned(
              right: -3,
              bottom: -3,
              child: Container(
                decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
                padding: const EdgeInsets.all(1.5),
                child: Icon(AppIcons.verified, size: size * 0.38, color: c.brandText),
              ),
            )
          else if (online)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: size * 0.28,
                height: size * 0.28,
                decoration: BoxDecoration(
                  color: const Color(0xFF22A861),
                  shape: BoxShape.circle,
                  border: Border.all(color: c.surface, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class Stars extends StatelessWidget {
  const Stars(this.rating, {super.key, this.count, this.size = 15});

  final double rating;
  final int? count;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(AppIcons.star, size: size, color: context.c.gold),
      const SizedBox(width: 4),
      Text(Fmt.rating(rating), style: context.tt.labelSm.copyWith(color: context.c.text)),
      if (count != null) ...[
        const SizedBox(width: 4),
        Text('($count)', style: context.tt.caption.copyWith(color: context.c.textMuted)),
      ],
    ],
  );
}

class DeltaBadge extends StatelessWidget {
  const DeltaBadge(this.delta, {super.key});

  final double delta;

  @override
  Widget build(BuildContext context) => AppBadge(
    delta == 0 ? 'Sabit' : Fmt.percent(delta.abs()),
    tone: delta > 0 ? Tone.success : (delta < 0 ? Tone.danger : Tone.neutral),
    icon: delta > 0 ? AppIcons.trendUp : (delta < 0 ? AppIcons.trendDown : null),
  );
}

/// Etiket solda, değer sağda.
class DetailLine extends StatelessWidget {
  const DetailLine(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(label, style: context.tt.body.copyWith(color: context.c.textSecondary)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(value, textAlign: TextAlign.right, style: context.tt.label),
        ),
      ],
    ),
  );
}

// ───────────────────────────────────────────────────────────── Görseller
/// Uygulamayla gelen fotoğraf (`Photos`).
class AssetPhoto extends StatelessWidget {
  const AssetPhoto(this.path, {super.key, this.fit = BoxFit.cover, this.alignment = Alignment.center});

  final String path;
  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Image.asset(
    path,
    fit: fit,
    alignment: alignment,
    gaplessPlayback: true,
    excludeFromSemantics: true,
    errorBuilder: (context, _, _) => ColoredBox(color: context.c.bgDeep),
  );
}

/// İnternetteki görselin kaynağı. İndirilen görsel telefonda saklanır, her açılışta internet harcamaz.
final remoteImageProvider = Provider<ImageProvider Function(String url)>((ref) => CachedNetworkImageProvider.new);

/// Dosya deposundaki herkese açık görsel (ilan fotoğrafı, profil fotoğrafı, kurum logosu).
class StoredImage extends ConsumerWidget {
  const StoredImage(
    this.path, {
    super.key,
    this.bucket = FileBucket.listingPhotos,
    this.small = false,
    this.quiet = false,
    this.fit = BoxFit.cover,
  });

  final String path;
  final FileBucket bucket;

  /// Kart boyundaki küçük kopya.
  final bool small;

  /// Yüklenemezse boş görsel simgesi yerine hiçbir şey gösterme.
  final bool quiet;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final url = ref.watch(fileStoreProvider).publicUrl(bucket, small ? thumbPath(path) : path);
    final blank = quiet ? const SizedBox.shrink() : ColoredBox(color: c.fill, child: const SizedBox.expand());
    return Image(
      image: ref.watch(remoteImageProvider)(url),
      fit: fit,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      frameBuilder: (context, child, frame, sync) => sync
          ? child
          : Stack(
              fit: StackFit.passthrough,
              children: [
                if (frame == null) blank,
                AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: ThMotion.base, child: child),
              ],
            ),
      errorBuilder: (context, _, _) => quiet
          ? blank
          : ColoredBox(
              color: c.fill,
              child: Center(child: Icon(AppIcons.image, color: c.textMuted)),
            ),
    );
  }
}
