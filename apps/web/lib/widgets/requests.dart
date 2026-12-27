import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/icons.dart';
import 'feedback.dart';
import 'form_dialog.dart';
import 'month_grid.dart';
import 'place_picker.dart';
import 'ui.dart';

/// Kiralama, sipariş, randevu, başvuru ve taşıma talepleri: pazar sayfaları ve
/// ilan sayfası aynı parçaları kullanır. Her talep satıcıyla sohbeti açar.
/// Sunucu kabul etmezse [onFail] çalışır (takvim ya da saatler değişmiş olabilir).
Future<void> sendRequest(BuildContext context, WidgetRef ref, Future<Offer> Function(ServicesRepository repo) action, {required String success, VoidCallback? onFail}) async {
  if (!requireSignIn(context, ref)) return;
  Offer? offer;
  final ok = await runAction(context, () async => offer = await action(ref.read(servicesRepositoryProvider)), success: success);
  if (!context.mounted) return;
  ok ? context.go('/mesajlar?sohbet=${offer!.conversationId}') : onFail?.call();
}

/// Sunucunun talep ve teklif notunda kabul ettiği uzunluk.
final noteLimit = [LengthLimitingTextInputFormatter(1000)];

/// İlan sahibiyle ya da üyeyle sohbeti açar.
Future<void> openChat(BuildContext context, WidgetRef ref, {String? listingId, String? userId}) async {
  if (!requireSignIn(context, ref, 'Mesaj göndermek için önce giriş yapmalısın.')) return;
  Conversation? chat;
  final ok = await runAction(context, () async => chat = await ref.read(messagingRepositoryProvider).start(listingId: listingId, userId: userId));
  if (ok && context.mounted) context.go('/mesajlar?sohbet=${chat!.id}');
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Açılışta seçili ilan: üyenin kendi ilanı dışındaki ilk ilan, yoksa ilk ilan.
Listing _firstFor(WidgetRef ref, List<Listing> listings) {
  final me = ref.read(currentUserIdProvider);
  return listings.firstWhere((l) => l.seller?.id != me, orElse: () => listings.first);
}

/// Etiket solda, değer sağda.
class DetailLine extends StatelessWidget {
  const DetailLine(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(child: Text(label, style: context.tt.body.copyWith(color: context.c.textSecondary))),
            Expanded(child: Text(value, textAlign: TextAlign.right, style: context.tt.label)),
          ],
        ),
      );
}

/// Birden çok ilan varsa hangisi için işlem yapıldığını seçtirir.
class _ListingChoice extends StatelessWidget {
  const _ListingChoice({required this.listings, required this.value, required this.onChanged});

  final List<Listing> listings;
  final Listing value;
  final ValueChanged<Listing> onChanged;

  @override
  Widget build(BuildContext context) => listings.length < 2
      ? Text(value.title, style: context.tt.title)
      : DropdownButtonFormField<String>(
          key: ValueKey(value.id),
          initialValue: value.id,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'İlan'),
          items: [for (final l in listings) DropdownMenuItem(value: l.id, child: Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis))],
          onChanged: (id) => onChanged(listings.firstWhere((l) => l.id == id)),
        );
}

// ───────────────────────────────────────────────────────────── Kiralama
/// Müsaitlik takvimi ve anlık kira teklifi. İlan sahibinde teklif yerine gün
/// kapatma / açma düğmeleri çıkar.
class RentalBooking extends ConsumerStatefulWidget {
  const RentalBooking(this.listings, {super.key});

  /// Kiralık ilanlar (ilan sayfasında tek öğe).
  final List<Listing> listings;

  @override
  ConsumerState<RentalBooking> createState() => _RentalBookingState();
}

class _RentalBookingState extends ConsumerState<RentalBooking> {
  static final _thisMonth = DateTime(DateTime.now().year, DateTime.now().month);

  final _note = TextEditingController();
  late String _id = _firstFor(ref, widget.listings).id;
  DateTime _month = _thisMonth;
  DateTime? _start;
  DateTime? _end;

  Listing get _listing => widget.listings.firstWhere((l) => l.id == _id, orElse: () => widget.listings.first);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// İlk dokunuş başlangıcı, ikincisi bitişi seçer; aynı güne dokunmak siler.
  void _tap(int day) {
    final d = DateTime(_month.year, _month.month, day);
    setState(() {
      if (_start == d && _end == d) {
        _start = _end = null;
      } else if (_start == null || _start != _end || d.isBefore(_start!)) {
        _start = _end = d;
      } else {
        _end = d;
      }
    });
  }

