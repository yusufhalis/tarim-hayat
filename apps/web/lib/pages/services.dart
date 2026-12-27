import 'dart:async';
import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import '../widgets/feedback.dart';
import '../widgets/form_dialog.dart';
import '../widgets/listing_map.dart';
import '../widgets/listing_results.dart';
import '../widgets/photo_band.dart';
import '../widgets/place_picker.dart';
import '../widgets/requests.dart';
import '../widgets/ui.dart';

/// Çoban ve tarım işçisi ilanları.
class JobsPage extends ConsumerWidget {
  const JobsPage({super.key, this.params = const {}});

  final Map<String, String> params;

  /// Bir tarafa özel süzgeçler.
  static const _only = {'deneyim': [0], 'sigorta': [1], 'konaklama': [1], 'aile': [1], 'maas': [1]};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seekers = this.params['sekme'] == 'arayan';
    final params = tabParams(this.params, seekers ? 0 : 1, _only);
    final position = choiceParam(params, 'pozisyon', ListingLabels.jobPosition);
    final salary = numberParam(params, 'maas');
    return PageBody(
      children: [
        PhotoBand(
          image: 'farm/shepherd_01.jpg',
          alignment: const Alignment(0, 0.62),
          title: 'Çoban İlanları',
          text: 'Sürü sahipleri ile deneyimli çobanları ve tarım işçilerini şeffaf koşullarla buluşturuyoruz.',
          actions: [
            FilledButton.icon(onPressed: () => context.go('/ilan-ver?tur=job&side=employer'), style: bandPrimary(), icon: const Icon(AppIcons.add, size: 16), label: const Text('Çoban Arıyorum')),
            OutlinedButton(onPressed: () => context.go('/ilan-ver?tur=job&side=seeker'), style: bandOutline(), child: const Text('İş Arıyorum')),
          ],
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 14,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MarketTabs(const {'arayan': 'İş Arayan', null: 'İş Veren'}, index: seekers ? 0 : 1, only: _only),
            if (seekers)
              TogglePill(params, 'deneyim', '5 yıl ve üzeri deneyim')
            else ...[
              TogglePill(params, 'sigorta', 'SSK'),
              TogglePill(params, 'konaklama', 'Konaklama'),
              TogglePill(params, 'aile', 'Aile evi'),
            ],
            ProvincePill(params),
            if (position != null) ActivePill(position.value, const ['pozisyon']),
            if (salary != null) ActivePill('En az ${fmtTl(salary)} maaş', const ['maas']),
          ],
        ),
        const SizedBox(height: 22),
        ListingResults(
          params: params,
          views: const [MarketView.list, MarketView.map],
          onFilter: () => openFilterDialog(context, [
            choiceField(params, 'pozisyon', 'Pozisyon', ListingLabels.jobPosition),
            if (!seekers) numberField(params, 'maas', 'En az aylık maaş', suffix: 'TL', hint: '30.000'),
          ]),
          saveName: position != null ? '${position.value} ilanları' : (seekers ? 'İş arayan çobanlar' : 'Çoban aranan işler'),
          query: ListingQuery(
            kinds: const [ListingKind.job],
            filters: {
              ...commonFilters(ref, params),
              'side': seekers ? 'seeker' : 'employer',
              if (position != null) 'positions': [position.key],
              'min_salary': ?salary,
              if (params['sigorta'] == '1') 'insurance': true,
              if (params['konaklama'] == '1') 'accommodation': true,
              if (params['aile'] == '1') 'family_housing': true,
              if (params['deneyim'] == '1') 'min_experience_years': 5,
            },
          ),
        ),
        const SizedBox(height: 32),
        const ResponsiveGrid(
          minItemWidth: 280,
          maxColumns: 3,
          children: [
            Callout(title: 'Doğrulanmış işverenler', text: 'Kimlik ve ÇKS kaydı onaylı işletmeler rozetle gösterilir.', icon: AppIcons.verified),
            Callout(title: 'Puan ve yorumlar', text: 'Siteden görüştüğün kişiyi puanla; önceki yorumları profilinde oku.', icon: AppIcons.star, tone: Tone.gold),
            Callout(title: 'Şeffaf koşullar', text: 'İlanda maaş, sigorta, konaklama ve yemek için ayrı alanlar var; eksik olanı mesajla sor.', icon: AppIcons.clipboard, tone: Tone.sky),
          ],
        ),
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────── Veteriner
/// Veteriner hizmetleri.
class VetPage extends ConsumerWidget {
  const VetPage({super.key, this.params = const {}});

  /// Süzgeçler; `acil` bildirimden gelen çağrının kimliğidir.
  final Map<String, String> params;

  static const _services = <(IconData, String, String, String)>[
    (AppIcons.syringe, 'mass_vaccination', 'Toplu Aşılama', 'Sürüye yerinde'),
    (AppIcons.birth, 'emergency_birth', 'Acil Doğum', 'Güç doğum'),
    (AppIcons.herd, 'ultrasound', 'Ultrason', 'Gebelik kontrolü'),
    (AppIcons.breeding, 'insemination', 'Suni Tohumlama', 'Yerinde uygulama'),
  ];

  /// Adres değeri, sekme adı, arama süzgeci.
  static const _tabs = <(String?, String, Map<String, Object?>)>[
    (null, 'Veterinerler', {'vet_listing_type': 'provider', 'provider_type': 'vet'}),
    ('klinik', 'Klinikler', {'vet_listing_type': 'provider', 'provider_type': 'clinic'}),
    ('hizmet', 'Hizmetler', {'vet_listing_type': 'service'}),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = math.max(0, _tabs.indexWhere((t) => t.$1 == params['sekme']));
    final service = params['hizmet'];
    final isVet = ref.watch(accountProvider.select((a) => a.value?.role == UserRole.vet));
    final diploma = ref.watch(accountProvider.select((a) => a.value?.badges.vet ?? false));
    final filters = {...commonFilters(ref, params), if (_services.any((s) => s.$2 == service)) 'services': [service]};
    final everyVet = ListingQuery(kinds: const [ListingKind.vet], filters: filters);
    final providers = ref.watch(listingSearchProvider(marketQuery(ref, ListingQuery(kinds: const [ListingKind.vet], filters: {...filters, 'vet_listing_type': 'provider'}), const {}))).value?.items ?? const <Listing>[];
    final points = ref.watch(listingMapProvider(everyVet)).value ?? const <Listing>[];

    final calls = _IncomingCalls(highlighted: params['acil']);
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (context.isDesktop) calls,
        ResponsiveGrid(
          minItemWidth: 150,
          maxColumns: 4,
          gap: 14,
          children: [
            for (final (icon, key, label, text) in _services)
              CategoryTile(icon: icon, label: label, subtitle: text, selected: key == service, onTap: () => setMarketParams(context, {'hizmet': key == service ? null : key})),
          ],
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 14,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MarketTabs({for (final t in _tabs) t.$1: t.$2}, index: tab),
            ProvincePill(params),
          ],
        ),
        const SizedBox(height: 18),
        ListingResults(
          params: {...params}..remove('acil'),
          views: const [MarketView.list],
          saveName: 'Veteriner araması',
          query: ListingQuery(kinds: const [ListingKind.vet], filters: {...filters, ..._tabs[tab].$3}),
        ),
        if (points.isNotEmpty) ...[const SizedBox(height: 24), ListingMap(points, height: 340)],
      ],
    );
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _EmergencyPanel(),
        if (isVet && !diploma) ...[const SizedBox(height: 16), const DiplomaNote()],
        if (isVet) ...[
          const SizedBox(height: 16),
          Callout(
            title: 'Hekim hesabın açık',
            text: 'Randevu verdiğin gün ve saatleri buradan belirle.',
            icon: AppIcons.clock,
            action: OutlinedButton(onPressed: () => editVetHours(context, ref), child: const Text('Randevu Saatlerim')),
          ),
        ],
        if (providers.isNotEmpty) ...[const SizedBox(height: 16), VetBooking(providers, title: 'Hızlı randevu')],
      ],
    );
    return PageBody(
      children: [
        const PageHeader(
          title: 'Veteriner Hizmetleri',
          subtitle: 'Yakınındaki hekim ve klinikler, randevu ve acil çağrı',
          icon: AppIcons.vet,
          actions: [CreateListingButton(ListingKind.vet)],
        ),
        if (context.isDesktop)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: main), const SizedBox(width: 22), SizedBox(width: 350, child: side)])
        else ...[
          // Hekim telefonda bildirime dokununca ilk gördüğü, gelen çağrı olsun.
          calls,
          side,
          const SizedBox(height: 22),
          main,
        ],
      ],
    );
  }
}

