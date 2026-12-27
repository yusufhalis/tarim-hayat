// Ekibin düzenlediği içerik tablolarının tanımları: hangi alan nasıl sorulur, listede nasıl görünür.
import 'dart:math' as math;

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';

import '../../app/icons.dart';

enum FieldKind { text, number, lines, choice, toggle, date, dateTime, cover }

/// İçerik formundaki tek alan. [min] ve [max] metinde harf sayısı, sayıda değer sınırıdır.
class ContentField {
  const ContentField(
    this.key,
    this.label, {
    this.kind = FieldKind.text,
    this.min = 0,
    this.max = 200,
    this.rows = 1,
    this.choices = const {},
    this.icons = const {},
    this.initial,
    this.hint,
    this.https = false,
  });

  final String key;
  final String label;
  final FieldKind kind;
  final int min;
  final int max;
  final int rows;

  /// Saklanan değer → görünen ad.
  final Map<String, String> choices;

  /// Saklanan değer → seçim listesindeki simge.
  final Map<String, IconData> icons;
  final Object? initial;
  final String? hint;
  final bool https;

  /// Boş bırakılabilen alanın başlığında bu yazar.
  bool get isOptional => switch (kind) {
    FieldKind.text => min == 0,
    FieldKind.lines || FieldKind.cover => true,
    _ => false,
  };

  String? check(String s) {
    if (kind == FieldKind.number) {
      final n = int.tryParse(s);
      return n == null || n < min || n > max ? '$min ile $max arasında bir sayı yaz' : null;
    }
    if (s.isEmpty) return min > 0 ? 'Bu alanı doldur' : null;
    if (s.length < min) return 'En az $min karakter yaz';
    if (s.length > max) return 'En fazla $max karakter yazabilirsin';
    final link = Uri.tryParse(s);
    if (https && (link == null || !s.startsWith('https://') || link.host.isEmpty)) {
      return 'https:// ile başlayan bir bağlantı yaz';
    }
    return null;
  }
}

/// Ekibin düzenlediği bir içerik tablosu.
class ContentType {
  const ContentType({
    required this.table,
    required this.label,
    required this.noun,
    required this.icon,
    required this.fields,
    required this.describe,
    this.place = '',
    this.titleKey = 'title',
    this.orderBy = 'sort_order',
    this.ascending = true,
    this.deleteNote = '',
  });

  final String table;
  final String label;

  /// Cümle içindeki ad: `Bilgi kartı`.
  final String noun;
  final IconData icon;
  final List<ContentField> fields;
  final String Function(JsonMap row) describe;

  /// İçeriğin uygulamada göründüğü yer.
  final String place;
  final String titleKey;
  final String orderBy;
  final bool ascending;

  /// Silinince birlikte kaybolanlar.
  final String deleteNote;

  /// Düğme ve sayfa başlığındaki ad: `Bilgi Kartı`.
  String get heading => [for (final w in noun.split(' ')) '${w[0].toUpperCase()}${w.substring(1)}'].join(' ');

  bool get canHide => fields.any((f) => f.key == 'is_published');

  /// Sıra numarasıyla dizilen tablolarda yeni kayıt sona eklenir.
  int nextOrder(List<JsonMap> rows) => rows.map((r) => r[orderBy]).whereType<int>().fold(0, math.max) + 1;
}

const _order = ContentField('sort_order', 'Sıra', kind: FieldKind.number, max: 9999, hint: 'Küçük olan önce görünür');
const _published = ContentField('is_published', 'Yayında', kind: FieldKind.toggle, initial: true);

