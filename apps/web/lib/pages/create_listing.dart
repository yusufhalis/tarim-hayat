import 'dart:async';
import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../app/app_state.dart';
import '../app/back_button.dart';
import '../app/browser.dart';
import '../app/icons.dart';
import '../app/listing_form.dart';
import '../widgets/feedback.dart';
import '../widgets/form_dialog.dart';
import '../widgets/listing_map.dart';
import '../widgets/listing_widgets.dart';
import '../widgets/place_picker.dart';
import '../widgets/ui.dart';

/// İlan verme ve düzenleme sayfası.
class CreateListingPage extends ConsumerWidget {
  const CreateListingPage({super.key, this.editSlug, this.kind = ListingKind.animal, this.initial = const {}});

  /// Düzenlenecek ilan; yeni ilanda null.
  final String? editSlug;

  /// Yeni ilanda seçili gelen tür.
  final ListingKind kind;

  /// Yeni ilanda seçili gelen seçenekler (alan → değer), ör. `side: seeker`;
  /// `suru` ise satışa çıkarılan hayvanın sürü defterindeki kimliğidir.
  final Map<String, String> initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editing = editSlug != null;
    final Widget body;
    if (!ref.watch(isSignedInProvider)) {
      body = const SignInPanel(title: 'İlan vermek için giriş yap', text: 'Ücretsiz hesabınla birkaç dakikada ilanını hazırlayıp yayınlayabilirsin.');
    } else if (editing) {
      final provider = listingDetailProvider(editSlug!);
      body = AsyncBody(
        ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        loading: const LoadingBox(height: 520),
        builder: (detail) => detail.canEdit
            ? _ListingWizard(kind: detail.listing.kind, edited: detail)
            : const EmptyState(title: 'Bu ilanı düzenleyemezsin', text: 'Yalnızca ilanın sahibi değişiklik yapabilir.', icon: AppIcons.lock),
      );
    } else if (initial['suru'] case final id? when kind == ListingKind.animal) {
      final animal = ref.watch(herdAnimalProvider(id));
      final found = animal.hasValue;
      body = !found && animal.isLoading
          ? const LoadingBox(height: 520)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Callout(
                  title: found ? 'Bilgiler sürü defterinden geldi' : 'Hayvanın kaydı açılamadı',
                  text: found ? 'Kontrol et, değişeni düzelt. Fiyatı ve fotoğrafları sen ekle.' : 'Sürü defterindeki bilgiler gelmedi. Formu kendin doldurabilirsin.',
                  icon: found ? AppIcons.herd : AppIcons.warning,
                  tone: found ? Tone.brand : Tone.warning,
                ),
                const SizedBox(height: 18),
                _ListingWizard(kind: kind, initial: initial, animal: animal.value?.animal),
              ],
            );
    } else {
      body = _ListingWizard(kind: kind, initial: initial);
    }
    return PageBody(
      maxWidth: 1240,
      children: [
        PageHeader(
          title: editing ? 'İlanı Düzenle' : 'İlan Ver',
          subtitle: editing ? 'Bilgileri, fotoğrafları ve konumu güncelle' : 'Üç adımda ilanını hazırla',
          icon: editing ? AppIcons.edit : AppIcons.add,
          actions: [if (!editing) OutlinedButton.icon(onPressed: () => context.go('/kurumsal'), icon: const Icon(AppIcons.xls, size: 18), label: const Text('Toplu Yükle (Excel/CSV)'))],
        ),
        body,
      ],
    );
  }
}

/// İlan fotoğrafı. Yükleme bitince [record] sunucuya gidecek kaydı taşır.
class _Photo {
  _Photo(this.preview) : record = null;
  _Photo.saved(ListingPhoto photo)
      : preview = null,
        record = {'path': photo.path, 'width': photo.width, 'height': photo.height};

  /// Bu oturumda seçilen fotoğrafın küçük hâli.
  final Uint8List? preview;
  Map<String, dynamic>? record;

  String? get path => record?['path'] as String?;
}

/// 3 adımlı ilan sihirbazı.
class _ListingWizard extends ConsumerStatefulWidget {
  const _ListingWizard({required this.kind, this.edited, this.initial = const {}, this.animal});

  final ListingKind kind;
  final ListingDetail? edited;
  final Map<String, String> initial;

  /// Satışa çıkarılan sürü hayvanı: form onunla dolar, ilan ona bağlanır.
  final HerdAnimal? animal;

  @override
  ConsumerState<_ListingWizard> createState() => _ListingWizardState();
}

class _ListingWizardState extends ConsumerState<_ListingWizard> {
  static const _maxPhotos = 6;
  static const _maxBytes = 10 * 1024 * 1024;

  final _form = GlobalKey<FormState>();

  /// Aynı ilan yeniden denemede ikinci kez açılmasın diye sunucuya gider.
  final _clientId = const Uuid().v4();
  late final FileStore _files;

