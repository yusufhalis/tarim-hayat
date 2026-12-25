import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/app_state.dart';
import '../app/icons.dart';
import '../app/sheet_import.dart';
import '../data/data.dart';
import '../widgets/form_dialog.dart';
import '../widgets/listing_widgets.dart';
import '../widgets/ui.dart';
import 'auth.dart' show showToast;
import 'markets.dart' show EmptyState;

/// Profil: ilanlarım, favoriler, ayarlar.
class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  int _tab = 0;
  final Set<int> _on = <int>{0, 1, 2};

  Future<void> _edit(UserProfile p) async {
    final v = await showFormDialog(
      context,
      title: 'Profili Düzenle',
      subtitle: 'Diğer üyeler bu bilgileri görür',
      icon: AppIcons.edit,
      submit: 'Kaydet',
      fields: [
        FieldSpec('name', 'Ad soyad', initial: p.name, validator: (s) => s.length < 3 ? 'En az 3 harf yaz' : null),
        FieldSpec('role', 'Rol', initial: p.role, options: const ['Bireysel Üretici', 'Büyük Çiftlik', 'Alıcı', 'Çoban', 'Veteriner', 'Nakliyeci', 'Bayi'], half: true),
        FieldSpec('place', 'Konum', initial: p.place, hint: 'İl / İlçe', half: true),
        FieldSpec('about', 'Hakkında', initial: p.about, hint: 'İşletmeni birkaç cümleyle anlat', lines: 3, required: false),
      ],
    );
    if (v == null || !mounted) {
      return;
    }
    ref.read(profileProvider.notifier).save(UserProfile(name: v['name']!, role: v['role']!, place: v['place']!, about: v['about']!));
    showToast(context, 'Profilin güncellendi.');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final favs = ref.watch(favoritesProvider);
    final profile = ref.watch(profileProvider);
    final mine = [...sessionListings, ...sampleListings.where((l) => l.seller == 'Mehmet Yılmaz')];
    final favItems = allListings.where((l) => favs.contains(l.id)).toList();

    final header = ClipRRect(
      borderRadius: ThRadius.brXl,
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.surface, border: Border.all(color: c.border), borderRadius: ThRadius.brXl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 150, child: AppImage(Img.steppe)),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Wrap(
                spacing: 18,
                runSpacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  InitialsAvatar(profile.name, size: 84, verified: true),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(profile.name, style: tt.h2),
                      const SizedBox(height: 4),
                      Text('${profile.role}  •  ${profile.place}', style: tt.body.copyWith(color: c.textSecondary)),
                      if (profile.about.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: Text(profile.about, style: tt.bodySm.copyWith(color: c.textSecondary))),
                      ],
                      const SizedBox(height: 8),
                      const Wrap(spacing: 6, runSpacing: 6, children: [AppBadge('Kimlik onaylı', tone: Tone.success, icon: AppIcons.checkCircle), AppBadge('ÇKS kayıtlı', icon: AppIcons.verified), AppBadge('4,9 puan', tone: Tone.gold, icon: AppIcons.star)]),
                    ],
                  ),
                  OutlinedButton.icon(onPressed: () => _edit(profile), icon: const Icon(AppIcons.edit, size: 17), label: const Text('Profili Düzenle')),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final body = switch (_tab) {
      0 => ResponsiveGrid(minItemWidth: 420, maxColumns: 2, children: [for (final l in mine) ListingRowCard(l)]),
      1 => favItems.isEmpty
          ? EmptyState(title: 'Henüz favorin yok', text: 'Beğendiğin ilanlardaki kalbe dokun, burada görünsün.', icon: AppIcons.heart, action: FilledButton(onPressed: () => context.go('/ilanlar/hayvan'), child: const Text('İlanlara Göz At')))
          : ResponsiveGrid(minItemWidth: 238, maxColumns: 4, children: [for (final l in favItems) ListingCard(l)]),
      _ => Panel(
          title: 'Ayarlar',
          icon: AppIcons.gear,
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: context.isDark,
                onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(),
                title: Text('Gece modu', style: tt.label),
                subtitle: Text('Koyu temayı kullan', style: tt.caption.copyWith(color: c.textMuted)),
              ),
              for (final (i, (t, s)) in const [('Mesaj bildirimleri', 'Yeni mesaj ve teklifler'), ('Aşı hatırlatmaları', 'Takvimindeki yaklaşan işler'), ('Fiyat düşüşü', 'Favori ilanlarındaki değişiklikler'), ('Haftalık piyasa bülteni', 'E-posta ile özet')].indexed)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _on.contains(i),
                  onChanged: (v) => setState(() => v ? _on.add(i) : _on.remove(i)),
                  title: Text(t, style: tt.label),
                  subtitle: Text(s, style: tt.caption.copyWith(color: c.textMuted)),
                ),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => context.go('/'), icon: const Icon(AppIcons.signOut, size: 18), label: const Text('Çıkış Yap'))),
            ],
          ),
        ),
    };

    return PageBody(
      children: [
        header,
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 150,
          maxColumns: 4,
          children: [
            StatTile(label: 'Yayındaki ilan', value: '${mine.length}', icon: AppIcons.listings),
            const StatTile(label: 'Aylık görüntülenme', value: '1.284', icon: AppIcons.eye, tone: Tone.sky, delta: 12.4),
            const StatTile(label: 'Gelen teklif', value: '9', icon: AppIcons.handCoins, tone: Tone.gold),
            StatTile(label: 'Favori ilan', value: '${favs.length}', icon: AppIcons.heart, tone: Tone.danger),
          ],
        ),
        const SizedBox(height: 24),
        Align(alignment: Alignment.centerLeft, child: PillTabs(labels: const ['İlanlarım', 'Favoriler', 'Ayarlar'], index: _tab, onChanged: (i) => setState(() => _tab = i))),
        const SizedBox(height: 18),
        body,
      ],
    );
  }
}

