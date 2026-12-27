import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'requests.dart';

/// Alıcının altta sabit düğmeleri: telefon, mesaj ve ilanın türüne göre asıl iş.
class ContactBar extends ConsumerStatefulWidget {
  const ContactBar(this.listing, {super.key, required this.onPanel});

  final Listing listing;

  /// Sayfadaki takvim, randevu ya da sipariş bölümünü görünür yere getirir.
  final VoidCallback onPanel;

  @override
  ConsumerState<ContactBar> createState() => _ContactBarState();
}

class _ContactBarState extends ConsumerState<ContactBar> {
  /// Satıcının numarası; ilk dokunuşta istenir, ikincisinde aranır.
  String? _phone;

  Future<void> _reveal() async {
    if (!requireSignIn(context, ref, 'Telefon numarasını görmek için önce giriş yapmalısın.')) return;
    await runAction(context, () async {
      final phone = await ref.read(listingRepositoryProvider).revealPhone(widget.listing.id);
      if (mounted) setState(() => _phone = phone);
    });
  }

  Future<void> _message() => openChat(context, ref, listingId: widget.listing.id);

  @override
  Widget build(BuildContext context) {
    final l = widget.listing;
    final (label, icon, action) = switch (l.kind) {
      ListingKind.job => (
        l.specs.isJobSeeker ? 'İş Teklif Et' : 'Başvur',
        AppIcons.briefcase,
        () => applyToJob(context, ref, l),
      ),
      ListingKind.transport => ('Taşıma Talebi', AppIcons.truck, () => requestTransport(context, ref, l)),
      ListingKind.rental => ('Gün Seç', AppIcons.calendar, widget.onPanel),
      ListingKind.vet => ('Randevu Al', AppIcons.calendar, widget.onPanel),
      ListingKind.feed => ('Sipariş Ver', AppIcons.package, widget.onPanel),
      _ => ('Teklif Ver', AppIcons.handCoins, () => offerPrice(context, ref, l)),
    };
    // Ayrılmış ilana yeni teklif verilemez, soru sorulabilir.
    final open = l.status == ListingStatus.active;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: BottomActions(
        above: switch (_phone) {
          final phone? => OutlinedButton.icon(
            onPressed: () => runAction(context, () => callPhone(phone)),
            icon: const Icon(AppIcons.phoneFill, size: 20),
            label: FitText(Fmt.phonePretty(phone), style: context.tt.title.copyWith(color: context.c.brandText)),
          ),
          null => null,
        },
        children: [
          if (_phone == null) _BarButton('Ara', AppIcons.phone, _reveal),
          if (open) ...[
            _BarButton('Mesaj', AppIcons.messages, _message),
            Expanded(
              child: FilledButton(
                onPressed: action,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: FittedBox(child: Row(children: [Icon(icon, size: 20), const SizedBox(width: 8), Text(label)])),
              ),
            ),
          ] else
            Expanded(
              child: ActionButton(label: 'Mesaj Gönder', icon: AppIcons.messages, onPressed: _message),
            ),
        ],
      ),
    );
  }
}

/// Simgesi üstte, adı altta küçük düğme; iş bitene kadar kendini kilitler.
class _BarButton extends StatefulWidget {
  const _BarButton(this.label, this.icon, this.onPressed);

  final String label;
  final IconData icon;
  final Future<void> Function() onPressed;

  @override
  State<_BarButton> createState() => _BarButtonState();
}

class _BarButtonState extends State<_BarButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    await widget.onPressed();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 66,
    height: 52,
    child: OutlinedButton(
      onPressed: _busy ? null : _run,
      style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          if (_busy)
            SizedBox.square(
              dimension: 21,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: CircularProgressIndicator(strokeWidth: 2.2, color: context.c.textMuted),
              ),
            )
          else
            Icon(widget.icon, size: 21),
          Text(widget.label, maxLines: 1, style: const TextStyle(fontSize: 12, height: 1.2)),
        ],
      ),
    ),
  );
}

