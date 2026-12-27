import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../kit/kit.dart';
import 'shared.dart';

Tone _riskTone(int risk) => risk > 60 ? Tone.danger : (risk > 30 ? Tone.warning : Tone.success);

/// İlanı yayına alır ya da gerekçesini sorup reddeder; karar işlendiyse true döner.
Future<bool> _decide(BuildContext context, WidgetRef ref, Listing listing, {required bool approve}) {
  final repo = ref.read(listingRepositoryProvider);
  if (approve) {
    return runAction(context, () => repo.setStatus(listing.id, ListingStatus.active), success: 'İlan yayına alındı.');
  }
  return reasonSheet(
    context,
    title: 'İlanı Reddet',
    submit: 'Reddet',
    subtitle: 'Gerekçe üyeye gönderilir; ilanı düzeltip yeniden yollayabilir',
    hint: 'Örn. Açıklamada telefon numarası var. Numarayı kaldırıp yeniden gönderebilirsin.',
    onSave: (reason) => repo.setStatus(listing.id, ListingStatus.rejected, reason: reason),
    success: 'İlan reddedildi, gerekçe üyeye gönderildi.',
  );
}

/// Onay bekleyen ilanlar.
class ListingQueuePage extends StatelessWidget {
  const ListingQueuePage({super.key});

  @override
  Widget build(BuildContext context) => QueuePage<ListingDetail>(
    title: 'İlan onayı',
    noun: 'ilan',
    queue: adminListingQueueProvider,
    idOf: (d) => d.listing.id,
    loading: const ListingSkeletons(),
    empty: const EmptyState(
      title: 'Kuyruk boş',
      text: 'Onay bekleyen ilan yok. Riskli bulunan ve çok şikâyet alan ilanlar buraya düşer.',
      icon: AppIcons.checkCircle,
    ),
    card: _QueueCard.new,
  );
}

class _QueueCard extends ConsumerWidget {
  const _QueueCard(this.detail, this.settle);

  final ListingDetail detail;
  final Settle settle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final l = detail.listing;
    return Panel(
      padding: const EdgeInsets.all(12),
      onTap: () => openSection<void>(context, ListingReviewPage(detail)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: ThRadius.brMd,
                child: SizedBox.square(dimension: 92, child: ListingVisual(l, iconSize: 34)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tt.subtitle.copyWith(color: c.textStrong, height: 1.25),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [?l.seller?.displayName, l.location].join('  •  '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodySm.copyWith(color: c.textSecondary),
                    ),
                    const SizedBox(height: 4),
                    FitText(l.priceLabel, style: tt.price.copyWith(color: c.brandText, fontSize: 16.5)),
                  ],
                ),
              ),
            ],
          ),
          if (detail.riskScore case final risk?) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppBadge('Risk %$risk', tone: _riskTone(risk), icon: AppIcons.warning),
                if (detail.riskReasons.isNotEmpty)
                  Text(
                    detail.riskReasons.join('  •  '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tt.caption.copyWith(color: c.textSecondary),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          DecisionButtons(onDecide: (approve) => settle(() => _decide(context, ref, l, approve: approve))),
        ],
      ),
    );
  }
}

/// İlanın bütün ayrıntısı ve altta sabit karar düğmeleri. Karar verilince kuyruktaki
/// sıradaki ilan aynı sayfada açılır; sıra bitince listeye dönülür.
class ListingReviewPage extends ConsumerStatefulWidget {
  const ListingReviewPage(this.first, {super.key});

  final ListingDetail first;

  @override
  ConsumerState<ListingReviewPage> createState() => _ListingReviewPageState();
}

class _ListingReviewPageState extends ConsumerState<ListingReviewPage> {
  final _scroll = ScrollController();
  late ListingDetail _detail = widget.first;
  final _settled = <String>{};

  /// Yeni açılan ilan görülmeden onaylanmasın: düğmeye fazladan dokunan parmak için
  /// kararın ardından düğmeler kısa süre kilitli kalır.
  Timer? _lock;

  /// Karar gönderilirken geri tuşu sayfayı kapatmaz; sonucu görülmeden kalmasın.
  bool _deciding = false;