/// Kurumsal işletme paneli ve toplu ilan yükleme.
class OrganizationPage extends StatefulWidget {
  const OrganizationPage({super.key});

  @override
  State<OrganizationPage> createState() => _OrganizationPageState();
}

class _OrganizationPageState extends State<OrganizationPage> {
  final _team = <(String, String, bool)>[('Mehmet Yılmaz', 'Sahip', true), ('Zeynep Kara', 'Yönetici', true), ('Emre Doğan', 'Editör', true), ('Fatma Şen', 'İzleyici', true)];
  final _files = <(String, String, bool)>[('kasim_stok.xlsx', '124 ilan aktarıldı', true), ('duveler.csv', '3 satırda eksik bilgi', false)];

  Tone _roleTone(String r) => switch (r) { 'Sahip' => Tone.gold, 'Yönetici' => Tone.brand, 'Editör' => Tone.sky, _ => Tone.neutral };

  Future<void> _invite() async {
    final v = await showFormDialog(
      context,
      title: 'Üye Davet Et',
      subtitle: 'Ekibine katılacak kişinin bilgileri',
      icon: AppIcons.users,
      submit: 'Ekibe Ekle',
      fields: [
        const FieldSpec('name', 'Ad soyad', hint: 'Ayşe Kaya'),
        FieldSpec('mail', 'E-posta', hint: 'ornek@eposta.com', keyboard: TextInputType.emailAddress, half: true, validator: (s) => RegExp(r'^\S+@\S+\.\S+$').hasMatch(s) ? null : 'Geçerli bir e-posta yaz'),
        const FieldSpec('role', 'Yetki', options: ['İzleyici', 'Editör', 'Yönetici'], half: true),
      ],
    );
    if (v == null || !mounted) {
      return;
    }
    setState(() => _team.add((v['name']!, v['role']!, false)));
    showToast(context, '${v['name']} davet listesine eklendi.');
  }