  Set<int> _daysWhere(bool Function(DateTime day) test) => {
        for (var d = 1; d <= DateTime(_month.year, _month.month + 1, 0).day; d++)
          if (test(DateTime(_month.year, _month.month, d))) d,
      };

  Future<void> _block(bool blocked) async {
    final ok = await runAction(
      context,
      () => ref.read(servicesRepositoryProvider).setRentalBlocked(_listing.id, _start!, _end!, blocked: blocked),
      success: blocked ? 'Seçtiğin günler kapatıldı.' : 'Seçtiğin günler yeniden açıldı.',
    );
    if (!ok || !mounted) return;
    ref.invalidate(rentalBusyProvider(_listing.id));
    setState(() => _start = _end = null);
  }

  @override
  Widget build(BuildContext context) {
    final listing = _listing;
    final isOwner = listing.seller != null && listing.seller!.id == ref.watch(currentUserIdProvider);
    final today = _day(DateTime.now());
    bool inside(BusyRange r, DateTime d) => !d.isBefore(r.from) && !d.isAfter(r.to);

    final calendar = Panel(
      title: 'Müsaitlik takvimi',
      icon: AppIcons.calendar,
      child: AsyncBody(
        ref.watch(rentalBusyProvider(listing.id)),
        compact: true,
        onRetry: () => ref.invalidate(rentalBusyProvider(listing.id)),
        loading: const LoadingBox(height: 300),
        builder: (ranges) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MonthGrid(
              month: _month,
              today: today,
              firstMonth: _thisMonth,
              onMonth: (m) => setState(() => _month = m),
              selected: _start == null ? const {} : _daysWhere((d) => !d.isBefore(_start!) && !d.isAfter(_end!)),
              // Sahibi, kendi kapattığı günlere dokunup yeniden açabilsin.
              busy: _daysWhere((d) => d.isBefore(today) || ranges.any((r) => (!isOwner || !r.manual) && inside(r, d))),
              events: {
                if (isOwner)
                  for (final d in _daysWhere((d) => ranges.any((r) => r.manual && inside(r, d)))) d: Tone.gold,
              },
              onTap: _tap,
            ),
            const SizedBox(height: 10),
            Text(
              isOwner ? 'Üstü çizili günler kiralandı ya da geçmiş, sarı günleri sen kapattın.' : 'Başlangıç ve bitiş gününe dokun. Üstü çizili günler dolu ya da geçmiş.',
              style: context.tt.caption.copyWith(color: context.c.textMuted),
            ),
          ],
        ),
      ),
    );
    final side = Panel(
      title: isOwner ? 'Günleri yönet' : 'Anlık kira teklifi',
      icon: isOwner ? AppIcons.lock : AppIcons.handCoins,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ListingChoice(
            listings: widget.listings,
            value: listing,
            onChanged: (l) => setState(() {
              _id = l.id;
              _start = _end = null;
            }),
          ),
          const SizedBox(height: 4),
          Text([?listing.seller?.displayName, listing.priceLabel].join('  •  '), style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
          const SizedBox(height: 18),
          if (isOwner) ..._owner(context) else ..._quote(context, listing),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth > 820
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 3, child: calendar), const SizedBox(width: 18), Expanded(flex: 2, child: side)])
          : Column(children: [calendar, const SizedBox(height: 16), side]),
    );
  }

  String get _range => _start == _end ? Fmt.dateLong(_start!) : '${Fmt.dateShort(_start!)} – ${Fmt.dateShort(_end!)}';

  List<Widget> _owner(BuildContext context) => [
        Text(
          _start == null ? 'Bakım ya da kendi işin için takvimden gün seç, o günlere kira talebi gelmesin.' : _range,
          style: _start == null ? context.tt.body.copyWith(color: context.c.textSecondary) : context.tt.title,
        ),
        const SizedBox(height: 16),
        ActionButton(label: 'Seçili Günleri Kapat', onPressed: _start == null ? null : () => _block(true)),
        const SizedBox(height: 10),
        ActionButton(label: 'Seçili Günleri Aç', outlined: true, onPressed: _start == null ? null : () => _block(false)),
      ];

  List<Widget> _quote(BuildContext context, Listing listing) {
    final c = context.c;
    final tt = context.tt;
    if (_start == null) {
      return [Text('Takvimden günlerini seç, tutarı hemen hesaplayalım.', style: tt.body.copyWith(color: c.textSecondary))];
    }
    final key = (listingId: listing.id, start: _start!, end: _end!);
    return [
      AsyncBody(
        ref.watch(rentalQuoteProvider(key)),
        compact: true,
        onRetry: () => ref.invalidate(rentalQuoteProvider(key)),
        builder: (q) {
          final problem = !q.available
              ? 'Bu aralıkta dolu gün var. Takvimden boş günler seç.'
              : !q.minDaysOk
                  ? 'Bu makine en az ${q.minDays} gün kiralanıyor.'
                  : null;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DetailLine('Tarih', _range),
              DetailLine('Süre', '${q.days} gün'),
              DetailLine('Operatör', q.withOperator ? 'Dahil' : 'Hariç'),
              if (q.fuelIncluded != null) DetailLine('Yakıt', q.fuelIncluded! ? 'Dahil' : 'Hariç'),
              DetailLine('Depozito', (q.deposit ?? 0) > 0 ? Fmt.price(q.deposit!) : 'Yok'),
              const Divider(height: 26),
              Row(
                children: [
                  Expanded(child: Text('Toplam', style: tt.title)),
                  if ((q.total ?? 0) > 0) Text(Fmt.price(q.total!), style: tt.priceLg.copyWith(color: c.brandText, fontSize: 26)) else Text('Satıcıyla belirlenir', style: tt.label),
                ],
              ),
              const SizedBox(height: 14),
              TextField(controller: _note, maxLines: 2, inputFormatters: noteLimit, decoration: const InputDecoration(hintText: 'Not (isteğe bağlı), örneğin: 40 dekar tarla sürülecek')),
              if (problem != null) ...[const SizedBox(height: 12), Text(problem, style: tt.bodySm.copyWith(color: c.danger))],
              const SizedBox(height: 16),
              ActionButton(
                label: 'Teklif İste',
                onPressed: problem != null
                    ? null
                    : () => sendRequest(
                          context,
                          ref,
                          (s) => s.requestRental(listing.id, key.start, key.end, note: _note.text.trim().isEmpty ? null : _note.text.trim()),
                          success: 'Kira talebin satıcıya iletildi.',
                          onFail: () => ref
                            ..invalidate(rentalBusyProvider(listing.id))
                            ..invalidate(rentalQuoteProvider(key)),
                        ),
              ),
            ],
          );
        },
      ),
    ];
  }
}

