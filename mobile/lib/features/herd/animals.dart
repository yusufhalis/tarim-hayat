import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';

/// Hayvan listesinin hazır süzgeçleri.
enum HerdView {
  all('Tümü'),
  milking('Sağmal', group: HerdGroup.milking),
  dry('Kuru', group: HerdGroup.dry),
  heifer('Düve', group: HerdGroup.heifer),
  fattening('Besi', group: HerdGroup.fattening),
  calf('Buzağı', group: HerdGroup.calf),
  other('Diğer', group: HerdGroup.other),
  pregnant('Gebe', status: HerdStatus.pregnant),
  treatment('Tedavide', status: HerdStatus.treatment),
  gone('Sürüden çıkanlar', exited: true);

  const HerdView(this.label, {this.group, this.status, this.exited = false});

  final String label;
  final HerdGroup? group;
  final HerdStatus? status;
  final bool exited;
}

/// Hayvanın sayfası.
String animalPath(String id) => '/suru-yonetimi/hayvan/$id';

/// Yeni hayvan sayfası.
const addAnimalPath = '/suru-yonetimi/hayvan-ekle';

IconData speciesIcon(String species) => switch (species) {
  'cattle' || 'buffalo' => AppIcons.cow,
  _ => AppIcons.smallRuminant,
};

/// Durum etiketi; sürüden çıkan hayvanda çıkış nedeni.
AppBadge statusBadge(HerdAnimal a) => switch (HerdExit.tryFromDb(a.exitType)) {
  final exit? => AppBadge(exit.label, tone: Tone.neutral),
  null => AppBadge(
    a.status.label,
    tone: switch (a.status) {
      HerdStatus.pregnant => Tone.gold,
      HerdStatus.treatment => Tone.danger,
      HerdStatus.dry => Tone.sky,
      HerdStatus.healthy => Tone.success,
    },
  ),
};

/// Küpe numarası. Hayvanlar ahırda son dört rakamıyla ayırt edilir: orası koyu yazılır,
/// yer dar olunca numara kesilmez, küçülür.
class HerdTag extends StatelessWidget {
  const HerdTag(this.tag, {super.key, this.style});

  final String tag;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = style ?? context.tt.bodySm.copyWith(color: context.c.textSecondary);
    final cut = tag.length - 4;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(
          text: tag.substring(0, cut),
          children: [
            TextSpan(
              text: tag.substring(cut),
              style: TextStyle(fontWeight: FontWeight.w800, color: context.c.text),
            ),
          ],
        ),
        maxLines: 1,
        style: base,
      ),
    );
  }
}

/// Listedeki hayvan: adı, küpesi, ırkı, yaşı, grubu, sütü ve durumu.
class AnimalCard extends StatelessWidget {
  const AnimalCard(this.animal, {super.key, required this.onTap});

