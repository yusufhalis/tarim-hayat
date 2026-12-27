// Yönetim bölümlerinin ortak parçaları: iş kuyruğu, sayfa sayfa yüklenen liste, kayıt kartı, karar düğmeleri.
import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';

/// Panelin bir bölümünü üstte açar; geri tuşu gelinen yere döner.
Future<T?> openSection<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<T>(builder: (_) => page));

/// Bir iş sonuçlanınca kuyruklar ve panelin başındaki sayılar yenilenir.
void refreshQueues(WidgetRef ref) => ref
  ..invalidate(adminOverviewProvider)
  ..invalidate(adminListingQueueProvider)
  ..invalidate(adminVerificationsProvider)
  ..invalidate(adminReportsProvider)
  ..invalidate(adminDisputePageProvider)
  ..invalidate(adminTicketPageProvider);

/// Aşağı çekince: [refresh] ile yenilemeyi başlatır, [wait] bitene kadar bekler.
Future<void> pullToRefresh(void Function() refresh, Future<Object?> Function() wait) async {
  refresh();
  try {
    await wait();
  } on Object {
    // Hata ilgili bölümde gösterilir.
  }
}

String? reasonError(String text) => text.length > 500 ? 'En fazla 500 karakter yazabilirsin' : null;

/// Gerekçeyi sorar ve [onSave] ile işler; sunucu kabul etmezse sayfa ve yazılan yerinde kalır.
/// İş tamamlandıysa true döner.
Future<bool> reasonSheet(
  BuildContext context, {
  required String title,
  required String submit,
  required String subtitle,
  required Future<void> Function(String reason) onSave,
  required String success,
  String? hint,
  bool required = true,
}) async {
  final done = await saveSheet(
    context,
    title: title,
    subtitle: subtitle,
    submit: submit,
    fields: [FieldSpec('reason', 'Gerekçe', hint: hint, lines: 4, required: required, validator: reasonError)],
    onSave: (v, _) => onSave(v['reason']!),
  );
  if (done && context.mounted) showToast(context, success);
  return done;
}

// ───────────────────────────────────────────────────────────── Kartlar
/// Kartın bir sayfa açtığını gösteren ok.
class OpenArrow extends StatelessWidget {
  const OpenArrow({super.key});

  @override
  Widget build(BuildContext context) => Icon(AppIcons.right, size: 16, color: context.c.textMuted);
}

/// Panel listelerindeki kayıt kartı: solda simge, ortada başlık, rozet ve satırlar, altta düğmeler.
class RecordCard extends StatelessWidget {
  const RecordCard({
    super.key,
    required this.leading,
    required this.title,
    this.badges = const [],
    this.lines = const [],
    this.maxLines,
    this.trailing,
    this.footer,
    this.onTap,
  });

  final Widget leading;
  final String title;
  final List<Widget> badges;
  final List<String> lines;

  /// Her satırın en çok kaç satıra yayılacağı; verilmezse kesilmez.
  final int? maxLines;

  /// Sağ üstteki ok ya da düğme.
  final Widget? trailing;

  /// Kartın altındaki düğmeler.
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: tt.subtitle.copyWith(color: c.textStrong, height: 1.3)),
                    if (badges.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 2),
                        child: Wrap(spacing: 6, runSpacing: 6, children: badges),
                      ),
                    for (final line in lines)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          line,
                          maxLines: maxLines,
                          overflow: maxLines == null ? null : TextOverflow.ellipsis,
                          style: tt.bodySm.copyWith(color: c.textSecondary),
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 6), trailing!],
            ],
          ),
          if (footer != null) ...[const SizedBox(height: 14), footer!],
        ],
      ),
    );
  }
}

/// Yüklenen kayıt kartlarının iskeleti.
class CardSkeletons extends StatelessWidget {
  const CardSkeletons({super.key, this.count = 4, this.buttons = false});

  final int count;