// ───────────────────────────────────────────────────────────── Toplu sipariş
/// Yem ve ürün için toplu sipariş teklifi; miktar ilanın satış birimindendir.
class BulkOrderPanel extends ConsumerStatefulWidget {
  const BulkOrderPanel(this.listings, {super.key});

  final List<Listing> listings;

  @override
  ConsumerState<BulkOrderPanel> createState() => _BulkOrderPanelState();
}

class _BulkOrderPanelState extends ConsumerState<BulkOrderPanel> {
  /// Birim → (en az, en çok, adım); satıcının alt sınırı ve stoğu bunları daraltır.
  static const _ranges = <String, (double, double, double)>{'ton': (1, 50, 1), 'kg': (100, 10000, 100), 'bag': (10, 1000, 10), 'bale': (10, 1000, 10)};

  late String _id = _firstFor(ref, widget.listings).id;
  double? _quantity;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final listing = widget.listings.firstWhere((l) => l.id == _id, orElse: () => widget.listings.first);
    final specs = listing.specs;
    final unit = _ranges.containsKey(specs.text('unit')) ? specs.text('unit')! : 'ton';
    final (low, high, step) = _ranges[unit]!;
    final stock = specs.number('stock_quantity')?.toDouble() ?? double.infinity;
    final least = math.min(math.max(low, specs.number('min_order_quantity')?.toDouble() ?? 0), stock);
    final most = math.max(least, math.min(math.max(high, least * 5), stock));
    final quantity = (_quantity ?? math.min(least * (least < 10 ? 10 : 1), most)).clamp(least, most).toDouble();
    final label = '${Fmt.number(quantity, decimals: 1)} ${ListingLabels.feedUnit[unit]}';
    final amount = bulkOrderTotal(listing, quantity, unit);
    final isOwner = listing.seller != null && listing.seller!.id == ref.watch(currentUserIdProvider);
    // Satıcının en az miktarı kadar stok kalmadıysa sunucu talebi kabul etmez.
    final enough = quantity > 0 && quantity >= (specs.number('min_order_quantity') ?? 0);

