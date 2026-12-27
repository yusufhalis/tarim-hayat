import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../app/icons.dart';
import '../widgets/disputes.dart';
import '../widgets/documents.dart';
import '../widgets/feedback.dart';
import '../widgets/form_dialog.dart';
import '../widgets/photo_band.dart';
import '../widgets/ui.dart';
import '../widgets/verify_phone.dart';

/// Güven sistemi ve emanet ödeme merkezi.
class TrustPage extends ConsumerStatefulWidget {
  const TrustPage({super.key, this.disputeId});

  /// Açılacak uyuşmazlık kaydı (`?kayit=`).
  final String? disputeId;

  @override
  ConsumerState<TrustPage> createState() => _TrustPageState();
}

class _TrustPageState extends ConsumerState<TrustPage> {
  static const _checksPref = 'guven_listesi';

  /// Bu ziyarette işaretlenenler; null ise hesaptaki liste geçerlidir.
  Set<String>? _checked;
  Future<void> _saving = Future<void>.value();

  static const _flow = <(IconData, String, String)>[
    (AppIcons.handshake, 'Anlaşma', 'Alıcı ve satıcı fiyatta anlaşır.'),
    (AppIcons.wallet, 'Emanet', 'Alıcı tutarı emanet havuzuna yatırır.'),
    (AppIcons.truck, 'Teslimat', 'Hayvan veya ürün alıcıya ulaşır.'),
    (AppIcons.clipboard, 'Kontrol', 'Alıcı kontrol eder ve onaylar.'),
    (AppIcons.checkCircle, 'Aktarım', 'Ödeme satıcının hesabına geçer.'),
  ];

  Future<void> _upload(VerificationType type) async {
    if (!requireSignIn(context, ref, 'Belge yüklemek için önce giriş yapmalısın.')) return;
    final file = await openFile(acceptedTypeGroups: const [docGroup]);
    if (file == null || !mounted) return;
    final repo = ref.read(profileRepositoryProvider);
    final sent = await runAction(context, () async {
      final doc = await readDoc(file);
      await repo.submitVerification(type, doc.bytes, extension: doc.extension, contentType: doc.contentType);
    }, success: 'Belgen alındı. İncelenince haber vereceğiz.');
    if (sent && mounted) ref.invalidate(verificationsProvider);
  }

  Future<void> _forget(VerificationEntry e) async {
    final sure = await confirmDialog(
      context,
      title: 'Belgen silinsin mi?',
      text: e.status.isApproved ? 'Dosya kalıcı olarak silinir. Doğrulaman ve rozetin kalır.' : 'Dosya kalıcı olarak silinir. Yeni belgeni istediğin zaman yükleyebilirsin.',
      action: 'Belgeyi Sil',
      icon: AppIcons.trash,
    );
    if (!sure || !mounted) return;
    final done = await runAction(context, () => ref.read(profileRepositoryProvider).deleteVerificationDocument(e.type, e.documentPath!), success: 'Belgen silindi.');
    if (done && mounted) ref.invalidate(verificationsProvider);
  }

