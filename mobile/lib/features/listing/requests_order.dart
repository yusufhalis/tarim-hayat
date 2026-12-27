part of 'requests.dart';

/// Yem ve ürün için toplu sipariş teklifi; miktar ilanın satış birimindendir.
class BulkOrderPanel extends ConsumerStatefulWidget {
  const BulkOrderPanel(this.listing, {super.key});

  final Listing listing;

  @override
  ConsumerState<BulkOrderPanel> createState() => _BulkOrderPanelState();
}

class _BulkOrderPanelState extends ConsumerState<BulkOrderPanel> with _Sender {
  /// Birim → (en az, sürgünün sonu, adım); satıcının alt sınırı ve stoğu bunları daraltır.
  static const _ranges = <String, (double, double, double)>{
    'ton': (1, 50, 1),
    'kg': (100, 10000, 100),
    'bag': (10, 1000, 10),
    'bale': (10, 1000, 10),
  };

  /// Sunucunun bir talepte kabul ettiği en çok miktar.
  static const _limit = 100000.0;

  late final _text = TextEditingController(text: _number(math.min(_least * (_least < 10 ? 10 : 1), _most)));

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String get _unit {
    final unit = widget.listing.specs.text('unit');
    return _ranges.containsKey(unit) ? unit! : 'ton';
  }

  double get _minOrder => widget.listing.specs.number('min_order_quantity')?.toDouble() ?? 0;
  double get _stock => widget.listing.specs.number('stock_quantity')?.toDouble() ?? double.infinity;
  double get _least => math.min(math.max(_ranges[_unit]!.$1, _minOrder), _stock);

  /// Sürgünün sonu; daha çoğu yazılarak istenir.
  double get _most => math.max(_least, math.min(math.max(_ranges[_unit]!.$2, _least * 5), _stock));

  /// Yazılan miktar; okunamıyorsa null.
  double? get _quantity {
    final n = Fmt.parse(_text.text);
    return n == null ? null : (n * 100).round() / 100;
  }

  static String _number(double quantity) => Fmt.number(quantity, decimals: 2);
  String _label(double quantity) => '${_number(quantity)} ${ListingLabels.feedUnit[_unit]}';

  String? _problem(double? quantity) => switch (quantity) {
    null => 'Miktarı rakamla yaz.',
    final q when q < _least => 'En az ${_label(_least)} isteyebilirsin.',
    final q when q > _stock => 'Stokta ${_label(_stock)} var.',
    > _limit => 'Tek seferde en çok ${_label(_limit)} isteyebilirsin.',
    _ => null,
  };

  void _set(double quantity) => setState(() {
    _refusal = null;
    _text.text = _number(quantity.clamp(_least, math.min(_stock, _limit)).toDouble());
  });

  /// Bir sonraki ya da önceki yuvarlak miktar.
  void _nudge(int way) {
    unawaited(HapticFeedback.selectionClick());
    final step = _ranges[_unit]!.$3;
    final steps = (_quantity ?? _least) / step;
    _set((way > 0 ? steps.floor() + 1 : steps.ceil() - 1) * step);
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final quantity = _quantity;
    final problem = _problem(quantity);
    // Satıcının en az miktarı kadar stok kalmadıysa sunucu talebi kabul etmez.
    final enough = _stock > 0 && _stock >= _minOrder;
    final isOwner = _isMine(ref, listing);
    return _Frame(
      title: 'Toplu sipariş teklifi',
      icon: AppIcons.package,
      subtitle: [?listing.seller?.displayName, listing.priceLabel].join('  •  '),
      sending: _sending,
      action: ActionButton(
        label: isOwner ? 'Bu ilan senin' : (enough ? 'Teklif İste' : 'Yeterli stok kalmadı'),
        icon: isOwner || !enough ? null : AppIcons.handCoins,
        onPressed: isOwner || !enough || problem != null || quantity == null
            ? null
            : () => _send(
                (s) => s.requestBulkOrder(listing.id, quantity, unit: _unit),
                success: '${_label(quantity)} için talebin satıcıya iletildi.',
              ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (enough) ...[
            LabeledField('Miktar', child: _entry(context, quantity)),
            if (_most > _least)
              Slider(
                padding: const EdgeInsets.fromLTRB(10, 18, 10, 12),
                value: (quantity ?? _least).clamp(_least, _most).toDouble(),
                min: _least,
                max: _most,
                divisions: math.max(1, ((_most - _least) / _ranges[_unit]!.$3).round()),
                semanticFormatterCallback: (v) => _label(v),
                onChanged: (v) => _set((v / _ranges[_unit]!.$3).round() * _ranges[_unit]!.$3),
              )
            else
              const SizedBox(height: 10),
            problem == null
                ? _limits(context)
                : IconLabel(AppIcons.warning, problem, color: context.c.danger, size: 17, maxLines: 3),
            Divider(height: 30, color: context.c.borderSoft),
            _Total(
              'Tahmini tutar',
              problem == null ? bulkOrderTotal(listing, quantity!, _unit) : null,
              missing: problem == null ? 'Satıcıyla belirlenir' : Fmt.dash,
            ),
            const SizedBox(height: 8),
          ] else ...[
            DetailLine('En az sipariş', _label(_minOrder)),
            DetailLine('Stok', _label(_stock)),
            const SizedBox(height: 8),
          ],
          IconLabel(
            AppIcons.truck,
            listing.specs.flag('delivery_included') ? 'Nakliye fiyata dahil.' : 'Nakliye satıcıyla ayrıca konuşulur.',
            size: 17,
            maxLines: 2,
          ),
          if (_refusal != null) SheetError(_refusal!),
        ],
      ),
    );
  }

  Widget _entry(BuildContext context, double? quantity) {
    final c = context.c;
    Widget button(IconData icon, String tooltip, VoidCallback? onPressed) => IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(50),
        backgroundColor: c.brandSoft,
        foregroundColor: c.brandText,
        disabledBackgroundColor: c.fill,
        shape: const RoundedRectangleBorder(borderRadius: ThRadius.brMd),
      ),
      icon: Icon(icon, size: 19),
    );
    return Row(
      spacing: 10,
      children: [
        button(AppIcons.minus, 'Azalt', quantity != null && quantity <= _least ? null : () => _nudge(-1)),
        Expanded(
          child: TextField(
            controller: _text,
            textAlign: TextAlign.center,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            style: context.tt.title,
            onChanged: (_) => setState(() => _refusal = null),
            // Yeni miktar eskisinin yerine yazılsın.
            onTap: () => _text.selection = TextSelection(baseOffset: 0, extentOffset: _text.text.length),
            decoration: InputDecoration(suffixText: ListingLabels.feedUnit[_unit]),
          ),
        ),
        button(AppIcons.add, 'Artır', quantity != null && quantity >= _stock ? null : () => _nudge(1)),
      ],
    );
  }

  Widget _limits(BuildContext context) {
    final style = context.tt.caption.copyWith(color: context.c.textMuted);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 12,
      children: [
        Text('En az ${_label(_least)}', style: style),
        if (_stock.isFinite) Text('Stokta ${_label(_stock)}', style: style),
      ],
    );
  }
}
