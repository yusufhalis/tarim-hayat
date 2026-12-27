import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'parts.dart';

/// Şifre yenileme bağlantısı uygulamada açılırsa yeni şifrenin belirlendiği ekran.
class NewPasswordScreen extends ConsumerStatefulWidget {
  const NewPasswordScreen({super.key, this.code});

  /// Bağlantıdaki tek kullanımlık kod; oturumu Supabase'in kendi bağlantısı açtıysa yoktur.
  final String? code;

  @override
  ConsumerState<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends ConsumerState<NewPasswordScreen> with RunsOnce {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();

  /// Henüz kullanılmamış kod.
  late String? _code = widget.code;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final auth = ref.read(authRepositoryProvider);
    final password = _password.text;
    final ok = await runAction(context, () async {
      if (_code case final code?) {
        try {
          await auth.verifyEmailLink(code, recovery: true);
          _code = null;
        } on ValidationFailure {
          if (mounted) setState(() => _code = null);
          rethrow;
        }
      }
      await auth.changePassword(password);
    }, success: 'Yeni şifren kaydedildi.');
    if (!ok || !mounted) return;
    TextInput.finishAutofillContext();
    context.go('/ana-sayfa');
  }

  void _submit() {
    if (!busy && checkForm(_form)) once(_save);
  }

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(isSignedInProvider) || _code != null;
    return AuthPage(
      title: 'Yeni şifre belirle',
      subtitle: ready ? 'Bundan sonra girişte bu şifreyi kullanacaksın.' : 'Bu bağlantı artık kullanılamıyor.',
      children: [
        if (ready)
          AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: Form(
              key: _form,
              autovalidateMode: AutovalidateMode.onUserInteractionIfError,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 18,
                children: [
                  PasswordField('Yeni şifre', _password, isNew: true, onSubmitted: _submit),
                  SubmitButton('Şifreyi Kaydet', busy: busy, onPressed: _submit),
                ],
              ),
            ),
          )
        else ...[
          const Callout(
            title: 'Bağlantı geçersiz',
            text:
                'Bağlantının süresi dolmuş ya da daha önce kullanılmış. Giriş sayfasından "Şifremi unuttum" ile '
                'yenisini iste.',
            icon: AppIcons.warning,
            tone: Tone.warning,
          ),
          FilledButton(onPressed: () => openLogin(context), child: const Text('Giriş Sayfasına Dön')),
        ],
      ],
    );
  }
}
