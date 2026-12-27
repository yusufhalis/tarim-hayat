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
import '../../app/theme.dart';
import '../../kit/kit.dart';
import 'composer.dart';
import 'outbox.dart';

/// Sohbet ekinin süreli adresi. Sohbet kapanıp açılınca fotoğraf yeniden inmesin diye adres,
/// süresi dolmadan yenilenene kadar hatırlanır.
final _attachmentUrl = FutureProvider.autoDispose.family<String, String>((ref, path) async {
  final url = await ref.watch(fileStoreProvider).signedUrl(FileBucket.chatMedia, path);
  if (!ref.mounted) return url;
  final link = ref.keepAlive();
  final timer = Timer(const Duration(minutes: 25), () {
    link.close();
    ref.invalidateSelf();
  });
  ref.onDispose(timer.cancel);
  return url;
});

/// Balonun renkleri: zemin, yazı, saat ve kenar.
({Color bg, Color fg, Color soft, Color border}) _colors(BuildContext context, {required bool mine}) {
  final c = context.c;
  if (!mine) return (bg: c.surface, fg: c.text, soft: c.textMuted, border: c.border);
  return context.isDark
      ? (bg: c.brandSoft, fg: c.text, soft: c.textSecondary, border: c.brandSoftBorder)
      : (bg: c.brand, fg: c.onBrand, soft: c.onBrand.withValues(alpha: 0.78), border: c.brand);
}

/// Balonun çerçevesi. Art arda gelen mesajlardan yalnızca sonuncusunun köşesi sivridir.
class _Shell extends StatelessWidget {
  const _Shell({
    required this.mine,
    required this.child,
    this.tail = true,
    this.padding = const EdgeInsets.fromLTRB(13, 8, 11, 7),
    this.border,
    this.onLongPress,
  });

  final bool mine;
  final bool tail;
  final EdgeInsets padding;
  final Color? border;
  final VoidCallback? onLongPress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = _colors(context, mine: mine);
    const round = Radius.circular(18);
    final end = tail ? const Radius.circular(5) : round;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: math.min(MediaQuery.sizeOf(context).width * 0.8, 440)),
        child: Semantics(
          onLongPressHint: onLongPress == null ? null : 'mesaj seçenekleri',
          child: Material(
            color: colors.bg,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: border ?? colors.border),
              borderRadius: BorderRadius.only(
                topLeft: round,
                topRight: round,
                bottomLeft: mine ? round : end,
                bottomRight: mine ? end : round,
              ),
            ),
            child: InkWell(
              onLongPress: onLongPress,
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Mesajın saati ve iletilme işareti: tek tik gönderildi, çift tik okundu.
class _Meta extends StatelessWidget {
  const _Meta(this.text, {required this.color, this.icon, this.iconLabel});

  /// [last]: okunan son mesajsa "Okundu" yazıyla da söylenir.
  factory _Meta.of(ChatMessage m, {required Color color, required bool read, required bool last}) => m.isSending
      ? _Meta('Gönderiliyor…', color: color, icon: AppIcons.clock)
      : _Meta(
          last ? 'Okundu • ${Fmt.time(m.createdAt)}' : Fmt.time(m.createdAt),
          color: color,
          icon: m.isMine ? (read ? AppIcons.checks : AppIcons.check) : null,
          iconLabel: m.isMine ? (read ? 'okundu' : 'gönderildi') : null,
        );

  final String text;
  final Color color;
  final IconData? icon;
  final String? iconLabel;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(text, style: context.tt.caption.copyWith(fontSize: 11.5, height: 1.3, color: color)),
      if (icon != null)
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Icon(icon, size: 14, color: color, semanticLabel: iconLabel),
        ),
    ],
  );
}

/// Yazı ve saat: kısa mesajda saat yazının yanında durur, sığmazsa altına iner.
class _TextWithMeta extends StatelessWidget {
  const _TextWithMeta(this.text, {required this.color, required this.meta, this.italic = false});