  /// Üyenin işaretleri hesabına yazılır; ziyaretçininki yalnızca bu ziyarette kalır.
  void _check(Set<String> now, String id, bool on) {
    final next = on ? {...now, id} : ({...now}..remove(id));
    setState(() => _checked = next);
    if (!ref.read(isSignedInProvider)) return;
    final repo = ref.read(profileRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    // Sırayla gönderilir: son işaretleme her zaman en son yazılır.
    _saving = _saving.then((_) => repo.setPref(_checksPref, [...next])).then(
      (_) => container.invalidate(userPrefsProvider),
      onError: (Object e) {
        if (mounted) showToast(context, AppFailure.from(e).message, icon: AppIcons.warning);
      },
    );
  }

  Future<void> _openDispute([Escrow? escrow]) async {
    if (!requireSignIn(context, ref, 'Uyuşmazlık kaydı açmak için önce giriş yapmalısın.')) return;
    final saved = await showDialog<Dispute>(context: context, builder: (context) => _DisputeDialog(escrow: escrow));
    if (saved == null || !mounted) return;
    ref
      ..invalidate(disputesProvider)
      ..invalidate(escrowsProvider);
    showToast(context, 'Uyuşmazlık kaydın oluşturuldu.');
    context.go('/guven-sistemi?kayit=${saved.id}');
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(isSignedInProvider);
    if (widget.disputeId case final id?) {
      return PageBody(
        maxWidth: 900,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(onPressed: () => context.go('/guven-sistemi'), icon: const Icon(AppIcons.arrowLeft, size: 18), label: const Text('Güven Sistemi')),
          ),
          const SizedBox(height: 10),
          if (signedIn) DisputeThread(id) else const SignInPanel(title: 'Bu kaydı görmek için giriş yap', text: 'Uyuşmazlık kayıtlarını yalnızca taraflar ve destek ekibi görebilir.'),
        ],
      );
    }
    final c = context.c;
    final tt = context.tt;
    // Ayar okunana kadar null: "kapalı" ya da "açık" diye kesin söz söylenmez.
    final escrowOpen = ref.watch(appConfigProvider).value?.escrowEnabled;
    final escrows = ref.watch(escrowsProvider).value ?? const <Escrow>[];
    final disputes = ref.watch(disputesProvider);
    final checks = <(String, String)>[
      ('rozet', 'Satıcının rozetlerine ve değerlendirmelerine bak'),
      ('kupe', 'Hayvanın küpe numarasını ve pasaportunu iste'),
      ('rapor', 'Veteriner sağlık raporunu gör'),
      ('yerinde', 'Mümkünse hayvanı yerinde incele'),
      ('kapora', escrowOpen ?? false ? 'Görmeden kapora gönderme, emanet ödeme kullan' : 'Görmeden kapora ya da ön ödeme gönderme'),
      ('nakliye', 'Nakliyecinin yetki belgesini doğrula'),
    ];
    final saved = switch (ref.watch(userPrefsProvider).value?[_checksPref]) {
      final List<dynamic> ids => {for (final id in ids) '$id'},
      _ => const <String>{},
    };
    final checked = _checked ?? saved;
    final done = checks.where((x) => checked.contains(x.$1)).length;

