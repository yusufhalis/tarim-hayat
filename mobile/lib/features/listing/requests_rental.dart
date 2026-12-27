part of 'requests.dart';

/// Müsaitlik takvimi ve anlık kira teklifi. İlan sahibinde teklif yerine gün
/// kapatma / açma düğmeleri çıkar.
class RentalBooking extends ConsumerStatefulWidget {
  const RentalBooking(this.listing, {super.key});

  final Listing listing;

  @override
  ConsumerState<RentalBooking> createState() => _RentalBookingState();
}

class _RentalBookingState extends ConsumerState<RentalBooking> with _Sender {
  static final _thisMonth = DateTime(DateTime.now().year, DateTime.now().month);

  final _note = TextEditingController();

  final _content = GlobalKey();

  DateTime _month = _thisMonth;
  DateTime? _start;
  DateTime? _end;

  /// Yeni tutar gelene kadar ekranda kalan son hesap; takvim zıplamasın.
  RentalQuote? _last;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// İlk dokunuş başlangıcı, ikincisi bitişi seçer; aynı güne dokunmak siler.
  void _tap(int day) {
    unawaited(HapticFeedback.selectionClick());
    final d = DateTime(_month.year, _month.month, day);
    setState(() {
      _refusal = null;
      if (_start == d && _end == d) {
        _start = _end = null;
      } else if (_start == null || _start != _end || d.isBefore(_start!)) {
        _start = _end = d;
      } else {
        _end = d;
      }
    });
  }