Future<void> _closeCall(BuildContext context, WidgetRef ref, VetEmergency call) async {
  await runAction(
    context,
    () async {
      try {
        await ref.read(servicesRepositoryProvider).closeEmergency(call.id);
      } on NotFoundFailure {
        throw const NotFoundFailure('Bu çağrı zaten kapanmış.');
      }
    },
    success: call.isOpen ? 'Acil çağrın iptal edildi.' : 'Acil çağrı kapatıldı.',
  );
  // Çağrı bu arada başka yerden kapanmış ya da üstlenilmiş olabilir: kutu her durumda yenilenir.
  if (context.mounted) ref.invalidate(emergenciesProvider);
}

/// Acil çağrı kutusu; açık çağrı varken onun durumunu gösterir.
class _EmergencyPanel extends ConsumerWidget {
  const _EmergencyPanel();

  Future<void> _call(BuildContext context, WidgetRef ref) async {
    if (!requireSignIn(context, ref, 'Acil hekim çağırmak için önce giriş yapmalısın.')) return;
    final call = await showDialog<VetEmergency>(context: context, builder: (context) => const _EmergencyDialog());
    if (!context.mounted) return;
    ref.invalidate(emergenciesProvider);
    if (call == null) return;
    if (call.calledCount > 0) {
      showToast(context, '${call.calledCount} hekime haber verildi. Çağrını kabul eden seninle iletişime geçecek.', icon: AppIcons.phoneFill);
    } else {
      await showDialog<void>(context: context, builder: (context) => _NearestVetsDialog(call.nearest));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final mine = ref.watch(emergenciesProvider).value?.mine;
    if (mine != null) return _MyCall(mine);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFC8382F), Color(0xFF8E1F1B)]),
        borderRadius: ThRadius.brLg,
        boxShadow: c.shadowLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(AppIcons.firstAid, color: Colors.white, size: 28),
              const SizedBox(width: 10),
              Expanded(child: Text('Acil durum', style: tt.h3.copyWith(color: Colors.white))),
              const AppBadge('7/24', tone: Tone.neutral, solid: false),
            ],
          ),
          const SizedBox(height: 10),
          Text('Güç doğum, zehirlenme, ani çökme… Bölgende 7/24 çalışan, diploması onaylı hekimlere aynı anda haber verelim.', style: tt.body.copyWith(color: Colors.white.withValues(alpha: 0.9))),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _call(context, ref),
            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF8E1F1B), minimumSize: const Size.fromHeight(50)),
            icon: const Icon(AppIcons.phoneFill, size: 18),
            label: const Text('Acil Hekim Çağır'),
          ),
        ],
      ),
    );
  }
}