    final verify = Panel(
      title: 'Doğrulama adımların',
      icon: AppIcons.idCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AsyncBody(
            ref.watch(verificationsProvider),
            compact: true,
            onRetry: () => ref.invalidate(verificationsProvider),
            builder: _verificationSteps,
          ),
          const SizedBox(height: 6),
          Text('Belgelerini yalnızca doğrulama ekibimiz görür; incelemesi bitince silebilirsin. JPG, PNG veya PDF; en fazla 10 MB.', style: tt.caption.copyWith(color: c.textMuted)),
        ],
      ),
    );
    final checklist = Panel(
      title: 'Güvenli ticaret kontrol listesi',
      icon: AppIcons.clipboard,
      trailing: Text('$done/${checks.length}', style: tt.label.copyWith(color: c.brandText)),
      child: Column(
        children: [
          for (final (id, t) in checks)
            CheckboxListTile(
              value: checked.contains(id),
              onChanged: (v) => _check(checked, id, v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(t, style: tt.body.copyWith(color: checked.contains(id) ? c.textMuted : c.text)),
            ),
        ],
      ),
    );
    return PageBody(
      children: [
        PhotoBand(
          image: 'farm/farmer_field_01.jpg',
          alignment: const Alignment(0, 0.72),
          title: 'Güvenli ticaret, güçlü tarım.',
          text: escrowOpen ?? false ? 'Doğrulanmış üyeler, emanet ödeme ve uyuşmazlık desteğiyle için rahat alıp sat.' : 'Doğrulanmış üyeler, kontrol listesi ve uyuşmazlık desteğiyle için rahat alıp sat.',
          badge: const AppBadge('Güven Sistemi', tone: Tone.brand, icon: AppIcons.trustFill, solid: true),
        ),
        const SizedBox(height: 28),
        SectionHeader('Emanet ödeme nasıl çalışır?', subtitle: switch (escrowOpen) { null => 'Emanet ödemenin beş adımı.', true => 'Para, teslimat onaylanana kadar iki taraf adına korunur.', false => 'Henüz açık değil; açıldığında adımlar böyle olacak.' }),
        ResponsiveGrid(
          minItemWidth: context.isDesktop ? 160 : 200,
          maxColumns: 5,
          gap: 14,
          children: [
            for (final (i, s) in _flow.indexed)
              Panel(
                child: Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(width: 62, height: 62, decoration: BoxDecoration(gradient: LinearGradient(colors: c.brandGradient), shape: BoxShape.circle, boxShadow: c.glow), child: Icon(s.$1, color: c.onBrand, size: 28)),
                        Positioned(
                          right: -4,
                          top: -4,
                          child: Container(width: 24, height: 24, alignment: Alignment.center, decoration: BoxDecoration(color: c.gold, shape: BoxShape.circle, border: Border.all(color: c.surface, width: 2)), child: Text('${i + 1}', style: tt.caption.copyWith(color: c.onGold, fontWeight: FontWeight.w800, fontSize: 11, height: 1))),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(s.$2, style: tt.title.copyWith(color: c.textStrong)),
                    const SizedBox(height: 5),
                    ConstrainedBox(constraints: const BoxConstraints(minHeight: 40), child: Text(s.$3, textAlign: TextAlign.center, style: tt.bodySm.copyWith(color: c.textSecondary))),
                  ],
                ),
              ),
          ],
        ),
        if (escrowOpen == false) ...[
          const SizedBox(height: 14),
          const Callout(
            title: 'Emanet ödeme henüz açık değil',
            text: 'Bu hizmet, lisanslı bir ödeme kuruluşu bağlandığında açılacak. O güne kadar ödemeni hayvanı ya da ürünü görüp teslim alırken yap; görmeden para gönderme.',
            icon: AppIcons.clock,
            tone: Tone.gold,
          ),
        ],
        if (escrows.isNotEmpty) ...[
          const SizedBox(height: 18),
          Panel(
            title: 'Emanet işlemlerin',
            icon: AppIcons.wallet,
            child: Column(children: [for (final e in escrows) _EscrowRow(e, onProblem: () => _openDispute(e))]),
          ),
        ],
        const SizedBox(height: 24),
        if (context.isDesktop) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: verify), const SizedBox(width: 18), Expanded(child: checklist)]) else ...[verify, const SizedBox(height: 18), checklist],
        const SizedBox(height: 18),
        Callout(
          title: 'Uyuşmazlık çözüm merkezi',
          text: escrowOpen ?? false
              ? 'Teslim aldığın hayvan veya ürün ilandaki gibi değilse kayıt aç; ödeme çözülene kadar havuzda kalır.'
              : 'Teslim aldığın hayvan veya ürün ilandaki gibi değilse kayıt aç ve kanıtını ekle; destek ekibimiz iki tarafı da dinler.',
          icon: AppIcons.headset,
          tone: Tone.sky,
          action: FilledButton(onPressed: _openDispute, child: const Text('Kayıt Aç')),
        ),
        if (signedIn && (disputes.hasError || (disputes.value?.isNotEmpty ?? false))) ...[
          const SizedBox(height: 14),
          Panel(
            title: 'Kayıtların',
            icon: AppIcons.clipboard,
            child: AsyncBody(
              disputes,
              compact: true,
              onRetry: () => ref.invalidate(disputesProvider),
              builder: (items) => Column(children: [for (final d in items) DisputeRow(d, onTap: () => context.go('/guven-sistemi?kayit=${d.id}'))]),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          escrowOpen ?? false ? 'Emanet hizmeti lisanslı bir ödeme kuruluşu üzerinden sunulur; para TarımHayat hesabına girmez.' : 'Emanet hizmeti yayına alınırken lisanslı bir ödeme kuruluşu üzerinden sunulacaktır.',
          style: tt.caption.copyWith(color: c.textMuted),
        ),
      ],
    );
  }

  /// Adımlar ziyaretçiye de görünür; mesleki belgeler yalnızca ilgili role gösterilir.
  Widget _verificationSteps(List<VerificationEntry> entries) {
    final role = ref.watch(accountProvider).value?.role;
    // SMS sağlayıcısı kurulmadıysa kod gönderilemez.
    final smsReady = ref.watch(authOptionsProvider).value?.phone ?? true;
    final byType = {for (final e in entries) e.type: e};
    final steps = [for (final type in VerificationType.values) byType[type] ?? (type: type, status: VerificationStatus.none, rejectReason: null, documentPath: null)].where(
      (e) =>
          e.status != VerificationStatus.none ||
          switch (e.type) {
            VerificationType.vetDiploma => role == UserRole.vet,
            VerificationType.vehiclePermit => role == UserRole.carrier,
            _ => true,
          },
    );
    return Column(
      children: [
        for (final e in steps)
          _StepRow(
            e,
            smsReady: smsReady,
            onStart: e.type == VerificationType.phone ? () => verifyPhone(context, ref) : () => _upload(e.type),
            onForget: e.documentPath == null ? null : () => _forget(e),
          ),
      ],
    );
  }
}