  /// Aralık tamamlanınca tutar ile düğme görünür yere kayar.
  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    if (_inSheet(context)) {
      final position = Scrollable.of(_content.currentContext!).position;
      unawaited(position.animateTo(position.maxScrollExtent, duration: ThMotion.slow, curve: ThMotion.standard));
    } else {
      unawaited(
        Scrollable.ensureVisible(
          context,
          duration: ThMotion.slow,
          curve: ThMotion.standard,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ),
      );
    }
  });

  Set<int> _daysWhere(bool Function(DateTime day) test) => {
    for (var d = 1; d <= DateTime(_month.year, _month.month + 1, 0).day; d++)
      if (test(DateTime(_month.year, _month.month, d))) d,
  };

  Future<void> _block({required bool blocked}) async {
    final id = widget.listing.id;
    setState(() => _refusal = null);
    try {
      await ref.read(servicesRepositoryProvider).setRentalBlocked(id, _start!, _end!, blocked: blocked);
    } on AppFailure catch (e) {
      if (mounted) setState(() => _refusal = e.message);
      return;
    }
    if (!mounted) return;
    showToast(context, blocked ? 'Seçtiğin günler kapatıldı.' : 'Seçtiğin günler yeniden açıldı.');
    ref.invalidate(rentalBusyProvider(id));
    setState(() => _start = _end = null);
  }

  String get _range => _start == _end ? Fmt.dateLong(_start!) : '${Fmt.dateShort(_start!)} – ${Fmt.dateShort(_end!)}';

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final isOwner = _isMine(ref, listing);
    if (isOwner || _start == null) {
      return _frame(context, isOwner: isOwner, details: isOwner ? _owner(context) : _hint(context));
    }
    final key = (listingId: listing.id, start: _start!, end: _end!);
    final value = ref.watch(rentalQuoteProvider(key));
    ref.listen(rentalQuoteProvider(key), (_, next) {
      // Tek gün seçiliyken takvim yerinde kalır: ikinci gün için oraya dokunulacak.
      if (next.hasValue && _start != _end) _reveal();
    });
    _last = value.value ?? _last;
    final problem = switch (value.value) {
      RentalQuote(available: false) => 'Bu aralıkta dolu gün var. Takvimden boş günler seç.',
      RentalQuote(minDaysOk: false, :final minDays) => 'Bu makine en az $minDays gün kiralanıyor.',
      _ => null,
    };
    return _frame(
      context,
      isOwner: false,
      details: value.isLoading && _last != null
          ? Opacity(opacity: 0.5, child: _quote(context, _last!, null))
          : AsyncBody(
              value,
              compact: true,
              onRetry: () => ref.invalidate(rentalQuoteProvider(key)),
              builder: (q) => _quote(context, q, problem),
            ),
      onSend: !value.hasValue || value.isLoading || problem != null
          ? null
          : () => _send(
              (s) => s.requestRental(listing.id, key.start, key.end, note: _noteOf(_note)),
              success: 'Kira talebin satıcıya iletildi.',
              onFail: () => ref
                ..invalidate(rentalBusyProvider(listing.id))
                ..invalidate(rentalQuoteProvider(key)),
            ),
    );
  }

  Widget _frame(
    BuildContext context, {
    required bool isOwner,
    required Widget details,
    Future<void> Function()? onSend,
  }) => _Frame(
    title: 'Müsaitlik takvimi',
    icon: AppIcons.calendar,
    subtitle: widget.listing.title,
    sending: _sending,
    action: isOwner ? null : ActionButton(label: 'Teklif İste', icon: AppIcons.handCoins, onPressed: onSend),
    child: Column(
      key: _content,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _calendar(context, isOwner: isOwner),
        Divider(height: 30, color: context.c.borderSoft),
        details,
        if (_refusal != null) SheetError(_refusal!),
      ],
    ),
  );

  Widget _calendar(BuildContext context, {required bool isOwner}) {
    final busy = rentalBusyProvider(widget.listing.id);
    final today = _day(DateTime.now());
    bool inside(BusyRange r, DateTime d) => !d.isBefore(r.from) && !d.isAfter(r.to);
    return AsyncBody(
      ref.watch(busy),
      compact: true,
      onRetry: () => ref.invalidate(busy),
      loading: const LoadingBox(height: 340),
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
            isOwner
                ? 'Üstü çizili günler kiralandı ya da geçmiş, sarı günleri sen kapattın.'
                : 'Başlangıç ve bitiş gününe dokun. Üstü çizili günler dolu ya da geçmiş.',
            style: context.tt.caption.copyWith(color: context.c.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _hint(BuildContext context) => Text(
    'Takvimden günlerini seç, tutarı hemen hesaplayalım.',
    style: context.tt.body.copyWith(color: context.c.textSecondary),
  );

  Widget _owner(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Günleri yönet', style: context.tt.title),
      const SizedBox(height: 4),
      Text(
        _start == null ? 'Bakım ya da kendi işin için takvimden gün seç, o günlere kira talebi gelmesin.' : _range,
        style: _start == null
            ? context.tt.body.copyWith(color: context.c.textSecondary)
            : context.tt.label.copyWith(color: context.c.brandText),
      ),
      const SizedBox(height: 14),
      ActionButton(label: 'Seçili Günleri Kapat', onPressed: _start == null ? null : () => _block(blocked: true)),
      const SizedBox(height: 10),
      ActionButton(
        label: 'Seçili Günleri Aç',
        outlined: true,
        onPressed: _start == null ? null : () => _block(blocked: false),
      ),
    ],
  );

  /// [problem] varken tutar yazılmaz; o günler zaten kiralanamaz.
  Widget _quote(BuildContext context, RentalQuote q, String? problem) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Anlık kira teklifi', style: context.tt.title),
      const SizedBox(height: 4),
      DetailLine('Tarih', _range),
      DetailLine('Süre', '${q.days} gün'),
      if (problem != null) ...[
        const SizedBox(height: 8),
        IconLabel(AppIcons.warning, problem, color: context.c.danger, size: 18, maxLines: 4),
      ] else ...[
        DetailLine('Operatör', q.withOperator ? 'Dahil' : 'Hariç'),
        if (q.fuelIncluded != null) DetailLine('Yakıt', q.fuelIncluded! ? 'Dahil' : 'Hariç'),
        DetailLine('Depozito', (q.deposit ?? 0) > 0 ? Fmt.price(q.deposit!) : 'Yok'),
        const SizedBox(height: 6),
        _Total('Toplam', q.total),
        const SizedBox(height: 14),
        LabeledField(
          'Not (isteğe bağlı)',
          child: TextField(
            controller: _note,
            minLines: 1,
            maxLines: 4,
            inputFormatters: noteLimit,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Örneğin: 40 dekar tarla sürülecek'),
          ),
        ),
      ],
    ],
  );
}