final contentTypes = <ContentType>[
  ContentType(
    table: 'faqs',
    label: 'Sık sorulanlar',
    noun: 'Soru',
    icon: AppIcons.help,
    place: 'Yardım sayfasında görünür',
    titleKey: 'question',
    describe: (r) => '${r['answer']}',
    fields: const [
      ContentField('question', 'Soru', min: 5),
      ContentField('answer', 'Yanıt', min: 5, max: 3000, rows: 8),
      _order,
      _published,
    ],
  ),
  ContentType(
    table: 'info_cards',
    label: 'Hibe ve sigorta',
    noun: 'Bilgi kartı',
    icon: AppIcons.finance,
    place: 'Finansman sayfasında görünür',
    describe: (r) => [r['section'] == 'grant' ? 'Hibe ve destek' : 'Sigorta', ?r['tag'], ?r['body']].join('  •  '),
    fields: const [
      ContentField(
        'section',
        'Bölüm',
        kind: FieldKind.choice,
        choices: {'grant': 'Hibe ve destek', 'insurance': 'Sigorta'},
        initial: 'grant',
      ),
      ContentField('title', 'Başlık', min: 2, max: 120),
      ContentField('body', 'Açıklama', max: 1000, rows: 4),
      ContentField('items', 'Maddeler', kind: FieldKind.lines, max: 3000, rows: 5, hint: 'Her satıra bir madde'),
      ContentField('tag', 'Etiket', max: 40, hint: 'Örn. IPARD'),
      ContentField(
        'icon',
        'Simge',
        kind: FieldKind.choice,
        choices: {
          'finance': 'Para',
          'cow': 'Büyükbaş',
          'smallRuminant': 'Küçükbaş',
          'dairy': 'Süt',
          'plant': 'Bitki',
          'tractor': 'Traktör',
          'users': 'Üreticiler',
          'insurance': 'Sigorta',
        },
        icons: {
          'finance': AppIcons.finance,
          'cow': AppIcons.cow,
          'smallRuminant': AppIcons.smallRuminant,
          'dairy': AppIcons.dairy,
          'plant': AppIcons.plant,
          'tractor': AppIcons.tractor,
          'users': AppIcons.users,
          'insurance': AppIcons.shield,
        },
        initial: 'finance',
      ),
      ContentField('url', 'Resmî sayfa', max: 500, hint: 'https://', https: true),
      _order,
      _published,
    ],
  ),
  ContentType(
    table: 'market_bulletins',
    label: 'Piyasa notları',
    noun: 'Piyasa notu',
    icon: AppIcons.market,
    place: 'Piyasa sayfasında görünür',
    orderBy: 'published_on',
    ascending: false,
    describe: (r) => '${Fmt.date(DateTime.parse('${r['published_on']}'))}  •  ${r['body']}',
    fields: const [
      ContentField('title', 'Başlık', min: 3, max: 120),
      ContentField('body', 'Metin', min: 10, max: 1000, rows: 6),
      ContentField(
        'tone',
        'Renk',
        kind: FieldKind.choice,
        choices: {
          'brand': 'Yeşil',
          'gold': 'Altın',
          'sky': 'Mavi',
          'success': 'Olumlu',
          'warning': 'Uyarı',
          'danger': 'Önemli',
        },
        initial: 'brand',
      ),
      ContentField('published_on', 'Yayın günü', kind: FieldKind.date),
      _published,
    ],
  ),
  ContentType(
    table: 'webinars',
    label: 'Canlı seminerler',
    noun: 'Seminer',
    icon: AppIcons.video,
    place: 'Eğitim sayfasında görünür',
    orderBy: 'starts_at',
    ascending: false,
    deleteNote: 'Kayıt olan üyelerin kaydı da silinir.',
    describe: (r) =>
        [Fmt.dateTime(DateTime.parse('${r['starts_at']}').toLocal()), '${r['minutes']} dk', ?r['host']].join('  •  '),
    fields: const [
      ContentField('title', 'Başlık', min: 3, max: 160),
      ContentField('description', 'Açıklama', max: 2000, rows: 5),
      ContentField('host', 'Konuşmacı', max: 120),
      ContentField('starts_at', 'Başlangıç', kind: FieldKind.dateTime),
      ContentField('minutes', 'Süre (dakika)', kind: FieldKind.number, min: 10, max: 600, initial: 60),
      ContentField('join_url', 'Katılım bağlantısı', max: 500, hint: 'https://', https: true),
      _published,
    ],
  ),
  ContentType(
    table: 'courses',
    label: 'Dersler',
    noun: 'Ders',
    icon: AppIcons.education,
    place: 'Eğitim sayfasında görünür',
    deleteNote: 'Bölümleri ve üyelerin ilerlemesi de silinir.',
    describe: (r) => '${r['category']}  •  ${r['level']}',
    fields: const [
      ContentField('title', 'Başlık', min: 3, max: 120),
      ContentField('category', 'Konu', min: 2, max: 40, hint: 'Örn. Hayvan sağlığı'),
      ContentField(
        'level',
        'Seviye',
        kind: FieldKind.choice,
        choices: {'Başlangıç': 'Başlangıç', 'Orta': 'Orta', 'İleri': 'İleri'},
        initial: 'Başlangıç',
      ),
      ContentField('summary', 'Özet', max: 600, rows: 4),
      ContentField('cover', 'Kapak görseli', kind: FieldKind.cover),
      _order,
      ContentField(
        'is_published',
        'Yayında',
        kind: FieldKind.toggle,
        initial: false,
        hint: 'Bölümleri ekledikten sonra aç',
      ),
    ],
  ),
  ContentType(
    table: 'market_products',
    label: 'Piyasa ürünleri',
    noun: 'Ürün',
    icon: AppIcons.package,
    place: 'Piyasa sayfasında fiyatı izlenir',
    titleKey: 'name',
    deleteNote: 'Ürünün bütün fiyat geçmişi de silinir.',
    describe: (r) => '${r['unit']}',
    fields: const [
      ContentField('name', 'Ad', min: 2, max: 60, hint: 'Örn. Çiğ süt'),
      ContentField('unit', 'Birim', min: 1, max: 20, hint: 'Örn. TL/litre'),
      _order,
      _published,
    ],
  ),
];

final lessonType = ContentType(
  table: 'course_lessons',
  label: 'Bölümler',
  noun: 'Bölüm',
  icon: AppIcons.book,
  orderBy: 'position',
  deleteNote: 'Üyelerin bu bölümdeki ilerlemesi de silinir.',
  describe: (r) => ['${r['minutes']} dk', if (r['video_url'] != null) 'videolu', ?r['body']].join('  •  '),
  fields: const [
    ContentField('title', 'Başlık', min: 3, max: 160),
    ContentField('body', 'Metin', max: 20000, rows: 12, hint: 'Paragrafların arasında boş satır bırak'),
    ContentField('video_url', 'Video bağlantısı', max: 500, hint: 'https://', https: true),
    ContentField('minutes', 'Süre (dakika)', kind: FieldKind.number, min: 1, max: 600, initial: 3),
    ContentField('position', 'Sıra', kind: FieldKind.number, max: 9999, hint: 'Küçük olan önce görünür'),
  ],
);
