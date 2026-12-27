import 'dart:async';
import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';

part 'requests_order.dart';
part 'requests_rental.dart';
part 'requests_vet.dart';

// ───────────────────────────────────────────────────────────── Gönderme ve sohbet
/// Kiralama, sipariş, randevu, başvuru ve taşıma talepleri: pazar ekranları ile ilan
/// sayfası aynı parçaları kullanır. Her talep satıcıyla sohbeti açar.
/// Sunucu kabul etmezse [onFail] çalışır (takvim ya da saatler değişmiş olabilir).
Future<void> sendRequest(
  BuildContext context,
  WidgetRef ref,
  Future<Offer> Function(ServicesRepository repo) action, {
  required String success,
  VoidCallback? onFail,
}) async {
  if (!requireSignIn(context, ref)) return;
  Offer? offer;
  final ok = await runAction(context, () async => offer = await action(ref.read(servicesRepositoryProvider)));
  if (!context.mounted) return;
  ok ? openOffer(context, offer!, success) : onFail?.call();
}

/// Sunucunun talep ve teklif notunda kabul ettiği uzunluk.
final noteLimit = [LengthLimitingTextInputFormatter(1000)];

/// İlan sahibiyle ya da üyeyle sohbeti açar.
Future<void> openChat(BuildContext context, WidgetRef ref, {String? listingId, String? userId}) async {
  if (!requireSignIn(context, ref, 'Mesaj göndermek için önce giriş yapmalısın.')) return;
  Conversation? chat;
  final ok = await runAction(
    context,
    () async => chat = await ref.read(messagingRepositoryProvider).start(listingId: listingId, userId: userId),
  );
  if (ok && context.mounted) _openConversation(context, chat!.id);
}

/// Gönderilen talebin haberini verir ve sohbetini açar.
void openOffer(BuildContext context, Offer offer, String success) =>
    _openConversation(context, offer.conversationId, success);

/// Alt sayfadaysa önce onu kapatır: sohbetten geri dönünce ilan ya da liste görünsün.
void _openConversation(BuildContext context, String id, [String? news]) {
  final navigator = Navigator.of(context);
  if (_inSheet(context)) navigator.pop();
  if (news != null) showToast(navigator.context, news);
  unawaited(navigator.context.push('/sohbet/$id'));
}

bool _inSheet(BuildContext context) => ModalRoute.of(context) is ModalBottomSheetRoute<Object?>;

/// Talep gönderen bölümlerin ortak işi. Ret nedeni düzeltilene kadar bölümün içinde kalır; bilgi
/// balonu birkaç saniyede kaybolurdu.
mixin _Sender<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool _sending = false;
  String? _refusal;

  Future<void> _send(
    Future<Offer> Function(ServicesRepository repo) action, {
    required String success,
    VoidCallback? onFail,
  }) async {
    if (!requireSignIn(context, ref)) return;
    final navigator = Navigator.of(context);
    setState(() {
      _sending = true;
      _refusal = null;
    });
    Offer? offer;
    String? refusal;
    await runAction(navigator.context, () async {
      try {
        offer = await action(ref.read(servicesRepositoryProvider));
      } on UnauthorizedFailure {
        rethrow;
      } on AppFailure catch (e) {
        refusal = e.message;
      }
    });
    if (!mounted) {
      // Sayfadan yanıt beklenirken çıkılmış; sonuç yine de bilinsin.
      if (navigator.mounted && (offer != null || refusal != null)) {
        showToast(
          navigator.context,
          refusal ?? success,
          icon: refusal == null ? AppIcons.checkCircle : AppIcons.warning,
        );
      }
      return;
    }
    setState(() {
      _sending = false;
      _refusal = refusal;
    });
    offer == null ? onFail?.call() : openOffer(context, offer!, success);
  }
}

// ───────────────────────────────────────────────────────────── Ortak parçalar
DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

bool _isMine(WidgetRef ref, Listing listing) =>
    listing.seller != null && listing.seller!.id == ref.watch(currentUserIdProvider);

String? _noteOf(TextEditingController text) => text.text.trim().isEmpty ? null : text.text.trim();