  Future<void> _import() async {
    final SheetData? data;
    try {
      data = await pickSheet();
    } on Object {
      if (mounted) {
        showToast(context, 'Dosya okunamadı. Excel (.xlsx) veya CSV dosyası seç.', icon: AppIcons.warning);
      }
      return;
    }
    if (data == null || !mounted) {
      return;
    }
    final sheet = data;
    final ok = await showDialog<bool>(context: context, builder: (context) => _ImportPreview(sheet));
    if (ok != true || !mounted) {
      return;
    }
    setState(() => _files.insert(0, (sheet.name, '${sheet.rows.length} satır taslak olarak alındı', sheet.missing == 0)));
    showToast(context, '${sheet.rows.length} satır taslaklara eklendi.', icon: AppIcons.upload);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final team = Panel(
      title: 'Ekip ve yetkiler',
      icon: AppIcons.users,
      trailing: OutlinedButton(onPressed: _invite, child: const Text('Üye Davet Et')),
      child: Column(
        children: [
          for (final (n, r, joined) in _team)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(children: [InitialsAvatar(n), const SizedBox(width: 12), Expanded(child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong))), if (!joined) ...[const AppBadge('Davet bekliyor', tone: Tone.warning), const SizedBox(width: 6)], AppBadge(r, tone: _roleTone(r))]),
            ),
        ],
      ),
    );
    final bulk = Panel(
      title: 'Toplu ilan yükleme',
      icon: AppIcons.xls,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HoverCard(
            onTap: _import,
            lift: 0,
            color: c.brandSoft,
            borderColor: c.brandSoftBorder,
            padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
            child: Column(
              children: [
                Icon(AppIcons.upload, size: 42, color: c.brandText),
                const SizedBox(height: 10),
                Text('Excel veya CSV dosyanı seç', textAlign: TextAlign.center, style: tt.title.copyWith(color: c.textStrong)),
                const SizedBox(height: 4),
                Text('İlk satır sütun başlığı olmalı: Başlık, Fiyat, İl, İlçe', textAlign: TextAlign.center, style: tt.bodySm.copyWith(color: c.textSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final (f, s, ok) in _files)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Icon(f.endsWith('csv') ? AppIcons.csv : AppIcons.xls, color: c.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(f, style: tt.label), Text(s, style: tt.caption.copyWith(color: c.textMuted))])),
                  AppBadge(ok ? 'Tamamlandı' : 'Kontrol et', tone: ok ? Tone.success : Tone.warning),
                ],
              ),
            ),
        ],
      ),
    );
    return PageBody(
      children: [
        const PageHeader(title: 'Kurumsal Panel', subtitle: 'Çiftlik, kooperatif ve bayi hesapları', icon: AppIcons.buildings),
        ResponsiveGrid(
          minItemWidth: 150,
          maxColumns: 4,
          children: [
            const StatTile(label: 'Aktif ilan', value: '148', icon: AppIcons.listings, delta: 8.2),
            const StatTile(label: 'Aylık satış', value: '2,4 Mn TL', icon: AppIcons.wallet, delta: 11.6, tone: Tone.success),
            const StatTile(label: 'Bekleyen teklif', value: '27', icon: AppIcons.handCoins, tone: Tone.gold),
            StatTile(label: 'Ekip üyesi', value: '${_team.where((m) => m.$3).length}', icon: AppIcons.users, tone: Tone.sky),
          ],
        ),
        const SizedBox(height: 18),
        if (context.isDesktop) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: bulk), const SizedBox(width: 18), Expanded(child: team)]) else ...[bulk, const SizedBox(height: 18), team],
      ],
    );
  }
}

/// Seçilen tablo dosyasının önizlemesi.
class _ImportPreview extends StatelessWidget {
  const _ImportPreview(this.sheet);

  final SheetData sheet;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return AppDialog(
      title: 'Dosya Önizleme',
      subtitle: sheet.name,
      icon: AppIcons.xls,
      width: 640,
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Vazgeç')),
        FilledButton(onPressed: sheet.rows.isEmpty ? null : () => Navigator.of(context).pop(true), child: Text('${sheet.rows.length} Satırı Al')),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [AppBadge('${sheet.rows.length} satır', icon: AppIcons.rows), AppBadge('${sheet.header.length} sütun', tone: Tone.sky), if (sheet.missing > 0) AppBadge('${sheet.missing} satırda eksik bilgi', tone: Tone.warning, icon: AppIcons.warning)]),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 22,
              horizontalMargin: 4,
              columns: [for (final h in sheet.header) DataColumn(label: Text(h))],
              rows: [
                for (final r in sheet.rows.take(6))
                  DataRow(cells: [for (final v in r) DataCell(ConstrainedBox(constraints: const BoxConstraints(maxWidth: 200), child: Text(v.isEmpty ? '—' : v, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: v.isEmpty ? c.danger : c.text))))]),
              ],
            ),
          ),
          if (sheet.rows.length > 6) Padding(padding: const EdgeInsets.only(top: 10), child: Text('+${sheet.rows.length - 6} satır daha', style: tt.caption.copyWith(color: c.textMuted))),
        ],
      ),
    );
  }
}

