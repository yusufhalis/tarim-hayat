// Giriş, kayıt ve şifre ekranlarının ortak parçaları.
import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../app/links.dart';
import '../../app/photos.dart';
import '../../kit/kit.dart';

/// Sunucuda açık olan giriş yolları; henüz öğrenilemediyse e-posta varsayılır.
const _emailOnly = (phone: false, email: true, signupOpen: true, emailAutoConfirm: false);

AuthOptions watchAuthOptions(WidgetRef ref) => ref.watch(authOptionsProvider).value ?? _emailOnly;

/// Girişten sonra açılacak sayfa; yalnızca uygulama içi adres kabul edilir.
String? safeNext(String? next) =>
    next != null && next.startsWith('/') && !next.startsWith('//') && !next.startsWith('/giris') ? next : null;

/// `/giris` ya da `/kayit` adresi; girişten sonra dönülecek sayfa ikisi arasında da taşınır.
String authAddress(String page, String? next) => next == null ? page : '$page?donus=${Uri.encodeQueryComponent(next)}';

/// Karşılama fotoğraflı başlık ve altında form.
class AuthPage extends StatelessWidget {
  const AuthPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.bottom,
    this.controller,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget? bottom;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => AppPage(
    title: title,
    subtitle: subtitle,
    photo: Photos.welcome,
    // Dik fotoğrafın gün batımı ve hayvanın yüzü olan kesiti.
    photoAlignment: const Alignment(0, 0.5),
    controller: controller,
    bottom: bottom,
    children: children,
  );
}

/// Oturum açılınca ekranı bırakır: istenen sayfaya, yoksa gelinen yere döner.
/// Oturumu zaten açık olan da burada kalmaz.
mixin LeavesWhenSignedIn<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  String? get next;

  bool _leaving = false;

  /// `build` içinde çağrılır. Üstünde başka bir sayfa açıkken bekler; yoksa o sayfa kapanırdı.
  void watchSession() {
    final here = ModalRoute.isCurrentOf(context) ?? true;
    if (!ref.watch(isSignedInProvider) || !here || _leaving) return;
    _leaving = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _leave();
    });
  }

  void _leave() {
    TextInput.finishAutofillContext();
    final to = switch (safeNext(next)) {
      final address? => phoneAddress(address),
      null => null,
    };
    if (to == null && context.canPop()) return context.pop();
    if (to == null || tabPaths.contains(Uri.parse(to).path)) return context.go(to ?? '/ana-sayfa');
    if (context.canPop()) {
      context.pushReplacement(to);
    } else {
      GoRouter.of(context)
        ..go('/ana-sayfa')
        ..push(to);
    }
  }
}

/// Düğmeden de klavyenin "Bitti" tuşundan da başlatılabilen iş; sürerken ikinci kez çalışmaz.
mixin RunsOnce<T extends StatefulWidget> on State<T> {
  bool busy = false;

  Future<void> once(Future<void> Function() job) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await job();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

/// [RunsOnce] ile çalışan formların gönder düğmesi.
class SubmitButton extends StatelessWidget {
  const SubmitButton(this.label, {super.key, required this.busy, required this.onPressed});

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
    child: busy
        ? SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: context.c.textMuted,
              semanticsLabel: '$label, bekle',
            ),
          )
        : Text(label, textAlign: TextAlign.center),
  );
}

InputDecoration authInput(BuildContext context, String hint, IconData icon, {Widget? suffix}) => InputDecoration(
  hintText: hint,
  prefixIcon: Icon(icon, size: 20, color: context.c.textMuted),
  suffixIcon: suffix,
);

class EmailField extends StatelessWidget {
  const EmailField(this.controller, {super.key});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => LabeledField(
    'E-posta',
    child: TextFormField(
      controller: controller,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      // Şifre yöneticisi kayıtlı hesabı bu ipucuyla bulur.
      autofillHints: const [AutofillHints.username, AutofillHints.email],
      validator: (v) => Validators.required(v, field: 'E-posta') ?? Validators.email(v),
      decoration: authInput(context, 'ornek@eposta.com', AppIcons.envelope),
    ),
  );
}

class PhoneField extends StatelessWidget {
  const PhoneField(this.controller, {super.key, this.required = true, this.onSubmitted});