/// Fiyat teklifi sayfasını açar; teklif iletilince satıcıyla sohbete götürür.
Future<void> offerPrice(BuildContext context, WidgetRef ref, Listing listing) async {
  if (!requireSignIn(context, ref, 'Teklif vermek için önce giriş yapmalısın.')) return;
  final offer = await showAppSheet<Offer>(context, (context) => _OfferSheet(listing));
  if (offer != null && context.mounted) openOffer(context, offer, 'Teklifin satıcıya iletildi.');
}

/// Fiyat teklifi: tutar yazılır ya da sürgüyle seçilir. Teklif sunucuya ulaşınca kapanır.
class _OfferSheet extends ConsumerStatefulWidget {
  const _OfferSheet(this.listing);

  final Listing listing;

  @override
  ConsumerState<_OfferSheet> createState() => _OfferSheetState();
}

class _OfferSheetState extends ConsumerState<_OfferSheet> {
  /// İstenen fiyat; ilanda yazmıyorsa 0.
  late final double _price = widget.listing.price ?? 0;
  late final _suggested = _price > 0 ? _text(_price * 0.95) : '';
  late final _amount = TextEditingController(text: _suggested);
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  /// Büyük tutarda kuruş sorulmaz.
  static String _text(double v) => priceText(v >= 1000 ? v.roundToDouble() : (v * 100).round() / 100);

  Future<void> _send(double amount) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final note = _note.text.trim();
    try {
      final offer = await ref
          .read(messagingRepositoryProvider)
          .offer(listingId: widget.listing.id, amount: amount, note: note.isEmpty ? null : note);
      if (mounted) Navigator.of(context).pop(offer);
    } on AppFailure catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final amount = Fmt.parse(_amount.text)?.toDouble() ?? 0;
    final diff = _price > 0 ? ((amount / _price - 1) * 100).round() : 0;
    final unit = widget.listing.priceUnit.suffix;
    return PopScope(
      // Teklif giderken sayfa kapanırsa sonucu görünmeden kaybolurdu.
      canPop: !_busy,
      child: AppSheet(
        title: 'Teklif ver',
        subtitle: _price > 0 ? 'İstenen fiyat: ${widget.listing.priceLabel}' : widget.listing.title,
        actions: [ActionButton(label: 'Teklifi Gönder', onPressed: amount < 1 ? null : () => _send(amount))],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              label: 'Teklif tutarı',
              child: TextField(
                controller: _amount,
                textAlign: TextAlign.center,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.done,
                // Önerilen tutarın yerine yazmak için silmek gerekmesin.
                onTap: () {
                  if (_amount.text == _suggested) {
                    _amount.selection = TextSelection(baseOffset: 0, extentOffset: _suggested.length);
                  }
                },
                onChanged: (_) => setState(() {}),
                style: tt.priceLg.copyWith(color: c.brandText, fontSize: 30),
                decoration: InputDecoration(hintText: 'Tutar', suffixText: unit == null ? 'TL' : 'TL / $unit'),
              ),
            ),
            if (_price > 0) ...[
              const SizedBox(height: 10),
              Text(
                diff == 0 ? 'İstenen fiyat' : 'İstenen fiyattan %${diff.abs()} ${diff < 0 ? 'düşük' : 'yüksek'}',
                textAlign: TextAlign.center,
                style: tt.label.copyWith(color: c.textSecondary),
              ),
              Slider(
                value: amount.clamp(_price * 0.7, _price * 1.1).toDouble(),
                min: _price * 0.7,
                max: _price * 1.1,
                divisions: 40,
                semanticFormatterCallback: (_) => 'Teklif: ${Fmt.price(amount)}',
                onChanged: (v) => setState(() => _amount.text = _text(v)),
              ),
            ],
            const SizedBox(height: 10),
            LabeledField(
              'Not (isteğe bağlı)',
              child: TextField(
                controller: _note,
                maxLines: 2,
                inputFormatters: noteLimit,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Örneğin: Yarın gelip görebilirim.'),
              ),
            ),
            if (_error != null) SheetError(_error!),
          ],
        ),
      ),
    );
  }
}
