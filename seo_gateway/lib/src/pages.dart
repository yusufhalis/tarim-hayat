import 'package:core_data/core_data.dart' show FileBucket, mapBackendError;
import 'package:core_domain/core_domain.dart';

import 'content.dart';
import 'html.dart';
import 'schema.dart';
import 'seo_page.dart';
import 'site_map.dart';

/// Pazar sayfasında listelenen ilan sayısı; geri kalanlara il sayfaları ve site haritası götürür.
const _marketSize = 48;

const _brandImage = (url: '/icons/Icon-512.png', width: 512, height: 512, alt: 'TarımHayat');

/// Adresin sayfasını hazırlar: sabit metin ile sunucudaki güncel içerik.
///
/// Sunucu yanıt vermezse sabit sayfalar listesiz, ilan / üye / kurs sayfaları sitenin
/// genel başlığıyla (503 durumuyla) sunulur; hiçbir zaman uydurma içerik yazılmaz.
class PageBuilder {
  /// [content] yoksa sayfalar yalnızca sabit metinlerle kurulur.
  PageBuilder({required this.siteUrl, this.content, required this.onFailure});

  /// Sitenin adresi.
  final String siteUrl;

  /// Sunucudaki içerik.
  final SiteContent? content;

  /// Sunucu hatasını bildirir (günlük).
  final void Function(AppFailure failure) onFailure;

  /// [address] sayfası.
  Future<SeoPage> build(PageAddress address) => switch (address) {
        PageAddress(:final listing?) => _listing(listing),
        PageAddress(:final member?) => _member(member),
        PageAddress(:final course?) => _course(course),
        PageAddress(:final section, :final province) => _section(section!, province),
      };

  /// Uygulamanın tanımadığı adres.
  SeoPage notFound([String title = 'Sayfa bulunamadı', String text = 'Aradığın sayfa kaldırılmış ya da adres hatalı olabilir.']) => SeoPage(
        title: _title(title),
        description: text,
        index: false,
        status: 404,
        body: [el('h1', [title]), el('p', [text]), _siteLinks()],
      );

  /// Sitenin genel başlığı; sayfanın kendi içeriği okunamadığında kullanılır.
  SeoPage general({int status = 200}) => SeoPage(
        title: siteTitle,
        description: homeSection.description,
        image: homeSection.image,
        index: false,
        status: status,
        isComplete: status == 200,
        body: [el('h1', [siteTitle]), el('p', [homeSection.description]), _siteLinks()],
      );

  // ── Sabit sayfalar ──────────────────────────────────────────────────

  Future<SeoPage> _section(SiteSection s, Province? province) async {
    final load = _Loader(this);
    final c = content;
    var title = s.title;
    var description = s.description;
    String? canonical = s.path;
    final main = <Html>[];
    final graph = <Node>[];

    if (c != null && !s.isPrivate) {
      if (s.kinds.isNotEmpty) {
        final (found, facets) = await (
          load(() => c.listings.search(ListingQuery(kinds: s.kinds, filters: {'province_id': ?province?.id}, pageSize: _marketSize))),
          load(() async => s.hasProvinces ? (await c.listings.facets(s.kinds.first))['province'] : null),
        ).wait;
        // İlde kaç ilan olduğu öğrenilemedi: pazarın kopyası mı, ayrı sayfa mı bilinmiyor.
        if (found == null && province != null) canonical = null;
        if (found != null && found.items.isNotEmpty) {
          if (province != null) {
            title = '${province.name} ${s.title}';
            description = '${province.name} ilinde ${found.totalLabel} ilan yayında. ${s.description}';
            if (found.total >= minProvinceListings) canonical = '${s.path}?il=${province.id}';
          }
          main
            ..add(el('p', ['${found.totalLabel} ilan yayında.']))
            ..add(_listingLinks(found.items));
        }
        main.addAll(_provinceLinks(s, facets ?? const {}));
      } else {
        await _addContent(c, load, s.path, main, graph);
      }
    }

    final trail = [('TarımHayat', '/'), if (s != homeSection) (s.title, s.path), if (canonical != null && canonical != s.path) (province!.name, canonical)];
    return SeoPage(
      title: s == homeSection ? siteTitle : _title(title),
      description: shorten(description, 170),
      canonical: canonical,
      index: !s.isPrivate,
      image: s.image,
      isComplete: load.isComplete,
      graph: [if (s == homeSection) ...siteNodes(siteUrl, s.description) else if (!s.isPrivate) breadcrumbNode(siteUrl, trail), ...graph],
      body: [
        if (s != homeSection) _trailLinks(trail),
        el('h1', [title]),
        el('p', [s.description]),
        for (final p in s.points) ...richText(p),
        ...main,
        _siteLinks(),
      ],
    );
  }