/// Yanıt beklenirken alt sayfa ne geri tuşuyla ne de aşağı çekilerek kapanır: sonuç görülmeden
/// çıkılmaz, yazılanlar kaybolmaz.
class SheetLock extends StatelessWidget {
  const SheetLock({super.key, required this.locked, required this.child});

  final bool locked;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !locked,
    // İçteki algılayıcı aşağı çekme hareketini alt sayfadan önce alır.
    child: GestureDetector(onVerticalDragStart: locked ? (_) {} : null, child: child),
  );
}

/// Talep bölümünün çerçevesi: sayfada başlıklı kart, alt sayfada düğmesi hep görünen [AppSheet].
/// Başka bir [AppSheet]'in içine konursa başlığı o yazar, burada yalnızca içerik kalır.
class _Frame extends StatelessWidget {
  const _Frame({
    required this.title,
    required this.icon,
    required this.subtitle,
    required this.child,
    this.action,
    this.sending = false,
  });

  final String title;
  final IconData icon;

  /// Yalnızca alt sayfada görünür; sayfada ilan zaten ekrandadır.
  final String subtitle;
  final Widget child;
  final Widget? action;

  /// Yanıt bekleniyor mu (bkz. [SheetLock])?
  final bool sending;

  @override
  Widget build(BuildContext context) {
    final sheet = _inSheet(context);
    if (sheet && context.findAncestorWidgetOfExactType<AppSheet>() == null) {
      return SheetLock(
        locked: sending,
        child: AppSheet(title: title, subtitle: subtitle, actions: [?action], child: child),
      );
    }
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        child,
        if (action != null) ...[const SizedBox(height: 16), action!],
      ],
    );
    return sheet ? body : Panel(title: title, icon: icon, child: body);
  }
}

/// Hesaplanan tutar: solda adı, sağda büyük yazıyla değeri.
class _Total extends StatelessWidget {
  const _Total(this.label, this.amount, {this.missing = 'Satıcıyla belirlenir'});

  final String label;
  final num? amount;

  /// Tutar hesaplanamadığında yazan.
  final String missing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(label, style: context.tt.title),
      const SizedBox(width: 12),
      Expanded(
        child: (amount ?? 0) > 0
            ? FitText(
                Fmt.price(amount!),
                alignment: Alignment.centerRight,
                maxWidth: 400,
                style: context.tt.priceLg.copyWith(fontSize: 25, color: context.c.brandText),
              )
            : Text(missing, textAlign: TextAlign.right, style: context.tt.label),
      ),
    ],
  );
}

// ───────────────────────────────────────────────────────────── İş ve nakliye
/// İşveren ilanına başvuru ya da iş arayana iş teklifi.
Future<void> applyToJob(BuildContext context, WidgetRef ref, Listing listing) async {
  if (!requireSignIn(context, ref)) return;
  final seeker = listing.specs.isJobSeeker;
  Offer? offer;
  final ok = await saveSheet(
    context,
    title: seeker ? 'İş teklif et' : 'İşe başvur',
    subtitle: listing.title,
    submit: seeker ? 'Teklifi Gönder' : 'Başvuruyu Gönder',
    fields: [
      FieldSpec(
        'ucret',
        seeker ? 'Önerdiğin aylık ücret' : 'Beklediğin aylık ücret',
        required: false,
        suffix: 'TL',
        hint: 'Örneğin: 35.000',
        keyboard: TextInputType.number,
        validator: (v) => (Fmt.parse(v) ?? 0) < 1 ? 'Rakamla yaz' : null,
      ),
      if (!seeker)
        FieldSpec(
          'deneyim',
          'Deneyimin',
          required: false,
          suffix: 'yıl',
          hint: 'Kaç yıldır bu işi yapıyorsun?',
          keyboard: TextInputType.number,
          validator: (v) => (Fmt.parse(v) ?? -1) < 0 || Fmt.parse(v)! > 80 ? 'Yıl olarak yaz' : null,
        ),
      FieldSpec(
        'not',
        seeker ? 'İşin ayrıntıları' : 'Kendini kısaca tanıt',
        required: false,
        lines: 4,
        formatters: noteLimit,
        hint: seeker ? 'Sürü büyüklüğü, konaklama, başlangıç günü' : 'Daha önce nerede, kaç hayvana baktın?',
      ),
    ],
    onSave: (form, _) async => offer = await ref
        .read(servicesRepositoryProvider)
        .applyToJob(
          listing.id,
          salary: Fmt.parse(form['ucret'])?.toDouble(),
          experienceYears: Fmt.parse(form['deneyim'])?.round(),
          note: form['not']!.isEmpty ? null : form['not'],
        ),
  );
  if (ok && context.mounted) {
    openOffer(context, offer!, seeker ? 'İş teklifin iletildi.' : 'Başvurun işverene iletildi.');
  }
}

