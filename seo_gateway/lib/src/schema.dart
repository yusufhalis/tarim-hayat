import 'package:core_domain/core_domain.dart';

import 'html.dart';

/// schema.org düğümü.
typedef Node = Map<String, Object?>;

/// Sitenin kendisi (karşılama sayfası).
List<Node> siteNodes(String siteUrl, String description) => [
      {'@type': 'WebSite', '@id': '$siteUrl/#site', 'name': 'TarımHayat', 'url': '$siteUrl/', 'description': description, 'inLanguage': 'tr-TR', 'publisher': {'@id': '$siteUrl/#kurum'}},
      {'@type': 'Organization', '@id': '$siteUrl/#kurum', 'name': 'TarımHayat', 'url': '$siteUrl/', 'logo': '$siteUrl/icons/Icon-512.png'},
    ];

/// Sayfanın sitedeki yeri; [trail] ana sayfadan bu sayfaya (ad, adres).
Node breadcrumbNode(String siteUrl, List<(String, String)> trail) => {
      '@type': 'BreadcrumbList',
      'itemListElement': [
        for (final (i, (name, path)) in trail.indexed) {'@type': 'ListItem', 'position': i + 1, 'name': name, 'item': '$siteUrl$path'},
      ],
    };

/// Sık sorulan sorular.
Node faqNode(List<Faq> faqs) => {
      '@type': 'FAQPage',
      'mainEntity': [
        for (final f in faqs)
          {
            '@type': 'Question',
            'name': f.question,
            'acceptedAnswer': {'@type': 'Answer', 'text': f.answer},
          },
      ],
    };

/// Kurs.
Node courseNode(Course course, {required String siteUrl, required String url, required String description, String? image}) => {
      '@type': 'Course',
      'name': course.title,
      'description': description,
      'url': url,
      'image': ?image,
      'inLanguage': 'tr-TR',
      'educationalLevel': course.level,
      'isAccessibleForFree': true,
      'provider': {'@type': 'Organization', 'name': 'TarımHayat', 'url': '$siteUrl/'},
      'offers': {'@type': 'Offer', 'category': 'Free', 'price': 0, 'priceCurrency': 'TRY'},
      if (course.minutes > 0) 'hasCourseInstance': {'@type': 'CourseInstance', 'courseMode': 'Online', 'courseWorkload': 'PT${course.minutes}M'},
    };

/// Üye sayfası.
Node profileNode(Profile profile, {required String siteUrl, String? image}) => {
      '@type': 'ProfilePage',
      'dateCreated': profile.summary.memberSince.toUtc().toIso8601String(),
      'mainEntity': {
        '@type': 'Person',
        'name': profile.summary.displayName,
        'url': '$siteUrl${profile.summary.routePath}',
        'description': ?profile.bio,
        'image': ?image,
        if (profile.summary.organizationName case final organization?) 'memberOf': {'@type': 'Organization', 'name': organization},
      },
    };

