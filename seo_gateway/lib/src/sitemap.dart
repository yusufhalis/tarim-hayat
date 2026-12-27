import 'dart:convert';

import 'content.dart';
import 'payload.dart';
import 'site_map.dart';

/// Bir site haritası dosyasındaki en çok adres (sitemaps.org sınırı).
const maxUrlsPerSitemap = 50000;

const _xml = HtmlEscape(HtmlEscapeMode(escapeLtGt: true, escapeQuot: true, escapeApos: true));
const _namespace = 'http://www.sitemaps.org/schemas/sitemap/0.9';

/// Site haritasındaki adres.
typedef SitemapUrl = ({String path, DateTime? updatedAt});

/// Sitedeki bütün adresler: sabit sayfalar, ilanı olan il sayfaları, kurslar ve yayındaki ilanlar.
/// Sunucu yanıt vermezse akış hatayla biter; eksik harita yayımlanmaz.
Stream<SitemapUrl> siteUrls(SiteContent? content) async* {
  for (final s in publicSections) {
    yield (path: s.path, updatedAt: null);
  }
  if (content == null) return;
  for (final s in publicSections.where((s) => s.hasProvinces)) {
    final facets = await content.listings.facets(s.kinds.first);
    for (final e in (facets['province'] ?? const <String, int>{}).entries) {
      if (e.value >= minProvinceListings) yield (path: '${s.path}?il=${e.key}', updatedAt: null);
    }
  }
  for (final c in await content.education.courses()) {
    yield (path: '/egitim-danismanlik?kurs=${c.slug}', updatedAt: null);
  }
  yield* content.allListings().map((l) => (path: '/ilan/${l.slug}', updatedAt: l.updatedAt));
}

/// `/sitemap.xml` ve gerekiyorsa `/sitemap-1.xml` … dosyaları.
///
/// Adresler tek dosyaya sığıyorsa yalnızca `sitemap.xml` üretilir; sığmıyorsa o dosya
/// parçaların dizini olur. Dolan parça hemen sıkıştırılır: bellekte adreslerin hepsi değil,
/// yalnızca o anki parça açık durur.
Future<Map<String, Payload>> buildSitemaps(String siteUrl, Stream<SitemapUrl> urls, {int maxUrls = maxUrlsPerSitemap}) async {
  Payload file(String root, Object items) =>
      Payload.text('<?xml version="1.0" encoding="UTF-8"?>\n<$root xmlns="$_namespace">\n$items</$root>\n', contentType: 'application/xml; charset=utf-8', cacheControl: 'public, max-age=600');

  final parts = <Payload>[];
  final items = StringBuffer();
  var count = 0;
  await for (final u in urls) {
    if (count == maxUrls) {
      parts.add(file('urlset', items));
      items.clear();
      count = 0;
    }
    items.write('<url><loc>${_xml.convert('$siteUrl${u.path}')}</loc>');
    if (u.updatedAt case final at?) items.write('<lastmod>${at.toUtc().toIso8601String().substring(0, 19)}Z</lastmod>');
    items.write('</url>\n');
    count++;
  }
  parts.add(file('urlset', items));
  if (parts.length == 1) return {'sitemap.xml': parts.single};

  final index = [for (var i = 1; i <= parts.length; i++) '<sitemap><loc>${_xml.convert('$siteUrl/sitemap-$i.xml')}</loc></sitemap>\n'].join();
  return {
    'sitemap.xml': file('sitemapindex', index),
    for (final (i, part) in parts.indexed) 'sitemap-${i + 1}.xml': part,
  };
}

/// `/robots.txt`: kişisel sayfalar taranmaz.
String buildRobots(String siteUrl) => [
      'User-agent: *',
      for (final s in siteSections)
        if (s.isPrivate) 'Disallow: ${s.path}',
      '',
      'Sitemap: $siteUrl/sitemap.xml',
      '',
    ].join('\n');