    return Panel(
      title: 'Toplu sipariş teklifi',
      icon: AppIcons.package,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ListingChoice(
            listings: widget.listings,
            value: listing,
            onChanged: (l) => setState(() {
              _id = l.id;
              _quantity = null;
            }),
          ),
          const SizedBox(height: 4),
          Text([?listing.seller?.displayName, listing.priceLabel].join('  •  '), style: tt.bodySm.copyWith(color: c.textSecondary)),
          const SizedBox(height: 12),
          DetailLine('Miktar', label),
          Slider(
            value: quantity,
            min: least,
            max: most,
            divisions: math.max(1, ((most - least) / step).round()),
            semanticFormatterCallback: (_) => 'Miktar: $label',
            onChanged: (v) => setState(() => _quantity = (v / step).round() * step),
          ),
          Row(
            children: [
              Expanded(child: Text('Tahmini tutar', style: tt.title)),
              Text(amount == null ? 'Satıcıyla belirlenir' : Fmt.price(amount), style: amount == null ? tt.label : tt.priceLg.copyWith(fontSize: 24, color: c.brandText)),
            ],
          ),
          const SizedBox(height: 4),
          Text(specs.flag('delivery_included') ? 'Nakliye fiyata dahil.' : 'Nakliye satıcıyla ayrıca konuşulur.', style: tt.caption.copyWith(color: c.textMuted)),
          const SizedBox(height: 16),
          ActionButton(
            label: isOwner ? 'Bu ilan senin' : (enough ? 'Teklif İste' : 'Yeterli stok kalmadı'),
            onPressed: isOwner || !enough ? null : () => sendRequest(context, ref, (s) => s.requestBulkOrder(listing.id, quantity, unit: unit), success: '$label için talebin satıcıya iletildi.'),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Randevu
/// Hekimin boş saatleri ve randevu talebi. İlanın sahibinde talep yerine
/// haftalık saatlerini düzenleme düğmesi çıkar.
class VetBooking extends ConsumerStatefulWidget {
  const VetBooking(this.listings, {super.key, this.title = 'Randevu al'});

  /// Hekim ilanları (ilan sayfasında tek öğe).
  final List<Listing> listings;
  final String title;

  @override
  ConsumerState<VetBooking> createState() => _VetBookingState();
}

class _VetBookingState extends ConsumerState<VetBooking> {
  final _note = TextEditingController();
  late Listing _listing = _firstFor(ref, widget.listings);

  /// Seçilen gün; `null` = boş saati olan ilk gün.
  DateTime? _date;
  DateTime? _at;
  String? _service;

  @override
  void didUpdateWidget(VetBooking old) {
    super.didUpdateWidget(old);
    final same = widget.listings.where((l) => l.id == _listing.id).firstOrNull;
    if (same == null) {
      _choose(_firstFor(ref, widget.listings));
    } else {
      _listing = same;
    }
  }

  void _choose(Listing listing) {
    _listing = listing;
    _date = _at = null;
    _service = null;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _open(DateTime day) => setState(() {
        _date = day;
        _at = null;
      });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final listing = _listing;
    final seller = listing.seller;
    final services = listing.specs.list('services').where(ListingLabels.vetService.containsKey).toList();
    final key = (listingId: listing.id, date: _date);
    final isOwner = seller != null && seller.id == ref.watch(currentUserIdProvider);
    final slots = ref.watch(vetSlotsProvider(key));
    // Seçilen saat bu arada dolmuş olabilir.
    final at = slots.value?.slots.where((s) => s.available && s.at == _at).firstOrNull?.at;
    return Panel(
      title: widget.title,
      icon: AppIcons.calendar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.listings.length > 1) ...[
            _ListingChoice(listings: widget.listings, value: listing, onChanged: (l) => setState(() => _choose(l))),
            const SizedBox(height: 16),
          ],
          if (seller != null) ...[
            Row(
              children: [
                InitialsAvatar(seller.displayName, size: 44, verified: seller.isVerified, photo: seller.avatarPath),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(seller.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong)),
                      if (seller.hasRating) Stars(seller.ratingAvg, count: seller.ratingCount) else Text(seller.subtitle, style: tt.caption.copyWith(color: c.textMuted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          AsyncBody(
            slots,
            compact: true,
            onRetry: () => ref.invalidate(vetSlotsProvider(key)),
            builder: (day) {
              final today = _day(DateTime.now());
              final shown = _day(day.date);
              final free = day.slots.any((s) => s.available);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('${shown.day} ${Fmt.months[shown.month - 1]} ${Fmt.weekday(shown)}', style: tt.label)),
                      IconButton(tooltip: 'Önceki gün', onPressed: shown.isAfter(today) ? () => _open(DateTime(shown.year, shown.month, shown.day - 1)) : null, icon: const Icon(AppIcons.left, size: 16)),
                      IconButton(tooltip: 'Sonraki gün', onPressed: shown.difference(today).inDays < 89 ? () => _open(DateTime(shown.year, shown.month, shown.day + 1)) : null, icon: const Icon(AppIcons.right, size: 16)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (day.slots.isEmpty || !free)
                    Text(day.slots.isEmpty ? 'Bu gün randevu saati yok. Sonraki güne bak.' : 'Bu günün saatleri dolu. Sonraki güne bak.', style: tt.bodySm.copyWith(color: c.textSecondary))
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final s in day.slots)
                          if (s.available) ChoicePill(label: s.time, selected: s.at == _at, onTap: () => setState(() => _at = s.at)),
                      ],
                    ),
                ],
              );
            },
          ),
          if (services.isNotEmpty && !isOwner) ...[
            const SizedBox(height: 16),
            DropdownButtonFormField<String?>(
              key: ValueKey(listing.id),
              initialValue: _service,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Hizmet'),
              items: [
                const DropdownMenuItem(child: Text('Belirtmek istemiyorum')),
                for (final s in services) DropdownMenuItem(value: s, child: Text(ListingLabels.vetService[s]!)),
              ],
              onChanged: (v) => setState(() => _service = v),
            ),
          ],
          if (!isOwner) ...[
            const SizedBox(height: 12),
            TextField(controller: _note, maxLines: 2, inputFormatters: noteLimit, decoration: const InputDecoration(hintText: 'Not (isteğe bağlı), örneğin: 12 baş için gebelik kontrolü')),
          ],
          const SizedBox(height: 16),
          if (isOwner)
            OutlinedButton.icon(onPressed: () => editVetHours(context, ref), icon: const Icon(AppIcons.edit, size: 17), label: const Text('Randevu Saatlerimi Düzenle'))
          else
            ActionButton(
              label: 'Randevu Al',
              onPressed: at == null
                  ? null
                  : () => sendRequest(
                        context,
                        ref,
                        (s) => s.requestAppointment(listing.id, at, service: _service, note: _note.text.trim().isEmpty ? null : _note.text.trim()),
                        success: 'Randevu talebin hekime iletildi.',
                        onFail: () => ref.invalidate(vetSlotsProvider(key)),
                      ),
            ),
        ],
      ),
    );
  }
}

