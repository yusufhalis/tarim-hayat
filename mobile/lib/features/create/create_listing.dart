import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_state.dart';
import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'draft.dart';
import 'fields.dart';
import 'my_listings.dart';
import 'photos.dart';
import 'review.dart';
import 'unfinished.dart';

/// İlan verme ve düzenleme.
class CreateListingScreen extends ConsumerStatefulWidget {
  const CreateListingScreen({super.key, required this.kind, this.editSlug, this.initial = const {}});

  /// Yeni ilanda seçili gelen tür.
  final ListingKind kind;

  /// Düzenlenecek ilan; yeni ilanda null.
  final String? editSlug;

  /// Adresteki değerler: `tur`, seçili gelecek alanlar (`side: seeker`), satışa çıkarılan
  /// hayvanın sürü defterindeki kimliği (`suru`) ve yarım kalan formu sormadan açan `taslak`.
  final Map<String, String> initial;

  @override
  ConsumerState<CreateListingScreen> createState() => _CreateListingScreenState();
}

class _CreateListingScreenState extends ConsumerState<CreateListingScreen> {
  /// Form açıldıktan sonra yerinde kalır: oturum düşse ya da veriler yeniden gelse de yazılanlar silinmez.
  Widget? _form;

  @override
  Widget build(BuildContext context) {
    if (_form case final form?) return form;
    final slug = widget.editSlug;
    Widget page(Widget body) => AppPage(title: slug == null ? 'İlan Ver' : 'İlanı Düzenle', children: [body]);
    if (!ref.watch(isSignedInProvider)) {
      return page(
        const SignInPanel(
          title: 'İlan vermek için giriş yap',
          text: 'Ücretsiz hesabınla birkaç dakikada ilanını hazırlayıp yayınlayabilirsin.',
          icon: AppIcons.add,
        ),
      );
    }
    if (slug != null) {
      final detail = ref.watch(listingDetailProvider(slug));
      if (detail.value case final edited? when edited.canEdit) {
        return _form = _ListingWizard(
          kind: edited.listing.kind,
          edited: edited,
          notice: edited.listing.status == ListingStatus.rejected ? _rejected(edited.rejectReason) : null,
        );
      }
      return page(
        AsyncBody(
          detail,
          onRetry: () => ref.invalidate(listingDetailProvider(slug)),
          loading: const _FormSkeleton(),
          builder: (_) => const EmptyState(
            title: 'Bu ilanı düzenleyemezsin',
            text: 'Yalnızca ilanın sahibi değişiklik yapabilir.',
            icon: AppIcons.lock,
          ),
        ),
      );
    }
    if (ref.watch(unfinishedListingProvider) case final left?) {
      if (!widget.initial.containsKey('taslak')) {
        return page(
          _Unfinished(left, onContinue: () => setState(() => _form = _resumed(left)), onDiscard: () => _discard(left)),
        );
      }
      return _form = _resumed(left);
    }
    if (widget.initial['suru'] case final id? when widget.kind == ListingKind.animal) {
      final animal = ref.watch(herdAnimalProvider(id));
      if (!animal.hasValue && animal.isLoading) return page(const _FormSkeleton());
      return _form = _ListingWizard(
        kind: widget.kind,
        initial: widget.initial,
        animal: animal.value?.animal,
        notice: animal.hasValue ? _fromHerd : _herdMissing,
      );
    }
    return _form = _ListingWizard(kind: widget.kind, initial: widget.initial);
  }

  static Widget _resumed(JsonMap left) =>
      _ListingWizard(kind: ListingKind.fromDb(left['kind'] as String?), unfinished: left);

  void _discard(JsonMap left) {
    if (left['uncertain'] != true) {
      PhotoTray(ref.read(listingRepositoryProvider), ref.read(fileStoreProvider), uploaded: photosOf(left))
        ..deleteUploaded()
        ..dispose();
    }
    ref.read(unfinishedListingProvider.notifier).clear();
  }

  static Widget _rejected(String? reason) => Callout(
    title: 'İlan reddedildi',
    text: '${reason == null ? '' : '$reason '}Düzeltip kaydedersen yeniden incelenir.',
    icon: AppIcons.warning,
    tone: Tone.danger,
  );

  static const _fromHerd = Callout(
    title: 'Bilgiler sürü defterinden geldi',
    text: 'Kontrol et, değişeni düzelt. Fiyatı ve fotoğrafları sen ekle.',
    icon: AppIcons.herd,
  );

