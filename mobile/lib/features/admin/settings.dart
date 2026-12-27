import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'settings_catalog.dart';
import 'shared.dart';

Future<void> _pull(WidgetRef ref) =>
    pullToRefresh(() => ref.invalidate(adminSettingsProvider), () => ref.read(adminSettingsProvider.future));

/// Sunucu ayarlarının bölümleri; yalnızca yöneticiye açıktır.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(
    title: 'Ayarlar',
    onRefresh: () => _pull(ref),
    children: [
      AsyncBody(
        ref.watch(adminSettingsProvider),
        onRetry: () => ref.invalidate(adminSettingsProvider),
        loading: const SkeletonRows(),
        builder: (settings) => MenuGroup(
          children: [
            for (final (:title, :icon, :rows) in groupSettings(settings))
              MenuTile(
                icon: icon,
                title: title,
                subtitle: '${rows.length} ayar',
                onTap: () => openSection<void>(context, _GroupPage(title)),
              ),
          ],
        ),
      ),
    ],
  );
}

class _GroupPage extends ConsumerWidget {
  const _GroupPage(this.title);

  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(
    title: title,
    onRefresh: () => _pull(ref),
    children: [
      AsyncBody(
        ref.watch(adminSettingsProvider),
        onRetry: () => ref.invalidate(adminSettingsProvider),
        loading: const SkeletonRows(),
        builder: (settings) => MenuGroup(
          children: [
            for (final group in groupSettings(settings))
              if (group.title == title)
                for (final (setting, info) in group.rows) _SettingRow(setting, info),
          ],
        ),
      ),
    ],
  );
}

class _SettingRow extends ConsumerWidget {
  const _SettingRow(this.setting, this.info);

  final AppSetting setting;
  final SettingInfo info;

  void _refresh(WidgetRef ref) => ref
    ..invalidate(adminSettingsProvider)
    ..invalidate(adminAuditProvider)
    ..invalidate(adminHealthProvider)
    ..invalidate(appConfigProvider);

  Future<void> _toggle(BuildContext context, WidgetRef ref, bool value) async {
    if (setting.key == 'escrow_enabled' && value) {
      await showAppSheet<void>(
        context,
        (context) => AppSheet(
          title: 'Emanet ödeme bu sürümde açılamaz',
          actions: [FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Tamam'))],
          child: Text(
            'Emanet başlatma ekranı henüz yok ve lisanslı bir ödeme kuruluşu bağlı değil. Şimdi açılsa üyelere '
            'kullanamayacakları bir hizmet vaat edilir. İkisi de hazır olunca uygulama güncellenir ve buradan açılır.',
            style: context.tt.body.copyWith(color: context.c.textSecondary),
          ),
        ),
      );
      return;
    }
    await runAction(
      context,
      () => ref.read(adminRepositoryProvider).setSetting(setting.key, value),
      success: 'Ayar kaydedildi.',
    );
    if (context.mounted) _refresh(ref);
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final value = setting.value;
    final isNumber = value is num;
    final range = '${info.min} ile ${info.max} arasında';
    final field = switch (setting.key) {
      _ when isNumber => FieldSpec(
        'value',
        'Yeni değer',
        initial: '$value',
        keyboard: const TextInputType.numberWithOptions(signed: true),
        validator: (t) => switch (int.tryParse(t)) {
          null => 'Tam sayı yaz',
          final n when n < info.min || n > info.max => '$range olmalı',
          _ => null,
        },
      ),
      'vet_default_slots' => FieldSpec(
        'value',
        'Yeni değer',
        initial: '$value'.replaceAll(',', ', '),
        hint: '09:00, 10:30, 14:00',
        validator: (t) => slotList(t) == null ? 'Saatleri 09:00, 10:30 gibi yaz; araya virgül koy' : null,
      ),
      'support_email' => FieldSpec(
        'value',
        'Yeni değer',
        initial: '$value',
        required: false,
        keyboard: TextInputType.emailAddress,
        validator: Validators.email,
      ),
      'support_phone' => FieldSpec(
        'value',
        'Yeni değer',
        initial: '$value',
        required: false,
        keyboard: TextInputType.phone,
        validator: (t) =>
            RegExp(r'^\+?[\d ()-]+$').hasMatch(t) &&
                const [7, 10, 11, 12].contains(t.replaceAll(RegExp(r'\D'), '').length)
            ? null
            : 'Geçerli bir telefon yaz',
      ),
      _ => FieldSpec(
        'value',
        'Yeni değer',
        initial: '${value ?? ''}',
        required: false,
        formatters: [LengthLimitingTextInputFormatter(200)],
      ),
    };
    final saved = await saveSheet(
      context,
      title: info.label,
      subtitle: info.note ?? setting.description,
      submit: 'Kaydet',
      note: isNumber ? '$range bir sayı yaz.' : null,
      fields: [field],
      onSave: (v, _) {
        final text = v['value']!;
        return ref
            .read(adminRepositoryProvider)
            .setSetting(
              setting.key,
              isNumber ? int.parse(text) : (setting.key == 'vet_default_slots' ? slotList(text)! : text),
            );
      },
    );
    if (!saved || !context.mounted) return;
    showToast(context, 'Ayar kaydedildi.');
    _refresh(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final value = setting.value;
    final text = switch (value) {
      final int n => Fmt.count(n),
      final String s when setting.key == 'vet_default_slots' => s.replaceAll(',', ', '),
      _ => '${value ?? ''}',
    };
    final note = switch (info.note ?? setting.description) {
      final n? when n != info.label => n,
      _ => null,
    };
    if (value is bool) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: SwitchRow(title: info.label, subtitle: note, value: value, onChanged: (v) => _toggle(context, ref, v)),
      );
    }
    return InkWell(
      onTap: () => _edit(context, ref),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(info.label, style: tt.label.copyWith(color: c.textStrong)),
                  const SizedBox(height: 2),
                  Text(
                    text.isEmpty ? 'Boş' : info.show.replaceFirst('#', text),
                    style: tt.subtitle.copyWith(color: text.isEmpty ? c.textMuted : c.brandText),
                  ),
                  if (note != null) ...[
                    const SizedBox(height: 3),
                    Text(note, style: tt.caption.copyWith(color: c.textSecondary)),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(AppIcons.edit, size: 18, color: c.textMuted),
          ],
        ),
      ),
    );
  }
}
