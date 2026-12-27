import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'parts.dart';

const _roles = <(IconData, String, String, UserRole)>[
  (AppIcons.barn, 'Bireysel Üretici', 'Çiftçi', UserRole.producer),
  (AppIcons.buildings, 'Büyük Çiftlik', 'Kooperatif', UserRole.enterprise),
  (AppIcons.handCoins, 'Alıcı', 'Tüccar, kasap', UserRole.buyer),
  (AppIcons.shepherd, 'Çoban', 'Tarım işçisi', UserRole.shepherd),
  (AppIcons.vet, 'Veteriner', 'Klinik', UserRole.vet),
  (AppIcons.truck, 'Nakliyeci', 'Lojistik', UserRole.carrier),
  (AppIcons.tractor, 'Bayi', 'Makine, yem', UserRole.dealer),
];

/// Kayıt: rol, kişisel bilgiler, ardından e-posta ile şifre ya da (sunucuda açıksa) SMS kodu.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.next});

  /// Hesap açılınca gidilecek adres; verilmezse gelinen sayfaya dönülür.
  final String? next;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> with LeavesWhenSignedIn, RunsOnce {
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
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
    for (final t in [_name, _phone, _email, _password]) {
      t.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  void _show(VoidCallback change) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(change);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _back() => _show(() {
    if (_mailedTo != null || _sentTo != null) {
      _mailedTo = _sentTo = null;
    } else {
      _step--;
    }
  });

  Future<bool> _create(AuthOptions options) async {
    final email = _email.text.trim();
    final form = SignUpForm(
      fullName: _name.text.trim(),
      role: _roles[_role].$4,
      phone: Validators.normalizePhone(_phone.text),
      email: email.isEmpty ? null : email,
      password: _password.text,
      place: _place ?? ref.read(placeProvider),
      kvkkConsent: _kvkk,
      marketingConsent: _news,
    );
    return runAction(context, () async {
      if (options.phone) {
        await _auth.signUpWithPhone(form);
        if (mounted) _show(() => _sentTo = form.phone);
      } else if (!await _auth.signUpWithEmail(
        form,
        redirectTo: publicLink(safeNext(widget.next) ?? '/ana-sayfa')?.toString(),
      )) {
        // Şifreyi kaydetme önerisi: hesap açıldı, yalnızca onayı kaldı.
        TextInput.finishAutofillContext();
        if (mounted) _show(() => _mailedTo = email);
      }
    });
  }

  void _submit(AuthOptions options) {
    if (busy || !checkForm(_form)) return;
    once(() => _create(options));
  }

  List<Widget> _roleStep(BuildContext context) => [
    TileGrid(
      columns: 2,
      gap: 10,
      children: [
        for (final (i, (icon, title, detail, _)) in _roles.indexed)
          _RoleTile(
            icon: icon,
            title: title,
            detail: detail,
            selected: i == _role,
            onTap: () => setState(() => _role = i),
          ),
        const _RoleHint(),
      ],
    ),
    Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('Zaten üye misin?', style: context.tt.body.copyWith(color: context.c.textSecondary)),
        TextButton(
          onPressed: () => context.pushReplacement(authAddress('/giris', widget.next)),
          child: const Text('Giriş yap'),
        ),
      ],
    ),
  ];

  /// Ad, telefon ve konum.
  List<Widget> _infoStep(AuthOptions options) => [
    LabeledField(
      'Ad soyad',
      child: TextFormField(
        controller: _name,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.name],
        inputFormatters: [LengthLimitingTextInputFormatter(120)],
        validator: Validators.fullName,
        decoration: authInput(context, 'Adın ve soyadın', AppIcons.profile),
      ),
    ),
    PhoneField(_phone, required: options.phone),
    LabeledField(
      'Konum',
      child: PlaceField(value: _place ?? ref.watch(placeProvider), onChanged: (p) => setState(() => _place = p)),
    ),
  ];

  List<Widget> _consents(BuildContext context) => [
    Panel(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FormField<bool>(
            initialValue: _kvkk,
            validator: (v) => v ?? false ? null : 'Hesap açmak için bu kutuyu işaretle',
            builder: (field) => _Consent(
              text: 'KVKK aydınlatma metnini okudum.',
              value: _kvkk,
              error: field.errorText,
              onChanged: (v) {
                setState(() => _kvkk = v);
                field.didChange(v);
              },
              action: TextButton(onPressed: () => context.push('/kvkk'), child: const Text('Metni oku')),
            ),
          ),
          Divider(height: 1, color: context.c.borderSoft),
          _Consent(
            text: 'Eğitim ve kampanya duyuruları almak istiyorum. (isteğe bağlı)',
            value: _news,
            onChanged: (v) => setState(() => _news = v),
          ),
        ],
      ),
    ),
  ];

  List<Widget> _mailed(BuildContext context, String mail) => [
    const Callout(
      title: 'Gelen kutunu kontrol et',
      text:
          'E-postadaki bağlantıya dokun ve açılan sayfada hesabını onayla. Sonra buraya dönüp '
          'giriş yap. E-posta gelmediyse istenmeyen klasörüne bak.',
      icon: AppIcons.envelope,
    ),
    SubmitButton(
      'Onayladım, Giriş Yap',
      busy: busy,
      onPressed: () => once(() => runAction(context, () => _auth.signInWithPassword(mail, _password.text))),
    ),
    ActionButton(
      label: 'Bağlantıyı Yeniden Gönder',
      outlined: true,
      onPressed: () =>
          runAction(context, () => _auth.resendConfirmation(mail), success: 'Onay bağlantısı yeniden gönderildi.'),
    ),
    TextButton(onPressed: _back, child: const Text('E-postayı değiştir')),
  ];

  @override
  Widget build(BuildContext context) {
    watchSession();
    final options = watchAuthOptions(ref);
    final waiting = _mailedTo != null || _sentTo != null;
    final closed = !options.signupOpen && !waiting;
    final (title, subtitle) = switch ((_mailedTo, _sentTo, _step)) {
      (final String mail, _, _) => ('E-postanı onayla', '$mail adresine bir bağlantı gönderdik.'),
      (_, String(), _) => ('Telefonunu doğrula', 'Son bir adım kaldı.'),
      _ when closed => ('Hesap oluştur', null),
      (_, _, 0) => ('Seni tanıyalım', 'Platformu hangi rolle kullanacaksın?'),
      (_, _, 1) => ('Bilgilerini gir', '${_roles[_role].$2} hesabı oluşturuyorsun.'),
      _ => ('E-posta ve şifren', 'Bundan sonra bu bilgilerle giriş yapacaksın.'),
    };
    // Telefonla kayıtta e-posta adımı yoktur; onaylar bilgilerle aynı ekrandadır.
    final last = _step == 2 || (_step == 1 && options.phone);

    return PopScope(
      canPop: !busy && !waiting && _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy) _back();
      },
      child: AuthPage(
        title: title,
        subtitle: subtitle,
        controller: _scroll,
        bottom: closed || waiting || _step > 0
            ? null
            : BottomActions(
                children: [
                  Expanded(
                    child: FilledButton(onPressed: () => _show(() => _step = 1), child: const Text('Devam Et')),
                  ),
                ],
              ),
        children: [
          if (_mailedTo case final mail?)
            ..._mailed(context, mail)
          else if (_sentTo != null) ...[
            const _Progress(3),
            CodeStep(
              phone: _sentTo!,
              onVerify: (code) => runAction(context, () => _auth.verifyCode(_sentTo!, code)),
              onResend: () => _create(options),
              onChange: _back,
            ),
          ] else if (closed)
            EmptyState(
              title: 'Yeni üyelik kapalı',
              text: 'Şu anda yeni hesap açılamıyor. Lütfen daha sonra tekrar dene.',
              icon: AppIcons.lock,
              action: FilledButton(
                onPressed: () => context.pushReplacement(authAddress('/giris', widget.next)),
                child: const Text('Üyeyim, Giriş Yap'),
              ),
            )
          else ...[
            _Progress(_step + 1),
            if (_step == 0)
              ..._roleStep(context)
            else
              AutofillGroup(
                onDisposeAction: AutofillContextAction.cancel,
                child: Form(
                  key: _form,
                  autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 14,
                    children: [
                      if (_step == 1)
                        ..._infoStep(options)
                      else ...[
                        EmailField(_email),
                        PasswordField('Şifre', _password, isNew: true),
                      ],
                      if (last) ..._consents(context),
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          spacing: 10,
                          children: [
                            OutlinedButton(
                              onPressed: busy ? null : _back,
                              style: OutlinedButton.styleFrom(minimumSize: const Size(88, 54)),
                              child: const Text('Geri'),
                            ),
                            Expanded(
                              child: SubmitButton(
                                last ? 'Hesap Oluştur' : 'Devam Et',
                                busy: busy,
                                onPressed: () {
                                  if (last) return _submit(options);
                                  if (checkForm(_form)) _show(() => _step = 2);
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Kaçıncı adımda olunduğu.
class _Progress extends StatelessWidget {
  const _Progress(this.step);

  static const _count = 3;

  final int step;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      label: '$_count adımdan $step.',
      excludeSemantics: true,
      child: Row(
        spacing: 6,
        children: [
          for (var i = 1; i <= _count; i++)
            Expanded(
              child: AnimatedContainer(
                duration: ThMotion.slow,
                height: 6,
                decoration: BoxDecoration(color: i <= step ? c.brandText : c.border, borderRadius: ThRadius.brPill),
              ),
            ),
          const SizedBox(width: 4),
          Text('$step / $_count', style: context.tt.labelSm.copyWith(color: c.textSecondary)),
        ],
      ),
    );
  }
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({
    required this.icon,
    required this.title,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      selected: selected,
      child: Panel(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        color: selected ? Color.alphaBlend(c.brandSoft, c.surface) : null,
        borderColor: selected ? c.brandText : null,
        child: Row(
          spacing: 11,
          children: [
            Icon(icon, size: 26, color: selected ? c.brandText : c.textSecondary),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.tt.label.copyWith(color: selected ? c.brandText : c.textStrong)),
                  Text(detail, style: context.tt.caption.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Son satırda kalan boşluğu doldurur.
class _RoleHint extends StatelessWidget {
  const _RoleHint();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.goldSoft, borderRadius: ThRadius.brLg),
      child: Row(
        spacing: 8,
        children: [
          Icon(AppIcons.sparkle, size: 20, color: c.goldText),
          Expanded(
            child: Text(
              'Rolünü sonra değiştirebilirsin.',
              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
              style: context.tt.caption.copyWith(color: c.text, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}

/// İşaretlenebilir onay satırı; satırın her yerine dokunulabilir.
class _Consent extends StatelessWidget {
  const _Consent({required this.text, required this.value, required this.onChanged, this.error, this.action});

  final String text;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? error;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: MergeSemantics(
            child: InkWell(
              onTap: () => onChanged(!value),
              borderRadius: ThRadius.brMd,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(value: value, isError: error != null, onChanged: (v) => onChanged(v ?? false)),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(text, style: context.tt.bodySm.copyWith(color: c.text)),
                          if (error != null) Text(error!, style: context.tt.caption.copyWith(color: c.danger)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ?action,
      ],
    );
  }
}
