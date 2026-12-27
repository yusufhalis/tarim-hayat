import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import '../app/images.dart';
import '../app/shell.dart';
import '../widgets/feedback.dart';
import '../widgets/form_dialog.dart';
import '../widgets/motion.dart';
import '../widgets/place_picker.dart';
import '../widgets/ui.dart';

/// Sol yanda fotoğraf, sağda form bulunan ortak düzen.
class _AuthLayout extends StatelessWidget {
  const _AuthLayout({required this.image, required this.child, this.maxWidth = 440});

  final String image;
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final form = SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: context.gutter, vertical: 32),
      child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child)),
    );
    final photo = Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(child: KenBurns(child: AppImage(image))),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x8006100A), Color(0x3306100A), Color(0xEB06100A)], stops: [0, 0.45, 1]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(44),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(onTap: () => context.go('/'), child: const TarimLogo(height: 46, color: Colors.white)),
              ),
              const Spacer(),
              Text('Hayvancılık ve Tarımın\nDijital Buluşma Noktası', style: tt.displaySm.copyWith(color: Colors.white, fontSize: 42)),
              const SizedBox(height: 14),
              Text('Tarım, hayvancılık, gelecek...', style: tt.bodyLg.copyWith(color: Colors.white.withValues(alpha: 0.82))),
            ],
          ),
        ),
      ],
    );
    return Scaffold(
      backgroundColor: context.c.bg,
      body: Stack(
        children: [
          if (context.isDesktop)
            Row(children: [Expanded(flex: 11, child: photo), Expanded(flex: 9, child: SizedBox.expand(child: Center(child: form)))])
          else
            SafeArea(child: Center(child: form)),
          const Positioned(right: 18, top: 18, child: ThemeToggle()),
        ],
      ),
    );
  }
}

/// Girişten sonra gidilecek sayfa; yalnızca site içi adres kabul edilir.
String _safeNext(String? next) => next != null && next.startsWith('/') && !next.startsWith('//') && !next.startsWith('/giris') ? next : '/ana-sayfa';

/// Sunucuda açık olan giriş yolları; henüz öğrenilemediyse e-posta varsayılır.
const _emailOnly = (phone: false, email: true, signupOpen: true, emailAutoConfirm: false);

/// Oturum açılınca (başka sekmeden bile olsa) istenen sayfaya geçer.
mixin _GoesOnAfterSignIn<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  String? get next;

  void _watchSession() {
    ref.listen(isSignedInProvider, (_, signedIn) {
      if (signedIn && mounted) context.go(_safeNext(next));
    });
  }

  @override
  void initState() {
    super.initState();
    if (ref.read(isSignedInProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(_safeNext(next));
      });
    }
  }
}

/// Göster/gizle düğmeli şifre alanı.
class _PasswordField extends StatefulWidget {
  const _PasswordField({required this.controller, this.hint = 'Şifren', this.isNew = false, this.onSubmitted});

  final TextEditingController controller;
  final String hint;
  final bool isNew;
  final VoidCallback? onSubmitted;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _hide = true;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TextFormField(
      controller: widget.controller,
      obscureText: _hide,
      autofillHints: [widget.isNew ? AutofillHints.newPassword : AutofillHints.password],
      onFieldSubmitted: (_) => widget.onSubmitted?.call(),
      validator: (v) {
        if ((v ?? '').isEmpty) return 'Şifreni yaz';
        return widget.isNew && v!.length < 8 ? 'Şifre en az 8 karakter olmalı' : null;
      },
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: Icon(AppIcons.lock, size: 20, color: c.textMuted),
        suffixIcon: IconButton(tooltip: _hide ? 'Şifreyi göster' : 'Şifreyi gizle', onPressed: () => setState(() => _hide = !_hide), icon: Icon(AppIcons.eye, size: 20, color: _hide ? c.textMuted : c.brandText)),
      ),
    );
  }
}

/// SMS ile gelen 6 haneli kod adımı.
class _CodeStep extends StatelessWidget {
  const _CodeStep({required this.phone, required this.controller, required this.onVerify, required this.onResend, required this.onChange});