  Future<void> _addContent(SiteContent c, _Loader load, String path, List<Html> main, List<Node> graph) async {
    switch (path) {
      case '/':
        final items = await load(() => c.listings.featured(limit: 24)) ?? const [];
        if (items.isNotEmpty) main.addAll([el('h2', ['Yayındaki ilanlardan seçmeler']), _listingLinks(items)]);
        main.addAll([
          el('h2', ['Çiftliğin tüm işleri, tek platformda']),
          el('ul', [
            for (final s in publicSections)
              if (s != homeSection) el('li', [link(s.path, s.title), ': ${s.description}']),
          ]),
        ]);
      case '/egitim-danismanlik':
        final (courses, webinars) = await (load(c.education.courses), load(c.education.webinars)).wait;
        if (courses != null && courses.isNotEmpty) {
          main.addAll([
            el('h2', ['Kurslar']),
            el('ul', [
              for (final course in courses) el('li', [link('$path?kurs=${course.slug}', course.title), ' (${_courseFacts(course)})${course.summary == null ? '' : ': ${course.summary}'}']),
            ]),
          ]);
        }
        if (webinars != null && webinars.isNotEmpty) {
          main.addAll([
            el('h2', ['Yaklaşan webinarlar']),
            el('ul', [for (final w in webinars) el('li', [['${_day(w.startsAt)} ${Fmt.time(_turkeyTime(w.startsAt))}', w.title, ?w.host].join(' • ')])]),
          ]);
        }
      case '/finansman':
        final cards = await load(c.finance.content);
        for (final (heading, items) in [('Hibe ve destekler', cards?.grants), ('Tarım sigortaları', cards?.insurance)]) {
          if (items == null || items.isEmpty) continue;
          main.addAll([
            el('h2', [heading]),
            for (final card in items) ...[
              el('h3', [card.title]),
              if (card.body case final body?) ...richText(body),
              if (card.items.isNotEmpty) el('ul', [for (final item in card.items) el('li', [item])]),
              if (_isWebUrl(card.url)) el('p', [link(card.url!, card.url!)]),
            ],
          ]);
        }
      case '/piyasa-raporlari':
        final market = await load(c.market.overview);
        if (market == null) return;
        if (market.priced.isNotEmpty) {
          main.addAll([
            el('h2', ['Güncel fiyatlar']),
            el('ul', [
              for (final p in market.priced) el('li', ['${p.name}: ${p.priceText} ${p.unit}${[if (p.day case final day?) Fmt.dateLong(day), if (p.source case final source?) 'Kaynak: $source'].map((x) => ' • $x').join()}']),
            ]),
          ]);
        }
        if (market.bulletins.isNotEmpty) {
          main.add(el('h2', ['Piyasa notları']));
          for (final b in market.bulletins) {
            main.addAll([el('h3', [b.title]), el('p', [Fmt.dateLong(b.publishedOn)]), ...richText(b.body)]);
          }
        }
      case '/yardim':
        final faqs = await load(c.support.faqs);
        if (faqs == null || faqs.isEmpty) return;
        graph.add(faqNode(faqs));
        main.add(el('h2', ['Sık sorulan sorular']));
        for (final f in faqs) {
          main.addAll([el('h3', [f.question]), ...richText(f.answer)]);
        }
    }
  }

  // ── İlan, üye, kurs ─────────────────────────────────────────────────