  int _step = 0;
  late ListingKind _kind = widget.kind;
  late final _title = TextEditingController(text: _old?.title);
  late final _price = TextEditingController(text: (_old?.price ?? 0) > 0 ? priceText(_old!.price!) : '');
  late final _desc = TextEditingController(text: widget.edited?.description);
  late PriceUnit? _unit = _old?.priceUnit;
  late bool _negotiable = _old?.negotiable ?? false;
  late bool _urgent = _old?.isUrgent ?? false;

  /// Metin ve sayı alanları; diğerleri [_values] içindedir. Tür değişince
  /// ortak alanlar (marka, model) korunur.
  final _text = <String, TextEditingController>{};
  final _values = <String, Object?>{};
  bool _ageInMonths = false;

  late PlaceRef? _place = _old?.place ?? ref.read(placeProvider);

  /// Haritada elle işaretlenen nokta.
  GeoPoint? _marker;

  late final List<_Photo> _photos = [for (final p in widget.edited?.photos ?? const <ListingPhoto>[]) _Photo.saved(p)];

  /// Seçilen fotoğraflar küçültülüyor mu?
  bool _preparing = false;

  /// Fotoğraf alanının üstünde dosya sürükleniyor mu?
  bool _dropping = false;

  /// Bu oturumda yüklenen dosyalar; ilana girmeyenler silinir.
  final _uploaded = <String>{};
  bool _submitted = false;

  Listing? get _old => widget.edited?.listing;
  ListingForm get _spec => listingForms[_kind]!;

  /// Düzenlenen ilanın ili ya da ilçesi değişti mi?
  bool get _moved => _old != null && (_place?.provinceId != _old!.place?.provinceId || _place?.districtId != _old!.place?.districtId);

  @override
  void initState() {
    super.initState();
    _files = ref.read(fileStoreProvider);
    for (final f in _spec.fields) {
      final value = widget.initial[f.key];
      if (f.options.containsKey(value)) _values[f.key] = value;
    }
    if (_old case final old?) _fill(old.specs);
    if (widget.animal case final animal?) {
      final draft = herdListing(animal, DateTime.now());
      _title.text = draft.title;
      _fill(draft.specs);
    }
    _initial = _typed;
    pageBackHandlers.add(_onBack);
  }

  late final String _initial;

  /// Formda yazılanlar; açılıştakiyle karşılaştırılıp değişiklik olup olmadığına bakılır.
  String get _typed => [_title.text, _price.text, _desc.text, for (final e in _text.entries) if (e.value.text.isNotEmpty) '${e.key}:${e.value.text}', _photos.length].join('\n');

  /// Geri tuşu önceki adıma götürür; ilk adımda yazılanlar varsa çıkmadan önce sorar.
  Future<bool> _onBack() async {
    if (_submitted) return false;
    if (_step > 0) {
      setState(() => _step--);
      return true;
    }
    if (_typed == _initial) return false;
    return !await confirmDialog(context, title: 'İlan formundan çıkılsın mı?', text: 'Yazdıkların henüz kaydedilmedi; çıkarsan silinir.', action: 'Çık');
  }

  @override
  void dispose() {
    pageBackHandlers.remove(_onBack);
    for (final c in [_title, _price, _desc, ..._text.values]) {
      c.dispose();
    }
    if (!_submitted) _deleteFiles(_uploaded);
    super.dispose();
  }

  /// Düzenlenen ilanın ya da sürüdeki hayvanın bilgilerini türe özel alanlara yerleştirir.
  void _fill(ListingSpecs specs) {
    for (final f in _spec.fields) {
      switch (f.input) {
        case FieldInput.text || FieldInput.suggest:
          _controller(f).text = specs.text(f.key) ?? '';
        case FieldInput.number:
          final n = specs.number(f.key);
          _controller(f).text = n == null ? '' : _numberText(f, n);
        case FieldInput.age:
          final months = specs.number(f.key)?.toInt();
          _ageInMonths = months != null && months % 12 != 0;
          _controller(f).text = months == null ? '' : '${_ageInMonths ? months : months ~/ 12}';
        case FieldInput.choice || FieldInput.date:
          _values[f.key] = specs.text(f.key);
        case FieldInput.many:
          _values[f.key] = specs.list(f.key).where(f.options.containsKey).toSet();
        case FieldInput.flag:
          _values[f.key] = specs.flag(f.key);
        case FieldInput.province:
          _values[f.key] = specs.number(f.key)?.toInt();
      }
    }
  }

  /// Yayına girmeyen fotoğrafları depodan kaldırır (küçük kopyalarıyla).
  void _deleteFiles(Iterable<String> paths) {
    if (paths.isEmpty) return;
    unawaited(_files.remove(FileBucket.listingPhotos, [for (final p in paths) ...[p, thumbPath(p)]]).catchError((Object _) {}));
  }

  // ── Değerler ──────────────────────────────────────────────────────────────

  TextEditingController _controller(ListingField f) => _text.putIfAbsent(f.key, TextEditingController.new);