  /// Kartın altında düğme satırı da var mı?
  final bool buttons;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    children: [
      for (var i = 0; i < count; i++)
        Panel(
          padding: const EdgeInsets.all(14),
          child: Shimmer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    SkeletonBox(width: 44, height: 44, radius: 13),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 9,
                        children: [SkeletonBox(width: 190, height: 15), SkeletonBox(width: 130, height: 11)],
                      ),
                    ),
                  ],
                ),
                if (buttons) ...[
                  const SizedBox(height: 14),
                  const Row(
                    spacing: 10,
                    children: [
                      Expanded(child: SkeletonBox(height: 50, radius: 14)),
                      Expanded(child: SkeletonBox(height: 50, radius: 14)),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
    ],
  );
}

/// Listenin üstündeki sayı: `33 başvuru bekliyor`.
class CountLine extends StatelessWidget {
  const CountLine(this.count, this.text, {super.key, this.hint});

  final String count;
  final String text;

  /// Sayının altındaki kısa yönerge.
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final muted = context.tt.bodySm.copyWith(color: c.textSecondary);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: count,
                  style: context.tt.label.copyWith(color: c.brandText),
                ),
                TextSpan(text: ' $text', style: muted),
              ],
            ),
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(hint!, style: muted),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Düğmeler
/// Reddetme ve geri alma gibi işlerin kırmızı çerçeveli düğmesi.
ButtonStyle dangerOutline(BuildContext context) => OutlinedButton.styleFrom(
  foregroundColor: context.c.danger,
  side: BorderSide(color: context.c.danger.withValues(alpha: 0.4)),
);

/// Onay ve ret düğmeleri; karar işlenene kadar ikisi de kilitli kalır.
class DecisionButtons extends StatefulWidget {
  const DecisionButtons({super.key, required this.onDecide, this.enabled = true});

  final Future<void> Function(bool approve) onDecide;
  final bool enabled;

  @override
  State<DecisionButtons> createState() => _DecisionButtonsState();
}

class _DecisionButtonsState extends State<DecisionButtons> {
  bool _busy = false;

  Future<void> _decide(bool approve) async {
    unawaited(HapticFeedback.lightImpact());
    setState(() => _busy = true);
    try {
      await widget.onDecide(approve);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = _busy || !widget.enabled;
    return Row(
      spacing: 10,
      children: [
        Expanded(
          child: ActionButton(
            label: 'Reddet',
            icon: AppIcons.close,
            outlined: true,
            style: dangerOutline(context),
            onPressed: locked ? null : () => _decide(false),
          ),
        ),
        Expanded(
          child: ActionButton(label: 'Onayla', icon: AppIcons.check, onPressed: locked ? null : () => _decide(true)),
        ),
      ],
    );
  }
}

/// Kayıt kartının üç nokta düğmesi; seçilen iş bitene kadar kilitli kalır.
class MoreButton extends StatefulWidget {
  const MoreButton({super.key, required this.tooltip, required this.onPressed});

  final String tooltip;
  final Future<void> Function() onPressed;

  @override
  State<MoreButton> createState() => _MoreButtonState();
}

class _MoreButtonState extends State<MoreButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await widget.onPressed();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: widget.tooltip,
    onPressed: _busy ? null : _run,
    icon: Icon(AppIcons.more, size: 22, color: _busy ? context.c.textMuted : context.c.textSecondary),
  );
}

// ───────────────────────────────────────────────────────────── Listeler
const _listPadding = EdgeInsets.symmetric(horizontal: kGutter);

/// Kararı işler; true dönerse kayıt listeden hemen düşer.
typedef Settle = Future<void> Function(Future<bool> Function() decide);

/// Karar verildikçe kısalan iş listesi (ilan, belge, şikâyet). Sunucu en çok 20 kaydı yollar;
/// gerisi bunlar sonuçlandıkça gelir.
class QueuePage<T> extends ConsumerStatefulWidget {
  const QueuePage({
    super.key,
    required this.title,
    required this.noun,
    required this.queue,
    required this.idOf,
    required this.card,
    required this.empty,
    this.hint,
    this.loading = const CardSkeletons(buttons: true),
  });

  final String title;

  /// Üstteki sayının birimi: `ilan`, `başvuru`.
  final String noun;
  final FutureProvider<Paged<T>> queue;
  final String Function(T item) idOf;
  final Widget Function(T item, Settle settle) card;
  final Widget empty;
  final String? hint;
  final Widget loading;