  final HerdAnimal animal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final a = animal;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(13),
      child: Row(
        children: [
          IconBox(speciesIcon(a.species), tone: a.exitType == null ? Tone.brand : Tone.neutral, size: 48),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: a.name == null
                          ? HerdTag(a.tag, style: tt.subtitle.copyWith(color: c.textSecondary))
                          : Text(
                              a.name!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: tt.subtitle.copyWith(color: c.textStrong, fontWeight: FontWeight.w700),
                            ),
                    ),
                    const SizedBox(width: 8),
                    statusBadge(a),
                  ],
                ),
                if (a.name != null) HerdTag(a.tag),
                const SizedBox(height: 3),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        [a.breedLabel, if (a.birthDate != null) a.ageLabel(DateTime.now()), a.group.label].join(' • '),
                        style: tt.bodySm.copyWith(color: c.textSecondary),
                      ),
                    ),
                    if (a.dailyMilk > 0) ...[
                      const SizedBox(width: 8),
                      Icon(AppIcons.dairy, size: 15, color: c.sky),
                      const SizedBox(width: 3),
                      Text('${Fmt.number(a.dailyMilk, decimals: 1)} lt', style: tt.labelSm.copyWith(color: c.text)),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Liste
/// Hayvanlar sekmesi: arama, süzgeçler ve kaydırdıkça uzayan liste (sliver).
class AnimalsTab extends ConsumerStatefulWidget {
  const AnimalsTab({super.key, required this.view});

  /// Açılıştaki süzgeç.
  final HerdView view;

  @override
  ConsumerState<AnimalsTab> createState() => _AnimalsTabState();
}

class _AnimalsTabState extends ConsumerState<AnimalsTab> {
  final _search = TextEditingController();
  Timer? _typing;
  late HerdView _view = widget.view;
  String _query = '';
  int _pages = 1;

  /// Süzgeç değişirken yeni sonuç gelene kadar ekranda kalan liste.
  ({List<HerdAnimal> items, int total})? _last;

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _filter({HerdView? view, String? query}) => setState(() {
    _view = view ?? _view;
    _query = query ?? _query;
    _pages = 1;
  });

  void _type(String text) {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 350), () => _filter(query: text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    HerdPageQuery query(int page) =>
        (query: _query, group: _view.group, status: _view.status, exited: _view.exited, page: page);
    final pages = [for (var p = 1; p <= _pages; p++) ref.watch(herdAnimalPageProvider(query(p)))];
    final first = pages.first;
    final merged = mergePages(pages, (a) => a.id);
    if (first.hasValue) _last = (items: merged.items, total: first.value!.total);
    final shown = first.hasValue || first.isLoading ? _last : null;
    final stale = !first.hasValue && shown != null;

    return SliverMainAxisGroup(
      slivers: [
        PinnedHeaderSliver(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.surface,
              border: Border(bottom: BorderSide(color: c.borderSoft)),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(kGutter, 10, kGutter, 10),
              child: SearchField(controller: _search, hint: 'Küpe no, isim veya ırk ara', onChanged: _type),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              PillRow(
                children: [
                  for (final v in HerdView.values)
                    ChoicePill(
                      label: v.label,
                      selected: v == _view,
                      onTap: () {
                        if (v == _view) return;
                        unawaited(HapticFeedback.selectionClick());
                        _filter(view: v);
                      },
                    ),
                ],
              ),
              if (shown != null && shown.total > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(kGutter + 2, 14, kGutter, 10),
                  child: Text.rich(
                    TextSpan(
                      text: Fmt.count(shown.total),
                      style: tt.label.copyWith(color: c.brandText),
                      children: [
                        TextSpan(
                          text: ' hayvan',
                          style: tt.bodySm.copyWith(color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                )
              else
                const SizedBox(height: 16),
            ],
          ),
        ),
        if (shown == null)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: kGutter),
            sliver: SliverToBoxAdapter(
              child: AsyncBody(
                first,
                onRetry: () => ref.invalidate(herdAnimalPageProvider(query(1))),
                loading: const AnimalSkeletons(),
                builder: (_) => const SizedBox.shrink(),
              ),
            ),
          )
        else if (shown.items.isEmpty)
          SliverToBoxAdapter(child: _nothing(context))
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: kGutter),
            sliver: SliverOpacity(
              opacity: stale ? 0.55 : 1,
              sliver: SliverList.separated(
                itemCount: shown.items.length + (!stale && (merged.more || !pages.last.hasValue) ? 1 : 0),
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  if (i == shown.items.length) {
                    return NextPage(
                      key: ValueKey((query(1), _pages)),
                      page: pages.last,
                      onNeeded: () => setState(() => _pages++),
                      onRetry: () => ref.invalidate(herdAnimalPageProvider(query(_pages))),
                    );
                  }
                  final a = shown.items[i];
                  return AnimalCard(a, key: ValueKey(a.id), onTap: () => context.push(animalPath(a.id)));
                },
              ),
            ),
          ),
      ],
    );
  }

  Widget _nothing(BuildContext context) => _query.isEmpty && _view == HerdView.all
      ? EmptyState(
          title: 'Sürü defterin hazır',
          text: 'İlk hayvanını ekle; küpe, aşı, süt ve soy bilgileri burada dursun.',
          icon: AppIcons.cow,
          action: FilledButton.icon(
            onPressed: () => context.push(addAnimalPath),
            icon: const Icon(AppIcons.add, size: 17),
            label: const Text('Hayvan Ekle'),
          ),
        )
      : EmptyState(
          title: 'Hayvan bulunamadı',
          text: _query.isEmpty ? '“${_view.label}” süzgecine uyan kayıt yok.' : '“$_query” aramasına uyan kayıt yok.',
          icon: AppIcons.search,
          action: OutlinedButton(
            onPressed: () {
              _typing?.cancel();
              _search.clear();
              _filter(view: HerdView.all, query: '');
            },
            child: const Text('Bütün Hayvanları Göster'),
          ),
        );
}