/// Hekimin haftalık randevu saatlerini düzenler.
Future<void> editVetHours(BuildContext context, WidgetRef ref) async {
  final saved = await showDialog<bool>(context: context, builder: (context) => const _VetHoursDialog());
  if (saved != true || !context.mounted) return;
  ref
    ..invalidate(myVetHoursProvider)
    ..invalidate(vetSlotsProvider);
  showToast(context, 'Randevu saatlerin kaydedildi.');
}

class _VetHoursDialog extends ConsumerStatefulWidget {
  const _VetHoursDialog();

  @override
  ConsumerState<_VetHoursDialog> createState() => _VetHoursDialogState();
}

class _VetHoursDialogState extends ConsumerState<_VetHoursDialog> {
  /// 07:00 – 21:30, yarım saatte bir.
  static final _times = [for (var m = 7 * 60; m < 22 * 60; m += 30) Fmt.time(DateTime(2000, 1, 1, 0, m))];

  int _weekday = DateTime.now().weekday;

  /// Düzenlenen saatler; dokunulana kadar kayıtlı saatler geçerlidir.
  Map<int, Set<String>>? _edited;
  String? _error;

  Future<void> _save() async {
    setState(() => _error = null);
    try {
      await ref.read(servicesRepositoryProvider).saveVetHours({for (final e in _edited!.entries) e.key: e.value.toList()..sort()});
      if (mounted) Navigator.of(context).pop(true);
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final saved = ref.watch(myVetHoursProvider);
    final hours = _edited ?? {for (final e in (saved.value ?? const <int, List<String>>{}).entries) e.key: {...e.value}};
    final day = hours[_weekday] ?? const <String>{};
    void setDays(Iterable<int> days, Set<String> times) => setState(() => _edited = {...hours, for (final d in days) d: times});

    return AppDialog(
      title: 'Randevu saatlerim',
      subtitle: 'Yetiştiriciler yalnızca bu saatlere randevu isteyebilir',
      icon: AppIcons.clock,
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
        ActionButton(label: 'Kaydet', onPressed: _edited == null ? null : _save),
      ],
      child: AsyncBody(
        saved,
        compact: true,
        onRetry: () => ref.invalidate(myVetHoursProvider),
        builder: (_) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            PillTabs(labels: Fmt.weekdaysShort, index: _weekday - 1, expand: true, onChanged: (i) => setState(() => _weekday = i + 1)),
            const SizedBox(height: 14),
            Text(
              day.isEmpty ? '${Fmt.weekdays[_weekday - 1]} günü randevu vermiyorsun. Saat seçerek açabilirsin.' : '${Fmt.weekdays[_weekday - 1]} günü ${day.length} randevu saatin var.',
              style: context.tt.bodySm.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in {..._times, ...day}.toList()..sort())
                  ChoicePill(label: t, selected: day.contains(t), onTap: () => setDays([_weekday], day.contains(t) ? ({...day}..remove(t)) : {...day, t})),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 4,
              children: [
                TextButton(onPressed: () => setDays([1, 2, 3, 4, 5, 6, 7], day), child: const Text('Bütün günlere uygula')),
                TextButton(onPressed: day.isEmpty ? null : () => setDays([_weekday], const {}), child: const Text('Bu günü kapat')),
              ],
            ),
            if (_error != null) DialogError(_error!),
          ],
        ),
      ),
    );
  }
}