/// Yardım merkezi.
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  static const _faq = <(String, String)>[
    ('Nasıl ilan verebilirim?', 'Sol menüdeki "İlan Ver" düğmesine bas. Bilgileri gir, fotoğraflarını ekle, konumunu işaretle ve yayınla.'),
    ('Telefon numaram görünür mü?', 'Hayır. Numaran gizlidir; yalnızca sen izin verirsen üye girişi yapan kişilere gösterilir.'),
    ('Emanet ödeme nedir?', 'Alıcının ödemesi, teslimat onaylanana kadar havuzda bekler. Onay gelince satıcıya aktarılır.'),
    ('ÇKS rozetini nasıl alırım?', 'Güven Sistemi sayfasından ÇKS belgeni yükle. İncelendikten sonra profilinde rozet görünür.'),
    ('Sürü kayıtlarımı dışa aktarabilir miyim?', 'Evet. Sürü Yönetimi sayfasından PDF ve Excel raporunu indirebilirsin.'),
  ];

  Future<void> _support(BuildContext context, {required bool live}) async {
    final v = await showFormDialog(
      context,
      title: live ? 'Canlı Destek' : 'Bize Yaz',
      subtitle: live ? 'Hafta içi 09:00 – 18:00' : 'Sorununu ayrıntılı anlat',
      icon: live ? AppIcons.headset : AppIcons.envelope,
      submit: 'Talep Oluştur',
      fields: const [
        FieldSpec('topic', 'Konu', options: ['İlan verme', 'Ödeme ve emanet', 'Hesap ve giriş', 'Sürü yönetimi', 'Diğer']),
        FieldSpec('text', 'Mesajın', hint: 'Nasıl yardımcı olabiliriz?', lines: 4),
      ],
    );
    if (v != null && context.mounted) {
      showToast(context, '"${v['topic']}" konulu destek talebin oluşturuldu.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return PageBody(
      maxWidth: 1000,
      children: [
        const PageHeader(title: 'Yardım Merkezi', subtitle: 'Sık sorulan sorular ve destek', icon: AppIcons.help),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: Column(
              children: [
                for (final (i, (q, a)) in _faq.indexed)
                  ExpansionTile(
                    initiallyExpanded: i == 0,
                    title: Text(q, style: tt.title.copyWith(color: c.textStrong)),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    expandedAlignment: Alignment.centerLeft,
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [Text(a, style: tt.body.copyWith(color: c.textSecondary))],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          minItemWidth: 260,
          maxColumns: 3,
          children: [
            CategoryTile(icon: AppIcons.headset, label: 'Canlı destek', subtitle: 'Hafta içi 09:00 – 18:00', onTap: () => _support(context, live: true)),
            CategoryTile(icon: AppIcons.envelope, label: 'E-posta', subtitle: 'Bize yaz', onTap: () => _support(context, live: false)),
            CategoryTile(icon: AppIcons.trust, label: 'Güven Sistemi', subtitle: 'Emanet ve doğrulama', onTap: () => context.go('/guven-sistemi')),
          ],
        ),
      ],
    );
  }
}

class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const TarimLogoMark(size: 72),
              const SizedBox(height: 20),
              Text('Bu tarla boş', style: context.tt.h1),
              const SizedBox(height: 8),
              Text('Aradığın sayfayı bulamadık.', style: context.tt.body.copyWith(color: context.c.textSecondary)),
              const SizedBox(height: 22),
              FilledButton(onPressed: () => context.go('/'), child: const Text('Ana Sayfaya Dön')),
            ],
          ),
        ),
      ),
    );
  }
}
