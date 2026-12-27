import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'dial.dart';
import 'feed_sheet.dart';
import 'saved.dart';

/// Yem karışımı: bir hayvana günde verilen yemler ve istenirse hayvan sayısı.
class FeedMix extends ChangeNotifier {
  static const kind = 'ration';

  /// Bir karışımdaki en çok yem.
  static const limit = 10;

  List<RationFeed> _feeds = const [];
  final headsText = TextEditingController();

  List<RationFeed> get feeds => _feeds;
  bool get isFull => _feeds.length >= limit;
  Ration get ration => Ration(_feeds);

  /// Bir hayvanın günlük yem gideri.
  double get cost => round2(ration.cost);

  /// Hayvan sayısı isteğe bağlıdır; boşsa ya da yanlış yazıldıysa null.
  int? get heads => headsError == null ? Fmt.parse(headsText.text)?.toInt() : null;

  String? get headsError => switch (Fmt.parse(headsText.text)) {
    final n? when n < 1 || n > 100000 => '1 ile 100.000 arasında tam sayı yaz',
    _ => null,
  };

  void changed() => notifyListeners();

  /// [at] sırasındaki yemi değiştirir; verilmezse sona ekler.
  void put(RationFeed feed, {int? at}) {
    _feeds = at == null ? [..._feeds, feed] : [for (final (i, f) in _feeds.indexed) i == at ? feed : f];
    notifyListeners();
  }

  void remove(int at) {
    _feeds = [..._feeds]..removeAt(at);
    notifyListeners();
  }

  Future<void> save(FinanceRepository repo) => repo.saveRation(feeds: _feeds, heads: heads);

  void open(SavedCalculation s) {
    _feeds = s.feeds;
    headsText.text = s.inputOf('heads') > 0 ? Fmt.count(s.inputOf('heads')) : '';
    notifyListeners();
  }

  static (String, String, String) describe(SavedCalculation s) => (
    s.feeds.isEmpty
        ? 'Yem karışımı'
        : '${s.feeds.take(3).map((f) => f.name).join(', ')}${s.feeds.length > 3 ? ' +${s.feeds.length - 3}' : ''}',
    [
      if (s.inputOf('heads') > 0) Fmt.heads(s.inputOf('heads').round()),
      'hayvan başına ${Fmt.number(s.resultOf('kg_per_head'), decimals: 2)} kg',
    ].join('  •  '),
    '${Fmt.price(s.resultOf('cost_per_head'))} / gün',
  );

  @override
  void dispose() {
    headsText.dispose();
    super.dispose();
  }
}

/// Karışımdaki yemler; satıra dokununca düzeltilir ya da kaldırılır.
class FeedList extends StatelessWidget {
  const FeedList(this.mix, {super.key});

  final FeedMix mix;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: mix,
    builder: (context, _) {
      if (mix.feeds.isEmpty) {
        return const EmptyState(
          title: 'Karışımını yaz',
          text: 'Yemin günlük miktarını ve fiyatını yazınca gideri burada görürsün.',
          icon: AppIcons.feed,
        );
      }
      final c = context.c;
      return Panel(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, f) in mix.feeds.indexed) ...[
              _FeedRow(
                f,
                share: mix.cost > 0 ? f.kg * f.price / mix.cost : 0,
                onTap: () => editFeed(context, mix, at: i),
              ),
              Divider(height: 1, color: c.borderSoft),
            ],
            TextButton.icon(
              onPressed: mix.isFull ? null : () => editFeed(context, mix),
              style: TextButton.styleFrom(minimumSize: const Size(0, 54), shape: const RoundedRectangleBorder()),
              icon: const Icon(AppIcons.add, size: 17),
              label: Text(mix.isFull ? 'En çok ${FeedMix.limit} yem yazılabilir' : 'Yem Ekle'),
            ),
          ],
        ),
      );
    },
  );
}

class _FeedRow extends StatelessWidget {
  const _FeedRow(this.feed, {required this.share, required this.onTap});

  final RationFeed feed;

  /// Günlük giderdeki payı (0–1).
  final double share;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final (:name, :kg, :price, :protein) = feed;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(name, style: tt.subtitle.copyWith(color: c.textStrong)),
                ),
                const SizedBox(width: 10),
                Text(Fmt.price(round2(kg * price)), style: tt.label.copyWith(color: c.textStrong, fontSize: 15)),
                const SizedBox(width: 8),
                Icon(AppIcons.edit, size: 17, color: c.textMuted),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              [
                '${Fmt.number(kg, decimals: 3)} kg × ${Fmt.price(price)}',
                if (protein != null) '${Fmt.percent(protein)} protein',
              ].join('  •  '),
              style: tt.bodySm.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: LinearProgressIndicator(
                    value: share,
                    minHeight: 6,
                    borderRadius: ThRadius.brPill,
                    backgroundColor: c.fill,
                    color: c.brandText,
                  ),
                ),
                SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(44),
                  child: Text(
                    '%${(share * 100).round()}',
                    textAlign: TextAlign.end,
                    style: tt.bodySm.copyWith(color: c.textSecondary),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Karışımın sürüye göre gideri ve proteini.
class MixSummary extends StatelessWidget {
  const MixSummary(this.mix, {super.key, required this.onUse});

  final FeedMix mix;

  /// Günlük gideri besi hesabına taşır.
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: mix,
    builder: (context, _) {
      if (mix.feeds.isEmpty) return const SizedBox.shrink();
      final ration = mix.ration;
      final heads = mix.heads;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Panel(
            title: 'Sonuç',
            icon: AppIcons.chartPie,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DetailLine('Hayvan başına', '${Fmt.number(ration.kg, decimals: 2)} kg yem'),
                switch (ration.protein) {
                  final p? => DetailLine('Ham protein', Fmt.percent(p)),
                  null => DetailLine('Protein için oranı eksik', ration.withoutProtein.join(', ')),
                },
                const SizedBox(height: 8),
                NumberRow(
                  'Hayvan sayısı',
                  unit: 'baş',
                  hint: '20',
                  text: mix.headsText,
                  error: mix.headsError,
                  onChanged: mix.changed,
                ),
                if (heads != null) ...[
                  const SizedBox(height: 8),
                  DetailLine('${Fmt.heads(heads)}, günde', fmtTl(mix.cost * heads)),
                  DetailLine('${Fmt.heads(heads)}, 30 günde', fmtTl(mix.cost * heads * 30)),
                ],
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: onUse,
            icon: const Icon(AppIcons.fattening, size: 19),
            label: const Text('Besi hesabında kullan'),
          ),
        ],
      );
    },
  );
}