/// Diploması onaylanmamış hekime acil çağrıların neden gelmediğini söyler.
class DiplomaNote extends ConsumerWidget {
  const DiplomaNote({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = ref.watch(verificationsProvider).value?.any((v) => v.type == VerificationType.vetDiploma && v.status == VerificationStatus.pending) ?? false;
    return Callout(
      title: 'Acil çağrılar sana gelmiyor',
      text: waiting ? 'Çağrılar yalnızca diploması onaylı hekimlere gider. Diploman inceleniyor; onaylanınca çağrılar sana da gelir.' : 'Çağrılar yalnızca diploması onaylı hekimlere gider. Diplomanı yükle; onaylanınca çağrılar sana da gelir.',
      icon: AppIcons.warning,
      tone: Tone.warning,
      action: waiting ? null : FilledButton(onPressed: () => context.go('/guven-sistemi'), child: const Text('Diplomamı Yükle')),
    );
  }
}

// ───────────────────────────────────────────────────────────── İş ve nakliye
/// İşveren ilanına başvuru ya da iş arayana iş teklifi.
Future<void> applyToJob(BuildContext context, WidgetRef ref, Listing listing) async {
  if (!requireSignIn(context, ref)) return;
  final seeker = listing.specs.isJobSeeker;
  Offer? offer;
  final ok = await saveDialog(
    context,
    title: seeker ? 'İş teklif et' : 'İşe başvur',
    subtitle: listing.title,
    icon: AppIcons.briefcase,
    submit: seeker ? 'Teklifi Gönder' : 'Başvuruyu Gönder',
    fields: [
      FieldSpec('ucret', seeker ? 'Önerdiğin aylık ücret' : 'Beklediğin aylık ücret', required: false, half: true, suffix: 'TL', keyboard: TextInputType.number, validator: _salaryError),
      if (!seeker) FieldSpec('deneyim', 'Deneyimin', required: false, half: true, suffix: 'yıl', keyboard: TextInputType.number, validator: (v) => (Fmt.parse(v) ?? -1) < 0 || Fmt.parse(v)! > 80 ? 'Yıl olarak yaz' : null),
      FieldSpec('not', seeker ? 'İşin ayrıntıları' : 'Kendini kısaca tanıt', required: false, lines: 4, formatters: noteLimit, hint: seeker ? 'Sürü büyüklüğü, konaklama, başlangıç günü' : 'Daha önce nerede, kaç hayvana baktın?'),
    ],
    onSave: (form, _) async => offer = await ref.read(servicesRepositoryProvider).applyToJob(
          listing.id,
          salary: Fmt.parse(form['ucret'])?.toDouble(),
          experienceYears: Fmt.parse(form['deneyim'])?.round(),
          note: form['not']!.isEmpty ? null : form['not'],
        ),
  );
  if (ok && context.mounted) openOffer(context, offer!, seeker ? 'İş teklifin iletildi.' : 'Başvurun işverene iletildi.');
}

String? _salaryError(String v) => (Fmt.parse(v) ?? 0) < 1 ? 'Rakamla yaz' : null;

/// Pencereden gönderilen talebin haberini verir ve sohbetini açar.
void openOffer(BuildContext context, Offer offer, String success) {
  showToast(context, success);
  context.go('/mesajlar?sohbet=${offer.conversationId}');
}

/// Nakliyeciye taşıma talebi.
Future<void> requestTransport(BuildContext context, WidgetRef ref, Listing listing, {Province? from, Province? to}) async {
  if (!requireSignIn(context, ref)) return;
  final offer = await showDialog<Offer>(context: context, builder: (context) => _TransportDialog(listing, from: from, to: to));
  if (offer != null && context.mounted) openOffer(context, offer, 'Taşıma talebin nakliyeciye iletildi.');
}

/// Talep sunucuya ulaşınca kapanır; ulaşmazsa yazılanlar pencerede kalır.
class _TransportDialog extends ConsumerStatefulWidget {
  const _TransportDialog(this.listing, {this.from, this.to});