  final String text;
  final Color color;
  final Widget meta;
  final bool italic;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Text.rich(
        TextSpan(
          text: text,
          children: [
            // Saatin yeri; satır içi parçayı Flutter yazı boyutuna göre kendisi büyütür.
            WidgetSpan(
              child: MediaQuery.withNoTextScaling(
                child: Visibility.maintain(
                  visible: false,
                  child: Padding(padding: const EdgeInsets.only(left: 12), child: meta),
                ),
              ),
            ),
          ],
        ),
        style: context.tt.body.copyWith(
          color: color,
          fontSize: 16,
          height: 1.38,
          fontStyle: italic ? FontStyle.italic : null,
        ),
      ),
      Positioned(right: 0, bottom: 0, child: meta),
    ],
  );
}

/// Yazı, fotoğraf, belge ya da silinmiş mesaj.
class MessageBubble extends StatelessWidget {
  const MessageBubble(
    this.message, {
    super.key,
    required this.read,
    required this.lastRead,
    required this.tail,
    required this.onLongPress,
  });

  final ChatMessage message;

  /// Karşı taraf okudu mu; [lastRead] okuduğu son mesaj mı?
  final bool read;
  final bool lastRead;
  final bool tail;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final colors = _colors(context, mine: m.isMine);
    final body = (m.body ?? '').trim();
    final path = m.deleted ? null : m.attachmentPath;
    final photo = path != null && m.type == MessageType.image;
    Widget meta(Color color) => _Meta.of(m, color: color, read: read, last: lastRead);
    Widget text(String value, {bool italic = false}) =>
        _TextWithMeta(value, color: italic ? colors.soft : colors.fg, italic: italic, meta: meta(colors.soft));
    return MergeSemantics(
      child: _Shell(
        mine: m.isMine,
        tail: tail,
        onLongPress: onLongPress,
        padding: photo ? const EdgeInsets.all(4) : const EdgeInsets.fromLTRB(13, 8, 11, 7),
        child: switch ((path, photo)) {
          (null, _) => m.deleted ? text('Mesaj silindi', italic: true) : text(body),
          (final path?, true) => _Photo(
            path: path,
            name: m.attachmentName ?? 'Fotoğraf',
            color: colors.soft,
            meta: body.isEmpty ? meta(Colors.white) : null,
            caption: body.isEmpty ? null : Padding(padding: const EdgeInsets.fromLTRB(9, 7, 7, 3), child: text(body)),
          ),
          (final path?, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _FileRow(name: m.attachmentName ?? 'Belge', path: path, color: colors.fg),
              const SizedBox(height: 6),
              if (body.isEmpty) Align(alignment: Alignment.centerRight, child: meta(colors.soft)) else text(body),
            ],
          ),
        },
      ),
    );
  }
}

/// Gönderilmekte olan dosya ya da gönderilemeyen mesaj; nedeni ve yeniden deneme düğmesi altındadır.
class UnsentBubble extends StatelessWidget {
  const UnsentBubble(this.item, {super.key, required this.onRetry, required this.onDiscard});

  final Unsent item;
  final VoidCallback onRetry;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final colors = _colors(context, mine: true);
    final file = item.file;
    final photo = file != null && file.extension != 'pdf';
    final failed = item.error != null;
    final meta = _Meta(
      failed ? 'Gönderilemedi' : 'Gönderiliyor…',
      color: photo ? Colors.white : colors.soft,
      icon: failed ? AppIcons.warning : AppIcons.clock,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _Shell(
          mine: true,
          border: failed ? c.danger : null,
          padding: photo ? const EdgeInsets.all(4) : const EdgeInsets.fromLTRB(13, 8, 11, 7),
          child: switch (file) {
            null => _TextWithMeta(item.text!, color: colors.fg, meta: meta),
            final file when photo => _PhotoFrame(
              meta: meta,
              child: Image.memory(file.bytes, fit: BoxFit.cover, semanticLabel: file.name),
            ),
            final file => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _FileRow(name: file.name, color: colors.fg),
                const SizedBox(height: 6),
                Align(alignment: Alignment.centerRight, child: meta),
              ],
            ),
          },
        ),
        if (item.error case final error?) ...[
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 40),
            child: Text(
              error,
              textAlign: TextAlign.right,
              style: context.tt.bodySm.copyWith(color: c.danger),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              TextButton(
                onPressed: onDiscard,
                style: TextButton.styleFrom(foregroundColor: c.textSecondary),
                child: const Text('Sil'),
              ),
              TextButton(onPressed: onRetry, child: const Text('Yeniden dene')),
            ],
          ),
        ],
      ],
    );
  }
}