  final TextEditingController controller;
  final bool required;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => LabeledField(
    required ? 'Telefon numarası' : 'Telefon numarası (isteğe bağlı)',
    child: TextFormField(
      controller: controller,
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.telephoneNumber],
      onFieldSubmitted: (_) => onSubmitted?.call(),
      validator: (v) => (required ? Validators.required(v, field: 'Telefon numarası') : null) ?? Validators.phone(v),
      decoration: authInput(context, '05XX XXX XX XX', AppIcons.phone),
    ),
  );
}

/// Göster / gizle düğmeli şifre alanı.
class PasswordField extends StatefulWidget {
  const PasswordField(this.label, this.controller, {super.key, this.isNew = false, this.onSubmitted});

  final String label;
  final TextEditingController controller;

  /// Yeni belirlenen şifre: en az 8 karakter istenir, telefon da kaydetmeyi önerir.
  final bool isNew;
  final VoidCallback? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => LabeledField(
    widget.label,
    child: TextFormField(
      controller: widget.controller,
      obscureText: _hidden,
      // Şifre görünürken de klavye yazılanı öğrenip önermesin.
      keyboardType: TextInputType.visiblePassword,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.done,
      autofillHints: [widget.isNew ? AutofillHints.newPassword : AutofillHints.password],
      onFieldSubmitted: (_) => widget.onSubmitted?.call(),
      // Alttaki düğme de klavyenin üstünde kalsın.
      scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 140),
      validator: (v) {
        if ((v ?? '').isEmpty) return 'Şifreni yaz';
        return widget.isNew && v!.length < 8 ? 'Şifre en az 8 karakter olmalı' : null;
      },
      decoration: authInput(
        context,
        widget.isNew ? 'En az 8 karakter' : 'Şifren',
        AppIcons.lock,
        suffix: IconButton(
          tooltip: _hidden ? 'Şifreyi göster' : 'Şifreyi gizle',
          onPressed: () => setState(() => _hidden = !_hidden),
          icon: Icon(AppIcons.eye, size: 21, color: _hidden ? context.c.textMuted : context.c.brandText),
        ),
      ),
    ),
  );
}

/// SMS ile gelen 6 haneli kod adımı.
class CodeStep extends StatefulWidget {
  const CodeStep({
    super.key,
    required this.phone,
    required this.onVerify,
    required this.onResend,
    required this.onChange,
  });

  final String phone;
  final Future<void> Function(String code) onVerify;

  /// Kod yeniden gönderildiyse true döner.
  final Future<bool> Function() onResend;
  final VoidCallback onChange;

  @override
  State<CodeStep> createState() => _CodeStepState();
}

class _CodeStepState extends State<CodeStep> with RunsOnce {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _verify() {
    if (Validators.otp(_code.text) case final problem?) return showToast(context, problem, icon: AppIcons.warning);
    once(() => widget.onVerify(_code.text));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LabeledField(
        '${Fmt.phonePretty(widget.phone)} numarasına gelen kod',
        child: TextField(
          controller: _code,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          // Son rakam yazılınca ya da kod SMS'ten gelince düğmeye basmak gerekmesin.
          onChanged: (v) => v.length == 6 ? _verify() : null,
          onSubmitted: (_) => _verify(),
          scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 140),
          decoration: authInput(context, '6 haneli kod', AppIcons.lock),
        ),
      ),
      const SizedBox(height: 18),
      SubmitButton('Doğrula ve Devam Et', busy: busy, onPressed: _verify),
      const SizedBox(height: 6),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        children: [
          TextButton(onPressed: widget.onChange, child: const Text('Numarayı değiştir')),
          TextButton(
            onPressed: () => once(() async {
              if (await widget.onResend() && context.mounted) showToast(context, 'Kodu yeniden gönderdik.');
            }),
            child: const Text('Kodu yeniden gönder'),
          ),
        ],
      ),
    ],
  );
}

/// E-posta bağlantısıyla açılan ekranlardan girişe geçer; altında gelinen bir sayfa yoktur,
/// geri tuşu uygulamayı kapatmasın diye ana sayfa konur.
void openLogin(BuildContext context) => GoRouter.of(context)
  ..go('/ana-sayfa')
  ..push('/giris');
