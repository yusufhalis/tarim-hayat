import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'parts.dart';

/// Kayıt e-postasındaki bağlantı uygulamada açılırsa: adres, düğmeye basınca onaylanır.
class ConfirmEmailScreen extends ConsumerStatefulWidget {
  const ConfirmEmailScreen({super.key, this.code});

  /// Bağlantıdaki tek kullanımlık kod.
  final String? code;

  @override
  ConsumerState<ConfirmEmailScreen> createState() => _ConfirmEmailScreenState();
}

class _ConfirmEmailScreenState extends ConsumerState<ConfirmEmailScreen> {
  late bool _valid = widget.code?.isNotEmpty ?? false;

  Future<void> _confirm() async {
    final ok = await runAction(context, () async {
      try {
        await ref.read(authRepositoryProvider).verifyEmailLink(widget.code!);
      } on ValidationFailure {
        if (mounted) setState(() => _valid = false);
        rethrow;
      }
    });
    if (ok && mounted) context.go('/ana-sayfa');
  }

  @override
  Widget build(BuildContext context) => AuthPage(
    title: 'E-postanı onayla',
    subtitle: _valid ? 'Son adım: düğmeye bas, hesabın açılsın.' : 'Bu bağlantı artık kullanılamıyor.',
    children: [
      if (_valid)
        ActionButton(label: 'E-postamı Onayla', icon: AppIcons.check, onPressed: _confirm)
      else ...[
        const Callout(
          title: 'Bağlantı geçersiz',
          text:
              'Bağlantının süresi dolmuş ya da daha önce kullanılmış. Giriş yapmayı dene; hesabın hâlâ '
              'onaylanmadıysa e-postana yeni bir bağlantı göndeririz.',
          icon: AppIcons.warning,
          tone: Tone.warning,
        ),
        FilledButton(onPressed: () => openLogin(context), child: const Text('Giriş Sayfasına Git')),
      ],
    ],
  );
}