/// Fotoğrafın sabit boylu yeri: görsel gelince liste kaymaz.
class _PhotoFrame extends StatelessWidget {
  const _PhotoFrame({required this.child, this.meta});

  final Widget child;
  final Widget? meta;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: SizedBox(
      width: 236,
      height: 236,
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          if (meta != null)
            Positioned(
              right: 7,
              bottom: 7,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5), borderRadius: ThRadius.brPill),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), child: meta),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Gelen ya da gönderilmiş fotoğraf; dokununca büyür.
class _Photo extends ConsumerWidget {
  const _Photo({required this.path, required this.name, required this.color, this.meta, this.caption});

  final String path;
  final String name;
  final Color color;
  final Widget? meta;
  final Widget? caption;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(_attachmentUrl(path));
    final failed = Center(
      child: IconButton(
        tooltip: 'Yeniden yükle',
        onPressed: () => ref.invalidate(_attachmentUrl(path)),
        icon: Icon(AppIcons.image, color: color, size: 28),
      ),
    );
    final frame = _PhotoFrame(
      meta: meta,
      child: switch (url) {
        AsyncValue(value: final link?) => GestureDetector(
          onTap: () => _openPhoto(context, url: link, name: name),
          child: Image(
            image: ref.watch(remoteImageProvider)(link),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            semanticLabel: name,
            errorBuilder: (_, _, _) => failed,
          ),
        ),
        AsyncValue(hasError: true, isLoading: false) => failed,
        _ => Center(
          child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: color)),
        ),
      },
    );
    if (caption == null) return frame;
    // Alttaki yazı fotoğraftan geniş olmasın.
    return SizedBox(
      width: 236,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [frame, caption!]),
    );
  }
}

/// Belge satırı; [path] verilirse dokununca telefonun okuyucusunda açılır.
class _FileRow extends ConsumerStatefulWidget {
  const _FileRow({required this.name, required this.color, this.path});

  final String name;
  final Color color;
  final String? path;

  @override
  ConsumerState<_FileRow> createState() => _FileRowState();
}

class _FileRowState extends ConsumerState<_FileRow> {
  bool _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    setState(() => _busy = true);
    await runAction(context, () async => openLink(await ref.read(_attachmentUrl(widget.path!).future)));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: widget.path == null ? null : _open,
    borderRadius: ThRadius.brSm,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: widget.color.withValues(alpha: 0.12), borderRadius: ThRadius.brSm),
            child: BusyIcon(AppIcons.pdf, busy: _busy, color: widget.color, size: 24),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              widget.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.tt.label.copyWith(color: widget.color),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Gün ayracı ve sistem bilgisi: ortada, küçük yazıyla.
class CenterNote extends StatelessWidget {
  const CenterNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 24),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(color: context.c.fill, borderRadius: ThRadius.brMd),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: context.tt.labelSm.copyWith(color: context.c.textSecondary),
      ),
    ),
  );
}

void _openPhoto(BuildContext context, {required String url, required String name}) => unawaited(
  Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      // Altındaki sohbet açık sayılır: liste yerinde durur, gelen mesajlar işlenir.
      opaque: false,
      transitionDuration: ThMotion.base,
      reverseTransitionDuration: ThMotion.fast,
      pageBuilder: (_, _, _) => _PhotoView(url: url, name: name),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
    ),
  ),
);

/// Tam ekran fotoğraf; iki parmakla büyür.
class _PhotoView extends ConsumerWidget {
  const _PhotoView({required this.url, required this.name});

  final String url;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget button(String tooltip, IconData icon, VoidCallback onPressed) => IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Colors.black.withValues(alpha: 0.5),
        foregroundColor: Colors.white,
        minimumSize: const Size.square(48),
      ),
      icon: Icon(icon, size: 21),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBars(dark: true),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            InteractiveViewer(
              maxScale: 6,
              child: Image(
                image: ref.watch(remoteImageProvider)(url),
                fit: BoxFit.contain,
                semanticLabel: name,
                errorBuilder: (_, _, _) => const Center(child: Icon(AppIcons.image, color: Colors.white70, size: 40)),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      button('Kapat', AppIcons.close, () => Navigator.of(context).pop()),
                      button(
                        'Tarayıcıda aç',
                        AppIcons.arrowUpRight,
                        () => unawaited(runAction(context, () => openLink(url))),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