  static const _herdMissing = Callout(
    title: 'Hayvanın kaydı açılamadı',
    text: 'Sürü defterindeki bilgiler gelmedi. Formu kendin doldurabilirsin.',
    icon: AppIcons.warning,
    tone: Tone.warning,
  );
}

/// Uygulama kapanınca yarım kalan form: sürdürülür ya da silinip yenisine başlanır.
class _Unfinished extends StatelessWidget {
  const _Unfinished(this.left, {required this.onContinue, required this.onDiscard});

  final JsonMap left;
  final VoidCallback onContinue;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final title = '${left['title']}'.trim();
    final photos = photosOf(left).length;
    return EmptyState(
      title: 'Yarım kalan ilanın var',
      text:
          '${title.isEmpty ? 'Yazdıkların' : '"$title" için yazdıkların'}'
          '${photos == 0 ? '' : ' ve $photos fotoğrafın'} telefonunda duruyor. Yeni ilana başlarsan silinir.',
      icon: AppIcons.edit,
      action: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          FilledButton(onPressed: onContinue, child: const Text('Kaldığım Yerden Devam Et')),
          OutlinedButton(onPressed: onDiscard, child: const Text('Yeni İlana Başla')),
        ],
      ),
    );
  }
}

class _FormSkeleton extends StatelessWidget {
  const _FormSkeleton();

  @override
  Widget build(BuildContext context) => Shimmer(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 9,
      children: [
        for (var i = 0; i < 5; i++) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBox(width: 90.0 + 30 * (i % 2)),
          ),
          const SkeletonBox(height: 54, radius: 14),
          const SizedBox(height: 6),
        ],
      ],
    ),
  );
}

/// Üç adımlı ilan formu.
class _ListingWizard extends ConsumerStatefulWidget {
  const _ListingWizard({
    required this.kind,
    this.edited,
    this.animal,
    this.notice,
    this.initial = const {},
    this.unfinished,
  });

  final ListingKind kind;
  final ListingDetail? edited;
  final HerdAnimal? animal;

  /// İlk adımın üstündeki bilgi.
  final Widget? notice;
  final Map<String, String> initial;

  /// Geri getirilen yarım form; bkz. [UnfinishedListing].
  final JsonMap? unfinished;

  @override
  ConsumerState<_ListingWizard> createState() => _ListingWizardState();
}

class _ListingWizardState extends ConsumerState<_ListingWizard> {
  final _fields = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late final ListingDraft _draft;
  late final PhotoTray _tray;
  late final UnfinishedListing _store;
  late final AppLifecycleListener _lifecycle;

  /// Form telefona yazıldı; fotoğrafları da onunla birlikte durur.
  bool _kept = false;

  /// Kamera ya da galeri açık.
  bool _picking = false;

  int _step = 0;
  bool _saving = false;
  Listing? _saved;

  /// Yanıt gelmeden kopan istekte ilan kaydedilmiş olabilir; o zaman fotoğrafları silinmez.
  bool _uncertain = false;

  bool get _editing => widget.edited != null;

