part of 'requests.dart';

/// Hekimin boş saatleri ve randevu talebi. İlanın sahibinde talep yerine haftalık
/// saatlerini düzenleme düğmesi çıkar.
class VetBooking extends ConsumerStatefulWidget {
  const VetBooking(this.listing, {super.key, this.title = 'Randevu al', this.service});

  final Listing listing;
  final String title;

  /// Baştan seçili hizmet (listede süzülen).
  final String? service;

  @override
  ConsumerState<VetBooking> createState() => _VetBookingState();
}

class _VetBookingState extends ConsumerState<VetBooking> with _Sender {
  /// Sunucu en çok 90 gün sonrasına randevu verir.
  static const _days = 90;

  final _today = _day(DateTime.now());
  final _note = TextEditingController();

  /// Seçilen gün; `null` = boş saati olan ilk gün.
  DateTime? _date;
  DateTime? _at;
  late String? _service = _services.contains(widget.service) ? widget.service : null;

  List<String> get _services =>
      widget.listing.specs.list('services').where(ListingLabels.vetService.containsKey).toList();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _open(DateTime day) => setState(() {
    _date = day;
    _at = null;
    _refusal = null;
  });

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final isOwner = _isMine(ref, listing);
    final key = (listingId: listing.id, date: _date);
    final slots = ref.watch(vetSlotsProvider(key));
    // Seçilen saat bu arada dolmuş olabilir.
    final at = slots.value?.slots.where((s) => s.available && s.at == _at).firstOrNull?.at;
    return _Frame(
      title: widget.title,
      icon: AppIcons.calendar,
      subtitle: [?listing.seller?.displayName, listing.priceLabel].join('  •  '),
      sending: _sending,
      action: isOwner
          ? OutlinedButton.icon(
              onPressed: () => editVetHours(context, ref),
              icon: const Icon(AppIcons.edit, size: 17),
              label: const Text('Randevu Saatlerimi Düzenle', maxLines: 1, overflow: TextOverflow.ellipsis),
            )
          : ActionButton(
              label: 'Randevu Al',
              onPressed: at == null
                  ? null
                  : () => _send(
                      (s) => s.requestAppointment(listing.id, at, service: _service, note: _noteOf(_note)),
                      success: 'Randevu talebin hekime iletildi.',
                      onFail: () => ref.invalidate(vetSlotsProvider(key)),
                    ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DayStrip(
            first: _today,
            count: _days,
            selected: _date ?? (slots.value == null ? null : _day(slots.value!.date)),
            onTap: _open,
          ),
          const SizedBox(height: 16),
          AsyncBody(
            slots,
            compact: true,
            onRetry: () => ref.invalidate(vetSlotsProvider(key)),
            loading: const _HourSkeletons(),
            builder: (day) => _hours(context, _day(day.date), day.slots, isOwner: isOwner),
          ),
          if (!isOwner) ...[
            const SizedBox(height: 18),
            if (_services.isNotEmpty) ...[
              LabeledField(
                'Hizmet (isteğe bağlı)',
                child: OptionField<String>(
                  title: 'Hizmet',
                  hint: 'Belirtmek istemiyorum',
                  value: _service,
                  clearable: true,
                  options: {for (final s in _services) s: ListingLabels.vetService[s]!},
                  onChanged: (v) => setState(() => _service = v),
                ),
              ),
              const SizedBox(height: 14),
            ],
            LabeledField(
              'Not (isteğe bağlı)',
              child: TextField(
                controller: _note,
                minLines: 1,
                maxLines: 4,
                inputFormatters: noteLimit,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Örneğin: 12 baş için gebelik kontrolü'),
              ),
            ),
          ],
          if (_refusal != null) SheetError(_refusal!),
        ],
      ),
    );
  }

  Widget _hours(BuildContext context, DateTime day, List<VetSlot> slots, {required bool isOwner}) {
    final free = [
      for (final s in slots)
        if (s.available) s,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${day.day} ${Fmt.months[day.month - 1]} ${Fmt.weekday(day)}', style: context.tt.label),
        const SizedBox(height: 8),
        if (free.isNotEmpty)
          _HourGrid(
            [for (final s in free) s.time],
            selected: {
              for (final s in free)
                if (s.at == _at) s.time,
            },
            onTap: isOwner
                ? null
                : (time) => setState(() {
                    _at = free.firstWhere((s) => s.time == time).at;
                    _refusal = null;
                  }),
          )
        else
          _noHours(context, day, slots, isOwner: isOwner),
      ],
    );
  }

  Widget _noHours(BuildContext context, DateTime day, List<VetSlot> slots, {required bool isOwner}) {
    // Gün seçilmeden boş dönen yanıt, sunucunun baktığı iki haftanın tamamını anlatır.
    final (text, label, Future<void> Function()? action) = _date == null
        ? (
            'Önümüzdeki iki haftada boş randevu saati yok. Daha ileri bir gün seç${isOwner ? '.' : ' ya da hekime yaz.'}',
            'Hekime Yaz',
            isOwner ? null : () => openChat(context, ref, listingId: widget.listing.id),
          )
        : (
            slots.isEmpty ? 'Bu gün randevu saati yok. Sonraki güne bak.' : 'Bu günün saatleri dolu. Sonraki güne bak.',
            'Sonraki Gün',
            day.difference(_today).inDays < _days - 1
                ? () async => _open(DateTime(day.year, day.month, day.day + 1))
                : null,
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: context.tt.body.copyWith(color: context.c.textSecondary)),
        if (action != null) ...[
          const SizedBox(height: 10),
          ActionButton(label: label, outlined: true, onPressed: action),
        ],
      ],
    );
  }
}

