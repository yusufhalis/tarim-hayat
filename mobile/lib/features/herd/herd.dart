import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'animals.dart';
import 'calendar.dart';
import 'entries.dart';
import 'money.dart';
import 'overview.dart';
import 'report.dart';

/// Hayvan sağlık ve dijital sürü kayıt sistemi.
class HerdScreen extends ConsumerStatefulWidget {
  const HerdScreen({super.key, this.tab});

  /// Açılacak sekme: `hayvanlar`, `takvim` ya da `gelir-gider`; boşsa özet.
  final String? tab;

  @override
  ConsumerState<HerdScreen> createState() => _HerdScreenState();
}

enum _Tab {
  overview('Özet'),
  animals('Hayvanlar'),
  calendar('Takvim'),
  money('Gelir-Gider');

  const _Tab(this.label);

  final String label;

  static _Tab fromAddress(String? name) => switch (name) {
    'hayvanlar' => animals,
    'takvim' => calendar,
    'gelir-gider' => money,
    _ => overview,
  };
}

class _HerdScreenState extends ConsumerState<HerdScreen> {
  final _scroll = ScrollController();
  late _Tab _tab = _Tab.fromAddress(widget.tab);
  HerdView _view = HerdView.all;

  /// Takvimde seçili gün; "İş Ekle" o günle açılır.
  DateTime? _day;

  /// Gelir-Gider sekmesinde gösterilen ayın ilk günü.
  DateTime _month = _firstOfMonth(DateTime.now());

  static DateTime _firstOfMonth(DateTime day) => DateTime(day.year, day.month);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _go(_Tab tab, {HerdView view = HerdView.all}) {
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      _view = view;
      _day = null;
      _month = _firstOfMonth(DateTime.now());
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _refresh() async {
    ref
      ..invalidate(herdOverviewProvider)
      ..invalidate(herdBirthsProvider)
      ..invalidate(herdAnimalPageProvider)
      ..invalidate(herdCalendarProvider)
      ..invalidate(herdFinanceProvider);
    try {
      await ref.read(herdOverviewProvider.future);
    } on Object {
      // Hata ilgili bölümde gösterilir.
    }
  }

  Future<void> _addMoney() async {
    final day = await addHerdMoney(context);
    if (day == null || !mounted) return;
    setState(() => _month = _firstOfMonth(day));
  }

  Future<void> _addEvent({HerdEventType? type}) async {
    final birth = type == HerdEventType.birth;
    final picked = await pickAnimal(
      context,
      title: birth ? 'Hangi hayvan doğurdu?' : 'Hangi hayvana?',
      first: birth ? HerdStatus.pregnant : null,
      female: birth ? true : null,
    );
    if (picked?.animal case final animal? when mounted) await addHerdEvent(context, animal, type: type);
  }

  /// Ahırda en sık yazılanlar üstte.
  void _quickAdd() => unawaited(
    showActions(
      context,
      title: 'Ne eklemek istiyorsun?',
      actions: [
        SheetAction(
          'Süt gir',
          AppIcons.dairy,
          () => enterHerdMilk(context, overview: ref.read(herdOverviewProvider).value),
          detail: 'Sürünün günlük toplamı',
        ),
        SheetAction('Aşı ya da işlem yaz', AppIcons.syringe, _addEvent, detail: 'Tedavi, muayene, tartım…'),
        SheetAction('Doğum yaz', AppIcons.birth, () => _addEvent(type: HerdEventType.birth)),
        SheetAction(
          'İş planla',
          AppIcons.calendar,
          () => addHerdTask(context),
          detail: 'Aşı ve bakım günü, zamanı gelince haber verilir',
        ),
        SheetAction('Gelir ya da gider ekle', AppIcons.receipt, _addMoney),
        SheetAction('Hayvan ekle', AppIcons.cow, () => context.push(addAnimalPath)),
      ],
    ),
  );

  Widget? _floating() {
    final overview = ref.watch(herdOverviewProvider).value;
    final (label, onPressed) = switch (_tab) {
      _Tab.overview => ('Ekle', _quickAdd),
      _Tab.animals => ('Hayvan Ekle', () => unawaited(context.push(addAnimalPath))),
      _Tab.calendar => ('İş Ekle', () => unawaited(addHerdTask(context, date: _day))),
      _Tab.money => ('Kayıt Ekle', () => unawaited(_addMoney())),
    };
    // Boş defterde sayfanın ortasındaki "Hayvan Ekle" yeter.
    final hidden = switch (_tab) {
      _Tab.overview => overview == null || overview.isEmpty,
      _Tab.animals => overview?.animalCount == 0,
      _ => false,
    };
    if (hidden) return null;
    return FloatingActionButton.extended(
      heroTag: null,
      backgroundColor: context.c.brand,
      foregroundColor: context.c.onBrand,
      onPressed: onPressed,
      icon: const Icon(AppIcons.add, size: 18),
      label: Text(label, style: context.tt.label.copyWith(color: context.c.onBrand)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isSignedInProvider)) {
      return const AppPage(
        title: 'Sürü Yönetimi',
        children: [
          SignInPanel(
            title: 'Sürü defterin seni bekliyor',
            text: 'Hayvanlarını, aşı takvimini, günlük sütü ve gelir-giderini tek yerde tutmak için giriş yap. Kayıtlarını yalnızca sen görürsün.',
          ),
        ],
      );
    }
    return AppPage(
      title: 'Sürü Yönetimi',
      controller: _scroll,
      actions: [
        IconButton(tooltip: 'Çiftlik raporu', onPressed: () => openHerdReport(context), icon: const Icon(AppIcons.pdf)),
      ],
      header: LineTabs(
        labels: [for (final t in _Tab.values) t.label],
        index: _tab.index,
        onChanged: (i) => _go(_Tab.values[i]),
      ),
      onRefresh: _refresh,
      floating: _floating(),
      slivers: [
        switch (_tab) {
          _Tab.overview => OverviewTab(
            onAnimals: (view) => _go(_Tab.animals, view: view),
            onCalendar: () => _go(_Tab.calendar),
            onMoney: () => _go(_Tab.money),
          ),
          _Tab.animals => AnimalsTab(view: _view),
          _Tab.calendar => CalendarTab(day: _day, onDay: (day) => setState(() => _day = day)),
          _Tab.money => MoneyTab(month: _month, onMonth: (month) => setState(() => _month = month)),
        },
      ],
    );
  }
}
