import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'shared.dart';

String _nameOf(VerificationRequest v) => v.fullName ?? v.user?.displayName ?? 'Üye';

/// Rozetin yanında duracağı ad: işletme belgesinde kurumun adı, ötekilerde yasal addan
/// farklıysa üyenin görünen adı.
String? _shownAs(VerificationRequest v) {
  if (v.type == VerificationType.company) {
    return 'Uygulamadaki kurum: ${v.user?.organizationName ?? 'yok, üye henüz kurum açmamış'}';
  }
  final shown = v.user?.displayName;
  return shown == null || shown == v.fullName ? null : 'Uygulamada görünen ad: $shown';
}

/// Bekleyen belge başvuruları.
class VerificationQueuePage extends StatelessWidget {
  const VerificationQueuePage({super.key});

  @override
  Widget build(BuildContext context) => QueuePage<VerificationRequest>(
    title: 'Doğrulamalar',
    noun: 'başvuru',
    hint: 'Belgeyi aç, adla eşleştiğini kontrol et, sonra karar ver.',
    queue: adminVerificationsProvider,
    idOf: (v) => v.id,
    empty: const EmptyState(
      title: 'Bekleyen başvuru yok',
      text: 'Üyelerin yüklediği kimlik, ÇKS, diploma ve şirket belgeleri burada incelenir.',
      icon: AppIcons.idCard,
    ),
    card: _RequestCard.new,
  );
}

class _RequestCard extends ConsumerWidget {
  const _RequestCard(this.request, this.settle);

  final VerificationRequest request;
  final Settle settle;

  Future<bool> _decide(BuildContext context, WidgetRef ref, bool approve) async {
    final v = request;
    final repo = ref.read(adminRepositoryProvider);
    if (!approve) {
      return reasonSheet(
        context,
        title: 'Belgeyi Reddet',
        submit: 'Reddet',
        subtitle: 'Gerekçe üyeye gönderilir; yeni belge yükleyebilir',
        hint: 'Örn. Belge okunmuyor. Daha net bir fotoğraf yükleyebilir misin?',
        onSave: (reason) => repo.reviewVerification(v.id, approve: false, reason: reason),
        success: 'Reddedildi, gerekçe üyeye gönderildi.',
      );
    }
    final sure = await confirmSheet(
      context,
      title: 'Belge onaylansın mı?',
      text: [
        '${_nameOf(v)} adlı üyeye "${v.type.badgeLabel}" rozeti verilecek. Belgedeki adın aynı olduğunu kontrol et.',
        ?_shownAs(v),
      ].join('\n\n'),
      action: 'Onayla',
    );
    if (!sure || !context.mounted) return false;
    return runAction(
      context,
      () => repo.reviewVerification(v.id, approve: true),
      success: 'Onaylandı; rozet üyenin profiline işlendi.',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = request;
    final user = v.user;
    return RecordCard(
      leading: IconBox(v.documentPath.toLowerCase().endsWith('.pdf') ? AppIcons.pdf : AppIcons.idCard),
      title: _nameOf(v),
      badges: [AppBadge(v.type.label, tone: Tone.sky)],
      lines: [?_shownAs(v), 'Başvuru: ${Fmt.dateTime(v.createdAt)}', if (v.note case final note?) 'Not: $note'],
      trailing: user == null
          ? null
          : IconButton(
              tooltip: 'Üyenin profili',
              onPressed: () => context.push('/uye/${user.id}'),
              icon: const Icon(AppIcons.profile, size: 21),
            ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          OutlinedButton.icon(
            onPressed: () =>
                showStoredDoc(context, bucket: FileBucket.verificationDocs, path: v.documentPath, title: v.type.label),
            icon: const Icon(AppIcons.eye, size: 19),
            label: const Text('Belgeyi Aç'),
          ),
          DecisionButtons(onDecide: (approve) => settle(() => _decide(context, ref, approve))),
        ],
      ),
    );
  }
}
