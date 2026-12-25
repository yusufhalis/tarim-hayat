import 'package:core_theme/core_theme.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../app/icons.dart';
import '../widgets/form_dialog.dart';
import '../widgets/ui.dart';
import 'auth.dart' show showToast;
import 'services.dart' show PhotoBand;

/// Güven sistemi ve emanet ödeme merkezi.
class TrustPage extends StatefulWidget {
  const TrustPage({super.key});

  @override
  State<TrustPage> createState() => _TrustPageState();
}

class _TrustPageState extends State<TrustPage> {
  final Set<int> _done = <int>{0, 1};

  /// Belge adı → seçilen dosya.
  final Map<String, String> _docs = <String, String>{};
  final List<Map<String, String>> _disputes = <Map<String, String>>[];

  Future<void> _upload(String doc) async {
    final file = await openFile(acceptedTypeGroups: const [XTypeGroup(label: 'Belge', extensions: ['pdf', 'jpg', 'jpeg', 'png'])]);
    if (file == null || !mounted) {
      return;
    }
    setState(() => _docs[doc] = file.name);
    showToast(context, '$doc eklendi.', icon: AppIcons.upload);
  }

  Future<void> _dispute() async {
    final v = await showFormDialog(
      context,
      title: 'Uyuşmazlık Kaydı',
      subtitle: 'Sorunu kısaca anlat, taslağın hazırlansın',
      icon: AppIcons.headset,
      submit: 'Kaydı Oluştur',
      fields: const [
        FieldSpec('no', 'İlan No', hint: '10482', keyboard: TextInputType.number, half: true),
        FieldSpec('reason', 'Sorun', options: ['İlandaki gibi değil', 'Teslim edilmedi', 'Sağlık sorunu var', 'Eksik belge', 'Diğer'], half: true),
        FieldSpec('text', 'Açıklama', hint: 'Ne oldu, ne zaman fark ettin?', lines: 4),
      ],
    );
    if (v == null || !mounted) {
      return;
    }
    setState(() => _disputes.insert(0, v));
    showToast(context, 'Uyuşmazlık kaydın oluşturuldu.');
  }

  static const _flow = <(IconData, String, String)>[
    (AppIcons.handshake, 'Anlaşma', 'Alıcı ve satıcı fiyatta anlaşır.'),
    (AppIcons.wallet, 'Emanet', 'Alıcı tutarı emanet havuzuna yatırır.'),
    (AppIcons.truck, 'Teslimat', 'Hayvan veya ürün alıcıya ulaşır.'),
    (AppIcons.clipboard, 'Kontrol', 'Alıcı kontrol eder ve onaylar.'),
    (AppIcons.checkCircle, 'Aktarım', 'Ödeme satıcının hesabına geçer.'),
  ];

  static const _checks = <String>[
    'Satıcının kimlik ve telefon rozetini kontrol et',
    'Hayvanın küpe numarasını ve pasaportunu iste',
    'Veteriner sağlık raporunu gör',
    'Mümkünse hayvanı yerinde incele',
    'Görmeden kapora gönderme, emanet ödeme kullan',
    'Nakliyecinin yetki belgesini doğrula',
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final verify = Panel(
      title: 'Doğrulama adımların',
      icon: AppIcons.idCard,
      child: Column(
        children: [
          for (final (icon, t, s, ok) in const [
            (AppIcons.phone, 'Telefon', 'SMS ile onaylandı', true),
            (AppIcons.idCard, 'Kimlik', 'Kimliğin onaylandı', true),
            (AppIcons.certificate, 'ÇKS belgesi', 'Belgeni yükle, rozetini al', false),
            (AppIcons.buildings, 'İşletme belgesi', 'Kurumsal hesaplar için', false),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  Container(width: 44, height: 44, decoration: BoxDecoration(color: ok ? c.successSoft : c.fill, borderRadius: ThRadius.brSm), child: Icon(icon, size: 21, color: ok ? c.success : (_docs.containsKey(t) ? c.warning : c.textMuted))),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: tt.label.copyWith(color: c.textStrong)), Text(_docs[t] ?? s, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textSecondary))])),
                  const SizedBox(width: 8),
                  if (ok) const AppBadge('Onaylı', tone: Tone.success, icon: AppIcons.checkCircle) else if (_docs.containsKey(t)) const AppBadge('İnceleme bekliyor', tone: Tone.warning, icon: AppIcons.clock) else OutlinedButton(onPressed: () => _upload(t), child: const Text('Yükle')),
                ],
              ),
            ),
        ],
      ),
    );
    final checklist = Panel(
      title: 'Güvenli ticaret kontrol listesi',
      icon: AppIcons.clipboard,
      trailing: Text('${_done.length}/${_checks.length}', style: tt.label.copyWith(color: c.brandText)),
      child: Column(
        children: [
          for (final (i, t) in _checks.indexed)
            CheckboxListTile(
              value: _done.contains(i),
              onChanged: (v) => setState(() => (v ?? false) ? _done.add(i) : _done.remove(i)),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(t, style: tt.body.copyWith(color: _done.contains(i) ? c.textMuted : c.text)),
            ),
        ],
      ),
    );
    return PageBody(
      children: [
        const PhotoBand(image: 'farm/farmer_field_01.jpg', alignment: Alignment(0, 0.72), title: 'Güvenli ticaret, güçlü tarım.', text: 'Doğrulanmış üyeler, emanet ödeme ve uyuşmazlık desteğiyle içiniz rahat alıp satın.', badge: AppBadge('Güven Sistemi', tone: Tone.brand, icon: AppIcons.trustFill, solid: true)),
        const SizedBox(height: 28),
        const SectionHeader('Emanet ödeme nasıl çalışır?', subtitle: 'Para, teslimat onaylanana kadar iki taraf adına korunur.'),
        ResponsiveGrid(
          minItemWidth: 200,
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
                    SizedBox(height: 40, child: Text(s.$3, textAlign: TextAlign.center, maxLines: 2, style: tt.bodySm.copyWith(color: c.textSecondary))),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        if (context.isDesktop) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: verify), const SizedBox(width: 18), Expanded(child: checklist)]) else ...[verify, const SizedBox(height: 18), checklist],
        const SizedBox(height: 18),
        Callout(
          title: 'Uyuşmazlık çözüm merkezi',
          text: 'Teslim aldığın hayvan veya ürün ilandaki gibi değilse kayıt aç; ödeme çözülene kadar havuzda kalır.',
          icon: AppIcons.headset,
          tone: Tone.sky,
          action: FilledButton(onPressed: _dispute, child: const Text('Kayıt Aç')),
        ),
        if (_disputes.isNotEmpty) ...[
          const SizedBox(height: 14),
          Panel(
            title: 'Kayıtların',
            icon: AppIcons.clipboard,
            child: Column(
              children: [
                for (final d in _disputes)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('İlan ${d['no']}  •  ${d['reason']}', style: tt.label.copyWith(color: c.textStrong)), Text(d['text']!, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textSecondary))])),
                        const SizedBox(width: 10),
                        const AppBadge('Açık', tone: Tone.warning),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text('Emanet hizmeti yayına alınırken lisanslı bir ödeme kuruluşu üzerinden sunulacaktır.', style: tt.caption.copyWith(color: c.textMuted)),
      ],
    );
  }
}