/// Tek bir doğrulama adımı: durumu, ret nedeni, başlatma ve belgeyi silme düğmeleri.
class _StepRow extends StatelessWidget {
  const _StepRow(this.entry, {required this.smsReady, required this.onStart, this.onForget});

  final VerificationEntry entry;
  final bool smsReady;
  final Future<void> Function() onStart;

  /// İncelemesi biten belge hâlâ duruyorsa siler.
  final VoidCallback? onForget;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final isPhone = entry.type == VerificationType.phone;
    final (icon, title, todo, done) = switch (entry.type) {
      VerificationType.phone => (AppIcons.phone, 'Telefon', smsReady ? 'Numaranı SMS koduyla doğrula' : 'SMS ile doğrulama yakında açılacak', 'SMS ile onaylandı'),
      VerificationType.identity => (AppIcons.idCard, 'Kimlik', 'Kimlik kartının ön yüzünü yükle', 'Kimliğin onaylandı'),
      VerificationType.cks => (AppIcons.certificate, 'ÇKS belgesi', 'Belgeni yükle, rozetini al', 'Çiftçi kaydın onaylandı'),
      VerificationType.vetDiploma => (AppIcons.vet, 'Veteriner diploması', 'Diplomanı veya oda kayıt belgeni yükle', 'Diploman onaylandı'),
      VerificationType.company => (AppIcons.buildings, 'İşletme belgesi', 'Kurumsal hesaplar için: vergi levhası', 'İşletmen onaylandı'),
      VerificationType.vehiclePermit => (AppIcons.truck, 'Taşıma yetki belgesi', 'Hayvan nakil yetki belgeni yükle', 'Yetki belgen onaylandı'),
    };
    final (note, iconColor) = switch (entry.status) {
      VerificationStatus.approved => (done, c.success),
      VerificationStatus.pending => ('Belgen ekibimizde, sonucu bildireceğiz', c.warning),
      VerificationStatus.rejected => ('Reddedildi: ${entry.rejectReason ?? 'Belge uygun bulunmadı'}', c.danger),
      VerificationStatus.none => (todo, c.textMuted),
    };
    final rejected = entry.status == VerificationStatus.rejected;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: entry.status.isApproved ? c.successSoft : c.fill, borderRadius: ThRadius.brSm),
            child: Icon(icon, size: 21, color: iconColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: tt.label.copyWith(color: c.textStrong)),
                Text(note, maxLines: rejected ? 4 : 2, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: rejected ? c.danger : c.textSecondary)),
                if (onForget != null)
                  TextButton(
                    onPressed: onForget,
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 30)),
                    child: const Text('Belgemi sil'),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          switch (entry.status) {
            VerificationStatus.approved => const AppBadge('Onaylı', tone: Tone.success, icon: AppIcons.checkCircle),
            VerificationStatus.pending => const AppBadge('İnceleme bekliyor', tone: Tone.warning, icon: AppIcons.clock),
            _ when isPhone && !smsReady => const AppBadge('Yakında', tone: Tone.neutral),
            _ => ActionButton(label: isPhone ? 'Doğrula' : (rejected ? 'Yeniden Yükle' : 'Yükle'), outlined: true, onPressed: onStart),
          },
        ],
      ),
    );
  }
}

/// Emanet işlemi satırı ve bu adımda yapılabilecekler.
class _EscrowRow extends ConsumerWidget {
  const _EscrowRow(this.escrow, {required this.onProblem});

