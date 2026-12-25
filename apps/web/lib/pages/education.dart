import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import '../app/icons.dart';
import '../widgets/form_dialog.dart';
import '../widgets/ui.dart';
import 'auth.dart' show showToast;
import 'services.dart' show PhotoBand, bandPrimary;

/// Eğitim ve uzman danışmanlık akademisi.
class EducationPage extends StatefulWidget {
  const EducationPage({super.key});

  @override
  State<EducationPage> createState() => _EducationPageState();
}

class _EducationPageState extends State<EducationPage> {
  String? _cat;
  final Set<String> _mine = <String>{};
  final Set<String> _joined = <String>{};
  final _questions = <(String, String, int)>[('Doğum sonrası süt humması belirtileri neler?', 'Veteriner', 6), ('Yonca ekimi için en uygun toprak hazırlığı?', 'Ziraat', 4), ('Kuzularda ishal için ilk ne yapmalıyım?', 'Veteriner', 9)];

  static const _topics = <String, List<String>>{
    'Buzağı Kayıplarını Azaltma': ['Doğum öncesi hazırlık', 'Ağız sütü ne zaman, ne kadar verilir?', 'İshal ve zatürrede erken belirtiler', 'Buzağı kulübesi ve altlık düzeni'],
    'Süt Sığırlarında Besleme': ['Laktasyon dönemine göre rasyon', 'Kaba ve kesif yem dengesi', 'Kuru dönem beslemesi', 'Yem değişiminde geçiş süreci'],
    'Kaliteli Mısır Silajı Yapımı': ['Doğru hasat zamanı', 'Parça boyu ve sıkıştırma', 'Örtme ve hava almayı önleme', 'Silaj kalitesini gözle değerlendirme'],
    'Damla Sulama ile Verim': ['Sistem parçaları ve kurulum', 'Sulama zamanını planlama', 'Damlatıcı bakımı ve filtre temizliği', 'Gübreyi suyla verme'],
    'Dijital Çiftçiliğe Giriş': ['Küpe numarasıyla sürü kaydı', 'Aşı ve doğum hatırlatmaları', 'Gelir-gider takibi', 'Drone ile arazi gözlemi'],
    'Koyunculukta Kuzulama Dönemi': ['Kuzulama bölmesi hazırlığı', 'Doğuma ne zaman müdahale edilir?', 'İlk 24 saatte kuzu bakımı', 'Anne koyunun beslenmesi'],
  };

  Future<void> _ask() async {
    final v = await showFormDialog(
      context,
      title: 'Uzmana Sor',
      subtitle: 'Sorun listede diğer üyelere de görünür',
      icon: AppIcons.help,
      submit: 'Soruyu Ekle',
      fields: [
        const FieldSpec('tag', 'Alan', options: ['Veteriner', 'Ziraat']),
        FieldSpec('q', 'Soru', hint: 'Örneğin: Gebe düveye hangi aşılar yapılır?', lines: 3, validator: (s) => s.length < 10 ? 'Biraz daha ayrıntı yaz' : null),
      ],
    );
    if (v == null || !mounted) {
      return;
    }
    setState(() => _questions.insert(0, (v['q']!, v['tag']!, 0)));
    showToast(context, 'Sorun listeye eklendi.');
  }

