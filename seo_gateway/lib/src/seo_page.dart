import 'html.dart';

/// Paylaşım görseli; [url] tam adres ya da `/` ile başlayan site yoludur.
typedef SeoImage = ({String url, int? width, int? height, String alt});

/// Bir adresin arama motoruna ve bağlantı önizlemesine anlattıkları.
class SeoPage {
  /// Sayfa oluşturur.
  const SeoPage({
    required this.title,
    required this.description,
    this.canonical,
    this.index = true,
    this.image,
    this.graph = const [],
    this.body = const [],
    this.status = 200,
    this.isComplete = true,
  });

  /// Sekme ve arama sonucu başlığı.
  final String title;

  /// Arama sonucunda ve önizlemede görünen açıklama.
  final String description;

  /// Sayfanın asıl adresi (`/ilanlar/hayvan?il=25`); bulunamayan sayfada `null`.
  final String? canonical;

  /// Arama sonuçlarında görünsün mü?
  final bool index;

  /// Paylaşım görseli.
  final SeoImage? image;

  /// JSON-LD düğümleri.
  final List<Map<String, Object?>> graph;

  /// Sayfa metni.
  final List<Html> body;

  /// HTTP durumu.
  final int status;

  /// Sunucudan beklenen her şey geldi mi? Gelmediyse sayfa yalnızca birkaç saniye saklanır.
  final bool isComplete;

  /// `<head>` etiketleri.
  List<Object> headTags(String siteUrl) {
    String absolute(String url) => url.startsWith('/') ? '$siteUrl$url' : url;
    Html name(String key, String value) => el('meta', const [], {'name': key, 'content': value});
    Html property(String key, String value) => el('meta', const [], {'property': key, 'content': value});

    final address = canonical;
    final picture = image;
    return [
      el('title', [title]),
      name('description', description),
      name('robots', index ? 'index, follow, max-image-preview:large' : 'noindex'),
      if (address != null) el('link', const [], {'rel': 'canonical', 'href': absolute(address)}),
      property('og:type', 'website'),
      property('og:site_name', 'TarımHayat'),
      property('og:locale', 'tr_TR'),
      property('og:title', title),
      property('og:description', description),
      if (address != null) property('og:url', absolute(address)),
      if (picture != null) ...[
        property('og:image', absolute(picture.url)),
        if (picture.width case final w?) property('og:image:width', '$w'),
        if (picture.height case final h?) property('og:image:height', '$h'),
        property('og:image:alt', picture.alt),
      ],
      // Kare simge geniş kartta kırpılır; küçük kartla gösterilir.
      name('twitter:card', picture == null || (picture.width != null && picture.width == picture.height) ? 'summary' : 'summary_large_image'),
      name('twitter:title', title),
      name('twitter:description', description),
      if (picture != null) name('twitter:image', absolute(picture.url)),
      if (graph.isNotEmpty) jsonLdTag(graph),
    ];
  }
}