/// Yan yana günler; seçilen gün ortaya kayar.
class _DayStrip extends StatefulWidget {
  const _DayStrip({required this.first, required this.count, required this.selected, required this.onTap});

  final DateTime first;
  final int count;
  final DateTime? selected;
  final ValueChanged<DateTime> onTap;

  @override
  State<_DayStrip> createState() => _DayStripState();
}

class _DayStripState extends State<_DayStrip> {
  static const _extent = 64.0;

  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(_DayStrip old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _reveal();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || widget.selected == null || !_scroll.hasClients) return;
    final p = _scroll.position;
    final index = widget.selected!.difference(widget.first).inDays;
    final target = index * _extent - (p.viewportDimension - _extent) / 2;
    unawaited(
      _scroll.animateTo(
        target.clamp(0, p.maxScrollExtent).toDouble(),
        duration: ThMotion.slow,
        curve: ThMotion.standard,
      ),
    );
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56 + MediaQuery.textScalerOf(context).clamp(maxScaleFactor: _DayBox.maxScale).scale(22),
    child: ListView.builder(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      itemExtent: _extent,
      itemCount: widget.count,
      itemBuilder: (context, i) {
        final day = DateTime(widget.first.year, widget.first.month, widget.first.day + i);
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: _DayBox(
            top: i == 0 ? 'Bugün' : Fmt.weekdaysShort[day.weekday - 1],
            main: '${day.day}',
            bottom: Fmt.monthsShort[day.month - 1],
            label: '${i == 0 ? 'Bugün, ' : ''}${day.day} ${Fmt.months[day.month - 1]} ${Fmt.weekday(day)}',
            selected: day == widget.selected,
            onTap: () => widget.onTap(day),
          ),
        );
      },
    ),
  );
}

/// Gün kutusu: üstte adı, ortada büyük yazıyla tarihi ya da saat sayısı.
class _DayBox extends StatelessWidget {
  const _DayBox({
    required this.top,
    required this.main,
    required this.label,
    required this.selected,
    required this.onTap,
    this.bottom,
  });

  static const maxScale = 1.2;

  final String top;
  final String main;
  final String? bottom;