  bool _visible(ListingField f) =>
      // Tablodan yüklenen yemde satış birimi "ton", fiyat birimi "çuval" olabilir: ağırlık yine gerekir.
      (f.key == 'package_weight_kg' && const {PriceUnit.perBag, PriceUnit.perBale}.contains(_priceUnit)) ||
      f.when.entries.every((c) {
        final other = _spec.fields.firstWhere((o) => o.key == c.key);
        return c.value.contains(_value(other));
      });

  /// Alanın sunucuya gidecek değeri; boşsa null.
  Object? _value(ListingField f) {
    String text() => _controller(f).text.trim();
    return switch (f.input) {
      FieldInput.text || FieldInput.suggest => text().isEmpty ? null : text(),
      FieldInput.number => f.decimal ? Fmt.parse(text()) : Fmt.parse(text())?.round(),
      FieldInput.age => _months(text()),
      FieldInput.many => [...?_values[f.key] as Set<String>?],
      FieldInput.flag => _values[f.key] == true,
      FieldInput.choice => _values[f.key] ?? f.initial,
      FieldInput.date || FieldInput.province => _values[f.key],
    };
  }

  int? _months(String text) {
    final n = Fmt.parse(text);
    return n == null ? null : (n * (_ageInMonths ? 1 : 12)).round();
  }

  /// Sayının formdaki yazımı; yıllarda binlik ayırıcı olmaz (2019).
  String _numberText(ListingField f, num n) => f.key.endsWith('_year') ? '${n.round()}' : Fmt.number(n, decimals: f.decimal ? 2 : 0);

  /// Seçilebilen fiyat birimleri. Tablodan yüklenen ilanın birimi türün listesinde
  /// olmayabilir; düzenlerken o da seçenektir ki fiyat kendiliğinden değişmesin.
  List<PriceUnit> get _units => {...PriceUnit.forKind(_kind), ?_old?.priceUnit}.toList();

  /// Yemde fiyat birimi satış birimidir; diğer türlerde listeden seçilir. Tablodan
  /// yüklenen yemde ikisi farklı olabilir (çuvalla satılır, fiyatı ton başına): satış
  /// birimi yeniden seçilene kadar ilandaki fiyat birimi korunur.
  PriceUnit get _priceUnit {
    if (_kind == ListingKind.feed) return (_old == null ? null : _unit) ?? PriceUnit.fromDb('per_${_values['unit'] ?? 'ton'}');
    return _units.contains(_unit) ? _unit! : _units.first;
  }

  double? get _amount => _spec.price == null || _price.text.trim().isEmpty ? null : Fmt.parse(_price.text)?.toDouble();

  Map<String, Object?> get _details => {
        for (final f in _spec.fields) f.key: _visible(f) ? _value(f) : null,
        if (_kind == ListingKind.rental)
          'rental_period': switch (_priceUnit) { PriceUnit.perWeek => 'weekly', PriceUnit.perMonth => 'monthly', PriceUnit.perSeason => 'seasonal', _ => 'daily' },
        // Düzenlemede hiç gönderilmez: sunucu gelmeyen alanda eski bağı korur.
        if (_kind == ListingKind.animal) 'herd_animal_id': ?widget.animal?.id,
      };

  /// Önizleme kartı.
  Listing get _draft => Listing(
        id: _old?.id ?? _clientId,
        slug: _old?.slug ?? '',
        kind: _kind,
        title: _title.text.trim().isEmpty ? _spec.title : _title.text.trim(),
        price: _amount,
        priceUnit: _priceUnit,
        place: _place,
        coverPath: _photos.firstOrNull?.path,
        isUrgent: _urgent,
        createdAt: _old?.publishedAt ?? DateTime.now(),
        specs: ListingSpecs(_kind, {
          ..._details,
          'origin_province_name': TurkeyProvinces.nameOf(_values['origin_province_id'] as int?),
          'destination_province_name': TurkeyProvinces.nameOf(_values['destination_province_id'] as int?),
        }),
      );

  // ── Fotoğraflar ───────────────────────────────────────────────────────────

  bool get _uploading => _preparing || _photos.any((p) => p.record == null);

  Future<void> _pickPhotos() async => _addPhotos(await openFiles(acceptedTypeGroups: const [XTypeGroup(label: 'Fotoğraf', extensions: ['jpg', 'jpeg', 'png', 'webp'])]));