  @override
  void initState() {
    super.initState();
    _draft = ListingDraft(
      widget.kind,
      edited: widget.edited,
      animal: widget.animal,
      place: ref.read(placeProvider),
      initial: widget.initial,
      unfinished: widget.unfinished,
    );
    final left = widget.unfinished;
    _tray = PhotoTray(
      ref.read(listingRepositoryProvider),
      ref.read(fileStoreProvider),
      saved: widget.edited?.photos ?? const [],
      uploaded: left == null ? const [] : photosOf(left),
    );
    if (left != null) {
      _kept = true;
      _uncertain = left['uncertain'] == true;
      _step = left['step'] as int;
      if (left['picking'] == true) {
        final lost = ref.read(lostPhotosProvider);
        _tray.add([...lost]);
        lost.clear();
      }
    }
    _tray.addListener(_photosChanged);
    _store = ref.read(unfinishedListingProvider.notifier);
    _lifecycle = AppLifecycleListener(onHide: () => unawaited(_keep()));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    if (_saved == null && !_saving && !_uncertain && !_kept) _tray.deleteUploaded();
    _tray.dispose();
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ───────────────────────────────────────────────────────────── Adımlar
  void _go(int step) {
    if (step == _step || _saving || !_check()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _step = step);
  }

  /// İlk adımdan ancak alanlar doğruysa çıkılır; sonraki adımlarda form hep geçerlidir.
  bool _check() {
    if (_step != 0 || checkForm(_fields)) return true;
    showToast(context, 'Kırmızı işaretli alanları düzelt.', icon: AppIcons.warning);
    return false;
  }

  /// Geri tuşu önceki adıma götürür; ilk adımda değişiklik varsa çıkmadan önce sorar.
  Future<void> _back() async {
    if (_saving) return;
    if (_step > 0) return _go(_step - 1);
    final leave =
        !_draft.isChanged && !_tray.isChanged ||
        await confirmSheet(
          context,
          title: 'İlan formundan çıkılsın mı?',
          text: 'Yazdıkların henüz kaydedilmedi; çıkarsan silinir.',
          action: 'Çık',
          danger: true,
        );
    if (leave && mounted) _leave();
  }

  void _leave() {
    _forget();
    context.canPop() ? context.pop() : context.go('/ana-sayfa');
  }

  // ───────────────────────────────────────────────────────────── Yarım kalırsa
  /// Yeni ilanın formunu telefona yazar; bkz. [UnfinishedListing].
  Future<void> _keep() async {
    if (_editing || _saved != null || !_draft.isChanged && !_tray.isChanged) return;
    _kept = true;
    await _store.keep({
      ..._draft.toJson(),
      'photos': _tray.records,
      'step': _step,
      'picking': _picking,
      'uncertain': _uncertain || _saving,
    });
  }

  /// Fotoğrafların yüklenmesi kamera açıkken de biter; telefondaki kayıt geri kalmasın.
  void _photosChanged() {
    if (_kept) unawaited(_keep());
  }

  void _forget() {
    if (_kept) _store.clear();
    _kept = false;
  }

  /// Kamerayı ya da galeriyi açar. Android bu sırada uygulamayı kapatabilir; form önce telefona yazılır.
  Future<List<XFile>> _pick(Future<List<XFile>> Function() open) async {
    _picking = true;
    await _keep();
    try {
      return await open();
    } finally {
      _picking = false;
    }
  }

  // ───────────────────────────────────────────────────────────── Kaydetme
  Future<void> _pickPlace() async {
    final picked = await pickPlace(context, title: 'Konum Seç');
    if (picked != null && mounted) _draft.place = picked;
  }

  Future<void> _save() async {
    if (_saving || !_check()) return;
    if (_draft.place == null) return _pickPlace();
    if (_tray.failed > 0) {
      final go = await confirmSheet(
        context,
        title: '${_tray.failed} fotoğraf yüklenemedi',
        text: 'Fotoğraflar adımına dönüp yeniden deneyebilir ya da ilanını onlarsız kaydedebilirsin.',
        action: 'Onlarsız Kaydet',
      );
      if (!go || !mounted) return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final repository = ref.read(listingRepositoryProvider);
    final body = _draft.body(_tray.records);
    ListingDetail? saved;
    setState(() => _saving = true);
    await runAction(context, () async {
      try {
        saved = _editing ? await repository.update(widget.edited!.listing.id, body) : await repository.create(body);
      } on AppFailure catch (e) {
        _uncertain = _uncertain || e is NetworkFailure || e is UnknownFailure;
        rethrow;
      }
    });
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = saved?.listing;
    });
    final listing = _saved;
    if (listing == null) return;
    _forget();
    _tray.deleteUnused();
    refreshMyListings(ref.invalidate);
    if (!_editing) return;
    showToast(
      context,
      listing.status == ListingStatus.pending
          ? 'İlanın kaydedildi ve incelemeye alındı. Onaylanınca haber vereceğiz.'
          : 'İlanın güncellendi.',
    );
    _leave();
  }