  final String phone;
  final TextEditingController controller;
  final Future<void> Function() onVerify;
  final Future<void> Function() onResend;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledField(
          '${Fmt.phonePretty(phone)} numarasına gelen kod',
          child: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            onSubmitted: (_) => onVerify(),
            decoration: InputDecoration(hintText: '6 haneli kod', prefixIcon: Icon(AppIcons.lock, size: 20, color: c.textMuted)),
          ),
        ),
        const SizedBox(height: 18),
        ActionButton(label: 'Doğrula ve Devam Et', onPressed: onVerify, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54))),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(onPressed: onChange, child: const Text('Numarayı değiştir')),
            TextButton(onPressed: onResend, child: const Text('Kodu yeniden gönder')),
          ],
        ),
      ],
    );
  }
}

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key, this.next, this.deadLink = false});

  final String? next;

  /// Süresi dolmuş ya da kullanılmış bir e-posta bağlantısından mı gelindi?
  final bool deadLink;

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> with _GoesOnAfterSignIn {
  static const _deadLink = 'Bağlantının süresi dolmuş ya da daha önce kullanılmış.';

  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  /// 0 telefon, 1 e-posta; yeni bağlantı e-posta sekmesinden istenir.
  late int _mode = widget.deadLink ? 1 : 0;
  String? _sentTo;

  @override
  String? get next => widget.next;

  AuthRepository get _auth => ref.read(authRepositoryProvider);

  @override
  void initState() {
    super.initState();
    // Oturumu açık olan bu sayfada kalmaz; bağlantının neden çalışmadığını yine de görsün.
    if (widget.deadLink && ref.read(isSignedInProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showToast(context, _deadLink, icon: AppIcons.warning);
      });
    }
  }

  @override
  void dispose() {
    for (final t in [_phone, _code, _email, _password]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _sendCode() async {
    final phone = Validators.normalizePhone(_phone.text);
    if (phone == null) {
      _form.currentState?.validate();
      return;
    }
    if (await runAction(context, () => _auth.sendLoginCode(phone)) && mounted) setState(() => _sentTo = phone);
  }

  Future<void> _verify() async {
    final problem = Validators.otp(_code.text);
    if (problem != null) return showToast(context, problem, icon: AppIcons.warning);
    await runAction(context, () => _auth.verifyCode(_sentTo!, _code.text.trim()));
  }

  Future<void> _signIn() async {
    if (!_form.currentState!.validate()) return;
    await runAction(context, () => _auth.signInWithPassword(_email.text, _password.text));
  }

  Future<void> _forgot() async {
    final sent = await saveDialog(
      context,
      title: 'Şifreni mi unuttun?',
      subtitle: 'E-posta adresine yeni şifre bağlantısı gönderelim.',
      icon: AppIcons.lock,
      submit: 'Bağlantı Gönder',
      fields: [FieldSpec('email', 'E-posta', initial: _email.text.trim(), keyboard: TextInputType.emailAddress, validator: Validators.email)],
      onSave: (v, _) => _auth.sendPasswordReset(v['email']!, redirectTo: '${Uri.base.origin}/sifre-yenile'),
    );
    if (sent && mounted) showToast(context, 'Bu adresle bir hesap varsa bağlantı e-postana gönderildi.');
  }

  @override
  Widget build(BuildContext context) {
    _watchSession();
    final c = context.c;
    final tt = context.tt;
    final options = ref.watch(authOptionsProvider).value ?? _emailOnly;
    final byPhone = options.phone && (_mode == 0 || !options.email);
    final wide = FilledButton.styleFrom(minimumSize: const Size.fromHeight(54));
    return _AuthLayout(
      image: Img.heroGold,
      child: Reveal(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!context.isDesktop) ...[const Align(alignment: Alignment.centerLeft, child: TarimLogo(height: 42)), const SizedBox(height: 30)],
              Text('Tekrar hoş geldin', style: tt.h1),
              const SizedBox(height: 6),
              Text('Hesabına giriş yap, kaldığın yerden devam et.', style: tt.body.copyWith(color: c.textSecondary)),
              const SizedBox(height: 26),
              if (widget.deadLink) ...[
                const Callout(
                  title: 'Bağlantı artık geçerli değil',
                  text: '$_deadLink Yenisini iste. Şifren için "Şifremi unuttum"a bas; hesap onayı için giriş yap, yeni bağlantı gönderelim.',
                  icon: AppIcons.warning,
                  tone: Tone.warning,
                ),
                const SizedBox(height: 20),
              ],
              if (options.phone && options.email) ...[
                PillTabs(labels: const ['Telefon', 'E-posta'], index: _mode, expand: true, onChanged: (i) => setState(() => _mode = i)),
                const SizedBox(height: 20),
              ],
              if (byPhone && _sentTo != null)
                _CodeStep(phone: _sentTo!, controller: _code, onVerify: _verify, onResend: _sendCode, onChange: () => setState(() => _sentTo = null))
              else if (byPhone) ...[
                LabeledField(
                  'Telefon numarası',
                  child: TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    onFieldSubmitted: (_) => _sendCode(),
                    validator: (v) => Validators.required(v, field: 'Telefon numarası') ?? Validators.phone(v),
                    decoration: InputDecoration(hintText: '05XX XXX XX XX', prefixIcon: Icon(AppIcons.phone, size: 20, color: c.textMuted)),
                  ),
                ),
                const SizedBox(height: 10),
                Text('Numarana SMS ile tek kullanımlık kod göndereceğiz.', style: tt.caption.copyWith(color: c.textMuted)),
                const SizedBox(height: 22),
                ActionButton(label: 'Kod Gönder', onPressed: _sendCode, style: wide),
              ] else ...[
                LabeledField(
                  'E-posta',
                  child: TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    validator: (v) => Validators.required(v, field: 'E-posta') ?? Validators.email(v),
                    decoration: InputDecoration(hintText: 'ornek@eposta.com', prefixIcon: Icon(AppIcons.envelope, size: 20, color: c.textMuted)),
                  ),
                ),
                const SizedBox(height: 14),
                LabeledField('Şifre', child: _PasswordField(controller: _password, onSubmitted: _signIn)),
                Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _forgot, child: const Text('Şifremi unuttum'))),
                const SizedBox(height: 10),
                ActionButton(label: 'Giriş Yap', onPressed: _signIn, style: wide),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: Divider(color: c.border)),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('veya', style: tt.caption.copyWith(color: c.textMuted))),
                  Expanded(child: Divider(color: c.border)),
                ],
              ),
              const SizedBox(height: 18),
              OutlinedButton(
                onPressed: () => context.go('/ana-sayfa'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                child: const Text('Üye olmadan gezin'),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Hesabın yok mu?', style: tt.body.copyWith(color: c.textSecondary)),
                  TextButton(onPressed: () => context.go(widget.next == null ? '/kayit' : '/kayit?donus=${Uri.encodeQueryComponent(widget.next!)}'), child: const Text('Hesap oluştur')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key, this.next});

  final String? next;

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> with _GoesOnAfterSignIn {
  static const _roles = <(IconData, String, String, UserRole)>[
    (AppIcons.barn, 'Bireysel Üretici', 'Çiftçi', UserRole.producer),
    (AppIcons.buildings, 'Büyük Çiftlik', 'Kooperatif', UserRole.enterprise),
    (AppIcons.handCoins, 'Alıcı', 'Tüccar, kasap', UserRole.buyer),
    (AppIcons.shepherd, 'Çoban', 'Tarım işçisi', UserRole.shepherd),
    (AppIcons.vet, 'Veteriner', 'Klinik', UserRole.vet),
    (AppIcons.truck, 'Nakliyeci', 'Lojistik', UserRole.carrier),
    (AppIcons.tractor, 'Bayi', 'Makine, yem', UserRole.dealer),
  ];

  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  int _role = 0;
  int _step = 0;
  PlaceRef? _place;
  bool _kvkk = false;
  bool _news = false;

  /// SMS kodu gönderilen numara.
  String? _sentTo;

  /// Onay bağlantısı gönderilen e-posta.
  String? _mailedTo;

  @override
  String? get next => widget.next;

  AuthRepository get _auth => ref.read(authRepositoryProvider);

  @override
  void dispose() {
    for (final t in [_name, _phone, _email, _password, _code]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _create(AuthOptions options) async {
    if (!_form.currentState!.validate()) return;
    final email = _email.text.trim();
    final form = SignUpForm(
      fullName: _name.text.trim(),
      role: _roles[_role].$4,
      phone: Validators.normalizePhone(_phone.text),
      email: email.isEmpty ? null : email,
      password: _password.text,
      place: _place ?? ref.read(placeProvider),
      kvkkConsent: true,
      marketingConsent: _news,
    );
    await runAction(context, () async {
      if (options.phone) {
        await _auth.signUpWithPhone(form);
        if (mounted) setState(() => _sentTo = form.phone);
      } else if (!await _auth.signUpWithEmail(form, redirectTo: '${Uri.base.origin}${_safeNext(widget.next)}')) {
        if (mounted) setState(() => _mailedTo = email);
      }
    });
  }

  Future<void> _verify() async {
    final problem = Validators.otp(_code.text);
    if (problem != null) return showToast(context, problem, icon: AppIcons.warning);
    await runAction(context, () => _auth.verifyCode(_sentTo!, _code.text.trim()));
  }

  List<Widget> _roleStep(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return [
      LayoutBuilder(
        builder: (context, k) {
          final cols = k.maxWidth >= 474 ? 3 : 2;
          final w = ((k.maxWidth - 12 * (cols - 1)) / cols).floorToDouble();
          final free = cols - _roles.length % cols;
          final h = 88 + MediaQuery.textScalerOf(context).scale(54); // Büyük yazıda kutu da uzar.
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (var i = 0; i < _roles.length; i++)
                SizedBox(width: w, height: h, child: CategoryTile(icon: _roles[i].$1, label: _roles[i].$2, subtitle: _roles[i].$3, selected: i == _role, onTap: () => setState(() => _role = i))),
              // Son satırda kalan boşluğu ipucu doldurur.
              Container(
                width: w * free + 12 * (free - 1),
                height: h,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: c.goldSoft, borderRadius: ThRadius.brMd, border: Border.all(color: c.gold.withValues(alpha: 0.35))),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(AppIcons.sparkle, size: 22, color: c.goldText),
                    const SizedBox(height: 8),
                    Text(free > 1 ? 'Emin değil misin? Sana en yakın rolü seç, sonra profilinden değiştirebilirsin.' : 'Rolünü sonra değiştirebilirsin.', style: tt.bodySm.copyWith(color: c.text)),
                  ],
                ),
              ),
            ],
          );
        },
      ),
      const SizedBox(height: 22),
      FilledButton(onPressed: () => setState(() => _step = 1), style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)), child: const Text('Devam Et')),
    ];
  }

  List<Widget> _formStep(BuildContext context, AuthOptions options) {
    final c = context.c;
    final tt = context.tt;
    const gap = SizedBox(height: 14);
    return [
      LabeledField(
        'Ad soyad',
        child: TextFormField(
          controller: _name,
          autofillHints: const [AutofillHints.name],
          inputFormatters: [LengthLimitingTextInputFormatter(120)],
          validator: Validators.fullName,
          decoration: InputDecoration(hintText: 'Adın ve soyadın', prefixIcon: Icon(AppIcons.profile, size: 20, color: c.textMuted)),
        ),
      ),
      gap,
      LabeledField(
        options.phone ? 'Telefon numarası' : 'Telefon numarası (isteğe bağlı)',
        child: TextFormField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          validator: (v) => (options.phone ? Validators.required(v, field: 'Telefon numarası') : null) ?? Validators.phone(v),
          decoration: InputDecoration(hintText: '05XX XXX XX XX', prefixIcon: Icon(AppIcons.phone, size: 20, color: c.textMuted)),
        ),
      ),
      if (!options.phone) ...[
        gap,
        LabeledField(
          'E-posta',
          child: TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            validator: (v) => Validators.required(v, field: 'E-posta') ?? Validators.email(v),
            decoration: InputDecoration(hintText: 'ornek@eposta.com', prefixIcon: Icon(AppIcons.envelope, size: 20, color: c.textMuted)),
          ),
        ),
        gap,
        LabeledField('Şifre', child: _PasswordField(controller: _password, isNew: true, hint: 'En az 8 karakter')),
      ],
      gap,
      LabeledField('Konum', child: PlaceField(value: _place ?? ref.watch(placeProvider), onChanged: (p) => setState(() => _place = p))),
      const SizedBox(height: 16),
      CheckboxListTile(
        value: _kvkk,
        onChanged: (v) => setState(() => _kvkk = v ?? false),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
        title: Text('KVKK aydınlatma metnini okudum.', style: tt.bodySm.copyWith(color: c.textSecondary)),
        subtitle: Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 30)),
            onPressed: () => launchUrl(Uri.parse('${Uri.base.origin}/kvkk'), webOnlyWindowName: '_blank'),
            child: const Text('Metni oku'),
          ),
        ),
      ),
      CheckboxListTile(
        value: _news,
        onChanged: (v) => setState(() => _news = v ?? false),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
        title: Text('Eğitim ve kampanya duyuruları almak istiyorum. (isteğe bağlı)', style: tt.bodySm.copyWith(color: c.textSecondary)),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          OutlinedButton(onPressed: () => setState(() => _step = 0), style: OutlinedButton.styleFrom(minimumSize: const Size(96, 54)), child: const Text('Geri')),
          const SizedBox(width: 12),
          Expanded(
            child: ActionButton(label: 'Hesap Oluştur', onPressed: _kvkk ? () => _create(options) : null, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54))),
          ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    _watchSession();
    final c = context.c;
    final tt = context.tt;
    final options = ref.watch(authOptionsProvider).value ?? _emailOnly;
    final (title, subtitle) = switch ((_mailedTo, _sentTo, _step)) {
      (final String mail, _, _) => ('E-postanı onayla', '$mail adresine bir bağlantı gönderdik.'),
      (_, String(), _) => ('Telefonunu doğrula', 'Son bir adım kaldı.'),
      (_, _, 0) => ('Seni tanıyalım', 'Platformu hangi rolle kullanacaksın?'),
      _ => ('Bilgilerini gir', '${_roles[_role].$2} hesabı oluşturuyorsun.'),
    };
    return _AuthLayout(
      image: Img.alpine,
      maxWidth: 520,
      child: Reveal(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!context.isDesktop) ...[const Align(alignment: Alignment.centerLeft, child: TarimLogo(height: 42)), const SizedBox(height: 26)],
              Text(title, style: tt.h1),
              const SizedBox(height: 6),
              Text(subtitle, style: tt.body.copyWith(color: c.textSecondary)),
              const SizedBox(height: 18),
              ClipRRect(
                borderRadius: ThRadius.brPill,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: _step == 0 ? 0.5 : 1),
                  duration: ThMotion.slow,
                  builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 6, backgroundColor: c.fill, color: c.brandText),
                ),
              ),
              const SizedBox(height: 22),
              if (_mailedTo case final mail?) ...[
                const Callout(title: 'Gelen kutunu kontrol et', text: 'Bağlantıya tıkladığında hesabın açılır ve giriş yapmış olursun. E-posta gelmediyse istenmeyen klasörüne bak.', icon: AppIcons.envelope),
                const SizedBox(height: 14),
                ActionButton(
                  label: 'Bağlantıyı Yeniden Gönder',
                  outlined: true,
                  onPressed: () => runAction(context, () => _auth.resendConfirmation(mail), success: 'Onay bağlantısı yeniden gönderildi.'),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: () => setState(() => _mailedTo = null), child: const Text('E-postayı değiştir')),
              ] else if (_sentTo != null)
                _CodeStep(phone: _sentTo!, controller: _code, onVerify: _verify, onResend: () => _create(options), onChange: () => setState(() => _sentTo = null))
              else if (!options.signupOpen)
                const Callout(title: 'Yeni üyelik kapalı', text: 'Şu anda yeni hesap açılamıyor. Lütfen daha sonra tekrar dene.', icon: AppIcons.lock, tone: Tone.warning)
              else if (_step == 0)
                ..._roleStep(context)
              else
                ..._formStep(context, options),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Zaten üye misin?', style: tt.body.copyWith(color: c.textSecondary)),
                  TextButton(onPressed: () => context.go(widget.next == null ? '/giris' : '/giris?donus=${Uri.encodeQueryComponent(widget.next!)}'), child: const Text('Giriş yap')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kayıt e-postasındaki bağlantının açtığı sayfa: adres, düğmeye basınca onaylanır.
class ConfirmEmailPage extends ConsumerStatefulWidget {
  const ConfirmEmailPage({super.key, this.code});

  /// Bağlantıdaki tek kullanımlık kod.
  final String? code;

  @override
  ConsumerState<ConfirmEmailPage> createState() => _ConfirmEmailPageState();
}

class _ConfirmEmailPageState extends ConsumerState<ConfirmEmailPage> {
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
  Widget build(BuildContext context) {
    final tt = context.tt;
    return _AuthLayout(
      image: Img.alpine,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!context.isDesktop) ...[const Align(alignment: Alignment.centerLeft, child: TarimLogo(height: 42)), const SizedBox(height: 30)],
          Text('E-postanı onayla', style: tt.h1),
          const SizedBox(height: 6),
          Text(_valid ? 'Son adım: düğmeye bas, hesabın açılsın.' : 'Bu bağlantı artık kullanılamıyor.', style: tt.body.copyWith(color: context.c.textSecondary)),
          const SizedBox(height: 26),
          if (_valid)
            ActionButton(label: 'E-postamı Onayla', onPressed: _confirm, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)))
          else ...[
            const Callout(
              title: 'Bağlantı geçersiz',
              text: 'Bağlantının süresi dolmuş ya da daha önce kullanılmış. Giriş yapmayı dene; hesabın hâlâ onaylanmadıysa e-postana yeni bir bağlantı göndeririz.',
              icon: AppIcons.warning,
              tone: Tone.warning,
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: () => context.go('/giris'), child: const Text('Giriş Sayfasına Git')),
          ],
        ],
      ),
    );
  }
}