/// Açtığım acil çağrının durumu.
class _MyCall extends ConsumerWidget {
  const _MyCall(this.call);

  final VetEmergency call;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final vet = call.vet;
    return Panel(
      title: call.isAccepted ? 'Hekim çağrını kabul etti' : 'Hekimlere haber verildi',
      icon: AppIcons.firstAid,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(call.description, style: tt.body),
          const SizedBox(height: 8),
          IconLabel(AppIcons.pin, [?call.place?.label, 'saat ${Fmt.time(call.createdAt)}'].join('  •  '), color: c.textMuted),
          const SizedBox(height: 16),
          if (call.isAccepted && vet != null) ...[
            _VetRow(name: vet.displayName, text: vet.subtitle, photo: vet.avatarPath, verified: vet.isVerified, onTap: () => context.go(vet.routePath)),
            const SizedBox(height: 14),
            if (call.conversationId case final chat?) ...[
              FilledButton.icon(onPressed: () => context.go('/mesajlar?sohbet=$chat'), icon: const Icon(AppIcons.messages, size: 18), label: const Text('Hekimle Yazış')),
              const SizedBox(height: 10),
            ],
          ] else ...[
            Text('Haber verilen ${call.calledCount} hekimden çağrını kabul eden seninle iletişime geçer. Beklemeden aramak için hekimin ilanını aç.', style: tt.bodySm.copyWith(color: c.textSecondary)),
            const SizedBox(height: 8),
            for (final v in call.vets) _VetRow.listing(v, onTap: () => context.go(v.listing.routePath)),
            const SizedBox(height: 12),
          ],
          ActionButton(label: call.isAccepted ? 'Çağrıyı Kapat' : 'Çağrıyı İptal Et', outlined: true, onPressed: () => _closeCall(context, ref, call)),
        ],
      ),
    );
  }
}