  // ───────────────────────────────────────────────────────────── Görünüm
  @override
  Widget build(BuildContext context) {
    // Hesaptaki konum formdan sonra gelebilir; seçim yapılmadıysa o kullanılır.
    ref.listen(placeProvider, (_, place) {
      if (_draft.place == null && place != null) _draft.place = place;
    });
    if (_saved case final saved? when !_editing) return SavedListingPage(saved);
    return PopScope(
      canPop: _saved != null,
      onPopInvokedWithResult: (popped, _) => popped ? null : unawaited(_back()),
      child: AppPage(
        title: _editing ? 'İlanı Düzenle' : 'İlan Ver',
        controller: _scroll,
        actions: [
          if (!_editing)
            IconButton(
              tooltip: 'Toplu Yükle (Excel/CSV)',
              onPressed: () => context.push('/kurumsal'),
              icon: const Icon(AppIcons.xls),
            ),
        ],
        slivers: [
          SliverToBoxAdapter(
            child: _StepBar(_step, onTap: _go, canSkip: _editing),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(kGutter, 18, kGutter, 0),
            sliver: SliverToBoxAdapter(
              child: AbsorbPointer(
                absorbing: _saving,
                child: _Entrance(key: ValueKey(_step), child: _content()),
              ),
            ),
          ),
        ],
        bottom: ListenableBuilder(
          listenable: Listenable.merge([_draft, _tray]),
          builder: (context, _) => BottomActions(children: _step < 2 ? _nextButtons() : [_saveButton()]),
        ),
      ),
    );
  }

  Widget _content() => switch (_step) {
    0 => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 18,
      children: [
        ?widget.notice,
        Form(
          key: _fields,
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          child: InfoStep(_draft, kindGiven: widget.initial.containsKey('tur')),
        ),
      ],
    ),
    1 => PhotoStep(_tray, pick: _pick),
    _ => ReviewStep(draft: _draft, tray: _tray, onEdit: _go),
  };

  /// Düzenlerken adımları dolaşmadan her yerden kaydedilebilir.
  List<Widget> _nextButtons() {
    void next() => _go(_step + 1);
    return [
      Expanded(
        child: _editing
            ? OutlinedButton(onPressed: _saving ? null : next, child: const Text('Devam Et'))
            : FilledButton(onPressed: next, child: const Text('Devam Et')),
      ),
      if (_editing)
        Expanded(
          child: ActionButton(label: 'Kaydet', onPressed: _tray.uploading > 0 ? null : _save),
        ),
    ];
  }

  Widget _saveButton() {
    final total = _tray.photos.length;
    final uploading = _tray.uploading;
    return Expanded(
      child: ActionButton(
        label: uploading > 0
            ? 'Fotoğraflar yükleniyor (${total - uploading}/$total)'
            : _draft.place == null
            ? 'Önce Konum Seç'
            : _editing
            ? 'Değişiklikleri Kaydet'
            : 'İlanı Yayınla',
        onPressed: uploading > 0 ? null : _save,
      ),
    );
  }
}

/// Yeni adımın içeriği hafifçe belirerek gelir.
class _Entrance extends StatelessWidget {
  const _Entrance({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : ThMotion.base,
    curve: ThMotion.standard,
    builder: (context, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child),
    ),
    child: child,
  );
}

/// "1 İlan Bilgileri — 2 Fotoğraflar — 3 Onay" şeridi; geçilen adıma dokununca dönülür.
class _StepBar extends StatelessWidget {
  const _StepBar(this.step, {required this.onTap, required this.canSkip});

  final int step;
  final ValueChanged<int> onTap;

  /// Düzenlemede bütün adımlar doludur; ileriye de dokunularak gidilir.
  final bool canSkip;

  static const _labels = ['İlan Bilgileri', 'Fotoğraflar', 'Onay'];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.borderSoft)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(kGutter, 0, kGutter, 4),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.1,
          child: Row(
            children: [
              for (final (i, label) in _labels.indexed) ...[
                if (i > 0)
                  Expanded(
                    child: Container(
                      height: 1.5,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      color: i <= step ? c.brandText : c.border,
                    ),
                  ),
                _mark(context, i, label),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _mark(BuildContext context, int i, String label) {
    final c = context.c;
    final now = i == step;
    final done = i < step;
    return Semantics(
      button: done || canSkip,
      selected: now,
      label: 'Adım ${i + 1}: $label',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: done || canSkip ? () => onTap(i) : null,
        child: SizedBox(
          height: 46,
          child: Row(
            spacing: 6,
            children: [
              AnimatedContainer(
                duration: ThMotion.base,
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: now ? c.brand : (done ? c.brandSoft : c.fill), shape: BoxShape.circle),
                child: done
                    ? Icon(AppIcons.check, size: 13, color: c.brandText)
                    : Text(
                        '${i + 1}',
                        style: context.tt.labelSm.copyWith(color: now ? c.onBrand : c.textSecondary, height: 1),
                      ),
              ),
              Text(
                label,
                style: context.tt.labelSm.copyWith(
                  color: now ? c.brandText : c.textSecondary,
                  fontWeight: now ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