/// E-postadaki şifre yenileme bağlantısının açtığı sayfa.
class NewPasswordPage extends ConsumerStatefulWidget {
  const NewPasswordPage({super.key, this.code});

  /// Bağlantıdaki tek kullanımlık kod; oturumu Supabase'in kendi bağlantısı açtıysa yoktur.
  final String? code;

  @override
  ConsumerState<NewPasswordPage> createState() => _NewPasswordPageState();
}

class _NewPasswordPageState extends ConsumerState<NewPasswordPage> {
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
    if (!_form.currentState!.validate()) return;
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
    if (ok && mounted) context.go('/ana-sayfa');
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final ready = ref.watch(isSignedInProvider) || _code != null;
    return _AuthLayout(
      image: Img.heroGold,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!context.isDesktop) ...[const Align(alignment: Alignment.centerLeft, child: TarimLogo(height: 42)), const SizedBox(height: 30)],
            Text('Yeni şifre belirle', style: tt.h1),
            const SizedBox(height: 6),
            Text('Bundan sonra girişte bu şifreyi kullanacaksın.', style: tt.body.copyWith(color: context.c.textSecondary)),
            const SizedBox(height: 26),
            if (ready) ...[
              LabeledField('Yeni şifre', child: _PasswordField(controller: _password, isNew: true, hint: 'En az 8 karakter', onSubmitted: _save)),
              const SizedBox(height: 22),
              ActionButton(label: 'Şifreyi Kaydet', onPressed: _save, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54))),
            ] else ...[
              const Callout(title: 'Bağlantı geçersiz', text: 'Bağlantının süresi dolmuş ya da daha önce kullanılmış. Giriş sayfasından "Şifremi unuttum" ile yenisini iste.', icon: AppIcons.warning, tone: Tone.warning),
              const SizedBox(height: 18),
              FilledButton(onPressed: () => context.go('/giris'), child: const Text('Giriş Sayfasına Dön')),
            ],
          ],
        ),
      ),
    );
  }
}
