import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'common.dart';
import 'invite.dart';
import 'panel.dart';

/// Kurumsal işletme paneli ve toplu ilan yükleme. Davet bağlantısı da burada açılır.
class OrganizationScreen extends ConsumerWidget {
  const OrganizationScreen({super.key, this.inviteToken});

  /// Davet bağlantısındaki anahtar.
  final String? inviteToken;

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    if (!await organizationForm(context, ref) || !context.mounted) return;
    ref
      ..invalidate(accountProvider)
      ..invalidate(verificationsProvider);
    showToast(context, 'Kurumun açıldı.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final token = inviteToken;
    final signedIn = ref.watch(isSignedInProvider);
    final value = ref.watch(organizationProvider);
    if (signedIn) {
      if (value.value case final org?) return OrganizationHome(org, inviteToken: token);
    }
    return AppPage(
      title: 'Kurumsal Panel',
      children: [
        if (token != null) InviteCard(token),
        if (signedIn)
          AsyncBody(
            value,
            compact: token != null,
            onRetry: () => ref.invalidate(organizationProvider),
            loading: token == null ? const _Skeleton() : const SizedBox.shrink(),
            builder: (_) => token != null
                ? const SizedBox.shrink()
                : EmptyState(
                    title: 'Kurumsal hesabını aç',
                    text: 'Ekibini davet et, yetki ver, Excel dosyandan toplu ilan yükle.',
                    icon: AppIcons.buildings,
                    action: Column(
                      children: [
                        FilledButton(onPressed: () => _create(context, ref), child: const Text('Kurum Aç')),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: () => unawaited(enterInvite(context, ref)),
                          child: const Text('Davet kodum var'),
                        ),
                      ],
                    ),
                  ),
          )
        else if (token == null)
          const SignInPanel(
            title: 'Kurumsal hesabın burada',
            text: 'Ekibini yönetmek ve toplu ilan yüklemek için giriş yap.',
            icon: AppIcons.buildings,
          ),
      ],
    );
  }
}

/// Panelin kimlik kartı ve dört sayısı biçimindeki iskelet.
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => const Shimmer(
    child: Column(
      spacing: 14,
      children: [
        SkeletonBox(height: 150, radius: ThRadius.lg),
        Row(
          spacing: 12,
          children: [
            Expanded(child: SkeletonBox(height: 118, radius: ThRadius.lg)),
            Expanded(child: SkeletonBox(height: 118, radius: ThRadius.lg)),
          ],
        ),
        Row(
          spacing: 12,
          children: [
            Expanded(child: SkeletonBox(height: 118, radius: ThRadius.lg)),
            Expanded(child: SkeletonBox(height: 118, radius: ThRadius.lg)),
          ],
        ),
      ],
    ),
  );
}