/// Hekim satırı: ad, uzaklık ve ilan bağlantısı.
class _VetRow extends StatelessWidget {
  const _VetRow({required this.name, required this.text, required this.photo, required this.verified, required this.onTap});

  _VetRow.listing(EmergencyVet vet, {required this.onTap})
      : name = vet.listing.seller?.displayName ?? vet.listing.title,
        text = [?(vet.distanceKm == null ? null : Fmt.distanceKm(vet.distanceKm!)), vet.listing.location].join('  •  '),
        photo = vet.listing.seller?.avatarPath,
        verified = vet.listing.seller?.isVerified ?? false;

  final String name;
  final String text;
  final String? photo;
  final bool verified;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: ThRadius.brSm,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            children: [
              InitialsAvatar(name, size: 38, verified: verified, photo: photo),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.label.copyWith(color: context.c.textStrong)),
                    Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.caption.copyWith(color: context.c.textMuted)),
                  ],
                ),
              ),
              Icon(AppIcons.right, size: 15, color: context.c.textMuted),
            ],
          ),
        ),
      );
}

/// Acil çağrı formu. Çağrı gönderilemezse yazılanlar kaybolmasın diye pencere
/// açık kalır.
class _EmergencyDialog extends ConsumerStatefulWidget {
  const _EmergencyDialog();

  @override
  ConsumerState<_EmergencyDialog> createState() => _EmergencyDialogState();
}

