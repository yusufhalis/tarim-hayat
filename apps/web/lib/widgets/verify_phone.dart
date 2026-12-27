import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/icons.dart';
import 'feedback.dart';
import 'form_dialog.dart';

/// Üyenin telefonunu SMS koduyla doğrular; doğrulanmış numara da yenisiyle değiştirilebilir.
Future<void> verifyPhone(BuildContext context, WidgetRef ref) async {
  if (!requireSignIn(context, ref, 'Telefonunu doğrulamak için önce giriş yapmalısın.')) return;
  final auth = ref.read(authRepositoryProvider);
  final me = ref.read(accountProvider).value;
  final verified = me?.badges.phone ?? false;
  var phone = '';
  final sent = await saveDialog(
    context,
    title: verified ? 'Telefonunu Değiştir' : 'Telefonunu Doğrula',
    subtitle: '${verified ? 'Yeni numarana' : 'Numarana'} SMS ile 6 haneli bir kod göndereceğiz',
    icon: AppIcons.phone,
    submit: 'Kod Gönder',
    fields: [
      FieldSpec(
        'phone',
        verified ? 'Yeni cep telefonu' : 'Cep telefonu',
        initial: verified ? '' : me?.account.phonePretty ?? '',
        hint: '05XX XXX XX XX',
        keyboard: TextInputType.phone,
        // Doğrulanmış numaraya yeniden kod gönderilmez; pencere boşuna kod beklerdi.
        validator: (s) => Validators.phone(s) ?? (verified && Validators.normalizePhone(s) == me?.account.phone ? 'Bu numaran zaten doğrulanmış' : null),
      ),
    ],
    onSave: (v, _) => auth.addPhone(phone = Validators.normalizePhone(v['phone']!)!),
  );
  if (!sent || !context.mounted) return;
  final done = await saveDialog(
    context,
    title: 'Kodu Gir',
    subtitle: '${Fmt.phonePretty(phone)} numarasına gönderdik',
    icon: AppIcons.phone,
    submit: 'Doğrula',
    fields: const [FieldSpec('code', 'SMS kodu', hint: '6 haneli kod', keyboard: TextInputType.number, validator: Validators.otp)],
    onSave: (v, _) => auth.verifyAddedPhone(phone, v['code']!),
  );
  if (!done || !context.mounted) return;
  ref
    ..invalidate(accountProvider)
    ..invalidate(verificationsProvider);
  showToast(context, verified ? 'Telefonun değiştirildi.' : 'Telefonun doğrulandı.');
}