  Future<SeoPage> _listing(String ref) async {
    final missing = notFound('İlan bulunamadı', 'Bu ilan yayından kaldırılmış ya da adres hatalı olabilir.');
    if (ref.isEmpty) return missing;
    final c = content;
    if (c == null) return general();
    final ListingDetail detail;
    try {
      detail = await c.listings.detail(ref).timeout(c.timeout);
    } catch (e) {
      return _failed(e, missing);
    }
    final l = detail.listing;
    // Gelmezse sayfa onsuz da eksiksizdir; eskisiyle değiştirilmez.
    final similar = await _Loader(this)(() => c.listings.similar(l.id, limit: 6), timeout: const Duration(seconds: 1)) ?? const [];

    final section = siteSections.firstWhere((s) => s.kinds.contains(l.kind));
    final photos = [for (final p in detail.photos) c.fileUrl(FileBucket.listingPhotos, p.path)];
    final price = (l.price ?? 0) > 0 || (l.kind == ListingKind.job && l.specs.salaryLabel != null) ? l.priceLabel : null;
    final place = l.place;
    final trail = [
      ('TarımHayat', '/'),
      (section.title, section.path),
      if (place != null && section.hasProvinces && l.status.isLive) (place.provinceName, '${section.path}?il=${place.provinceId}'),
      (l.title, l.routePath),
    ];
    final description = shorten([if (!l.status.isLive) l.status.label, ?price, l.location, ...l.specs.summary, detail.description].where((x) => x.trim().isNotEmpty).join(' • '), 170);
    return SeoPage(
      title: _title([l.title, ?price].join(' – ')),
      description: description,
      canonical: l.routePath,
      index: l.status.isLive,
      image: photos.isEmpty ? _brandImage : (url: photos.first, width: detail.photos.first.width, height: detail.photos.first.height, alt: l.title),
      graph: [
        listingNode(detail, siteUrl: siteUrl, description: shorten(detail.description.trim().isEmpty ? description : detail.description, 5000), photos: photos),
        breadcrumbNode(siteUrl, trail),
      ],
      body: [
        _trailLinks(trail),
        el('h1', [l.title]),
        if (!l.status.isLive || l.status == ListingStatus.reserved) el('p', [el('strong', [l.status.label])]),
        if (price != null) el('p', [el('strong', [price])]),
        el('p', [[l.kind.label, l.location, if (l.publishedAt case final at?) _day(at), 'İlan no: ${l.publicNo}'].join(' • ')]),
        // Uygulama aynı dosyayı CORS ile ister; aynı kipte istenen görsel iki kez inmez.
        if (photos.isNotEmpty)
          el('img', const [], {
            'src': photos.first,
            'alt': l.title,
            'width': detail.photos.first.width?.toString(),
            'height': detail.photos.first.height?.toString(),
            'crossorigin': 'anonymous',
            'fetchpriority': 'low',
          }),
        ...richText(detail.description),
        if (l.specs.attributes.isNotEmpty) ...[
          el('h2', ['Özellikler']),
          el('ul', [for (final e in l.specs.attributes.entries) el('li', ['${e.key}: ${e.value}'])]),
        ],
        if (l.seller case final seller?) el('p', ['İlan sahibi: ', link(seller.routePath, seller.displayName), ' • ${seller.subtitle}']),
        if (similar.isNotEmpty) ...[el('h2', ['Benzer ilanlar']), _listingLinks(similar)],
        _siteLinks(),
      ],
    );
  }

  Future<SeoPage> _member(String id) async {
    final missing = notFound('Üye bulunamadı', 'Bu üye ayrılmış ya da adres hatalı olabilir.');
    if (id.isEmpty) return missing;
    final c = content;
    if (c == null) return general();
    final load = _Loader(this);
    final listed = load(() => c.listings.bySeller(id));
    final Profile profile;
    try {
      profile = await c.profiles.publicProfile(id).timeout(c.timeout);
    } catch (e) {
      return _failed(e, missing);
    }
    final listings = await listed;
    final s = profile.summary;
    final bio = profile.bio?.trim() ?? '';
    final facts = [s.roleLabel, ?s.organizationName, ?profile.place?.label, if (s.hasRating) 'Puanı ${s.ratingLabel}', ...s.badges.labels];
    final avatar = s.avatarPath == null ? null : c.fileUrl(FileBucket.avatars, s.avatarPath!);
    final path = '/uye/${s.id}';
    final trail = [('TarımHayat', '/'), (s.displayName, path)];
    return SeoPage(
      title: _title(s.displayName),
      description: shorten([s.displayName, ...facts, if (listings != null && listings.isNotEmpty) '${listings.totalLabel} ilan yayında', if (bio.isNotEmpty) bio].join(' • '), 170),
      canonical: path,
      // Yayında ilanı olmayan üyenin sayfası aramaya açılmaz; sunucu yanıt vermediyse karar verilmez.
      index: listings == null || listings.isNotEmpty,
      image: avatar == null ? _brandImage : (url: avatar, width: null, height: null, alt: s.displayName),
      isComplete: load.isComplete,
      graph: [profileNode(profile, siteUrl: siteUrl, image: avatar), breadcrumbNode(siteUrl, trail)],
      body: [
        _trailLinks(trail),
        el('h1', [s.displayName]),
        el('p', [[...facts, Fmt.memberSince(_turkeyTime(s.memberSince))].join(' • ')]),
        ...richText(bio),
        if (listings != null && listings.isNotEmpty) ...[el('h2', ['Yayındaki ilanları']), _listingLinks(listings.items)],
        _siteLinks(),
      ],
    );
  }