class _EmergencyDialogState extends ConsumerState<_EmergencyDialog> {
  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  late final _phone = TextEditingController(text: ref.read(accountProvider).value?.account.phonePretty);
  late PlaceRef? _place = ref.read(placeProvider);
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _error = _place == null ? 'Hekimlerin sana ulaşabilmesi için konumunu seç.' : null);
    if (!checkForm(_form) || _place == null) return;
    try {
      final call = await ref.read(servicesRepositoryProvider).callEmergency(place: _place!, description: _description.text.trim(), phone: _phone.text.trim());
      if (mounted) Navigator.of(context).pop(call);
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppDialog(
      title: 'Acil hekim çağır',
      subtitle: 'Yalnızca bölgendeki, diploması onaylı 7/24 hekimlere gider',
      icon: AppIcons.firstAid,
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
        ActionButton(label: 'Çağrıyı Gönder', icon: AppIcons.phoneFill, style: FilledButton.styleFrom(backgroundColor: c.danger, foregroundColor: Colors.white), onPressed: _send),
      ],
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            LabeledField(
              'Ne oldu?',
              child: TextFormField(
                controller: _description,
                autofocus: true,
                minLines: 3,
                maxLines: 6,
                maxLength: 1000,
                decoration: const InputDecoration(hintText: 'Örneğin: İneğim iki saattir doğuramıyor, buzağının ayağı göründü.'),
                validator: (v) => (v ?? '').trim().length < 5 ? 'Durumu birkaç kelimeyle anlat' : null,
              ),
            ),
            const SizedBox(height: 8),
            LabeledField('Hayvan nerede?', child: PlaceField(value: _place, onChanged: (p) => setState(() => _place = p))),
            const SizedBox(height: 14),
            LabeledField(
              'Hekimin arayacağı telefon',
              child: TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(hintText: '05xx xxx xx xx'),
                validator: (v) => Validators.first([Validators.required(v, field: 'Telefon'), Validators.phone(v)]),
              ),
            ),
            if (_error != null) DialogError(_error!, title: 'Çağrı gönderilemedi'),
          ],
        ),
      ),
    );
  }
}

/// Menzilde 7/24 hekim yokken aranabilecek en yakın hekimler.
class _NearestVetsDialog extends StatelessWidget {
  const _NearestVetsDialog(this.vets);

  final List<EmergencyVet> vets;

  @override
  Widget build(BuildContext context) => AppDialog(
        title: 'Çağrın kimseye ulaşmadı',
        icon: AppIcons.firstAid,
        width: 460,
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Kapat'))],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              vets.isEmpty
                  ? 'Bölgende acil çağrıya açık, diploması onaylı hekim henüz yok. En yakın kliniği ya da ilçe tarım müdürlüğünü ara.'
                  : 'Bölgende acil çağrıya açık, diploması onaylı hekim yok. Sana en yakın 7/24 hekim ilanları aşağıda; ilanı açıp hekimi kendin arayabilirsin.',
              style: context.tt.body.copyWith(color: context.c.textSecondary),
            ),
            const SizedBox(height: 10),
            for (final v in vets)
              _VetRow.listing(
                v,
                onTap: () {
                  Navigator.of(context).pop();
                  context.go(v.listing.routePath);
                },
              ),
          ],
        ),
      );
}

/// Hekime gelen acil çağrılar; yoksa yer kaplamaz.
class _IncomingCalls extends ConsumerWidget {
  const _IncomingCalls({this.highlighted});

  /// Bildirimden açılan çağrı.
  final String? highlighted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(emergenciesProvider).value;
    if (value == null) return const SizedBox.shrink();
    final gone = highlighted != null && value.mine?.id != highlighted && value.incoming.every((e) => e.id != highlighted);
    if (value.incoming.isEmpty && !gone) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (gone) const Callout(title: 'Bu çağrı artık açık değil', text: 'Başka bir hekim kabul etmiş ya da çağrı kapatılmış olabilir.', icon: AppIcons.info, tone: Tone.neutral),
          for (final call in value.incoming) _IncomingCall(call, highlighted: call.id == highlighted),
        ],
      ),
    );
  }
}

class _IncomingCall extends ConsumerWidget {
  const _IncomingCall(this.call, {required this.highlighted});

  final VetEmergency call;
  final bool highlighted;

