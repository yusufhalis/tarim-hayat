import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/device.dart';
import '../../kit/kit.dart';
import 'parts.dart';

/// Giriş: e-posta ve şifreyle ya da (sunucuda açıksa) telefona gelen kodla.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.next});

  /// Girişten sonra açılacak adres; verilmezse gelinen sayfaya dönülür.
  final String? next;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> with LeavesWhenSignedIn, RunsOnce {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  /// 0 telefon, 1 e-posta; seçilmediyse null.
  int? _mode;

  /// SMS kodu gönderilen numara.
  String? _sentTo;

  @override
  String? get next => widget.next;

  AuthRepository get _auth => ref.read(authRepositoryProvider);

  @override
  void dispose() {
    for (final t in [_phone, _email, _password]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<bool> _sendCode() async {
    final phone = Validators.normalizePhone(_phone.text)!;
    final sent = await runAction(context, () => _auth.sendLoginCode(phone));
    if (sent && mounted) setState(() => _sentTo = phone);
    return sent;
  }

  void _submit({required bool byPhone}) {
    if (busy || !checkForm(_form)) return;
    once(byPhone ? _sendCode : () => runAction(context, () => _auth.signInWithPassword(_email.text, _password.text)));
  }

  Future<void> _forgot() async {
    final sent = await saveSheet(
      context,
      title: 'Şifreni mi unuttun?',
      subtitle: 'E-posta adresine yeni şifre bağlantısı gönderelim.',
      note: 'Yeni şifreni o bağlantının açtığı sayfada belirlersin; sonra buraya dönüp giriş yaparsın.',
      submit: 'Bağlantı Gönder',
      fields: [
        FieldSpec(
          'email',
          'E-posta',
          initial: _email.text.trim(),
          hint: 'ornek@eposta.com',
          keyboard: TextInputType.emailAddress,
          validator: Validators.email,
        ),
      ],
      onSave: (v, _) => _auth.sendPasswordReset(v['email']!, redirectTo: publicLink('/sifre-yenile')?.toString()),
    );
    if (sent && mounted) showToast(context, 'Bu adresle bir hesap varsa bağlantı e-postana gönderildi.');
  }

  @override
  Widget build(BuildContext context) {
    watchSession();
    final c = context.c;
    final options = watchAuthOptions(ref);
    // Giriş yolları geç öğrenilirse yazılmaya başlanan e-posta ekrandan kaybolmasın.
    final mode = _mode ?? (_email.text.isEmpty ? 0 : 1);
    final byPhone = options.phone && (mode == 0 || !options.email);

    return AuthPage(
      title: 'Tekrar hoş geldin',
      subtitle: 'Hesabına giriş yap, kaldığın yerden devam et.',
      children: [
        if (options.phone && options.email)
          PillTabs(labels: const ['Telefon', 'E-posta'], index: mode, onChanged: (i) => setState(() => _mode = i)),
        if (byPhone && _sentTo != null)
          CodeStep(
            phone: _sentTo!,
            onVerify: (code) => runAction(context, () => _auth.verifyCode(_sentTo!, code)),
            onResend: _sendCode,
            onChange: () => setState(() => _sentTo = null),
          )
        else
          AutofillGroup(
            // Şifreyi kaydetme önerisi yalnızca giriş başarılı olunca çıksın.
            onDisposeAction: AutofillContextAction.cancel,
            child: Form(
              key: _form,
              autovalidateMode: AutovalidateMode.onUserInteractionIfError,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: byPhone
                    ? [
                        PhoneField(_phone, onSubmitted: () => _submit(byPhone: true)),
                        const SizedBox(height: 8),
                        Text(
                          'Numarana SMS ile tek kullanımlık kod göndereceğiz.',
                          style: context.tt.bodySm.copyWith(color: c.textSecondary),
                        ),
                        const SizedBox(height: 18),
                        SubmitButton('Kod Gönder', busy: busy, onPressed: () => _submit(byPhone: true)),
                      ]
                    : [
                        EmailField(_email),
                        const SizedBox(height: 14),
                        PasswordField('Şifre', _password, onSubmitted: () => _submit(byPhone: false)),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(onPressed: _forgot, child: const Text('Şifremi unuttum')),
                        ),
                        const SizedBox(height: 4),
                        SubmitButton('Giriş Yap', busy: busy, onPressed: () => _submit(byPhone: false)),
                      ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            spacing: 12,
            children: [
              Expanded(child: Divider(color: c.border)),
              Text('Hesabın yok mu?', style: context.tt.bodySm.copyWith(color: c.textSecondary)),
              Expanded(child: Divider(color: c.border)),
            ],
          ),
        ),
        OutlinedButton(
          onPressed: () => context.pushReplacement(authAddress('/kayit', widget.next)),
          child: const Text('Hesap Oluştur'),
        ),
        TextButton(
          onPressed: () => widget.next == null && context.canPop() ? context.pop() : context.go('/ana-sayfa'),
          child: const Text('Üye olmadan gezin'),
        ),
      ],
    );
  }
}
