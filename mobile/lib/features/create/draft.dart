import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:uuid/uuid.dart';

import '../../app/app_state.dart';
import '../../app/listing_form.dart';
import '../../kit/kit.dart';

/// İlan formuna girilenler ve bunların sunucuya gidecek hâli.
///
/// Seçimler değişince dinleyenlere haber verir; yazılanlar metin denetleyicilerinde durur.
class ListingDraft extends ChangeNotifier {
  /// [unfinished]: telefona yazılmış yarım form; bkz. [toJson].
  ListingDraft(
    this._kind, {
    this.edited,
    HerdAnimal? animal,
    PlaceRef? place,
    Map<String, String> initial = const {},
    JsonMap? unfinished,
  }) : _place = edited?.listing.place ?? place,
       _animalId = animal?.id,
       _clientId = unfinished?['client_id'] as String? ?? const Uuid().v4() {
    for (final f in spec.fields) {
      if (f.options.containsKey(initial[f.key])) _values[f.key] = initial[f.key];
    }
    if (_old case final old?) _fill(old.specs);
    if (animal != null) {
      final suggestion = herdListing(animal, DateTime.now());
      title.text = suggestion.title;
      _fill(suggestion.specs);
    }
    _opened = _entered;
    if (unfinished != null) _restore(unfinished);
  }

  /// Düzenlenen ilan; yeni ilanda null.
  final ListingDetail? edited;

  /// Satışa çıkarılan sürü hayvanı: form onunla dolar, ilan ona bağlanır.
  String? _animalId;

  /// Aynı ilan yeniden denemede ikinci kez açılmasın diye sunucuya gider.
  final String _clientId;

  late final title = TextEditingController(text: _old?.title);
  late final price = TextEditingController(text: (_old?.price ?? 0) > 0 ? priceText(_old!.price!) : '');
  late final about = TextEditingController(text: edited?.description);

  /// Metin ve sayı alanları; diğerleri [_values] içindedir. Tür değişince ortak alanlar (marka, model) korunur.
  final _texts = <String, TextEditingController>{};
  final _values = <String, Object?>{};

  ListingKind _kind;
  late PriceUnit? _unit = _old?.priceUnit;
  late bool _negotiable = _old?.negotiable ?? false;
  late bool _urgent = _old?.isUrgent ?? false;
  bool _ageInMonths = false;
  PlaceRef? _place;
  GeoPoint? _marker;
  late final String _opened;

  Listing? get _old => edited?.listing;
  ListingForm get spec => listingForms[_kind]!;

  @override
  void dispose() {
    for (final c in [title, price, about, ..._texts.values]) {
      c.dispose();
    }
    super.dispose();
  }

  void _set(VoidCallback change) {
    change();
    notifyListeners();
  }

  // ───────────────────────────────────────────────────────────── Girilenler
  ListingKind get kind => _kind;
  set kind(ListingKind value) => _set(() => _kind = value);

  bool get negotiable => _negotiable;
  set negotiable(bool value) => _set(() => _negotiable = value);

  bool get urgent => _urgent;
  set urgent(bool value) => _set(() => _urgent = value);

  bool get ageInMonths => _ageInMonths;
  set ageInMonths(bool value) => _set(() => _ageInMonths = value);

  PlaceRef? get place => _place;
  set place(PlaceRef? value) => _set(() {
    _place = value;
    _marker = null;
  });

  /// Haritada elle konan işaret.
  set marker(GeoPoint value) => _set(() => _marker = value);

  /// Düzenlenen ilanın ili ya da ilçesi değişti mi?
  bool get _moved =>
      _old != null && (_place?.provinceId != _old!.place?.provinceId || _place?.districtId != _old!.place?.districtId);

  /// Haritada gösterilecek yer.
  GeoPoint? get point => _marker ?? (_moved ? null : _old?.point) ?? _place?.effectivePoint;

  TextEditingController text(ListingField f) => _texts.putIfAbsent(f.key, TextEditingController.new);
  String? choice(ListingField f) => (_values[f.key] ?? f.initial) as String?;
  Set<String> picked(ListingField f) => _values[f.key] as Set<String>? ?? const {};
  bool isOn(ListingField f) => _values[f.key] == true;
  int? provinceId(ListingField f) => _values[f.key] as int?;
  DateTime? date(ListingField f) => DateTime.tryParse('${_values[f.key]}');

  void put(ListingField f, Object? value) => _set(() {
    _values[f.key] = value;
    // Yemde fiyat birimi yeni satış birimine uyar.
    if (f.key == 'unit') _unit = null;
  });

  /// Listeden seçilen metin (ırk, marka).
  void write(ListingField f, String value) => _set(() => text(f).text = value);

  /// Irk önerileri seçilen hayvan türüne göre gelir.
  String get species => _values['species'] as String? ?? 'cattle';

  /// İş arayanın ilanı da çoban ilanıdır; örnekleri iş vereninkinden farklıdır.
  bool get _seeksJob => _kind == ListingKind.job && _values['side'] == 'seeker';
  String get titleHint => _seeksJob ? 'Deneyimli Çoban İş Arıyor' : spec.title;
  String get aboutHint => _seeksJob ? '10 yıldır sürü bakıyorum. Yatılı çalışabilirim.' : spec.description;

