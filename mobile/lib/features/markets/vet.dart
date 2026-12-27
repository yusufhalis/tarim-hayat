import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../listing/requests.dart';
import 'service_card.dart';
import 'vet_emergency.dart';

/// Veteriner hizmetleri: acil çağrı, hekimler, klinikler ve randevu.
class VetScreen extends StatelessWidget {
  const VetScreen({super.key, this.params = const {}});

  /// Süzgeçler; `acil` bildirimden gelen çağrının kimliğidir.
  final Map<String, String> params;

  /// Adres değeri → sekme adı ve arama süzgeci.
  static const _tabs = <String?, (String, Map<String, Object?>)>{
    null: ('Veterinerler', {'vet_listing_type': 'provider', 'provider_type': 'vet'}),
    'klinik': ('Klinikler', {'vet_listing_type': 'provider', 'provider_type': 'clinic'}),
    'hizmet': ('Hizmetler', {'vet_listing_type': 'service'}),
  };

  static const _services = <String, (IconData, String)>{
    'mass_vaccination': (AppIcons.syringe, 'Toplu Aşılama'),
    'emergency_birth': (AppIcons.birth, 'Acil Doğum'),
    'ultrasound': (AppIcons.herd, 'Ultrason'),
    'insemination': (AppIcons.breeding, 'Suni Tohumlama'),
  };

  static String? _tab(MarketFilters f) => _tabs.containsKey(f['sekme']) ? f['sekme'] : null;

  @override
  Widget build(BuildContext context) => MarketScreen(
    title: 'Veteriner Hizmetleri',
    path: '/veteriner-hizmetleri',
    kind: ListingKind.vet,
    params: {...params}
      ..removeWhere((key, value) => key == 'acil' || (key == 'hizmet' && !_services.containsKey(value))),
    query: (ref, f) => ListingQuery(
      kinds: const [ListingKind.vet],
      filters: {
        ...f.common(ref),
        ..._tabs[_tab(f)]!.$2,
        if (f['hizmet'] case final service?) 'services': [service],
      },
    ),
    saveName: (_, _) => 'Veteriner araması',
    top: _top,
    loading: const ServiceSkeletons(),
    item: (context, f, listing) => VetCard(listing, service: f['hizmet']),
    onCreate: (context) => unawaited(context.push('/ilan-ver?tur=vet')),
    onRefresh: (ref) => ref.invalidate(emergenciesProvider),
    empty: const EmptyState(
      title: 'Burada henüz ilan yok',
      text:
          'Hekim ya da klinik sahibiysen ilanını ver, yetiştiriciler seni bulsun. '
          'Yeni ilan gelince haber almak için sağ üstteki zile dokun.',
      icon: AppIcons.vet,
      action: CreateListingButton(ListingKind.vet),
    ),
  );

  Widget _top(BuildContext context, WidgetRef ref, MarketFilters f) {
    final calls = ref.watch(emergenciesProvider).value;
    final (isVet, diploma) = ref.watch(
      accountProvider.select((a) => (a.value?.role == UserRole.vet, a.value?.badges.vet ?? false)),
    );
    final wanted = params['acil'];
    final gone =
        wanted != null &&
        calls != null &&
        ref.watch(isSignedInProvider) &&
        [?calls.mine, ...calls.incoming].every((e) => e.id != wanted);
    return Padding(
      padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          // Hekim telefonda bildirime dokununca ilk gördüğü, gelen çağrı olsun.
          if (gone)
            const Callout(
              title: 'Bu çağrı artık açık değil',
              text: 'Başka bir hekim kabul etmiş ya da çağrı kapatılmış olabilir.',
              tone: Tone.neutral,
            ),
          for (final first in [true, false])
            for (final call in calls?.incoming ?? const <VetEmergency>[])
              if ((call.id == wanted) == first)
                IncomingCall(call, key: ValueKey(call.id), highlighted: call.id == wanted),
          if (isVet) ...[
            if (!diploma) const DiplomaNote(),
            MenuGroup(
              children: [
                MenuTile(
                  icon: AppIcons.clock,
                  title: 'Randevu Saatlerim',
                  subtitle: 'Hekim hesabın açık. Randevu verdiğin gün ve saatleri buradan belirle.',
                  onTap: () => unawaited(editVetHours(context, ref)),
                ),
              ],
            ),
          ],
          EmergencyPanel(calls?.mine),
          TileGrid(
            columns: 4,
            gap: 8,
            children: [
              for (final MapEntry(:key, value: (icon, label)) in _services.entries)
                MarketCategory(
                  icon: icon,
                  label: label,
                  selected: f['hizmet'] == key,
                  onTap: () => f.set({'hizmet': f['hizmet'] == key ? null : key}),
                ),
            ],
          ),
          PillTabs(
            labels: [for (final (label, _) in _tabs.values) label],
            index: _tabs.keys.toList().indexOf(_tab(f)),
            onChanged: (i) => f.set({'sekme': _tabs.keys.elementAt(i)}),
          ),
        ],
      ),
    );
  }
}

/// Hekim, klinik ya da hizmet ilanı.
class VetCard extends StatelessWidget {
  const VetCard(this.listing, {super.key, this.service});

  final Listing listing;

  /// Süzülen hizmet; ilk sırada yazılır ve randevuda seçili gelir.
  final String? service;

  /// Kartta yazılan hizmet sayısı; gerisi `+3` diye özetlenir.
  static const _shown = 3;

  @override
  Widget build(BuildContext context) {
    final specs = listing.specs;
    final offered = specs.list('services').where(ListingLabels.vetService.containsKey);
    final services = [...offered.where((s) => s == service), ...offered.where((s) => s != service)];
    final clinic = specs.text('clinic_name');
    final years = specs.number('experience_years') ?? 0;
    final radius = specs.number('service_radius_km') ?? 0;
    return ServiceCard(
      listing,
      action: 'Randevu Al',
      onAction: (context, _) => unawaited(showAppSheet<void>(context, (_) => VetBooking(listing, service: service))),
      // Klinik adı çoğu zaman başlıkta zaten yazar.
      headline: clinic == null || listing.title.contains(clinic) ? null : clinic,
      facts: [if (years > 0) '${years.toInt()} yıl deneyim', if (radius > 0) '${Fmt.number(radius)} km çevreye gelir'],
      tags: [
        if (specs.flag('license_verified')) const AppBadge('Diploma onaylı', icon: AppIcons.certificate),
        for (final s in services.take(_shown)) AppBadge(ListingLabels.vetService[s]!, tone: Tone.neutral),
        if (services.length > _shown) AppBadge('+${services.length - _shown}', tone: Tone.neutral),
      ],
    );
  }
}