  Future<void> _accept(BuildContext context, WidgetRef ref) async {
    VetEmergency? accepted;
    final ok = await runAction(context, () async => accepted = await ref.read(servicesRepositoryProvider).acceptEmergency(call.id), success: 'Çağrıyı üstlendin. Yetiştiriciyi hemen ara.');
    if (!context.mounted) return;
    ref.invalidate(emergenciesProvider);
    if (ok && accepted?.conversationId != null) context.go('/mesajlar?sohbet=${accepted!.conversationId}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: c.surface, borderRadius: ThRadius.brMd, border: Border.all(color: c.danger, width: highlighted ? 2 : 1), boxShadow: c.shadowSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(AppIcons.firstAid, size: 22, color: c.danger),
              const SizedBox(width: 10),
              Expanded(child: Text(call.isAccepted ? 'Üstlendiğin acil çağrı' : 'Acil çağrı', style: tt.title)),
              if (call.distanceKm case final km?) AppBadge(Fmt.distanceKm(km), tone: Tone.danger),
            ],
          ),
          const SizedBox(height: 10),
          Text(call.description, style: tt.body),
          const SizedBox(height: 8),
          IconLabel(AppIcons.pin, [?call.place?.label, 'saat ${Fmt.time(call.createdAt)}'].join('  •  '), color: c.textMuted),
          if (call.requester case final from?) ...[const SizedBox(height: 4), IconLabel(AppIcons.profile, from.displayName, color: c.textMuted)],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (call.isOpen) ActionButton(label: 'Çağrıyı Üstlen', icon: AppIcons.checkCircle, onPressed: () => _accept(context, ref)),
              if (call.phone case final phone?)
                OutlinedButton.icon(onPressed: () => unawaited(launchUrl(Uri.parse(Fmt.phoneUri(phone)), webOnlyWindowName: '_self')), icon: const Icon(AppIcons.phoneFill, size: 17), label: Text(Fmt.phonePretty(phone))),
              if (call.isAccepted && call.conversationId != null)
                OutlinedButton.icon(onPressed: () => context.go('/mesajlar?sohbet=${call.conversationId}'), icon: const Icon(AppIcons.messages, size: 17), label: const Text('Yazış')),
              if (call.isAccepted) ActionButton(label: 'Çağrıyı Kapat', outlined: true, onPressed: () => _closeCall(context, ref, call)),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Nakliye
/// Nakliye ağı.
class TransportPage extends ConsumerWidget {
  const TransportPage({super.key, this.params = const {}});

  final Map<String, String> params;

  /// Nakil belgesi hayvan taşımada aranır.
  static const _only = {'belgeli': [0]};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final produce = this.params['sekme'] == 'urun';
    final params = tabParams(this.params, produce ? 1 : 0, _only);
    final type = produce ? 'produce' : 'livestock';
    final vehicle = choiceParam(params, 'arac', ListingLabels.vehicle);
    final from = TurkeyProvinces.byId(int.tryParse(params['nereden'] ?? ''));
    final to = TurkeyProvinces.byId(int.tryParse(params['nereye'] ?? ''));
    return PageBody(
      children: [
        PhotoBand(
          image: 'transport/livestock_truck_03.jpg',
          title: 'Nakliye Ağı',
          text: 'Hayvanın ve ürünün için nakliyeci bul. Güzergâhını seç, boş dönüş ilanlarına bak, talebini gönder.',
          actions: [FilledButton.icon(onPressed: () => context.go('/ilan-ver?tur=transport'), style: bandPrimary(), icon: const Icon(AppIcons.add, size: 16), label: const Text('Nakliye İlanı Ver'))],
        ),
        const SizedBox(height: 18),
        Panel(
          title: 'Güzergâh ara',
          icon: AppIcons.route,
          trailing: from == null && to == null ? null : TextButton(onPressed: () => setMarketParams(context, {'nereden': null, 'nereye': null}), child: const Text('Temizle')),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RoutePicker(from: from, to: to),
              const SizedBox(height: 16),
              _RouteEstimate(from: from, to: to, type: type),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 14,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MarketTabs(const {null: 'Hayvan Nakli', 'urun': 'Ürün Nakli'}, index: produce ? 1 : 0, only: _only),
            for (final v in ListingLabels.vehicle.values) ChoicePill(label: v, selected: v == vehicle?.value, onTap: () => setMarketParams(context, {'arac': v == vehicle?.value ? null : v.trSlug})),
            if (!produce) TogglePill(params, 'belgeli', 'Nakil belgesi olanlar', icon: AppIcons.clipboard),
            TogglePill(params, 'bos', 'Boş dönüş fırsatları', icon: AppIcons.sparkle),
          ],
        ),
        const SizedBox(height: 18),
        ListingResults(
          params: params,
          views: const [MarketView.list, MarketView.map],
          saveName: from == null && to == null ? 'Nakliye araması' : 'Nakliye: ${from?.name ?? 'her yer'} – ${to?.name ?? 'her yer'}',
          query: ListingQuery(
            kinds: const [ListingKind.transport],
            filters: {
              ...commonFilters(ref, params),
              'transport_type': type,
              if (vehicle != null) 'vehicle_types': [vehicle.key],
              if (params['belgeli'] == '1') 'has_permit': true,
              'origin_province_id': ?from?.id,
              'destination_province_id': ?to?.id,
              if (params['bos'] == '1') 'return_trip': true,
            },
          ),
        ),
      ],
    );
  }
}