  Future<SeoPage> _course(String slug) async {
    final section = sectionByPath['/egitim-danismanlik']!;
    final c = content;
    if (c == null) return _section(section, null);
    final Course course;
    try {
      course = await c.education.course(slug).timeout(c.timeout);
    } catch (e) {
      return _failed(e, notFound('Kurs bulunamadı', 'Bu kurs yayından kaldırılmış ya da adres hatalı olabilir.'));
    }
    final path = '${section.path}?kurs=${course.slug}';
    final trail = [('TarımHayat', '/'), (section.title, section.path), (course.title, path)];
    final image = switch (course.cover) {
      null || '' => section.image,
      final cover when cover.startsWith('asset:') => (url: '/assets/packages/core_ui/assets/images/${cover.substring(6)}', width: null, height: null, alt: course.title),
      final cover => (url: c.fileUrl(FileBucket.contentMedia, cover), width: null, height: null, alt: course.title),
    };
    final description = shorten(course.summary ?? '${course.title}: ${[for (final l in course.lessons) l.title].join(', ')}', 170);
    return SeoPage(
      title: _title(course.title),
      description: description,
      canonical: path,
      image: image,
      graph: [
        courseNode(course, siteUrl: siteUrl, url: '$siteUrl$path', description: description, image: image.url.startsWith('/') ? '$siteUrl${image.url}' : image.url),
        breadcrumbNode(siteUrl, trail),
      ],
      body: [
        _trailLinks(trail),
        el('h1', [course.title]),
        el('p', [[course.category, _courseFacts(course)].join(' • ')]),
        if (course.summary case final summary?) el('p', [summary]),
        for (final lesson in course.lessons) ...[el('h2', [lesson.title]), ...richText(lesson.body ?? '')],
        _siteLinks(),
      ],
    );
  }

  /// Kayıt yoksa [missing]; sunucu yanıt vermiyorsa genel başlık. 503 durumu, arama motoruna ve
  /// önizleme robotuna "bunu kaydetme, sonra yeniden gel" der; tarayıcı uygulamayı yine açar.
  /// Başka hiçbir hata "yok" sayılmaz: geçici bir arıza ilanları aramadan sildirirdi.
  SeoPage _failed(Object error, SeoPage missing) {
    final failure = mapBackendError(error);
    if (failure is NotFoundFailure) return missing;
    onFailure(failure);
    return general(status: 503);
  }

  // ── Ortak parçalar ──────────────────────────────────────────────────

  static String _title(String text) => '$text • TarımHayat';

  static Html _listingLinks(List<Listing> items) => el('ul', [
        for (final l in items) el('li', [link(l.routePath, l.title), ' – ${l.priceLabel}, ${l.location}']),
      ]);

  static List<Html> _provinceLinks(SiteSection section, Map<String, int> counts) {
    final provinces = [
      for (final e in counts.entries)
        if (TurkeyProvinces.byId(int.tryParse(e.key)) case final province? when e.value >= minProvinceListings) (province, e.value),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    if (provinces.isEmpty) return const [];
    return [
      el('h2', ['İllere göre ${section.title}']),
      el('ul', [for (final (p, n) in provinces) el('li', [link('${section.path}?il=${p.id}', p.name), ' (${Fmt.count(n)})'])]),
    ];
  }

  static Html _trailLinks(List<(String, String)> trail) => el('nav', [
        for (final (i, (name, path)) in trail.indexed) ...[if (i > 0) ' › ', link(path, name)],
      ], {'aria-label': 'Sayfa yolu'});

  static Html _siteLinks() => el('nav', [
        el('ul', [for (final s in publicSections) el('li', [link(s.path, s == homeSection ? 'TarımHayat' : s.title)])]),
      ], {'aria-label': 'Site bölümleri'});

  static String _courseFacts(Course c) => [c.level, '${c.lessonCount} ders', if (c.minutes > 0) '${c.minutes} dakika'].join(' • ');

  static bool _isWebUrl(String? url) => url != null && (url.startsWith('https://') || url.startsWith('http://'));

  /// Türkiye saati; sunucunun kendi saat diliminden bağımsızdır.
  static DateTime _turkeyTime(DateTime d) => d.toUtc().add(const Duration(hours: 3));

  /// Zaman damgasının Türkiye'deki günü. Yalın tarihler (fiyat günü) çevrilmeden yazılır.
  static String _day(DateTime d) => Fmt.dateLong(_turkeyTime(d));
}

/// Sayfanın ikinci derecedeki istekleri: yanıt gelmezse `null` döner, sayfa onsuz kurulur.
class _Loader {
  _Loader(this._builder);

  final PageBuilder _builder;

  /// Bütün istekler yanıt aldı mı?
  bool isComplete = true;

  Future<T?> call<T>(Future<T> Function() request, {Duration? timeout}) async {
    try {
      return await request().timeout(timeout ?? _builder.content!.timeout);
    } catch (e) {
      isComplete = false;
      _builder.onFailure(mapBackendError(e));
      return null;
    }
  }
}