  /// Seçilen ya da alana bırakılan dosyaları ekler.
  Future<void> _addPhotos(List<XFile> files) async {
    if (files.isEmpty || !mounted) return;
    final room = _maxPhotos - _photos.length;
    var skipped = math.max(0, files.length - room);
    final uploads = <Future<void>>[];
    setState(() => _preparing = true);
    try {
      for (final file in files.take(room)) {
        if (await file.length() > _maxBytes) {
          skipped++;
          continue;
        }
        if (!mounted) return;
        await runAction(context, () async {
          final ready = await preparePhoto(await file.readAsBytes());
          if (!mounted) return;
          final photo = _Photo(ready.thumb);
          setState(() => _photos.add(photo));
          uploads.add(_upload(photo, ready));
        });
        if (!mounted) return;
      }
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
    await Future.wait(uploads);
    if (skipped > 0 && mounted) showToast(context, '$skipped fotoğraf eklenmedi. En fazla $_maxPhotos adet ve 10 MB.', icon: AppIcons.warning);
  }

  Future<void> _upload(_Photo photo, PreparedPhoto ready) async {
    final repo = ref.read(listingRepositoryProvider);
    Map<String, dynamic>? record;
    await runAction(context, () async => record = await repo.uploadPhoto(full: ready.full, thumb: ready.thumb, width: ready.width, height: ready.height));
    final path = record?['path'] as String?;
    if (!mounted || !_photos.contains(photo)) {
      // Yüklenirken sayfadan çıkıldı ya da fotoğraf kaldırıldı.
      if (path != null) _deleteFiles([path]);
      return;
    }
    setState(() {
      if (path == null) {
        _photos.remove(photo);
      } else {
        photo.record = record;
        _uploaded.add(path);
      }
    });
  }

  // ── Kaydetme ──────────────────────────────────────────────────────────────

  Future<void> _publish() async {
    final place = _place!;
    final edited = widget.edited;
    // Haritada görünen yer gider: işaret, yoksa seçilen konumun noktası. Yeri değişmeyen ilanda hiç gönderilmez.
    final point = _marker ?? (edited == null || _moved ? place.point : null);
    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'description': _desc.text.trim(),
      'price': _amount,
      'price_unit': _priceUnit.dbValue,
      'negotiable': _negotiable && _spec.price != null,
      'is_urgent': _urgent,
      'province_id': place.provinceId,
      'district_id': place.districtId,
      // Boş giderse sunucu ilçe merkezini kullanır.
      if (point != null || _moved) ...{'lat': point?.lat, 'lng': point?.lng},
      'details': _details,
      'photos': [for (final p in _photos) p.record],
      if (edited == null) ...{'kind': _kind.dbValue, 'client_id': _clientId},
    };
    // İstek yolda kesilse bile ilan açılmış olabilir; fotoğrafları silinmez.
    _submitted = true;
    ListingDetail? saved;
    final repo = ref.read(listingRepositoryProvider);
    final ok = await runAction(context, () async => saved = edited == null ? await repo.create(body) : await repo.update(edited.listing.id, body));
    if (!ok || !mounted) return;
    final kept = {for (final p in _photos) p.path};
    _deleteFiles({..._uploaded, for (final p in edited?.photos ?? const <ListingPhoto>[]) p.path}.difference(kept));
    final listing = saved!.listing;
    ref
      ..invalidate(myListingsProvider)
      ..invalidate(listingDetailProvider);
    showToast(
      context,
      listing.status == ListingStatus.pending
          ? 'İlanın kaydedildi ve incelemeye alındı. Onaylanınca haber vereceğiz.'
          : edited == null
              ? 'İlanın yayında. İlan No: ${listing.publicNo}'
              : 'İlanın güncellendi.',
    );
    context.go(listing.routePath);
  }