/// Yüklenen hayvan kartlarının iskeleti.
class AnimalSkeletons extends StatelessWidget {
  const AnimalSkeletons({super.key, this.count = 6});

  final int count;

  @override
  Widget build(BuildContext context) => Shimmer(
    child: Column(spacing: 10, children: [for (var i = 0; i < count; i++) const SkeletonBox(height: 88, radius: 18)]),
  );
}

// ───────────────────────────────────────────────────────────── Sonsuz liste
/// Yüklenmiş sayfaları birleştirir. Araya kayıt girince sayfalar kayar; aynı kayıt iki kez görünmesin
/// diye kimliğe göre ayıklanır. `more`: sırada yeni kayıt getirecek sayfa var mı?
({List<T> items, bool more}) mergePages<T>(List<AsyncValue<Paged<T>>> pages, String Function(T item) id) {
  final items = <String, T>{};
  var added = 0;
  for (final page in pages) {
    final before = items.length;
    for (final item in page.value?.items ?? <T>[]) {
      items[id(item)] = item;
    }
    added = items.length - before;
  }
  return (items: items.values.toList(), more: added > 0 && (pages.last.value?.hasMore ?? false));
}

/// Listenin son satırı: ekrana yaklaşınca sıradaki sayfayı ister, gelmezse yeniden denetir.
class NextPage extends StatefulWidget {
  const NextPage({super.key, required this.page, required this.onNeeded, required this.onRetry});

  /// Son istenen sayfa.
  final AsyncValue<Object?> page;
  final VoidCallback onNeeded;
  final VoidCallback onRetry;

  @override
  State<NextPage> createState() => _NextPageState();
}

class _NextPageState extends State<NextPage> {
  bool _asked = false;

  @override
  Widget build(BuildContext context) {
    if (widget.page.hasValue && !_asked) {
      _asked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onNeeded();
      });
    }
    return widget.page.hasError && !widget.page.isLoading
        ? Padding(
            padding: const EdgeInsets.all(12),
            child: Center(
              child: OutlinedButton(onPressed: widget.onRetry, child: const Text('Devamını Yükle')),
            ),
          )
        : const LoadingBox(height: 76);
  }
}

// ───────────────────────────────────────────────────────────── Hayvan seçimi
/// Sürüden seçilen hayvan ya da (hayvan yoksa) elle yazılan ad.
typedef AnimalPick = ({HerdAnimal? animal, String name});

/// Sürüden hayvan seçtirir; vazgeçilirse null.
///
/// [first] verilirse liste önce o durumdaki hayvanlarla açılır. [free] açıkken sürüde olmayan
/// bir hayvanın adı da yazılabilir.
Future<AnimalPick?> pickAnimal(
  BuildContext context, {
  required String title,
  String? subtitle,
  HerdStatus? first,
  bool? female,
  String? exclude,
  bool free = false,
}) => showAppSheet<AnimalPick>(
  context,
  (context) =>
      _AnimalPicker(title: title, subtitle: subtitle, first: first, female: female, exclude: exclude, free: free),
);

class _AnimalPicker extends ConsumerStatefulWidget {
  const _AnimalPicker({
    required this.title,
    required this.subtitle,
    required this.first,
    required this.female,
    required this.exclude,
    required this.free,
  });

  final String title;
  final String? subtitle;
  final HerdStatus? first;
  final bool? female;
  final String? exclude;
  final bool free;

  @override
  ConsumerState<_AnimalPicker> createState() => _AnimalPickerState();
}