/// Nakliyeciye taşıma talebi.
Future<void> requestTransport(
  BuildContext context,
  WidgetRef ref,
  Listing listing, {
  Province? from,
  Province? to,
}) async {
  if (!requireSignIn(context, ref)) return;
  await showAppSheet<void>(context, (context) => _TransportSheet(listing, from: from, to: to));
}

/// Talep sunucuya ulaşınca kapanır; ulaşmazsa yazılanlar sayfada kalır.
class _TransportSheet extends ConsumerStatefulWidget {
  const _TransportSheet(this.listing, {this.from, this.to});

  final Listing listing;
  final Province? from;
  final Province? to;

  @override
  ConsumerState<_TransportSheet> createState() => _TransportSheetState();
}

class _TransportSheetState extends ConsumerState<_TransportSheet> with _Sender {
  final _form = GlobalKey<FormState>();
  final _note = TextEditingController();
  late PlaceRef? _from = _place(widget.from, 'origin_province_id');
  late PlaceRef? _to = _place(widget.to, 'destination_province_id');
  DateTime? _date;

  PlaceRef? _place(Province? given, String key) {
    final province = given ?? TurkeyProvinces.byId(widget.listing.specs.number(key)?.toInt());
    return province == null ? null : PlaceRef.of(province);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!checkForm(_form)) return;
    await _send(
      (s) => s.requestTransport(
        widget.listing.id,
        from: _from!.provinceId,
        to: _to!.provinceId,
        date: _date!,
        note: _noteOf(_note),
      ),
      success: 'Taşıma talebin nakliyeciye iletildi.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = _day(DateTime.now());
    return SheetLock(
      locked: _sending,
      child: AppSheet(
        title: 'Taşıma talebi',
        subtitle: widget.listing.title,
        actions: [ActionButton(label: 'Talebi Gönder', onPressed: _submit)],
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 14,
            children: [
              LabeledField(
                'Nereden',
                child: PlaceField(
                  value: _from,
                  districts: false,
                  title: 'Çıkış ili',
                  hint: 'Çıkış ilini seç',
                  onChanged: (p) => setState(() => _from = p),
                  validator: (p) => p == null ? 'Çıkış ilini seç' : null,
                ),
              ),
              LabeledField(
                'Nereye',
                child: PlaceField(
                  value: _to,
                  districts: false,
                  title: 'Varış ili',
                  hint: 'Varış ilini seç',
                  onChanged: (p) => setState(() => _to = p),
                  validator: (p) => p == null ? 'Varış ilini seç' : null,
                ),
              ),
              LabeledField(
                'Taşıma tarihi',
                child: DateField(
                  value: _date,
                  first: today,
                  last: today.add(const Duration(days: 365)),
                  onChanged: (d) => setState(() => _date = d),
                  validator: (d) => d == null ? 'Taşıma tarihini seç' : null,
                ),
              ),
              LabeledField(
                'Yükün (isteğe bağlı)',
                child: TextField(
                  controller: _note,
                  minLines: 2,
                  maxLines: 5,
                  inputFormatters: noteLimit,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Kaç baş hayvan ya da kaç ton ürün?'),
                ),
              ),
              if (_refusal != null) SheetError(_refusal!),
            ],
          ),
        ),
      ),
    );
  }
}