  final Escrow escrow;
  final VoidCallback onProblem;

  Future<void> _update(BuildContext context, WidgetRef ref, String action, {required String title, required String text, required String button, required String success}) async {
    if (!await confirmDialog(context, title: title, text: text, action: button, icon: AppIcons.wallet) || !context.mounted) return;
    final done = await runAction(context, () => ref.read(trustRepositoryProvider).updateEscrow(escrow.id, action), success: success);
    if (done && context.mounted) ref.invalidate(escrowsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final e = escrow;
    final other = (e.isBuyer ? e.seller : e.buyer)?.displayName;
    final ends = e.inspectionEndsAt;
    final tone = switch (e.status) {
      EscrowStatus.awaitingPayment => Tone.warning,
      EscrowStatus.funded || EscrowStatus.delivered => Tone.sky,
      EscrowStatus.disputed => Tone.danger,
      EscrowStatus.released => Tone.success,
      EscrowStatus.refunded || EscrowStatus.cancelled => Tone.neutral,
    };
    final actions = <Widget>[
      if (e.status == EscrowStatus.awaitingPayment)
        ActionButton(
          label: 'İptal Et',
          outlined: true,
          onPressed: () => _update(context, ref, 'cancel', title: 'Emanet iptal edilsin mi?', text: 'Ödeme yapılmadığı için iki taraf da iptal edebilir.', button: 'İptal Et', success: 'Emanet iptal edildi.'),
        ),
      if (e.status == EscrowStatus.funded && !e.isBuyer)
        ActionButton(
          label: 'Teslim Ettim',
          onPressed: () => _update(context, ref, 'deliver', title: 'Teslim ettin mi?', text: 'Alıcı kontrol edip onaylayınca tutar sana aktarılır.', button: 'Evet, Teslim Ettim', success: 'Teslimat bildirildi.'),
        ),
      if (e.status == EscrowStatus.delivered && e.isBuyer)
        ActionButton(
          label: 'Teslim Aldım, Onayla',
          onPressed: () => _update(context, ref, 'approve', title: 'Teslimatı onaylıyor musun?', text: 'Onayından sonra tutar satıcıya aktarılır ve bu işlem geri alınamaz.', button: 'Onayla', success: 'Teslimat onaylandı.'),
        ),
      if (e.status == EscrowStatus.funded || e.status == EscrowStatus.delivered) TextButton(onPressed: onProblem, child: const Text('Sorun Bildir')),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.borderSoft))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.listing?.title ?? 'Emanet #${e.publicNo}', maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong)),
                    Text(
                      ['Emanet #${e.publicNo}', e.isBuyer ? 'Alıcı sensin' : 'Satıcı sensin', ?other].join('  •  '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tt.caption.copyWith(color: c.textSecondary),
                    ),
                    if (e.status == EscrowStatus.delivered && ends != null)
                      Text('İtiraz için son gün: ${Fmt.dateTime(ends)}', style: tt.caption.copyWith(color: c.warning, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(Fmt.price(e.amount), style: tt.price.copyWith(color: c.textStrong, fontSize: 16)), const SizedBox(height: 4), AppBadge(e.status.label, tone: tone)]),
            ],
          ),
          if (actions.isNotEmpty) ...[const SizedBox(height: 10), Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 8, children: actions)],
        ],
      ),
    );
  }
}

/// Uyuşmazlık kaydı açma penceresi. Sunucu hata verirse yazılanlar kaybolmaz.
class _DisputeDialog extends ConsumerStatefulWidget {
  const _DisputeDialog({this.escrow});

  /// Emanet işleminden açılıyorsa ilan numarası sorulmaz.
  final Escrow? escrow;

  @override
  ConsumerState<_DisputeDialog> createState() => _DisputeDialogState();
}

class _DisputeDialogState extends ConsumerState<_DisputeDialog> {
  static const _maxFiles = 6;

  final _form = GlobalKey<FormState>();
  final _no = TextEditingController();
  final _text = TextEditingController();
  final _files = <XFile>[];

  /// Yüklenen dosyaların depodaki yolu; yeniden denemede ikinci kez yüklenmez.
  final _uploaded = <XFile, String>{};