/// Çıkış ve varış ili; dar ekranda alt alta.
class _RoutePicker extends StatelessWidget {
  const _RoutePicker({required this.from, required this.to});

  final Province? from;
  final Province? to;

  @override
  Widget build(BuildContext context) {
    Widget pick(String title, Province? value, String param) => PlaceField(
          value: value == null ? null : PlaceRef.of(value),
          districts: false,
          title: title,
          hint: title,
          onChanged: (p) => setMarketParams(context, {param: '${p.provinceId}'}),
        );
    final start = pick('Çıkış ili', from, 'nereden');
    final end = pick('Varış ili', to, 'nereye');
    final swap = IconButton(
      tooltip: 'Yer değiştir',
      onPressed: from == null && to == null ? null : () => setMarketParams(context, {'nereden': to == null ? null : '${to!.id}', 'nereye': from == null ? null : '${from!.id}'}),
      icon: const Icon(AppIcons.swap),
    );
    return context.isMobile
        ? Row(children: [Expanded(child: Column(children: [start, const SizedBox(height: 10), end])), const SizedBox(width: 6), swap])
        : Row(children: [Expanded(child: start), Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: swap), Expanded(child: end)]);
  }
}

/// Seçilen iki il için mesafe, süre ve yayındaki ilanlardan ücret aralığı.
class _RouteEstimate extends ConsumerWidget {
  const _RouteEstimate({required this.from, required this.to, required this.type});

  final Province? from;
  final Province? to;
  final String type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final muted = tt.body.copyWith(color: c.textSecondary);
    final Widget body;
    if (from == null || to == null || from == to) {
      body = Text('Mesafe ve tahmini ücret için iki farklı il seç.', style: muted);
    } else {
      final route = (from: from!.id, to: to!.id, type: type);
      body = AsyncBody(
        ref.watch(transportEstimateProvider(route)),
        compact: true,
        onRetry: () => ref.invalidate(transportEstimateProvider(route)),
        loading: const LoadingBox(height: 48),
        builder: (e) => Wrap(
          spacing: 28,
          runSpacing: 12,
          children: [
            _fact(context, 'Yaklaşık mesafe', '${fmtInt(e.distanceKm)} km'),
            _fact(context, 'Tahmini süre', '${e.durationHours.ceil()} saat'),
            if (e.priceMin != null && e.priceMax != null)
              _fact(context, 'Tahmini ücret (${e.sampleCount} ilandan)', '${fmtTl(e.priceMin!)} – ${fmtTl(e.priceMax!)}')
            else
              _fact(context, 'Tahmini ücret', 'Yeterli ilan yok'),
          ],
        ),
      );
    }
    return Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: c.fill, borderRadius: ThRadius.brSm), child: body);
  }

  Widget _fact(BuildContext context, String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(label, style: context.tt.caption.copyWith(color: context.c.textMuted)), Text(value, style: context.tt.title.copyWith(color: context.c.textStrong))],
      );
}