  // ── Görünüm ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Hesaptaki konum sayfadan sonra gelebilir; seçim yapılmadıysa o kullanılır.
    ref.listen(placeProvider, (_, place) {
      if (_place == null && place != null) setState(() => _place = place);
    });
    final body = switch (_step) { 0 => _info(context), 1 => _photoStep(context), _ => _confirm(context) };
    final nav = Row(
      children: [
        if (_step > 0) OutlinedButton.icon(onPressed: () => setState(() => _step--), icon: const Icon(AppIcons.arrowLeft, size: 17), label: const Text('Geri')),
        const Spacer(),
        if (_step < 2)
          FilledButton(
            onPressed: () {
              final wrong = _step == 0 ? _form.currentState!.validateGranularly() : const <FormFieldState<Object?>>{};
              if (wrong.isNotEmpty) {
                // Düğme formun altında; ilk yanlış alan ekranın dışında kalabilir.
                Scrollable.ensureVisible(wrong.first.context, alignment: 0.3, duration: ThMotion.slow, curve: ThMotion.standard);
                showToast(context, 'Kırmızı işaretli alanları düzelt.', icon: AppIcons.warning);
              } else {
                setState(() => _step++);
              }
            },
            style: FilledButton.styleFrom(minimumSize: const Size(170, 52)),
            child: const Text('Devam Et'),
          )
        else
          ActionButton(
            label: _uploading ? 'Fotoğraflar yükleniyor' : _place == null ? 'Önce Konum Seç' : (widget.edited == null ? 'İlanı Yayınla' : 'Değişiklikleri Kaydet'),
            style: FilledButton.styleFrom(minimumSize: const Size(170, 52)),
            onPressed: _uploading || _place == null ? null : _publish,
          ),
      ],
    );
    final form = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [body, const SizedBox(height: 20), nav]);
    final preview = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Canlı önizleme', style: context.tt.label.copyWith(color: context.c.textMuted)),
        const SizedBox(height: 10),
        IgnorePointer(child: ListingCard(_draft)),
        const SizedBox(height: 16),
        const Callout(title: 'İpucu', text: 'Net, gündüz çekilmiş 4-6 fotoğraf ve doğru bilgiler ilanını öne çıkarır.', icon: AppIcons.sparkle, tone: Tone.gold),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepBar(labels: const ['İlan Bilgileri', 'Fotoğraflar', 'Onay'], current: _step),
        const SizedBox(height: 24),
        if (context.isDesktop) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: form), const SizedBox(width: 26), SizedBox(width: 300, child: preview)]) else form,
      ],
    );
  }

  Widget _info(BuildContext context) {
    final fields = _spec.fields.where(_visible).toList();
    final inputs = fields.where((f) => f.input != FieldInput.flag && f.input != FieldInput.many);
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.edited == null) ...[
            Panel(
              title: 'İlan tipi',
              icon: AppIcons.all,
              child: ResponsiveGrid(
                minItemWidth: 130,
                maxColumns: 4,
                gap: 12,
                children: [
                  for (final MapEntry(key: kind, value: spec) in listingForms.entries)
                    CategoryTile(icon: spec.icon, label: spec.label, selected: kind == _kind, onTap: () => setState(() => _kind = kind)),
                ],
              ),
            ),
            const SizedBox(height: 18),
          ],
          Panel(
            title: 'Bilgiler',
            icon: AppIcons.edit,
            // Tür değişince eski uyarılar ve açılır listeler sıfırlansın.
            child: Column(
              key: ValueKey(_kind),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _labeled(
                  'İlan başlığı',
                  TextFormField(
                    controller: _title,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(hintText: _spec.title),
                    validator: (v) => Validators.first([Validators.required(v, field: 'Başlık'), Validators.minLength(v, 5, field: 'Başlık'), Validators.maxLength(v, 120, field: 'Başlık')]),
                  ),
                ),
                const SizedBox(height: 16),
                ResponsiveGrid(minItemWidth: 260, maxColumns: 2, children: [
                  for (final f in inputs) _labeled(f.required ? f.label : '${f.label} (isteğe bağlı)', _input(f)),
                  if (_spec.price != null) _labeled(_spec.price!, _priceInput(context)),
                ]),
                for (final f in fields)
                  if (f.input == FieldInput.many) ...[const SizedBox(height: 16), _labeled(f.label, _choices(f))],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final f in fields)
                      if (f.input == FieldInput.flag) _flag(f.label, _values[f.key] == true, (on) => _values[f.key] = on),
                    if (_spec.price != null) _flag('Pazarlık payı var', _negotiable, (on) => _negotiable = on),
                    _flag('Acil', _urgent, (on) => _urgent = on),
                  ],
                ),
                for (final f in fields)
                  if (f.input == FieldInput.flag && f.hint != null && _values[f.key] == true) ...[
                    const SizedBox(height: 10),
                    Text(f.hint!, style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
                  ],
                const SizedBox(height: 16),
                _labeled(
                  'Açıklama',
                  TextFormField(
                    controller: _desc,
                    minLines: 4,
                    maxLines: 12,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(hintText: _spec.description),
                    validator: (v) => Validators.maxLength(v, 5000, field: 'Açıklama'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _labeled(String label, Widget child) => LabeledField(label, child: child);

  Widget _flag(String label, bool on, ValueChanged<bool> onChanged) => ChoicePill(label: label, icon: on ? AppIcons.check : null, selected: on, onTap: () => setState(() => onChanged(!on)));

  Widget _priceInput(BuildContext context) {
    final units = _units;
    final amount = Expanded(
      child: TextFormField(
        controller: _price,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(hintText: '85.000', helperText: 'Boş bırakırsan "Fiyat sorunuz" yazar', helperMaxLines: 3, suffixText: _kind == ListingKind.feed && _priceUnit.suffix != null ? 'TL / ${_priceUnit.suffix}' : 'TL'),
        validator: (v) => v!.trim().isEmpty ? null : numberError(v) ?? (Fmt.parse(v)! > 999999999 ? 'Fiyat çok yüksek' : null),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        amount,
        if (_kind != ListingKind.feed && units.length > 1) ...[
          const SizedBox(width: 10),
          SizedBox(
            width: 128,
            child: DropdownButtonFormField<PriceUnit>(
              initialValue: _priceUnit,
              isExpanded: true,
              items: [for (final u in units) DropdownMenuItem(value: u, child: Text(u == PriceUnit.total ? 'Toplam' : '/ ${u.suffix}'))],
              onChanged: (u) => setState(() => _unit = u),
            ),
          ),
        ],
      ],
    );
  }

  Widget _choices(ListingField f) {
    final picked = _values[f.key] as Set<String>? ?? const {};
    return FormField<void>(
      validator: (_) => f.required && (_values[f.key] as Set<String>? ?? const {}).isEmpty ? 'En az bir seçim yap' : null,
      builder: (state) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final MapEntry(key: value, value: label) in f.options.entries)
                ChoicePill(label: label, selected: picked.contains(value), onTap: () => setState(() => _values[f.key] = picked.contains(value) ? picked.difference({value}) : {...picked, value})),
            ],
          ),
          if (state.hasError) Padding(padding: const EdgeInsets.only(top: 6), child: Text(state.errorText!, style: context.tt.caption.copyWith(color: context.c.danger))),
        ],
      ),
    );
  }

  Widget _input(ListingField f) {
    String? check(String? v) {
      final text = (v ?? '').trim();
      if (text.isEmpty) return f.required ? 'Bu alanı doldur' : null;
      if (f.key == 'ear_tag_no') return Validators.earTag(text);
      if (f.input == FieldInput.text || f.input == FieldInput.suggest) return Validators.maxLength(text, f.max.toInt(), field: f.label);
      final n = Fmt.parse(text);
      if (n == null) return 'Rakamla yaz';
      final limit = f.input == FieldInput.age && !_ageInMonths ? f.max ~/ 12 : f.max;
      if (n < f.min) return 'En az ${_numberText(f, f.min)} olabilir';
      if (n > limit) return 'En çok ${_numberText(f, limit)} olabilir';
      if (f.key == 'salary_max' && n < (Fmt.parse(_text['salary_min']?.text) ?? 0)) return 'En az ücretten küçük olamaz';
      return null;
    }

    final unit = _kind == ListingKind.feed && (f.key == 'stock_quantity' || f.key == 'min_order_quantity') ? ListingLabels.feedUnit[_values['unit'] ?? 'ton'] : f.suffix;
    final decoration = InputDecoration(hintText: f.hint, suffixText: unit);
    Widget number() => TextFormField(
          controller: _controller(f),
          keyboardType: TextInputType.numberWithOptions(decimal: f.decimal),
          onChanged: (_) => setState(() {}),
          decoration: decoration,
          validator: check,
        );
    return switch (f.input) {
      FieldInput.text => TextFormField(controller: _controller(f), onChanged: (_) => setState(() {}), decoration: decoration, validator: check),
      FieldInput.number => number(),
      FieldInput.age => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: number()),
            const SizedBox(width: 10),
            SizedBox(width: 128, child: PillTabs(labels: const ['Yıl', 'Ay'], index: _ageInMonths ? 1 : 0, expand: true, onChanged: (i) => setState(() => _ageInMonths = i == 1))),
          ],
        ),
      FieldInput.suggest => SuggestField(controller: _controller(f), options: _suggestions(f), decoration: decoration, validator: check, onChanged: () => setState(() {})),
      FieldInput.choice when f.options.length <= 3 => PillTabs(
          labels: f.options.values.toList(),
          index: f.options.keys.toList().indexOf('${_values[f.key] ?? f.initial}'),
          expand: true,
          onChanged: (i) => setState(() => _values[f.key] = f.options.keys.elementAt(i)),
        ),
      FieldInput.choice => DropdownButtonFormField<String>(
          initialValue: (_values[f.key] ?? f.initial) as String?,
          isExpanded: true,
          hint: const Text('Seç'),
          items: [for (final o in f.options.entries) DropdownMenuItem(value: o.key, child: Text(o.value))],
          onChanged: (v) => setState(() {
            _values[f.key] = v;
            if (f.key == 'unit') _unit = null; // yemde fiyat birimi yeni satış birimine uyar
          }),
          validator: (v) => f.required && v == null ? 'Seçim yap' : null,
        ),
      FieldInput.date => _DateInput(value: DateTime.tryParse('${_values[f.key]}'), onChanged: (d) => setState(() => _values[f.key] = d?.toIso8601String().substring(0, 10))),
      FieldInput.province => _ProvinceInput(id: _values[f.key] as int?, hint: f.hint!, title: f.label, onChanged: (id) => setState(() => _values[f.key] = id)),
      FieldInput.flag || FieldInput.many => const SizedBox.shrink(),
    };
  }

  List<String> _suggestions(ListingField f) => f.key == 'brand'
      ? ref.watch(machineryBrandsProvider).value ?? const []
      : [
          for (final b in ref.watch(breedsProvider).value ?? const <Breed>[])
            if (b.species == (_values['species'] ?? 'cattle')) b.name,
        ];

  Widget _photoStep(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final full = _photos.length >= _maxPhotos;
    return Panel(
      title: 'Fotoğraf Ekle',
      icon: AppIcons.camera,
      trailing: Text('${_photos.length}/$_maxPhotos', style: tt.label.copyWith(color: c.textMuted)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropTarget(
            enable: !context.isMobile && !_preparing,
            onDragEntered: (_) => setState(() => _dropping = true),
            onDragExited: (_) => setState(() => _dropping = false),
            onDragDone: (drop) => _addPhotos(drop.files),
            child: MouseRegion(
              // Dosya değil de yazı bırakılırsa bitiş haberi gelmez; fare kıpırdayınca vurgu kalkar.
              onHover: _dropping ? (_) => setState(() => _dropping = false) : null,
              child: HoverCard(
                onTap: full || _preparing ? null : _pickPhotos,
                lift: 0,
                color: _dropping ? Color.alphaBlend(c.brandText.withValues(alpha: 0.2), c.surface) : c.brandSoft,
                borderColor: _dropping ? c.brandText : c.brandSoftBorder,
                padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),
                child: Column(
                  children: [
                    Icon(AppIcons.upload, size: 46, color: c.brandText),
                    const SizedBox(height: 12),
                    Text(
                      _dropping
                          ? 'Fotoğrafları buraya bırak'
                          : context.isMobile
                              ? 'Telefonundan fotoğraf seç'
                              : 'Bilgisayarından fotoğraf seç${context.isDesktop ? ' ya da buraya sürükle' : ''}',
                      textAlign: TextAlign.center,
                      style: tt.title.copyWith(color: c.textStrong),
                    ),
                    const SizedBox(height: 4),
                    Text(_preparing ? 'Fotoğraflar hazırlanıyor...' : full ? 'Fotoğraf sınırına ulaştın.' : 'JPG veya PNG, en fazla $_maxPhotos adet, her biri 10 MB', textAlign: TextAlign.center, style: tt.bodySm.copyWith(color: c.textSecondary)),
                  ],
                ),
              ),
            ),
          ),
          if (_photos.isNotEmpty) ...[
            const SizedBox(height: 18),
            ResponsiveGrid(minItemWidth: 150, maxColumns: 4, gap: 12, children: [for (final (i, p) in _photos.indexed) _photoTile(context, i, p)]),
          ],
        ],
      ),
    );
  }

  Widget _photoTile(BuildContext context, int i, _Photo p) {
    Widget button(IconData icon, String tip, VoidCallback onPressed) => IconButton(
          tooltip: tip,
          onPressed: onPressed,
          style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white, minimumSize: const Size(32, 32)),
          icon: Icon(icon, size: 15, color: Colors.white),
        );
    return AspectRatio(
      key: ObjectKey(p),
      aspectRatio: 4 / 3,
      child: ClipRRect(
        borderRadius: ThRadius.brSm,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (p.preview != null) Image.memory(p.preview!, fit: BoxFit.cover, gaplessPlayback: true) else StoredImage(p.path!, small: true),
            if (p.record == null) const ColoredBox(color: Color(0x73000000), child: Center(child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white)))),
            if (i == 0) const Positioned(left: 8, top: 8, child: AppBadge('Kapak', solid: true)) else Positioned(left: 4, top: 4, child: button(AppIcons.starLine, 'Kapak yap', () => setState(() => _photos.insert(0, _photos.removeAt(i))))),
            Positioned(right: 4, top: 4, child: button(AppIcons.close, 'Kaldır', () => setState(() => _photos.removeAt(i)))),
          ],
        ),
      ),
    );
  }

  Widget _confirm(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final draft = _draft;
    final point = _marker ?? (_moved ? null : _old?.point) ?? _place?.effectivePoint;
    Widget row(String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 130, child: Text(a, style: tt.body.copyWith(color: c.textMuted))), Expanded(child: Text(b, style: tt.label.copyWith(color: c.text)))]),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          title: 'Konum Seç',
          icon: AppIcons.pin,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PlaceField(
                value: _place,
                onChanged: (p) => setState(() {
                  _place = p;
                  _marker = null;
                }),
              ),
              const SizedBox(height: 12),
              if (point == null)
                Text('İlanın hangi il ve ilçede görüneceğini seç.', style: tt.body.copyWith(color: c.textSecondary))
              else ...[
                PointMap(
                  key: ValueKey(_place!.label),
                  lat: point.lat,
                  lng: point.lng,
                  height: 300,
                  interactive: true,
                  onTap: (lat, lng) {
                    final tapped = GeoPoint(lat, lng);
                    if (!tapped.isInTurkey) return showToast(context, 'İşareti Türkiye içinde bir yere koy.', icon: AppIcons.warning);
                    setState(() => _marker = tapped);
                  },
                ),
                const SizedBox(height: 10),
                Text('İşareti taşımak için haritaya dokun. Tam adresin ilanda gösterilmez.', style: tt.caption.copyWith(color: c.textMuted)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Panel(title: 'İletişim', icon: AppIcons.phone, child: _PhoneSwitch()),
        const SizedBox(height: 18),
        Panel(
          title: 'İlan özeti',
          icon: AppIcons.clipboard,
          child: Column(
            children: [
              row('İlan tipi', _spec.label),
              row('Başlık', draft.title),
              row(_spec.price ?? 'Ücret', draft.priceLabel),
              for (final e in draft.specs.attributes.entries) row(e.key, e.value),
              row('Fotoğraf', _photos.isEmpty ? 'Yok (fotoğraflı ilanlar çok daha fazla ilgi görür)' : '${_photos.length} adet'),
              if (_desc.text.trim().isNotEmpty) row('Açıklama', _desc.text.trim()),
            ],
          ),
        ),
      ],
    );
  }
}