  /// Düzenlenen ilanın ya da sürüdeki hayvanın bilgilerini türe özel alanlara yerleştirir.
  void _fill(ListingSpecs specs) {
    for (final f in spec.fields) {
      final n = specs.number(f.key);
      switch (f.input) {
        case FieldInput.text || FieldInput.suggest:
          text(f).text = specs.text(f.key) ?? '';
        case FieldInput.number:
          text(f).text = n == null ? '' : _numberText(f, n);
        case FieldInput.age:
          final months = n?.toInt();
          _ageInMonths = months != null && months % 12 != 0;
          text(f).text = months == null ? '' : '${_ageInMonths ? months : months ~/ 12}';
        case FieldInput.choice || FieldInput.date:
          _values[f.key] = specs.text(f.key);
        case FieldInput.many:
          _values[f.key] = specs.list(f.key).where(f.options.containsKey).toSet();
        case FieldInput.flag:
          _values[f.key] = specs.flag(f.key);
        case FieldInput.province:
          _values[f.key] = n?.toInt();
      }
    }
  }

  /// Uygulama kapanırsa geri getirilmek üzere telefona yazılan hâli.
  JsonMap toJson() => {
    'kind': _kind.dbValue,
    'client_id': _clientId,
    'animal_id': _animalId,
    'title': title.text,
    'price': price.text,
    'about': about.text,
    'unit': _unit?.dbValue,
    'negotiable': _negotiable,
    'urgent': _urgent,
    'age_in_months': _ageInMonths,
    'place': _place == null ? null : placeToText(_place!),
    'marker': _marker == null ? null : [_marker!.lat, _marker!.lng],
    'texts': {for (final f in spec.fields) f.key: ?_texts[f.key]?.text},
    'values': {
      for (final f in spec.fields)
        f.key: switch (_values[f.key]) {
          final Set<String> many => many.toList(),
          final value => value,
        },
    },
  };

  void _restore(JsonMap saved) {
    title.text = '${saved['title']}';
    price.text = '${saved['price']}';
    about.text = '${saved['about']}';
    final unit = saved['unit'] as String?;
    _unit = unit == null ? null : PriceUnit.fromDb(unit);
    _negotiable = saved['negotiable'] == true;
    _urgent = saved['urgent'] == true;
    _ageInMonths = saved['age_in_months'] == true;
    _animalId = saved['animal_id'] as String?;
    _place = placeFromText(saved['place'] as String?) ?? _place;
    if (saved['marker'] case [final num lat, final num lng]) _marker = GeoPoint(lat.toDouble(), lng.toDouble());
    final texts = saved['texts'] as JsonMap;
    final values = saved['values'] as JsonMap;
    for (final f in spec.fields) {
      if (texts[f.key] case final String written) text(f).text = written;
      final value = values[f.key];
      _values[f.key] = value is List ? {...value.whereType<String>()} : value;
    }
  }

  /// Girilenlerin özeti; açılıştakinden farklıysa çıkmadan önce sorulur.
  String get _entered => [
    title.text,
    price.text,
    about.text,
    ?_unit?.dbValue,
    if (_negotiable) 'pazarlık',
    if (_urgent) 'acil',
    for (final MapEntry(:key, :value) in _texts.entries)
      if (value.text.isNotEmpty) '$key:${value.text}',
    for (final MapEntry(:key, :value) in _values.entries)
      if (value != null && value != false && !(value is Set && value.isEmpty)) '$key:$value',
  ].join('\n');

  bool get isChanged => _entered != _opened;

  // ───────────────────────────────────────────────────────────── Değerler
  bool shows(ListingField f) =>
      // Tablodan yüklenen yemde satış birimi "ton", fiyat birimi "çuval" olabilir: ağırlık yine gerekir.
      (f.key == 'package_weight_kg' && const {PriceUnit.perBag, PriceUnit.perBale}.contains(priceUnit)) ||
      f.when.entries.every((c) => c.value.contains(_value(spec.fields.firstWhere((o) => o.key == c.key))));

  /// Alanın sunucuya gidecek değeri; boşsa null.
  Object? _value(ListingField f) {
    final written = text(f).text.trim();
    return switch (f.input) {
      FieldInput.text || FieldInput.suggest => written.isEmpty ? null : written,
      FieldInput.number => f.decimal ? Fmt.parse(written) : Fmt.parse(written)?.round(),
      FieldInput.age => switch (Fmt.parse(written)) {
        final n? => (n * (_ageInMonths ? 1 : 12)).round(),
        null => null,
      },
      FieldInput.many => picked(f).toList(),
      FieldInput.flag => isOn(f),
      FieldInput.choice => choice(f),
      FieldInput.date || FieldInput.province => _values[f.key],
    };
  }