  /// Ekran okuyucunun söylediği ad.
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final small = context.tt.caption.copyWith(
      fontSize: 12,
      height: 1.25,
      color: selected ? c.onBrand : c.textSecondary,
    );
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          unawaited(HapticFeedback.selectionClick());
          onTap();
        },
        child: AnimatedContainer(
          duration: ThMotion.fast,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? c.brand : c.surface,
            borderRadius: ThRadius.brMd,
            border: Border.all(color: selected ? c.brand : c.border),
          ),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: maxScale,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(top, style: small),
                  Text(main, style: context.tt.title.copyWith(height: 1.3, color: selected ? c.onBrand : c.textStrong)),
                  if (bottom != null) Text(bottom!, style: small),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Günün bölümlerine ayrılmış saat düğmeleri. [onTap] verilmezse yalnızca okunur.
class _HourGrid extends StatelessWidget {
  const _HourGrid(this.times, {required this.selected, required this.onTap});

  /// `09:30` biçiminde, küçükten büyüğe.
  final List<String> times;
  final Set<String> selected;
  final ValueChanged<String>? onTap;

  static String _part(String time) => switch (int.parse(time.substring(0, 2))) {
    < 12 => 'Sabah',
    < 17 => 'Öğleden sonra',
    _ => 'Akşam',
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, part) in {...times.map(_part)}.indexed) ...[
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 12, bottom: 6),
          child: Text(part, style: context.tt.caption.copyWith(color: context.c.textMuted)),
        ),
        TileGrid(
          columns: 4,
          gap: 8,
          children: [
            for (final time in times)
              if (_part(time) == part)
                _Hour(time, selected: selected.contains(time), onTap: onTap == null ? null : () => onTap!(time)),
          ],
        ),
      ],
    ],
  );
}

class _Hour extends StatelessWidget {
  const _Hour(this.time, {required this.selected, required this.onTap});

  final String time;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                unawaited(HapticFeedback.selectionClick());
                onTap!();
              },
        child: AnimatedContainer(
          duration: ThMotion.fast,
          constraints: const BoxConstraints(minHeight: 46),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? c.brand : c.surface,
            borderRadius: ThRadius.brSm,
            border: Border.all(color: selected ? c.brand : c.border),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(time, style: context.tt.numeric.copyWith(color: selected ? c.onBrand : c.text)),
          ),
        ),
      ),
    );
  }
}

class _HourSkeletons extends StatelessWidget {
  const _HourSkeletons();

  @override
  Widget build(BuildContext context) => Shimmer(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        const SkeletonBox(width: 150, height: 16),
        TileGrid(columns: 4, gap: 8, children: [for (var i = 0; i < 8; i++) const SkeletonBox(height: 46, radius: 10)]),
      ],
    ),
  );
}

// ───────────────────────────────────────────────────────────── Hekimin saatleri
/// Hekimin haftalık randevu saatlerini düzenler.
Future<void> editVetHours(BuildContext context, WidgetRef ref) async {
  final saved = await showAppSheet<bool>(context, (context) => const _VetHoursSheet());
  if (saved == true && context.mounted) showToast(context, 'Randevu saatlerin kaydedildi.');
}

class _VetHoursSheet extends ConsumerStatefulWidget {
  const _VetHoursSheet();

  @override
  ConsumerState<_VetHoursSheet> createState() => _VetHoursSheetState();
}

class _VetHoursSheetState extends ConsumerState<_VetHoursSheet> {
  /// 07:00 – 21:30, yarım saatte bir.
  static final _times = [for (var m = 7 * 60; m < 22 * 60; m += 30) Fmt.time(DateTime(2000, 1, 1, 0, m))];

  int _weekday = DateTime.now().weekday;

