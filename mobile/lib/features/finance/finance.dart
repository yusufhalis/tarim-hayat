import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'dial.dart';
import 'fattening.dart';
import 'feed_mix.dart';
import 'feed_sheet.dart';
import 'info_cards.dart';
import 'loan.dart';
import 'result.dart';
import 'saved.dart';

/// Sayfanın bölümleri; [slug] adresteki karşılığıdır (`/finansman?sekme=besi`).
/// Yaygın telefonda dördüncü sekme yarım görünecek sırayla dizilidir; sekmelerin yana kaydığı böyle anlaşılır.
enum FinanceTab {
  loan('kredi', 'Kredi'),
  grants('hibe', 'Hibe ve Destekler'),
  fattening('besi', 'Besi Hesaplayıcı'),
  mix('yem', 'Yem Karışımı'),
  insurance('sigorta', 'Sigorta');

  const FinanceTab(this.slug, this.label);

  final String slug;
  final String label;
}

/// Hesaplayıcılara yazılanlar; sayfadan çıkıp dönünce yerinde durur. Üye çıkınca silinir, ziyaretçi giriş yapınca
/// durur ki hesabını saklayabilsin.
final _deskProvider = Provider((ref) {
  ref.listen(currentUserIdProvider, (before, _) {
    if (before != null) ref.invalidateSelf();
  });
  final desk = (loan: Loan(), fattening: Fattening(), mix: FeedMix());
  ref.onDispose(() {
    desk.loan.dispose();
    desk.fattening.dispose();
    desk.mix.dispose();
  });
  return desk;
});

/// Çiftçi finansmanı: kredi, besi ve yem hesapları, hibe ve sigorta bilgileri.
class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key, this.tab});

  /// Açılacak bölüm; bkz. [FinanceTab.slug].
  final String? tab;

  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends ConsumerState<FinanceScreen> {
  final _scroll = ScrollController();
  late FinanceTab _tab = FinanceTab.values.firstWhere((t) => t.slug == widget.tab, orElse: () => FinanceTab.loan);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _show(FinanceTab tab) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tab = tab);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Kayıtlı hesabın değerleri yerine yazılır ve sayfanın başında görünür.
  void _reopen(VoidCallback open) {
    open();
    unawaited(_scroll.animateTo(0, duration: ThMotion.slow, curve: ThMotion.standard));
  }

  Future<void> _refresh() async {
    final provider = switch (_tab) {
      FinanceTab.grants || FinanceTab.insurance => financeContentProvider,
      FinanceTab.loan => calculationsProvider(Loan.kind),
      FinanceTab.fattening => calculationsProvider(Fattening.kind),
      FinanceTab.mix => calculationsProvider(FeedMix.kind),
    };
    ref.invalidate(provider);
  }

  Future<void> _save(String kind, Future<void> Function(FinanceRepository repo) save, {required bool ok}) async => ok
      ? saveCalculation(context, ref, kind, save)
      : showToast(context, 'Önce eksik ya da yanlış yazılan yerleri düzelt.', icon: AppIcons.warning);

  /// Karışımın maliyetini besi hesabına taşır; hesabın sınırları dışındaysa bunu söyler.
  void _useInFattening(FeedMix mix, Dial dailyFeed) {
    final cost = mix.cost;
    dailyFeed.set(cost);
    _show(FinanceTab.fattening);
    final same = dailyFeed.value == cost;
    showToast(
      context,
      same
          ? 'Günlük yem gideri ${Fmt.price(cost)} olarak yazıldı.'
          : 'Besi hesabında günlük yem gideri ${fmtTl(dailyFeed.min)} ile ${fmtTl(dailyFeed.max)} arasında olabilir. '
                '${fmtTl(dailyFeed.value)} yazıldı.',
      icon: same ? AppIcons.checkCircle : AppIcons.warning,
    );
  }

  @override
  Widget build(BuildContext context) {
    final (:loan, :fattening, :mix) = ref.watch(_deskProvider);
    return AppPage(
      title: 'Finansman',
      controller: _scroll,
      onRefresh: _refresh,
      header: LineTabs(
        labels: [for (final t in FinanceTab.values) t.label],
        index: _tab.index,
        onChanged: (i) => _show(FinanceTab.values[i]),
      ),
      bottom: switch (_tab) {
        FinanceTab.loan => ListenableBuilder(
          listenable: loan.changes,
          builder: (_, _) => ResultBar(
            label: 'Aylık taksit',
            value: loan.ok ? fmtTl(loan.installment) : null,
            onSave: () => _save(Loan.kind, loan.save, ok: loan.ok),
          ),
        ),
        FinanceTab.fattening => ListenableBuilder(
          listenable: fattening.changes,
          builder: (_, _) => ResultBar(
            label: fattening.profit < 0 ? 'Tahmini zarar' : 'Tahmini net kâr',
            value: fattening.ok ? fmtTl(fattening.profit) : null,
            loss: fattening.profit < 0,
            onSave: () => _save(Fattening.kind, fattening.save, ok: fattening.ok),
          ),
        ),
        FinanceTab.mix => ListenableBuilder(
          listenable: mix,
          builder: (context, _) => mix.feeds.isEmpty
              ? BottomActions(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => editFeed(context, mix),
                        icon: const Icon(AppIcons.add, size: 18),
                        label: const Text('Yem Ekle'),
                      ),
                    ),
                  ],
                )
              : ResultBar(
                  label: 'Bir hayvanın günlük yem gideri',
                  value: Fmt.price(mix.cost),
                  onSave: () => _save(FeedMix.kind, mix.save, ok: mix.headsError == null),
                ),
        ),
        FinanceTab.grants || FinanceTab.insurance => null,
      },
      children: switch (_tab) {
        FinanceTab.loan => [
          DialPanel(loan.dials, hint: 'Faiz oranını bankandan aldığın güncel teklife göre ayarla.'),
          LoanSummary(loan),
          SavedCalculations(kind: Loan.kind, describe: Loan.describe, onOpen: (s) => _reopen(() => loan.open(s))),
        ],
        FinanceTab.grants => [
          InfoCards(
            pick: (content) => content.grants,
            note: const Callout(
              title: 'Güncel şartları resmi kaynaktan doğrula',
              text: 'Destek tutarları ve başvuru tarihleri her yıl değişir. Başvurudan önce il/ilçe tarım müdürlüğü ve TKDK duyurularını kontrol et.',
              tone: Tone.sky,
            ),
          ),
        ],
        FinanceTab.insurance => [
          InfoCards(
            pick: (content) => content.insurance,
            note: const Callout(
              title: 'TARSİM',
              text: 'Tarım sigortaları TARSİM havuzu üzerinden, yetkili sigorta acenteleri ve bankalar aracılığıyla yapılır.',
              icon: AppIcons.trustFill,
            ),
          ),
        ],
        FinanceTab.fattening => [
          DialPanel(fattening.dials, hint: 'Değerleri kendi alış, yem ve satış fiyatlarına göre ayarla.'),
          FatteningSummary(fattening),
          SavedCalculations(
            kind: Fattening.kind,
            describe: Fattening.describe,
            onOpen: (s) => _reopen(() => fattening.open(s)),
          ),
        ],
        FinanceTab.mix => [
          FeedList(mix),
          MixSummary(mix, onUse: () => _useInFattening(mix, fattening.dailyFeed)),
          SavedCalculations(kind: FeedMix.kind, describe: FeedMix.describe, onOpen: (s) => _reopen(() => mix.open(s))),
        ],
      },
    );
  }
}
