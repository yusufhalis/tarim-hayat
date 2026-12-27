import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../listing/requests.dart';
import 'market_tabs.dart';
import 'service_card.dart';

const _post = '/ilan-ver?tur=job&side=';

/// Çoban ve tarım işçisi ilanları.
class JobsScreen extends StatelessWidget {
  const JobsScreen({super.key, this.params = const {}});

  final Map<String, String> params;

  /// Bir tarafa özel süzgeçler. Adressiz sekme "İş Veren"dir.
  static const _only = <String?, Set<String>>{
    'arayan': {'deneyim'},
    null: {'sigorta', 'konaklama', 'aile', 'maas'},
  };

  static bool _seekers(MarketFilters f) => f['sekme'] == 'arayan';

  static MapEntry<String, String>? _position(MarketFilters f) => f.choice('pozisyon', ListingLabels.jobPosition);

  static ListingQuery _query(WidgetRef ref, MarketFilters f) => ListingQuery(
    kinds: const [ListingKind.job],
    filters: {
      ...f.common(ref),
      'side': _seekers(f) ? 'seeker' : 'employer',
      if (_position(f) case final p?) 'positions': [p.key],
      'min_salary': ?f.number('maas'),
      if (f.on('sigorta')) 'insurance': true,
      if (f.on('konaklama')) 'accommodation': true,
      if (f.on('aile')) 'family_housing': true,
      if (f.on('deneyim')) 'min_experience_years': 5,
    },
  );

  static String _saveName(WidgetRef ref, MarketFilters f) => switch (_position(f)) {
    final p? => '${p.value} ilanları',
    null => _seekers(f) ? 'İş arayan çobanlar' : 'Çoban aranan işler',
  };

  @override
  Widget build(BuildContext context) => MarketScreen(
    title: 'Çoban İlanları',
    path: '/coban-ilanlari',
    kind: ListingKind.job,
    params: tabParams(params, _only),
    query: _query,
    saveName: _saveName,
    uncounted: const {'deneyim', 'sigorta', 'konaklama', 'aile'},
    top: (context, ref, f) => Padding(
      padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 12),
      child: PillTabs(
        labels: const ['İş Arayan', 'İş Veren'],
        index: _seekers(f) ? 0 : 1,
        onChanged: (i) => openTab(f, i == 0 ? 'arayan' : null, _only),
      ),
    ),
    pills: (context, ref, f) => [
      if (_position(f) case final p?) _Applied(p.value, () => f.set({'pozisyon': null})),
      if (f.number('maas') case final n?) _Applied('En az ${fmtTl(n)} maaş', () => f.set({'maas': null})),
      if (_seekers(f))
        TogglePill(f, 'deneyim', '5 yıl ve üzeri deneyim')
      else ...[
        TogglePill(f, 'sigorta', 'SSK', icon: AppIcons.shield),
        TogglePill(f, 'konaklama', 'Konaklama', icon: AppIcons.bed),
        TogglePill(f, 'aile', 'Aile evi', icon: AppIcons.home),
      ],
    ],
    filters: (context, ref, f) => [
      ChoiceFilter(f, title: 'Pozisyon', param: 'pozisyon', labels: ListingLabels.jobPosition),
      if (!_seekers(f)) NumberFilter(f, param: 'maas', title: 'En az aylık maaş', suffix: 'TL', hint: '30.000'),
      PlaceFilter(f, f.place(ref)),
    ],
    loading: const ServiceSkeletons(),
    item: (context, f, listing) => JobCard(listing),
    onCreate: (context) => unawaited(
      showActions(
        context,
        title: 'İlan ver',
        actions: [
          SheetAction(
            'Çoban Arıyorum',
            AppIcons.briefcase,
            () => context.push('${_post}employer'),
            detail: 'İşini yaz, çobanlar ve işçiler başvursun',
          ),
          SheetAction(
            'İş Arıyorum',
            AppIcons.shepherd,
            () => context.push('${_post}seeker'),
            detail: 'Deneyimini yaz, sürü sahipleri sana teklif versin',
          ),
        ],
      ),
    ),
    empty: EmptyState(
      title: 'Burada henüz ilan yok',
      text: 'Sürü sahipleri ile deneyimli çobanlar ve tarım işçileri burada buluşur. İlk ilanı sen ver.',
      icon: AppIcons.shepherd,
      action: Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.center,
        children: [
          FilledButton(onPressed: () => context.push('${_post}employer'), child: const Text('Çoban Arıyorum')),
          OutlinedButton(onPressed: () => context.push('${_post}seeker'), child: const Text('İş Arıyorum')),
        ],
      ),
    ),
    after: (context, ref, f, items) => const [_Promises()],
  );
}