/// İlan. Google'ın zorunlu saydığı alanlar gerçekten varsa ürün, iş ilanı ya da
/// hizmet; yoksa düz sayfa olarak tanımlanır.
Node listingNode(ListingDetail detail, {required String siteUrl, required String description, required List<String> photos}) {
  final l = detail.listing;
  final url = '$siteUrl${l.routePath}';
  final seller = l.seller == null ? null : _party(l.seller!, siteUrl);
  final hasPrice = (l.price ?? 0) > 0;
  final common = <String, Object?>{'name': l.title, 'description': description, 'url': url, if (photos.isNotEmpty) 'image': photos};

  switch (l.kind) {
    case ListingKind.job when !l.specs.isJobSeeker && l.seller?.organizationName != null && l.place != null && detail.description.trim().isNotEmpty:
      return {
        '@type': 'JobPosting',
        'title': l.title,
        'description': richText(detail.description).join(),
        'url': url,
        'identifier': {'@type': 'PropertyValue', 'name': 'TarımHayat', 'value': '${l.publicNo}'},
        'datePosted': (l.publishedAt ?? l.createdAt).toUtc().toIso8601String(),
        'validThrough': ?detail.expiresAt?.toUtc().toIso8601String(),
        'hiringOrganization': seller,
        'jobLocation': {'@type': 'Place', 'address': _address(l.place!)},
        if (l.specs.flag('seasonal')) 'employmentType': 'TEMPORARY',
        'baseSalary': ?_salary(l.specs),
      };
    case ListingKind.vet || ListingKind.transport when seller != null:
      return {
        '@type': 'Service',
        ...common,
        'serviceType': l.kind == ListingKind.vet ? 'Veteriner hizmeti' : 'Nakliye',
        'provider': seller,
        if (l.place case final place?) 'areaServed': {'@type': 'AdministrativeArea', 'name': place.provinceName},
        if (hasPrice) 'offers': _offer(detail, url, null),
      };
    case ListingKind.animal || ListingKind.machinery || ListingKind.rental || ListingKind.feed || ListingKind.other when hasPrice:
      return {
        '@type': 'Product',
        ...common,
        'sku': '${l.publicNo}',
        'category': l.kind.label,
        if (l.specs.text('brand') case final brand?) 'brand': {'@type': 'Brand', 'name': brand},
        'model': ?l.specs.text('model'),
        'offers': _offer(detail, url, seller),
      };
    case _:
      return {
        '@type': 'WebPage',
        ...common,
        'inLanguage': 'tr-TR',
        'datePublished': (l.publishedAt ?? l.createdAt).toUtc().toIso8601String(),
      };
  }
}

/// Kurum adına verilmişse kurum, değilse kişi. Telefon ve e-posta hiç yazılmaz.
Node _party(SellerSummary seller, String siteUrl) => {
      '@type': seller.organizationName == null ? 'Person' : 'Organization',
      'name': seller.organizationName ?? seller.displayName,
      'url': '$siteUrl${seller.routePath}',
    };

Node _address(PlaceRef place) => {'@type': 'PostalAddress', 'addressCountry': 'TR', 'addressRegion': place.provinceName, 'addressLocality': ?place.districtName};

/// UN/CEFACT ölçü kodları; kodu olmayan birim yalnızca adıyla yazılır.
const _unitCodes = {
  PriceUnit.perKg: 'KGM',
  PriceUnit.perTon: 'TNE',
  PriceUnit.perLiter: 'LTR',
  PriceUnit.perHour: 'HUR',
  PriceUnit.perDay: 'DAY',
  PriceUnit.perWeek: 'WEE',
  PriceUnit.perMonth: 'MON',
  PriceUnit.perKm: 'KMT',
};

Node _offer(ListingDetail detail, String url, Node? seller) {
  final l = detail.listing;
  final price = {'price': l.price!.toStringAsFixed(2), 'priceCurrency': 'TRY'};
  return {
    '@type': 'Offer',
    'url': url,
    // Birim fiyat (kilo, gün, baş) toplam fiyatmış gibi gösterilmez.
    if (l.priceUnit.suffix case final unit?) 'priceSpecification': {'@type': 'UnitPriceSpecification', ...price, 'unitText': unit, 'unitCode': ?_unitCodes[l.priceUnit]} else ...price,
    'availability': 'https://schema.org/${switch (l.status) {
      ListingStatus.active => 'InStock',
      ListingStatus.reserved => 'LimitedAvailability',
      _ => 'SoldOut',
    }}',
    if (l.kind == ListingKind.rental) 'businessFunction': 'http://purl.org/goodrelations/v1#LeaseOut',
    'itemCondition': ?switch (l.specs.text('condition')) {
      'brand_new' => 'https://schema.org/NewCondition',
      'used' => 'https://schema.org/UsedCondition',
      _ => null,
    },
    'priceValidUntil': ?detail.expiresAt?.toUtc().toIso8601String().substring(0, 10),
    'seller': ?seller,
  };
}

Node? _salary(ListingSpecs specs) {
  final min = specs.number('salary_min') ?? specs.number('salary_max');
  final max = specs.number('salary_max') ?? min;
  final unit = switch (specs.text('salary_period')) { 'daily' => 'DAY', 'monthly' => 'MONTH', _ => null };
  if (min == null || unit == null) return null;
  return {
    '@type': 'MonetaryAmount',
    'currency': 'TRY',
    'value': {'@type': 'QuantitativeValue', 'minValue': min, 'maxValue': max, 'unitText': unit},
  };
}