  /// Sayının formdaki yazımı; yıllarda binlik ayırıcı olmaz (2019).
  String _numberText(ListingField f, num n) =>
      f.key.endsWith('_year') ? '${n.round()}' : Fmt.number(n, decimals: f.decimal ? 2 : 0);

  /// Alanın yanında duran birim.
  String? unitOf(ListingField f) =>
      _kind == ListingKind.feed && const {'stock_quantity', 'min_order_quantity'}.contains(f.key)
      ? ListingLabels.feedUnit[_values['unit'] ?? 'ton']
      : f.suffix;

  /// Yazılan değerin uyarısı; sorun yoksa null.
  String? check(ListingField f, String? value) {
    final written = (value ?? '').trim();
    if (written.isEmpty) return f.required ? 'Bu alanı doldur' : null;
    if (f.key == 'ear_tag_no') return Validators.earTag(written);
    if (f.input == FieldInput.text || f.input == FieldInput.suggest) {
      return Validators.maxLength(written, f.max.toInt(), field: f.label);
    }
    final n = Fmt.parse(written);
    if (n == null) return 'Rakamla yaz';
    final limit = f.input == FieldInput.age && !_ageInMonths ? f.max ~/ 12 : f.max;
    if (n < f.min) return 'En az ${_numberText(f, f.min)} olabilir';
    if (n > limit) return 'En çok ${_numberText(f, limit)} olabilir';
    if (f.key == 'salary_max' && n < (Fmt.parse(_texts['salary_min']?.text) ?? 0)) {
      return 'En az ücretten küçük olamaz';
    }
    return null;
  }

  // ───────────────────────────────────────────────────────────── Fiyat
  /// Seçilebilen fiyat birimleri. Tablodan yüklenen ilanın birimi türün listesinde olmayabilir;
  /// düzenlerken o da seçenektir ki fiyat kendiliğinden değişmesin.
  List<PriceUnit> get units => {...PriceUnit.forKind(_kind), ?_old?.priceUnit}.toList();

  /// Yemde fiyat birimi satış birimidir; diğer türlerde listeden seçilir. Tablodan yüklenen yemde
  /// ikisi farklı olabilir (çuvalla satılır, fiyatı ton başına): satış birimi yeniden seçilene kadar
  /// ilandaki fiyat birimi korunur.
  PriceUnit get priceUnit {
    if (_kind == ListingKind.feed) {
      return (_old == null ? null : _unit) ?? PriceUnit.fromDb('per_${_values['unit'] ?? 'ton'}');
    }
    return units.contains(_unit) ? _unit! : units.first;
  }

  set priceUnit(PriceUnit value) => _set(() => _unit = value);

  double? get _amount => spec.price == null ? null : Fmt.parse(price.text)?.toDouble();

  // ───────────────────────────────────────────────────────────── Sunucuya gidenler
  Map<String, Object?> get _details => {
    for (final f in spec.fields) f.key: shows(f) ? _value(f) : null,
    if (_kind == ListingKind.rental)
      'rental_period': switch (priceUnit) {
        PriceUnit.perWeek => 'weekly',
        PriceUnit.perMonth => 'monthly',
        PriceUnit.perSeason => 'seasonal',
        _ => 'daily',
      },
    // Düzenlemede hiç gönderilmez: sunucu gelmeyen alanda eski bağı korur.
    if (_kind == ListingKind.animal) 'herd_animal_id': ?_animalId,
  };

  /// `create_listing` / `update_listing` gövdesi; [place] seçilmiş olmalıdır.
  JsonMap body(List<JsonMap> photos) {
    final place = _place!;
    // Haritada görünen yer gider: işaret, yoksa seçilen konumun noktası. Yeri değişmeyen ilanda hiç gönderilmez.
    final point = _marker ?? (edited == null || _moved ? place.point : null);
    return {
      'title': title.text.trim(),
      'description': about.text.trim(),
      'price': _amount,
      'price_unit': priceUnit.dbValue,
      'negotiable': _negotiable && spec.price != null,
      'is_urgent': _urgent,
      'province_id': place.provinceId,
      'district_id': place.districtId,
      // Boş giderse sunucu ilçe merkezini kullanır.
      if (point != null || _moved) ...{'lat': point?.lat, 'lng': point?.lng},
      'details': _details,
      'photos': photos,
      if (edited == null) ...{'kind': _kind.dbValue, 'client_id': _clientId},
    };
  }

  /// Alıcının listede göreceği ilan.
  Listing preview({String? cover, SellerSummary? seller}) => Listing(
    id: _old?.id ?? _clientId,
    slug: _old?.slug ?? '',
    kind: _kind,
    title: title.text.trim(),
    price: _amount,
    priceUnit: priceUnit,
    negotiable: _negotiable,
    place: _place,
    coverPath: cover,
    isUrgent: _urgent,
    createdAt: _old?.publishedAt ?? DateTime.now(),
    seller: seller,
    specs: ListingSpecs(_kind, {
      ..._details,
      for (final end in const ['origin', 'destination'])
        '${end}_province_name': TurkeyProvinces.nameOf(_values['${end}_province_id'] as int?),
    }),
  );
}