  @override
  ConsumerState<QueuePage<T>> createState() => _QueuePageState<T>();
}

class _QueuePageState<T> extends ConsumerState<QueuePage<T>> {
  /// Sonuçlanan ama yeni liste gelene kadar eski listede duran kayıtlar.
  final _settled = <String>{};

  /// Yanıtı beklenen karar sayısı; sonucu görülsün diye o sırada sayfadan çıkılmaz.
  int _deciding = 0;

  Future<void> _settle(T item, Future<bool> Function() decide) async {
    _deciding++;
    final done = await decide().whenComplete(() => _deciding--);
    if (!mounted) return;
    if (done) setState(() => _settled.add(widget.idOf(item)));
    refreshQueues(ref);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(widget.queue, (_, next) {
      if (next case AsyncData(isLoading: false) when _settled.isNotEmpty) setState(_settled.clear);
    });
    final queue = ref.watch(widget.queue);
    final page = queue.value;
    final items = [
      for (final x in page?.items ?? <T>[])
        if (!_settled.contains(widget.idOf(x))) x,
    ];
    final left = (page?.total ?? 0) - _settled.length;
    // Görünenlerin hepsi sonuçlandıysa liste boş değil, sıradakiler yoldadır.
    final waiting = _settled.isNotEmpty;
    return LeaveGuard(
      unsaved: () => false,
      busy: () => _deciding > 0,
      child: AppPage(
        title: widget.title,
        onRefresh: () => pullToRefresh(() => refreshQueues(ref), () => ref.read(widget.queue.future)),
        slivers: [
          if (page == null || items.isEmpty)
            SliverPadding(
              padding: _listPadding.copyWith(top: 16),
              sliver: SliverToBoxAdapter(
                child: AsyncBody(
                  switch (queue) {
                    AsyncValue(isLoading: true) when waiting => AsyncLoading<Paged<T>>(),
                    AsyncValue(:final error?, :final stackTrace?) when waiting => AsyncError<Paged<T>>(
                      error,
                      stackTrace,
                    ),
                    _ => queue,
                  },
                  onRetry: () => ref.invalidate(widget.queue),
                  loading: widget.loading,
                  builder: (_) => widget.empty,
                ),
              ),
            )
          else ...[
            SliverPadding(
              padding: _listPadding,
              sliver: SliverToBoxAdapter(
                child: CountLine(
                  '${Fmt.count(left)}${page.totalCapped ? '+' : ''}',
                  '${widget.noun} bekliyor',
                  hint: widget.hint,
                ),
              ),
            ),
            SliverPadding(
              padding: _listPadding,
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) => KeyedSubtree(
                  key: ValueKey(widget.idOf(items[i])),
                  child: widget.card(items[i], (decide) => _settle(items[i], decide)),
                ),
              ),
            ),
            if (left > items.length)
              SliverPadding(
                padding: _listPadding.copyWith(top: 16),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'Sırada ${Fmt.count(left - items.length)} ${widget.noun} daha var; bunlar sonuçlandıkça listeye gelir.',
                    textAlign: TextAlign.center,
                    style: context.tt.caption.copyWith(color: context.c.textMuted),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Sunucudan sayfa sayfa gelen liste; sonuna yaklaşılınca sıradaki sayfa istenir.
/// Süzgeç değişince baştan başlasın diye [key] süzgecin değeriyle verilir.
class PagedSliver<T> extends ConsumerStatefulWidget {
  const PagedSliver({
    super.key,
    required this.page,
    required this.idOf,
    required this.card,
    required this.empty,
    this.noun,
  });

  /// İstenen sayfanın sağlayıcısı (ilk sayfa 1).
  final FutureProvider<Paged<T>> Function(int page) page;
  final String Function(T item) idOf;
  final Widget Function(T item) card;
  final Widget empty;

  /// Verilirse listenin üstünde toplam yazar: `1.284 üye`.
  final String? noun;

  @override
  ConsumerState<PagedSliver<T>> createState() => _PagedSliverState<T>();
}

class _PagedSliverState<T> extends ConsumerState<PagedSliver<T>> {
  int _pages = 1;

  @override
  Widget build(BuildContext context) {
    final pages = [for (var i = 1; i <= _pages; i++) ref.watch(widget.page(i))];
    // Araya yeni kayıt girince sayfalar kayar; aynı kayıt iki kez görünmesin.
    final items = <String, T>{};
    var grew = true;
    for (final p in pages) {
      final before = items.length;
      items.addAll({for (final x in p.value?.items ?? <T>[]) widget.idOf(x): x});
      grew = items.length > before;
    }
    final shown = items.values.toList();
    if (shown.isEmpty) {
      return SliverPadding(
        padding: _listPadding.copyWith(top: 16),
        sliver: SliverToBoxAdapter(
          child: AsyncBody(
            pages.first,
            onRetry: () => ref.invalidate(widget.page(1)),
            loading: const CardSkeletons(),
            builder: (_) => widget.empty,
          ),
        ),
      );
    }

    final last = pages.last;
    final tail = switch (last) {
      _ when last.isLoading && !last.hasValue => const LoadingBox(height: 76),
      _ when last.hasError => Padding(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: OutlinedButton(
            onPressed: () => ref.invalidate(widget.page(_pages)),
            child: const Text('Devamını Yükle'),
          ),
        ),
      ),
      _ when grew && (last.value?.hasMore ?? false) => ListTail(
        key: ValueKey(_pages),
        onReached: () => setState(() => _pages++),
      ),
      _ => null,
    };
    return SliverPadding(
      padding: _listPadding.copyWith(top: widget.noun == null ? 16 : 0),
      sliver: SliverMainAxisGroup(
        slivers: [
          if (widget.noun case final noun?)
            SliverToBoxAdapter(child: CountLine(pages.first.value?.totalLabel ?? '${shown.length}', noun)),
          SliverList.builder(
            itemCount: shown.length + (tail == null ? 0 : 1),
            itemBuilder: (context, i) => i == shown.length
                ? tail
                : Padding(
                    key: ValueKey(widget.idOf(shown[i])),
                    padding: const EdgeInsets.only(bottom: 12),
                    child: widget.card(shown[i]),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Listenin sonu. Tembel listenin son satırı olduğu için ancak yaklaşılınca kurulur.
class ListTail extends StatefulWidget {
  const ListTail({super.key, required this.onReached});

  final VoidCallback onReached;

  @override
  State<ListTail> createState() => _ListTailState();
}

class _ListTailState extends State<ListTail> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onReached();
    });
  }

  @override
  Widget build(BuildContext context) => const LoadingBox(height: 76);
}

// ───────────────────────────────────────────────────────────── Uzun formlar
/// Uzun formun altındaki sabit düğme.
class FormActions extends StatelessWidget {
  const FormActions({super.key, required this.label, required this.onPressed, this.error});

  final String label;
  final Future<void> Function()? onPressed;

  /// Kaydedilemediyse nedeni; düğmenin hemen üstünde durur ki uzun formda gözden kaçmasın.
  final String? error;

  @override
  Widget build(BuildContext context) => BottomActions(
    above: error == null
        ? null
        : Semantics(
            liveRegion: true,
            child: Callout(title: 'Kaydedilmedi', text: error!, icon: AppIcons.warning, tone: Tone.danger),
          ),
    children: [
      Expanded(
        child: ActionButton(label: label, icon: AppIcons.check, onPressed: onPressed),
      ),
    ],
  );
}

/// Kaydedilmemiş form varken geri tuşu önce sorar; kayıt sürerken sayfa kapanmaz.
class LeaveGuard extends StatelessWidget {
  const LeaveGuard({super.key, required this.unsaved, required this.busy, required this.child});

  /// Kaydedilmemiş bir şey yazılmış mı?
  final bool Function() unsaved;
  final bool Function() busy;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) async {
      if (popped || busy()) return;
      final leave =
          !unsaved() ||
          await confirmSheet(
            context,
            title: 'Formdan çıkılsın mı?',
            text: 'Yazdıkların henüz kaydedilmedi; çıkarsan silinir.',
            action: 'Çık',
          );
      if (leave && context.mounted) Navigator.of(context).pop();
    },
    child: child,
  );
}
