import 'dart:async';

import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'outbox.dart';

/// Mesaj yazma satırı: ek, yazı ve gönder.
class Composer extends ConsumerStatefulWidget {
  const Composer(this.chatId, {super.key, required this.onSent});

  final String chatId;

  /// Mesaj yola çıkınca çalışır (liste en alta iner).
  final VoidCallback onSent;

  @override
  ConsumerState<Composer> createState() => _ComposerState();
}

class _ComposerState extends ConsumerState<Composer> {
  late final _input = TextEditingController(text: _outbox.draft);

  /// Seçilen fotoğraf küçültülürken.
  bool _preparing = false;

  Outbox get _outbox => ref.read(outboxProvider(widget.chatId).notifier);

  @override
  void initState() {
    super.initState();
    _input.addListener(() => _outbox.draft = _input.text);
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    unawaited(_outbox.sendText(text));
    widget.onSent();
  }

  Future<void> _attach() async {
    final source = await pickOption<String>(
      context,
      title: 'Fotoğraf veya PDF gönder',
      options: const {'kamera': 'Fotoğraf çek', 'galeri': 'Galeriden seç', 'dosya': 'Belge seç (PDF, JPG, PNG)'},
      icons: const {'kamera': AppIcons.camera, 'galeri': AppIcons.image, 'dosya': AppIcons.pdf},
    );
    if (source == null || !mounted) return;
    // Fotoğraf hazırlanırken sohbetten çıkılsa da gönderilir.
    final outbox = _outbox;
    void send(OutgoingFile file) {
      unawaited(outbox.sendFile(file));
      if (mounted) widget.onSent();
    }

    setState(() => _preparing = true);
    await runAction(context, () async {
      if (source == 'dosya') {
        if (await pickDocumentFile() case final file?) send(await _document(file));
        return;
      }
      for (final photo in source == 'kamera' ? [?await takePhoto()] : await pickPhotos(limit: 5)) {
        final ready = await preparePhoto(await photo.readAsBytes());
        send((bytes: ready.full, name: 'Fotoğraf.jpg', extension: 'jpg', contentType: 'image/jpeg'));
      }
    });
    if (mounted) setState(() => _preparing = false);
  }

  /// Belge kendi adıyla gider; sunucu en çok 200 harflik ad kabul eder.
  Future<OutgoingFile> _document(XFile file) async {
    final doc = await readDoc(file, shrink: true);
    final name = file.name.substring(0, file.name.lastIndexOf('.')).characters.take(190);
    return (bytes: doc.bytes, name: '$name.${doc.extension}', extension: doc.extension, contentType: doc.contentType);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    const round = BorderRadius.all(Radius.circular(24));
    return ComposerBar(
      padding: const EdgeInsets.fromLTRB(6, 8, 10, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          IconButton(
            tooltip: 'Fotoğraf veya PDF gönder',
            onPressed: _preparing ? null : _attach,
            icon: BusyIcon(AppIcons.attach, busy: _preparing),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: TextField(
              controller: _input,
              minLines: 1,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [LengthLimitingTextInputFormatter(4000)],
              decoration: InputDecoration(
                hintText: 'Mesaj yaz...',
                fillColor: c.fill,
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                enabledBorder: const OutlineInputBorder(
                  borderRadius: round,
                  borderSide: BorderSide(color: Colors.transparent),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: round,
                  borderSide: BorderSide(color: c.borderStrong),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder(
            valueListenable: _input,
            builder: (context, value, _) => IconButton.filled(
              tooltip: 'Gönder',
              onPressed: value.text.trim().isEmpty ? null : _send,
              style: IconButton.styleFrom(
                minimumSize: const Size.square(48),
                shape: const CircleBorder(),
                backgroundColor: c.brand,
                foregroundColor: c.onBrand,
                disabledBackgroundColor: c.fill,
                disabledForegroundColor: c.textMuted,
              ),
              icon: const Icon(AppIcons.send, size: 21),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ekranın altındaki satırın zemini; klavye açılınca üstünde durur.
class ComposerBar extends StatelessWidget {
  const ComposerBar({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 14, 20, 14)});

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final safe = keyboard > 0 ? 0.0 : MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.c.surface,
          border: Border(top: BorderSide(color: context.c.border)),
        ),
        child: Padding(
          padding: padding + EdgeInsets.only(bottom: safe),
          child: child,
        ),
      ),
    );
  }
}

/// İş sürerken yerini dönen halkaya bırakan simge.
class BusyIcon extends StatelessWidget {
  const BusyIcon(this.icon, {super.key, required this.busy, this.color, this.size = 23});

  final IconData icon;
  final bool busy;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shade = color ?? context.c.brandText;
    return busy
        ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: shade))
        : Icon(icon, size: size, color: shade);
  }
}
