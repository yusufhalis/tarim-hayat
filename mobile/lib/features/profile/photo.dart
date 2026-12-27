import 'dart:async';
import 'dart:typed_data';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';

/// Kameradan ya da galeriden fotoğraf aldırır ve küçültür; vazgeçilirse null döner.
Future<Uint8List?> pickThumb(BuildContext context, {required String title}) async {
  final files = await choosePhotos(context, title: title);
  return files.isEmpty ? null : (await preparePhoto(await files.first.readAsBytes())).thumb;
}

/// Yerine yenisi konan dosyayı siler; silinemese de yeni dosya geçerlidir.
void dropOldFile(WidgetRef ref, FileBucket bucket, String? path) {
  if (path != null) unawaited(ref.read(fileStoreProvider).remove(bucket, [path]).onError<AppFailure>((_, _) {}));
}

/// Üyenin profil fotoğrafı; dokununca çekilir, galeriden seçilir ya da kaldırılır.
class AvatarPicker extends ConsumerStatefulWidget {
  const AvatarPicker(this.me, {super.key, this.size = 72});

  final AppUser me;
  final double size;

  @override
  ConsumerState<AvatarPicker> createState() => _AvatarPickerState();
}

class _AvatarPickerState extends ConsumerState<AvatarPicker> {
  bool _busy = false;

  Future<void> _choose() async {
    final old = widget.me.profile.summary.avatarPath;
    if (old == null) return _upload(null);
    await showActions(
      context,
      title: 'Profil fotoğrafı',
      actions: [
        SheetAction('Fotoğrafı değiştir', AppIcons.camera, () => _upload(old)),
        SheetAction('Fotoğrafı kaldır', AppIcons.trash, () => _remove(old), danger: true),
      ],
    );
  }

  Future<void> _upload(String? old) => runAction(context, () async {
    final photo = await pickThumb(context, title: 'Profil fotoğrafı');
    if (photo == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(accountProvider.notifier).apply((r) => r.setAvatar(photo));
      if (!mounted) return;
      dropOldFile(ref, FileBucket.avatars, old);
      showToast(context, 'Profil fotoğrafın güncellendi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  });

  Future<void> _remove(String old) => runAction(context, () async {
    await ref.read(accountProvider.notifier).apply((r) => r.update(avatarPath: ''));
    if (mounted) dropOldFile(ref, FileBucket.avatars, old);
  }, success: 'Profil fotoğrafın kaldırıldı.');

  @override
  Widget build(BuildContext context) {
    final s = widget.me.profile.summary;
    return Tooltip(
      message: 'Profil fotoğrafı',
      child: Pressable(
        onTap: _busy ? null : _choose,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            InitialsAvatar(s.displayName, size: widget.size, photo: s.avatarPath),
            if (_busy) const Positioned.fill(child: CircularProgressIndicator(strokeWidth: 3)),
            const Positioned(right: -4, bottom: -4, child: CameraDot()),
          ],
        ),
      ),
    );
  }
}

/// Görselin değiştirilebildiğini gösteren küçük kamera işareti.
class CameraDot extends StatelessWidget {
  const CameraDot({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        shape: BoxShape.circle,
        border: Border.all(color: c.border),
      ),
      child: Icon(AppIcons.camera, size: 15, color: c.brandText),
    );
  }
}