  /// Yanıtı yolda kaybolan istek yeniden gönderilirse ikinci kayıt açılmaz.
  final _requestId = const Uuid().v4();
  DisputeReason _reason = DisputeReason.notAsDescribed;
  String? _error;

  @override
  void dispose() {
    _no.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _addFiles() async {
    final picked = await openFiles(acceptedTypeGroups: const [docGroup]);
    if (!mounted) return;
    setState(() => _files.addAll(picked.take(_maxFiles - _files.length)));
  }

  Future<void> _submit() async {
    if (!checkForm(_form)) return;
    setState(() => _error = null);
    final repo = ref.read(trustRepositoryProvider);
    try {
      for (final file in [..._files]) {
        if (_uploaded.containsKey(file)) continue;
        final doc = await readDoc(file, shrink: true);
        _uploaded[file] = await repo.uploadEvidence(doc.bytes, extension: doc.extension, contentType: doc.contentType);
        if (!mounted) return;
      }
      final dispute = await repo.openDispute(
        listingRef: widget.escrow == null ? _no.text.trim() : null,
        escrowId: widget.escrow?.id,
        reason: _reason,
        description: _text.text.trim(),
        attachmentPaths: [for (final f in _files) _uploaded[f]!],
        clientId: _requestId,
      );
      if (mounted) Navigator.of(context).pop(dispute);
    } on Object catch (e) {
      if (mounted) setState(() => _error = AppFailure.from(e).message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final reason = LabeledField(
      'Sorun',
      child: DropdownButtonFormField<DisputeReason>(
        initialValue: _reason,
        isExpanded: true,
        items: [for (final r in DisputeReason.values) DropdownMenuItem(value: r, child: Text(r.label, maxLines: 1, overflow: TextOverflow.ellipsis))],
        onChanged: (v) => _reason = v ?? _reason,
      ),
    );
    final number = LabeledField(
      'İlan No',
      child: TextFormField(
        controller: _no,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(hintText: 'İlan sayfasında yazar'),
        validator: (v) => (v ?? '').trim().isEmpty ? 'Bu alanı doldur' : null,
      ),
    );
    return AppDialog(
      title: 'Uyuşmazlık Kaydı',
      subtitle: 'Sorunu anlat, destek ekibimiz incelesin',
      icon: AppIcons.headset,
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
        ActionButton(label: 'Kaydı Oluştur', onPressed: _submit),
      ],
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.escrow case final e?) ...[
              Text('Emanet #${e.publicNo}  •  ${e.listing?.title ?? Fmt.price(e.amount)}', style: tt.label.copyWith(color: c.textStrong)),
              const SizedBox(height: 14),
              reason,
            ] else if (context.isMobile) ...[number, const SizedBox(height: 14), reason] else
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: number), const SizedBox(width: 14), Expanded(child: reason)]),
            const SizedBox(height: 14),
            LabeledField(
              'Açıklama',
              child: TextFormField(
                controller: _text,
                maxLines: 4,
                maxLength: 3000,
                decoration: const InputDecoration(hintText: 'Ne oldu, ne zaman fark ettin?'),
                validator: (v) => (v ?? '').trim().length < 10 ? 'Biraz daha ayrıntı yaz' : null,
              ),
            ),
            const SizedBox(height: 8),
            const FieldLabel('Kanıt (isteğe bağlı)'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in _files)
                  InputChip(
                    avatar: Icon(f.name.toLowerCase().endsWith('.pdf') ? AppIcons.pdf : AppIcons.image, size: 17),
                    label: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 170), child: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
                    deleteIcon: const Icon(AppIcons.close, size: 15),
                    onDeleted: () => setState(() => _files.remove(f)),
                  ),
                if (_files.length < _maxFiles) OutlinedButton.icon(onPressed: _addFiles, icon: const Icon(AppIcons.upload, size: 17), label: const Text('Dosya Ekle')),
              ],
            ),
            const SizedBox(height: 8),
            Text('Fotoğraf, rapor veya fatura: en fazla $_maxFiles dosya (JPG, PNG, PDF). Karşı taraf ve destek ekibi görebilir.', style: tt.caption.copyWith(color: c.textMuted)),
            if (_error != null) DialogError(_error!),
          ],
        ),
      ),
    );
  }
}
