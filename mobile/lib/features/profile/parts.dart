import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../app/router.dart';
import '../../kit/kit.dart';

/// Simge, başlık, açıklama ve anahtardan oluşan ayar satırı; satırın her yerine dokunulabilir.
class SwitchTile extends StatelessWidget {
  const SwitchTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  void _set(bool on) {
    unawaited(HapticFeedback.selectionClick());
    onChanged!(on);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final enabled = onChanged != null;
    return MergeSemantics(
      child: InkWell(
        onTap: enabled ? () => _set(!value) : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          child: Row(
            children: [
              IconBox(icon, tone: enabled ? Tone.brand : Tone.neutral),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.tt.subtitle.copyWith(color: c.textStrong)),
                    Text(subtitle, style: context.tt.caption.copyWith(color: c.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Switch(value: value, onChanged: enabled ? _set : null),
            ],
          ),
        ),
      ),
    );
  }
}

/// Oturumu kapatır ve ana sayfaya döner. [context] sayfanın kendisi olmalı: oturum kapanınca
/// üyeye özel bölümler ekrandan kalkar.
Future<void> signOut(BuildContext context, WidgetRef ref) async {
  final sure = await confirmSheet(
    context,
    title: 'Çıkış yapmak istiyor musun?',
    text: 'İlanların, mesajların ve favorilerin hesabında durur; yeniden giriş yapınca hepsini burada bulursun.',
    action: 'Çıkış Yap',
  );
  if (!sure || !context.mounted) return;
  if (await runAction(context, ref.read(authRepositoryProvider).signOut) && context.mounted) startOver(ref);
}

/// Bütün sayfaları kapatıp ana sayfayı baştan açar. Sekmeler arka planda açık kalır; yeniden kurulmazsa telefonda
/// sonra oturum açan üye, öncekinin sohbetlerini ve tekliflerini görebilirdi.
void startOver(WidgetRef ref) => ref.invalidate(routerProvider);

/// Solda görsel, yanında ad, açıklama ve rozetler bulunan satır; ölçüleri [MenuTile] ile aynıdır.
class BadgeRow extends StatelessWidget {
  const BadgeRow({
    super.key,
    required this.lead,
    required this.title,
    required this.onTap,
    this.text,
    this.badges = const [],
    this.trailing = AppIcons.right,
  });

  final Widget lead;
  final String title;
  final String? text;
  final List<Widget> badges;

  /// Null ise satıra dokunulmaz, sondaki simge de çıkmaz.
  final VoidCallback? onTap;
  final IconData trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            SizedBox(width: 44, child: Center(child: lead)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.subtitle.copyWith(color: c.textStrong),
                  ),
                  if (text != null)
                    Text(
                      text!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.caption.copyWith(color: c.textSecondary),
                    ),
                  if (badges.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 5, children: badges),
                  ],
                ],
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 10),
              Icon(trailing, size: trailing == AppIcons.right ? 16 : 22, color: c.textMuted),
            ],
          ],
        ),
      ),
    );
  }
}