  /// Düzenlenen saatler; dokunulana kadar kayıtlı saatler geçerlidir.
  Map<int, Set<String>>? _edited;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    // Sayfa yanıt gelmeden aşağı kaydırılıp kapatılsa da yeni saatler ekranlara yansısın.
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(servicesRepositoryProvider).saveVetHours({
        for (final MapEntry(:key, :value) in _edited!.entries) key: value.toList()..sort(),
      });
      container
        ..invalidate(myVetHoursProvider)
        ..invalidate(vetSlotsProvider);
      if (mounted) Navigator.of(context).pop(true);
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(myVetHoursProvider);
    final hours =
        _edited ??
        {
          for (final MapEntry(:key, :value) in (saved.value ?? const <int, List<String>>{}).entries) key: {...value},
        };
    final day = hours[_weekday] ?? const <String>{};
    final name = Fmt.weekdays[_weekday - 1];
    void setDays(Iterable<int> days, Set<String> times) =>
        setState(() => _edited = {...hours, for (final d in days) d: times});

    // Yazı, altındaki saatlerle aynı hizada başlasın.
    final flat = TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      minimumSize: const Size(0, 44),
    );
    return SheetLock(
      locked: _saving,
      child: AppSheet(
        title: 'Randevu saatlerim',
        subtitle: 'Yetiştiriciler yalnızca bu saatlere randevu isteyebilir',
        actions: [ActionButton(label: 'Kaydet', onPressed: _edited == null ? null : _save)],
        // Saatler kayarken seçili gün üstte görünür kalsın.
        scroll: false,
        child: AsyncBody(
          saved,
          compact: true,
          onRetry: () => ref.invalidate(myVetHoursProvider),
          loading: const _HourSkeletons(),
          builder: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                spacing: 5,
                children: [
                  for (var d = 1; d <= 7; d++)
                    Expanded(
                      child: _DayBox(
                        top: Fmt.weekdaysShort[d - 1],
                        main: (hours[d] ?? const {}).isEmpty ? Fmt.dash : '${hours[d]!.length}',
                        label: '${Fmt.weekdays[d - 1]}, ${hours[d]?.length ?? 0} randevu saati',
                        selected: d == _weekday,
                        onTap: () => setState(() => _weekday = d),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Divider(height: 1, color: context.c.borderSoft),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        day.isEmpty
                            ? '$name günü randevu vermiyorsun. Saat seçerek açabilirsin.'
                            : '$name günü ${day.length} randevu saatin var.',
                        style: context.tt.body.copyWith(color: context.c.textSecondary),
                      ),
                      Wrap(
                        spacing: 20,
                        children: [
                          TextButton(
                            onPressed: () => setDays([1, 2, 3, 4, 5, 6, 7], day),
                            style: flat,
                            child: const Text('Bütün günlere uygula'),
                          ),
                          TextButton(
                            onPressed: day.isEmpty ? null : () => setDays([_weekday], const {}),
                            style: flat,
                            child: const Text('Bu günü kapat'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      _HourGrid(
                        {..._times, ...day}.toList()..sort(),
                        selected: day,
                        onTap: (t) => setDays([_weekday], day.contains(t) ? ({...day}..remove(t)) : {...day, t}),
                      ),
                      if (_error != null) SheetError(_error!),
                    ],
                  ),
                ),
              ),
            ],
          ),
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
    final waiting =
        ref
            .watch(verificationsProvider)
            .value
            ?.any((v) => v.type == VerificationType.vetDiploma && v.status == VerificationStatus.pending) ??
        false;
    return Callout(
      title: 'Acil çağrılar sana gelmiyor',
      text: waiting
          ? 'Çağrılar yalnızca diploması onaylı hekimlere gider. Diploman inceleniyor; onaylanınca çağrılar sana da gelir.'
          : 'Çağrılar yalnızca diploması onaylı hekimlere gider. Diplomanı yükle; onaylanınca çağrılar sana da gelir.',
      icon: AppIcons.warning,
      tone: Tone.warning,
      action: waiting
          ? null
          : FilledButton(onPressed: () => context.push('/guven-sistemi'), child: const Text('Diplomamı Yükle')),
    );
  }
}