/// Yazarken öneri gösteren metin alanı; listede olmayan değer de yazılabilir.
class SuggestField extends StatefulWidget {
  const SuggestField({super.key, required this.controller, required this.options, required this.decoration, required this.onChanged, this.validator, this.formatters});

  final TextEditingController controller;
  final List<String> options;
  final InputDecoration decoration;
  final FormFieldValidator<String>? validator;
  final List<TextInputFormatter>? formatters;
  final VoidCallback onChanged;

  @override
  State<SuggestField> createState() => _SuggestFieldState();
}

class _SuggestFieldState extends State<SuggestField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => Autocomplete<String>(
          textEditingController: widget.controller,
          focusNode: _focus,
          optionsBuilder: (value) {
            final q = value.text.trNormalized;
            return widget.options.where((o) => o.trNormalized.contains(q));
          },
          onSelected: (_) => widget.onChanged(),
          fieldViewBuilder: (context, controller, focus, _) => TextFormField(controller: controller, focusNode: focus, onChanged: (_) => widget.onChanged(), decoration: widget.decoration, inputFormatters: widget.formatters, validator: widget.validator),
          optionsViewBuilder: (context, pick, options) => Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 8,
              color: context.c.surfaceRaised,
              borderRadius: ThRadius.brSm,
              child: SizedBox(
                width: constraints.maxWidth,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    shrinkWrap: true,
                    children: [
                      for (final o in options)
                        InkWell(onTap: () => pick(o), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), child: Text(o, style: context.tt.body))),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Takvimden gün seçimi; yeniden dokununca değiştirilir, çarpı ile kalkar.
class _DateInput extends StatelessWidget {
  const _DateInput({required this.value, required this.onChanged});

  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: ThRadius.brSm,
        onTap: () async {
          final now = DateTime.now();
          final first = value != null && value!.isBefore(now) ? value! : now;
          final picked = await showDatePicker(context: context, initialDate: value ?? now, firstDate: first, lastDate: now.add(const Duration(days: 730)));
          if (picked != null) onChanged(picked);
        },
        child: InputDecorator(
          isEmpty: value == null,
          decoration: InputDecoration(
            hintText: 'Tarih seç',
            prefixIcon: Icon(AppIcons.calendar, size: 19, color: context.c.textMuted),
            suffixIcon: value == null ? null : IconButton(tooltip: 'Kaldır', onPressed: () => onChanged(null), icon: Icon(AppIcons.close, size: 16, color: context.c.textMuted)),
          ),
          child: value == null ? null : Text(Fmt.dateLong(value!), style: context.tt.body),
        ),
      );
}

