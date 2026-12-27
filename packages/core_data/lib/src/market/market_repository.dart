import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';

import '../backend/json.dart';
import '../backend/providers.dart';
import '../backend/rpc.dart';

/// Piyasa fiyatları.
class MarketRepository {
  /// Depoyu oluşturur.
  MarketRepository(this._db);

  final SupabaseClient _db;

  /// Piyasa sayfası.
  Future<MarketOverview> overview() async {
    final j = await _db.callMap('market_overview');
    return MarketOverview(
      products: j.listOf(
        'products',
        (p) => MarketProduct(
          slug: p.str('slug'),
          name: p.str('name'),
          unit: p.str('unit'),
          price: p.dblOrNull('price'),
          day: p.timeOrNull('day'),
          source: p.strOrNull('source'),
          fromListings: p.strOrNull('origin') == 'listings',
          changePct: p.dblOrNull('change_pct'),
          series: [
            for (final m in p.mapList('series'))
              if (m.dblOrNull('price') case final price?) (month: m.time('month'), price: price),
          ],
        ),
      ),
      regions: [
        for (final r in j.mapList('regions'))
          if (Region.tryFromDb(r.strOrNull('region')) case final region?)
            RegionalPrice(region: region, beef: r.dblOrNull('beef'), lamb: r.dblOrNull('lamb'), day: r.timeOrNull('day'), source: r.strOrNull('source')),
      ],
      bulletins: j.listOf('bulletins', (b) => MarketBulletin(id: b.str('id'), title: b.str('title'), body: b.str('body'), tone: b.str('tone'), publishedOn: b.time('published_on'))),
    );
  }

  /// PERSONEL: günün fiyatlarını kaynağıyla yazar.
  Future<void> savePrices({required String source, DateTime? day, Map<String, double> products = const {}, List<RegionalPrice> regions = const []}) => _db.call<void>('save_market_prices', {
        'p': compact({
          'source': source,
          'day': dateOnly(day),
          'prices': products.isEmpty ? null : [for (final e in products.entries) {'slug': e.key, 'price': e.value}],
          'regions': regions.isEmpty ? null : [for (final r in regions) compact({'region': r.region.dbValue, 'beef': r.beef, 'lamb': r.lamb})],
        }),
      });
}

/// Piyasa deposu.
final marketRepositoryProvider = Provider<MarketRepository>((ref) => MarketRepository(ref.watch(supabaseClientProvider)));

/// Piyasa sayfası.
final marketOverviewProvider = FutureProvider<MarketOverview>((ref) => ref.watch(marketRepositoryProvider).overview());
