import 'package:core_data/core_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../kit/kit.dart';
import 'disputes.dart';

/// Üyenin tarafı olduğu uyuşmazlık kaydı.
class DisputeScreen extends ConsumerWidget {
  const DisputeScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(isSignedInProvider);
    return AppPage(
      title: 'Uyuşmazlık Kaydı',
      onRefresh: signedIn
          ? () {
              ref.invalidate(disputeProvider(id));
              return runAction(context, () => ref.read(disputeProvider(id).future));
            }
          : null,
      children: [
        if (signedIn)
          DisputeThread(id)
        else
          const SignInPanel(
            title: 'Bu kaydı görmek için giriş yap',
            text: 'Uyuşmazlık kayıtlarını yalnızca taraflar ve destek ekibi görebilir.',
          ),
      ],
    );
  }
}