/// Seçilmiş süzgeç; dokununca kalkar.
class _Applied extends StatelessWidget {
  const _Applied(this.label, this.onRemove);

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => ChoicePill(label: label, icon: AppIcons.close, selected: true, onTap: onRemove);
}

/// İş arayan ya da işveren ilanı; ilk bakışta kişi, deneyim, ücret ve barınma görünür.
class JobCard extends StatelessWidget {
  const JobCard(this.listing, {super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final specs = listing.specs;
    final info = specs.attributes;
    final seeker = specs.isJobSeeker;
    final years = info['Deneyim'];
    final references = specs.number('verified_reference_count') ?? 0;
    final facts = [
      if (seeker && years != null) 'Deneyim: $years' else ?info['Hayvan Sayısı'],
      ?info['Pozisyon'],
      if (seeker) ...[
        if (references > 0) '${references.toInt()} referans',
        if (years != null) ?info['Hayvan Sayısı'],
      ] else ...[
        ?info['Kişi Sayısı'],
        if (years != null) 'Deneyim: $years',
      ],
    ];
    return ServiceCard(
      listing,
      action: seeker ? 'İş Teklif Et' : 'Başvur',
      onAction: (context, ref) => applyToJob(context, ref, listing),
      headline: facts.firstOrNull,
      facts: facts.skip(1).toList(),
      tags: [
        if (!seeker) ...[
          if (specs.flag('insurance')) const AppBadge('SSK', tone: Tone.neutral, icon: AppIcons.shield),
          if (specs.flag('family_housing'))
            const AppBadge('Aile evi', tone: Tone.neutral, icon: AppIcons.home)
          else if (specs.flag('accommodation'))
            const AppBadge('Konaklama', tone: Tone.neutral, icon: AppIcons.bed),
          if (specs.flag('meals')) const AppBadge('Yemek dahil', tone: Tone.neutral, icon: AppIcons.check),
          if (specs.flag('seasonal')) const AppBadge('Sezonluk', tone: Tone.neutral, icon: AppIcons.calendar),
        ],
      ],
    );
  }
}

/// İki tarafın da anlaşmadan önce bilmesi gerekenler.
class _Promises extends StatelessWidget {
  const _Promises();

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      spacing: 16,
      children: [
        for (final (icon, tone, title, text) in const [
          (
            AppIcons.verified,
            Tone.brand,
            'Doğrulanmış işverenler',
            'Kimlik ve ÇKS kaydı onaylı işletmeler rozetle gösterilir.',
          ),
          (
            AppIcons.star,
            Tone.gold,
            'Puan ve yorumlar',
            'Uygulamadan görüştüğün kişiyi puanla; önceki yorumları profilinde oku.',
          ),
          (
            AppIcons.clipboard,
            Tone.sky,
            'Şeffaf koşullar',
            'İlanda maaş, sigorta, konaklama ve yemek için ayrı alanlar var; eksik olanı mesajla sor.',
          ),
        ])
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBox(icon, tone: tone, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.tt.label.copyWith(color: context.c.textStrong)),
                    const SizedBox(height: 2),
                    Text(text, style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
      ],
    ),
  );
}
