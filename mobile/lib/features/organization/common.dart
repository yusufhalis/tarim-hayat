import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';

Tone roleTone(OrgRole role) => switch (role) {
  OrgRole.owner => Tone.gold,
  OrgRole.admin => Tone.brand,
  OrgRole.editor => Tone.sky,
  OrgRole.viewer => Tone.neutral,
};

IconData roleIcon(OrgRole role) => switch (role) {
  OrgRole.owner => AppIcons.crown,
  OrgRole.admin => AppIcons.users,
  OrgRole.editor => AppIcons.edit,
  OrgRole.viewer => AppIcons.eye,
};

/// Kurumla ilgili işlemi yapar ve paneli tazeler.
Future<bool> runOnOrganization(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function(OrganizationRepository repo) action, {
  String? success,
}) => runAction(context, () async {
  await action(ref.read(organizationRepositoryProvider));
  if (context.mounted) ref.invalidate(organizationProvider);
}, success: success);

/// Kurum bilgilerini sorar ve kaydeder; [org] yoksa yeni kurum açar.
Future<bool> organizationForm(BuildContext context, WidgetRef ref, [OrganizationPanel? org]) => saveSheet(
  context,
  title: org == null ? 'Kurum Aç' : 'Kurum Bilgileri',
  subtitle: 'Kurum adın ilanlarında görünür',
  submit: org == null ? 'Kurumu Aç' : 'Kaydet',
  place: org?.place,
  note: org?.verified ?? false
      ? 'Kurum adını değiştirirsen "Kurumsal onaylı" işareti, belgen yeni adla incelenene kadar kalkar. '
            'Belgeni sildiysen yeniden göndermen gerekir.'
      : null,
  fields: [
    FieldSpec(
      'name',
      'Kurum adı',
      initial: org?.name ?? '',
      hint: 'Çiftlik, kooperatif ya da firma adı',
      formatters: [LengthLimitingTextInputFormatter(120)],
      validator: (s) => s.length < 2 ? 'En az 2 harf yaz' : null,
    ),
    FieldSpec(
      'type',
      'Kurum türü',
      initial: org?.type.label ?? '',
      options: [for (final t in OrganizationType.values) t.label],
    ),
    const FieldSpec('place', 'Konum', required: false),
    FieldSpec(
      'about',
      'Tanıtım',
      initial: org?.description ?? '',
      hint: 'Ne üretiyor, ne satıyorsunuz?',
      lines: 3,
      required: false,
      formatters: [LengthLimitingTextInputFormatter(2000)],
    ),
  ],
  onSave: (v, place) => ref
      .read(organizationRepositoryProvider)
      .save(
        name: v['name']!,
        type: OrganizationType.values.firstWhere((t) => t.label == v['type']),
        place: place == org?.place ? null : place,
        description: v['about'],
      ),
);