class _AnimalPickerState extends ConsumerState<_AnimalPicker> {
  final _search = TextEditingController();
  Timer? _typing;
  late HerdStatus? _status = widget.first;
  String _query = '';

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _pick(AnimalPick pick) => Navigator.of(context).pop(pick);

  @override
  Widget build(BuildContext context) {
    final page = herdAnimalPageProvider((query: _query, group: null, status: _status, exited: false, page: 1));
    return AppSheet(
      title: widget.title,
      subtitle: widget.subtitle,
      scroll: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.66,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.first case final first?) ...[
              PillTabs(
                labels: [first.label, 'Tüm sürü'],
                index: _status == null ? 1 : 0,
                onChanged: (i) => setState(() => _status = i == 0 ? first : null),
              ),
              const SizedBox(height: 10),
            ],
            SearchField(
              controller: _search,
              hint: 'Adı ya da küpesi',
              onChanged: (text) {
                _typing?.cancel();
                _typing = Timer(const Duration(milliseconds: 300), () => setState(() => _query = text.trim()));
              },
            ),
            const SizedBox(height: 8),
            if (widget.free && _query.isNotEmpty)
              OptionRow(
                '“$_query” olarak yaz',
                icon: AppIcons.edit,
                detail: 'Sürüde kayıtlı değilse yalnızca adı saklanır',
                onTap: () => _pick((animal: null, name: _query)),
              ),
            Expanded(
              child: AsyncBody(
                ref.watch(page),
                compact: true,
                onRetry: () => ref.invalidate(page),
                loading: const SkeletonRows(count: 4),
                builder: (found) => _results(context, found),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _results(BuildContext context, Paged<HerdAnimal> found) {
    final animals = [
      for (final a in found.items)
        if (a.id != widget.exclude && (widget.female == null || a.isFemale == widget.female)) a,
    ];
    if (animals.isNotEmpty) {
      return ListView.builder(
        padding: EdgeInsets.only(bottom: 16 + MediaQuery.paddingOf(context).bottom),
        itemCount: animals.length + (found.hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == animals.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'Listenin tamamı bu değil; aradığın hayvan yoksa adını ya da küpesini yaz.',
                textAlign: TextAlign.center,
                style: context.tt.bodySm.copyWith(color: context.c.textMuted),
              ),
            );
          }
          final a = animals[i];
          return OptionRow(
            a.displayName,
            icon: speciesIcon(a.species),
            detail: [if (a.name != null) a.tag, a.breedLabel, a.group.label].join(' • '),
            onTap: () => _pick((animal: a, name: a.displayName)),
          );
        },
      );
    }
    final status = _status;
    final (title, text) = switch (_query) {
      '' when widget.free => ('Adını ya da küpesini yaz', 'Sürüdeyse listeden seç, değilse yazdığın adla saklanır.'),
      '' when status != null => ('${status.label} hayvan yok', 'Hayvanı bulmak için “Tüm sürü” listesine bak.'),
      '' when found.total > 0 => ('Listede uygun hayvan yok', 'Hayvanın adını ya da küpesini yazarak ara.'),
      '' => ('Süründe henüz hayvan yok', 'Önce hayvanını deftere ekle, sonra işlemlerini yaz.'),
      _ when found.hasMore => (
        'Listede uygun hayvan yok',
        'Bu kelimeye uyan çok hayvan var; adını ya da küpesini tam yaz.',
      ),
      _ => ('Hayvan bulunamadı', '“$_query” aramasına uyan kayıt yok.'),
    };
    return SingleChildScrollView(
      child: EmptyState(
        compact: true,
        title: title,
        text: text,
        icon: _query.isEmpty ? AppIcons.cow : AppIcons.search,
        action: _query.isEmpty && status == null && !widget.free && found.total == 0
            ? FilledButton(
                onPressed: () {
                  final router = GoRouter.of(context);
                  Navigator.of(context).pop();
                  unawaited(router.push<void>(addAnimalPath));
                },
                child: const Text('Hayvan Ekle'),
              )
            : null,
      ),
    );
  }
}