/// İsteğe bağlı il seçimi.
class _ProvinceInput extends StatelessWidget {
  const _ProvinceInput({required this.id, required this.hint, required this.title, required this.onChanged});

  final int? id;
  final String hint;
  final String title;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final province = TurkeyProvinces.byId(id);
    return Row(
      children: [
        Expanded(child: PlaceField(value: province == null ? null : PlaceRef.of(province), districts: false, title: title, hint: hint, onChanged: (p) => onChanged(p.provinceId))),
        if (province != null) IconButton(tooltip: 'Kaldır', onPressed: () => onChanged(null), icon: Icon(AppIcons.close, size: 18, color: context.c.textMuted)),
      ],
    );
  }
}

/// Telefonun ilanlarda görünmesi izni; hesaptaki ayarın aynısıdır.
class _PhoneSwitch extends ConsumerWidget {
  const _PhoneSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider).value?.account;
    if (account?.phone == null) {
      return Text('Alıcılar sana mesajla ulaşır. Aranmak da istiyorsan telefonunu profil ayarlarından ekleyebilirsin.', style: context.tt.body.copyWith(color: context.c.textSecondary));
    }
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: account!.showPhoneOnListings,
      onChanged: (on) => runAction(context, () => ref.read(accountProvider.notifier).apply((repo) => repo.setShowPhone(on: on))),
      title: Text('Telefon numaram ilanlarımda görünsün', style: context.tt.body),
      subtitle: Text('${account.phonePretty}  •  Yalnızca giriş yapmış üyeler görebilir.', style: context.tt.caption.copyWith(color: context.c.textMuted)),
    );
  }
}

/// Yatay adım göstergesi.
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.labels, required this.current});

  final List<String> labels;
  final int current;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0)
              Expanded(
                child: AnimatedContainer(duration: ThMotion.slow, height: 2.5, margin: const EdgeInsets.symmetric(horizontal: 10), decoration: BoxDecoration(color: i <= current ? c.brandText : c.border, borderRadius: ThRadius.brPill)),
              ),
            AnimatedContainer(
              duration: ThMotion.base,
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: i <= current ? c.brand : c.fill, shape: BoxShape.circle, border: Border.all(color: i <= current ? c.brand : c.border)),
              child: i < current ? Icon(AppIcons.check, size: 16, color: c.onBrand) : Text('${i + 1}', style: tt.label.copyWith(color: i <= current ? c.onBrand : c.textMuted)),
            ),
            if (!context.isMobile || i == current) ...[
              const SizedBox(width: 10),
              Text(labels[i], style: tt.label.copyWith(color: i <= current ? c.textStrong : c.textMuted)),
            ],
          ],
        ],
      ),
    );
  }
}