  @override
  void dispose() {
    _lock?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _onDecide(bool approve) async {
    final id = _detail.listing.id;
    _deciding = true;
    final done = await _decide(context, ref, _detail.listing, approve: approve);
    _deciding = false;
    if (!mounted) return;
    final queue = ref.read(adminListingQueueProvider).value?.items ?? const <ListingDetail>[];
    refreshQueues(ref);
    if (!done) return;
    _settled.add(id);
    final at = queue.indexWhere((d) => d.listing.id == id);
    final next = [
      ...queue.skip(at + 1),
      ...queue.take(at < 0 ? 0 : at),
    ].where((d) => !_settled.contains(d.listing.id)).firstOrNull;
    if (next == null) return Navigator.of(context).pop();
    _scroll.jumpTo(0);
    setState(() {
      _detail = next;
      _lock = Timer(const Duration(milliseconds: 900), () => setState(() => _lock = null));
    });
  }

  @override
  Widget build(BuildContext context) {
    final listing = _detail.listing;
    return LeaveGuard(
      unsaved: () => false,
      busy: () => _deciding,
      child: AppPage(
        title: 'İlan ${listing.publicNo}',
        controller: _scroll,
        actions: [
          IconButton(
            tooltip: 'İlan sayfası',
            onPressed: () => context.push(listing.routePath),
            icon: const Icon(AppIcons.arrowUpRight),
          ),
        ],
        bottom: BottomActions(
          children: [
            Expanded(
              child: DecisionButtons(enabled: _lock == null, onDecide: _onDecide),
            ),
          ],
        ),
        children: [
          TweenAnimationBuilder(
            key: ValueKey(listing.id),
            tween: Tween<double>(begin: 0, end: 1),
            duration: ThMotion.slow,
            curve: ThMotion.standard,
            builder: (context, t, child) => Opacity(opacity: t, child: child),
            child: _ReviewBody(_detail),
          ),
        ],
      ),
    );
  }
}

class _ReviewBody extends StatelessWidget {
  const _ReviewBody(this.detail);

  final ListingDetail detail;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final l = detail.listing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        if (detail.riskReasons.isNotEmpty)
          Callout(
            title: 'Risk %${detail.riskScore ?? 0}',
            text: detail.riskReasons.join('  •  '),
            icon: AppIcons.warning,
            tone: _riskTone(detail.riskScore ?? 0),
          ),
        if (detail.photos.isNotEmpty) _Photos([for (final p in detail.photos) p.path]),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.title, style: tt.h3.copyWith(color: c.textStrong)),
              const SizedBox(height: 5),
              Text(
                '${l.kind.label}  •  ${Fmt.dateTime(l.createdAt)}',
                style: tt.bodySm.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: 12),
              FitText(l.priceLabel, style: tt.price.copyWith(color: c.brandText, fontSize: 21), maxWidth: 320),
              const SizedBox(height: 6),
              IconLabel(AppIcons.pin, l.location, maxLines: 2),
              if (detail.photos.isEmpty) ...[
                const SizedBox(height: 6),
                IconLabel(AppIcons.image, 'Fotoğraf eklenmemiş.', color: c.textMuted),
              ],
              const Divider(height: 28),
              SelectableText(
                detail.description.isEmpty ? 'Açıklama yazılmamış.' : detail.description,
                style: tt.body.copyWith(color: detail.description.isEmpty ? c.textMuted : c.text),
              ),
            ],
          ),
        ),
        if (l.specs.attributes.isNotEmpty)
          Panel(
            title: 'Özellikler',
            icon: AppIcons.rows,
            child: Column(
              children: [for (final MapEntry(:key, :value) in l.specs.attributes.entries) DetailLine(key, value)],
            ),
          ),
        if (l.seller case final seller?) SellerCard(seller),
      ],
    );
  }
}

/// Yana kaydırılan fotoğraflar; dokununca büyük açılır.
class _Photos extends StatefulWidget {
  const _Photos(this.paths);

  final List<String> paths;

  @override
  State<_Photos> createState() => _PhotosState();
}

class _PhotosState extends State<_Photos> {
  int _index = 0;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: ThRadius.brLg,
    child: AspectRatio(
      aspectRatio: 4 / 3,
      child: Stack(
        children: [
          PageView(
            onPageChanged: (i) => setState(() => _index = i),
            children: [
              for (final (i, path) in widget.paths.indexed)
                Semantics(
                  button: true,
                  label: 'Fotoğraf ${i + 1}, büyütmek için dokun',
                  child: GestureDetector(
                    onTap: () => openSection<void>(context, _PhotoViewer(path)),
                    child: StoredImage(path),
                  ),
                ),
            ],
          ),
          Positioned(
            right: 10,
            bottom: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: const BoxDecoration(color: Color(0x99000000), borderRadius: ThRadius.brPill),
              child: Text(
                '${_index + 1} / ${widget.paths.length}',
                style: context.tt.labelSm.copyWith(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Tek fotoğraf; iki parmakla büyütülür (fotoğraftaki yazı ve küpe numarası okunabilsin).
class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer(this.path);

  final String path;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      shape: const Border(),
      systemOverlayStyle: systemBars(dark: true),
      iconTheme: const IconThemeData(color: Colors.white),
    ),
    body: InteractiveViewer(
      maxScale: 6,
      child: SizedBox.expand(child: StoredImage(path, fit: BoxFit.contain)),
    ),
  );
}
