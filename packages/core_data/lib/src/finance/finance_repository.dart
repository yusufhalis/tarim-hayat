import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';
import 'package:uuid/uuid.dart';

import '../backend/json.dart';
import '../backend/providers.dart';
import '../backend/rpc.dart';

SavedCalculation _calculation(JsonMap j) => SavedCalculation(
      id: j.str('id'), kind: j.str('kind'), title: j.strOrNull('title'), input: j.obj('input'), result: j.obj('result'), createdAt: j.time('created_at'), //
      feeds: j.obj('input').listOf('feeds', (f) => (name: f.str('name'), kg: f.dbl('kg'), price: f.dbl('price'), protein: f.dblOrNull('protein'))),
    );

InfoCard _card(JsonMap j) =>
    InfoCard(id: j.str('id'), title: j.str('title'), body: j.strOrNull('body'), items: j.strList('items'), tag: j.strOrNull('tag'), icon: j.strOrNull('icon'), url: j.strOrNull('url'));

/// Çarpma artığı (0,30000000000000004) kayda girmesin.
double _round(double v) => (v * 1000).roundToDouble() / 1000;

/// Kayıtlı hesaplar ve finansman içerikleri.
class FinanceRepository {
  /// Depoyu oluşturur.
  FinanceRepository(this._db);

  final SupabaseClient _db;

  /// Hibe ve sigorta kartları.
  Future<FinanceContent> content() async {
    final j = await _db.callMap('finance_content');
    return (grants: j.listOf('grants', _card), insurance: j.listOf('insurance', _card));
  }

  /// Kayıtlı hesaplarım; [kind]: `loan`, `fattening` ya da `ration`.
  Future<List<SavedCalculation>> calculations(String kind) async => (await _db.callList('my_calculations', {'p_kind': kind})).map(_calculation).toList();

  /// Hesabı kaydeder. Aynı değerler ikinci kez kaydedilirse (yanıtı kaybolan istek
  /// yeniden denenirse de) listeye yeni satır eklenmez.
  Future<SavedCalculation> save(String kind, {required Map<String, num> input, required Map<String, num> result, String? title}) => _save(kind, input, result, title);

  /// Yem karışımını kaydeder: bir hayvana günde verilenler ve varsa hayvan sayısı ([heads]).
  Future<void> saveRation({required List<RationFeed> feeds, int? heads}) => _save(
        'ration',
        compact({
          'heads': heads,
          'feeds': [for (final f in feeds) compact({'name': f.name, 'kg': f.kg, 'price': f.price, 'protein': f.protein})],
        }),
        {'cost_per_head': _round(Ration(feeds).cost), 'kg_per_head': _round(Ration(feeds).kg)},
      );

  Future<SavedCalculation> _save(String kind, JsonMap input, JsonMap result, [String? title]) async => _calculation(await _db.callMap('save_calculation', {
        'p': compact({'kind': kind, 'title': title, 'input': input, 'result': result, 'client_id': const Uuid().v5(Namespace.url.value, '$kind $input $result')}),
      }));

  /// Hesabı siler.
  Future<void> delete(String id) => _db.call<void>('delete_calculation', {'p_id': id});
}

/// Finans deposu.
final financeRepositoryProvider = Provider<FinanceRepository>((ref) => FinanceRepository(ref.watch(supabaseClientProvider)));

/// Hibe ve sigorta kartları.
final financeContentProvider = FutureProvider<FinanceContent>((ref) => ref.watch(financeRepositoryProvider).content());

/// Kayıtlı hesaplar.
final calculationsProvider = FutureProvider.autoDispose.family<List<SavedCalculation>, String>(
  (ref, kind) async => ref.watch(currentUserIdProvider) == null ? const [] : ref.watch(financeRepositoryProvider).calculations(kind),
);
