import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'photo.dart';

/// Rollerin kayıt formundaki adları.
const _roles = {
  UserRole.producer: 'Bireysel Üretici',
  UserRole.enterprise: 'Büyük Çiftlik',
  UserRole.buyer: 'Alıcı',
  UserRole.shepherd: 'Çoban',
  UserRole.vet: 'Veteriner',
  UserRole.carrier: 'Nakliyeci',
  UserRole.dealer: 'Bayi',
};

const _roleIcons = {
  UserRole.producer: AppIcons.tractor,
  UserRole.enterprise: AppIcons.buildings,
  UserRole.buyer: AppIcons.handshake,
  UserRole.shepherd: AppIcons.shepherd,
  UserRole.vet: AppIcons.vet,
  UserRole.carrier: AppIcons.truck,
  UserRole.dealer: AppIcons.listings,
};

String? checkPhone(String? text) {
  final s = (text ?? '').trim();
  return s.isEmpty || Validators.isValidPhone(s) ? null : 'Geçerli bir cep telefonu yaz';
}

/// Profili düzenleme sayfası.
class EditProfileScreen extends ConsumerWidget {
  const EditProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider);
    if (account.value case final me?) return _Form(me);
    return AppPage(
      title: 'Profili Düzenle',
      children: [
        if (!ref.watch(isSignedInProvider))
          const SignInPanel(title: 'Profilin burada', text: 'Profilini düzenlemek için giriş yap.')
        else
          AsyncBody(
            account,
            onRetry: () => ref.invalidate(accountProvider),
            loading: const SkeletonRows(),
            builder: (_) => const SkeletonRows(),
          ),
      ],
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form(this.me);

  final AppUser me;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  final _form = GlobalKey<FormState>();
  late final AppUser _before = widget.me;
  late final _name = TextEditingController(text: _before.account.fullName);
  late final _display = TextEditingController(text: _before.displayName);
  late final _phone = TextEditingController(text: _before.account.phonePretty);
  late final _bio = TextEditingController(text: _before.profile.bio);
  late UserRole _role = _before.role;
  late PlaceRef? _place = _before.place;
  bool _busy = false;
  String? _error;

  /// Ekip belgedeki adı onayladı; ad sonradan değişirse rozet başka birini doğrulamış olur.
  late final _nameLocked = _before.badges.identity && _before.account.fullName.isNotEmpty;

  /// SMS ile doğrulanan numara yalnızca yeniden doğrulamayla değişir.
  late final _phoneLocked = _before.badges.phone;

  bool get _dirty =>
      _name.text != _before.account.fullName ||
      _display.text != _before.displayName ||
      _phone.text != (_before.account.phonePretty ?? '') ||
      _bio.text != (_before.profile.bio ?? '') ||
      _role != _before.role ||
      _place != _before.place;

  @override
  void dispose() {
    for (final t in [_name, _display, _phone, _bio]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!checkForm(_form)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(accountProvider.notifier)
          .apply(
            (r) => r.update(
              fullName: _nameLocked ? null : _name.text.trim(),
              displayName: _display.text.trim(),
              role: _role,
              place: _place == _before.place ? null : _place,
              phone: _phoneLocked ? null : _phone.text.trim(),
              bio: _bio.text.trim(),
            ),
          );
    } on AppFailure catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
      return;
    }
    if (!mounted) return;
    showToast(context, 'Profilin güncellendi.');
    context.pop();
  }

  Future<void> _leave() async {
    if (_busy) return;
    final sure = await confirmSheet(
      context,
      title: 'Kaydetmeden çıkılsın mı?',
      text: 'Yaptığın değişiklikler kaybolur.',
      action: 'Çık',
      danger: true,
    );
    if (sure && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_dirty && !_busy,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) unawaited(_leave());
    },
    child: AppPage(
      title: 'Profili Düzenle',
      bottom: BottomActions(
        children: [
          Expanded(
            child: ActionButton(label: 'Kaydet', onPressed: _save),
          ),
        ],
      ),
      children: [
        Center(child: AvatarPicker(widget.me, size: 92)),
        Text(
          'Ad soyadın ve telefonun dışındakileri diğer üyeler görür.',
          textAlign: TextAlign.center,
          style: context.tt.bodySm.copyWith(color: context.c.textSecondary),
        ),
        Form(
          key: _form,
          onChanged: () => setState(() {}),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              if (_nameLocked)
                LabeledField(
                  'Ad soyad',
                  help: 'Kimliğin onaylı olduğu için ad soyadın değişmez; görünen adında da adın ya da soyadın geçmeli. Değişiklik için Yardım Merkezi’nden yaz.',
                  child: TapField(text: _before.account.fullName, onTap: null, trailing: AppIcons.lock),
                )
              else
                LabeledField(
                  'Ad soyad',
                  child: TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                    inputFormatters: [LengthLimitingTextInputFormatter(120)],
                    validator: (v) => switch ((v ?? '').trim().length) {
                      0 => 'Bu alanı doldur',
                      < 3 => 'En az 3 harf yaz',
                      _ => null,
                    },
                  ),
                ),
              LabeledField(
                'Görünen ad',
                child: TextFormField(
                  controller: _display,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: _phoneLocked ? TextInputAction.done : TextInputAction.next,
                  inputFormatters: [LengthLimitingTextInputFormatter(60)],
                  validator: (v) => switch ((v ?? '').trim().length) {
                    0 => 'Bu alanı doldur',
                    < 2 => 'En az 2 harf yaz',
                    _ => null,
                  },
                ),
              ),
              if (!_phoneLocked)
                LabeledField(
                  'Cep telefonu (isteğe bağlı)',
                  child: TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    decoration: const InputDecoration(hintText: '0532 111 22 33'),
                    validator: checkPhone,
                  ),
                ),
              LabeledField(
                'Rol',
                child: OptionField<UserRole>(
                  title: 'Rol',
                  options: _roles,
                  icons: _roleIcons,
                  value: _role,
                  onChanged: (v) => setState(() => _role = v ?? _role),
                ),
              ),
              LabeledField(
                'Konum (isteğe bağlı)',
                child: PlaceField(value: _place, onChanged: (p) => setState(() => _place = p)),
              ),
              LabeledField(
                'Hakkında (isteğe bağlı)',
                child: TextFormField(
                  controller: _bio,
                  minLines: 4,
                  maxLines: 10,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: [LengthLimitingTextInputFormatter(1000)],
                  decoration: const InputDecoration(hintText: 'İşletmeni birkaç cümleyle anlat'),
                ),
              ),
              if (_error != null) SheetError(_error!, title: 'Kaydedilemedi'),
            ],
          ),
        ),
      ],
    ),
  );
}