  void _course((String, String, String, String, String) x) => showDialog<void>(
        context: context,
        builder: (context) {
          final c = context.c;
          final tt = context.tt;
          final (t, k, img, meta, lvl) = x;
          final added = _mine.contains(t);
          return AppDialog(
            title: t,
            subtitle: '$k  •  $meta',
            icon: AppIcons.book,
            actions: [
              TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Kapat')),
              FilledButton.icon(
                onPressed: () {
                  setState(() => added ? _mine.remove(t) : _mine.add(t));
                  Navigator.of(context).pop();
                },
                icon: Icon(added ? AppIcons.close : AppIcons.add, size: 16),
                label: Text(added ? 'Listemden Çıkar' : 'Listeme Ekle'),
              ),
            ],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(borderRadius: ThRadius.brMd, child: AspectRatio(aspectRatio: 16 / 7.5, child: AppImage(img))),
                const SizedBox(height: 16),
                Row(children: [Expanded(child: Text('Neler öğreneceksin?', style: tt.title.copyWith(color: c.textStrong))), AppBadge(lvl, tone: Tone.neutral)]),
                const SizedBox(height: 8),
                for (final (i, s) in (_topics[t] ?? const <String>[]).indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        Container(width: 28, height: 28, alignment: Alignment.center, decoration: BoxDecoration(color: c.brandSoft, shape: BoxShape.circle), child: Text('${i + 1}', style: tt.labelSm.copyWith(color: c.brandText))),
                        const SizedBox(width: 12),
                        Expanded(child: Text(s, style: tt.body.copyWith(color: c.text))),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      );

  static const _courses = <(String, String, String, String, String)>[
    ('Buzağı Kayıplarını Azaltma', 'Hayvancılık', 'vet/calf_care_01.jpg', '8 ders • 1 sa 40 dk', 'Başlangıç'),
    ('Süt Sığırlarında Besleme', 'Besleme', 'cattle/herd_barn_01.jpg', '12 ders • 2 sa 55 dk', 'Orta'),
    ('Kaliteli Mısır Silajı Yapımı', 'Besleme', 'feed/silage_clamp_01.jpg', '6 ders • 1 sa 10 dk', 'Başlangıç'),
    ('Damla Sulama ile Verim', 'Bitkisel Üretim', 'education/crop_rows_01.jpg', '9 ders • 2 sa', 'Orta'),
    ('Dijital Çiftçiliğe Giriş', 'Teknoloji', 'farm/drone_field_01.jpg', '7 ders • 1 sa 25 dk', 'Başlangıç'),
    ('Koyunculukta Kuzulama Dönemi', 'Hayvancılık', 'sheep_goat/lamb_02.jpg', '10 ders • 2 sa 15 dk', 'Orta'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final items = _courses.where((x) => _cat == null || x.$2 == _cat).toList();
    final webinars = Panel(
      title: 'Canlı seminer takvimi',
      icon: AppIcons.video,
      child: Column(
        children: [
          for (final (d, m, t, s) in const [('28', 'Ara', 'Kışın sürü sağlığı', 'Pazartesi 20:00 • Veteriner hekim'), ('05', 'Oca', 'IPARD başvuru rehberi', 'Salı 19:30 • Ziraat mühendisi'), ('12', 'Oca', 'Rasyon hazırlama', 'Salı 20:00 • Zootekni uzmanı')])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 54,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.goldSoft, borderRadius: ThRadius.brSm),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [Text(d, style: tt.title.copyWith(color: c.goldText, height: 1.1)), Text(m, style: tt.caption.copyWith(color: c.goldText, fontSize: 11, height: 1.1))]),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: tt.label.copyWith(color: c.textStrong)), Text(s, style: tt.caption.copyWith(color: c.textSecondary))])),
                  if (_joined.contains(t))
                    TextButton.icon(onPressed: () => setState(() => _joined.remove(t)), icon: const Icon(AppIcons.checkCircle, size: 17), label: const Text('Katılıyorsun'))
                  else
                    TextButton(onPressed: () => setState(() => _joined.add(t)), child: const Text('Katıl')),
                ],
              ),
            ),
        ],
      ),
    );
    final forum = Panel(
      title: 'Uzmana sor',
      icon: AppIcons.help,
      trailing: FilledButton(onPressed: _ask, child: const Text('Soru Sor')),
      child: Column(
        children: [
          for (final (q, tag, n) in _questions)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.borderSoft))),
              child: Row(
                children: [
                  Icon(AppIcons.messages, size: 20, color: c.brandText),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(q, style: tt.label.copyWith(color: c.textStrong)), Text(n == 0 ? 'Yanıt bekliyor' : '$n yanıt', style: tt.caption.copyWith(color: c.textMuted))])),
                  AppBadge(tag, tone: tag == 'Veteriner' ? Tone.sky : Tone.brand),
                ],
              ),
            ),
        ],
      ),
    );
    return PageBody(
      children: [
        PhotoBand(
          image: 'vet/herd_check_tablet_01.jpg',
          alignment: const Alignment(0, -0.35),
          badge: const AppBadge('Ücretsiz', tone: Tone.gold, icon: AppIcons.sparkle, solid: true),
          title: 'Eğitim ve Danışmanlık',
          text: 'Modern hayvancılık, sürü besleme ve dijital çiftçilik: uzmanlardan kısa, uygulanabilir dersler.',
          actions: [FilledButton.icon(onPressed: () => _course(_courses.first), style: bandPrimary(), icon: const Icon(AppIcons.play, size: 18), label: const Text('Öğrenmeye Başla'))],
        ),
        const SizedBox(height: 24),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final k in [null, 'Hayvancılık', 'Besleme', 'Bitkisel Üretim', 'Teknoloji']) Padding(padding: const EdgeInsets.only(right: 8), child: ChoicePill(label: k ?? 'Tüm dersler', selected: _cat == k, onTap: () => setState(() => _cat = k))),
            ],
          ),
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 300,
          maxColumns: 3,
          children: [
            for (final (t, k, img, meta, lvl) in items)
              HoverCard(
                onTap: () => _course((t, k, img, meta, lvl)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AppImage(img),
                          const ColoredBox(color: Color(0x33000000)),
                          const Center(child: Icon(AppIcons.play, size: 58, color: Colors.white)),
                          Positioned(left: 10, top: 10, child: Row(children: [AppBadge(k, solid: true)])),
                          if (_mine.contains(t)) const Positioned(right: 10, top: 10, child: Row(children: [AppBadge('Listende', tone: Tone.gold, icon: AppIcons.checkCircle, solid: true)])),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.title.copyWith(color: c.textStrong)),
                          const SizedBox(height: 8),
                          Row(children: [Expanded(child: IconLabel(AppIcons.clock, meta)), AppBadge(lvl, tone: Tone.neutral)]),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 26),
        if (context.isDesktop) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: webinars), const SizedBox(width: 18), Expanded(child: forum)]) else ...[webinars, const SizedBox(height: 18), forum],
      ],
    );
  }
}