  final Listing listing;
  final Province? from;
  final Province? to;

  @override
  ConsumerState<_TransportDialog> createState() => _TransportDialogState();
}

class _TransportDialogState extends ConsumerState<_TransportDialog> {
  final _note = TextEditingController();
  late PlaceRef? _from = _place(widget.from, 'origin_province_id');
  late PlaceRef? _to = _place(widget.to, 'destination_province_id');
  DateTime? _date;
  String? _error;

  PlaceRef? _place(Province? given, String key) {
    final province = given ?? TurkeyProvinces.byId(widget.listing.specs.number(key)?.toInt());
    return province == null ? null : PlaceRef.of(province);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: _date ?? now, firstDate: now, lastDate: now.add(const Duration(days: 365)));
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _send() async {
    setState(() => _error = null);
    final note = _note.text.trim();
    try {
      final offer = await ref.read(servicesRepositoryProvider).requestTransport(widget.listing.id, from: _from!.provinceId, to: _to!.provinceId, date: _date!, note: note.isEmpty ? null : note);
      if (mounted) Navigator.of(context).pop(offer);
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _from != null && _to != null && _date != null;
    return AppDialog(
      title: 'Taşıma talebi',
      subtitle: widget.listing.title,
      icon: AppIcons.truck,
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
        ActionButton(label: 'Talebi Gönder', onPressed: ready ? _send : null),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          LabeledField('Nereden', child: PlaceField(value: _from, districts: false, title: 'Çıkış ili', hint: 'Çıkış ilini seç', onChanged: (p) => setState(() => _from = p))),
          const SizedBox(height: 14),
          LabeledField('Nereye', child: PlaceField(value: _to, districts: false, title: 'Varış ili', hint: 'Varış ilini seç', onChanged: (p) => setState(() => _to = p))),
          const SizedBox(height: 14),
          LabeledField('Taşıma tarihi', child: OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(AppIcons.calendar, size: 18), label: Text(_date == null ? 'Tarih seç' : Fmt.dateLongWithDay(_date!)))),
          const SizedBox(height: 14),
          LabeledField('Yükün (isteğe bağlı)', child: TextField(controller: _note, maxLines: 3, inputFormatters: noteLimit, decoration: const InputDecoration(hintText: 'Kaç baş hayvan ya da kaç ton ürün?'))),
          if (_error != null) DialogError(_error!),
        ],
      ),
    );
  }
}
