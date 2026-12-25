import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app/icons.dart';
import '../app/shell.dart';
import '../data/data.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';

/// Sol yanda fotoğraf, sağda form bulunan ortak düzen.
class _AuthLayout extends StatelessWidget {
  const _AuthLayout({required this.image, required this.child, this.maxWidth = 440});

  final String image;
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final form = SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: context.gutter, vertical: 32),
      child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child)),
    );
    final photo = Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(child: KenBurns(child: AppImage(image))),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x8006100A), Color(0x3306100A), Color(0xEB06100A)], stops: [0, 0.45, 1]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(44),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(onTap: () => context.go('/'), child: const TarimLogo(height: 46, color: Colors.white)),
              ),
              const Spacer(),
              Text('Hayvancılık ve Tarımın\nDijital Buluşma Noktası', style: tt.displaySm.copyWith(color: Colors.white, fontSize: 42)),
              const SizedBox(height: 14),
              Text('Tarım, hayvancılık, gelecek...', style: tt.bodyLg.copyWith(color: Colors.white.withValues(alpha: 0.82))),
            ],
          ),
        ),
      ],
    );
    return Scaffold(
      backgroundColor: context.c.bg,
      body: Stack(
        children: [
          if (context.isDesktop)
            Row(children: [Expanded(flex: 11, child: photo), Expanded(flex: 9, child: SizedBox.expand(child: Center(child: form)))])
          else
            SafeArea(child: Center(child: form)),
          const Positioned(right: 18, top: 18, child: ThemeToggle()),
        ],
      ),
    );
  }
}

void showToast(BuildContext context, String text, {IconData icon = AppIcons.checkCircle}) {
  final c = context.c;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        width: context.isMobile ? null : 460,
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.surfaceRaised,
        shape: RoundedRectangleBorder(borderRadius: ThRadius.brMd, side: BorderSide(color: c.border)),
        content: Row(
          children: [
            Icon(icon, color: c.brandText, size: 21),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: context.tt.body.copyWith(color: c.text))),
          ],
        ),
      ),
    );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  int _mode = 0;
  bool _hide = true;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return _AuthLayout(
      image: Img.heroGold,
      child: Reveal(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!context.isDesktop) ...[const Align(alignment: Alignment.centerLeft, child: TarimLogo(height: 42)), const SizedBox(height: 30)],
            Text('Tekrar hoş geldin', style: tt.h1),
            const SizedBox(height: 6),
            Text('Hesabına giriş yap, kaldığın yerden devam et.', style: tt.body.copyWith(color: c.textSecondary)),
            const SizedBox(height: 26),
            PillTabs(labels: const ['Telefon', 'E-posta'], index: _mode, expand: true, onChanged: (i) => setState(() => _mode = i)),
            const SizedBox(height: 20),
            if (_mode == 0) ...[
              const FieldLabel('Telefon numarası'),
              TextField(
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(hintText: '05XX XXX XX XX', prefixIcon: Icon(AppIcons.phone, size: 20, color: c.textMuted)),
              ),
              const SizedBox(height: 10),
              Text('Numarana SMS ile tek kullanımlık kod göndereceğiz.', style: tt.caption.copyWith(color: c.textMuted)),
            ] else ...[
              const FieldLabel('E-posta'),
              TextField(
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(hintText: 'ornek@eposta.com', prefixIcon: Icon(AppIcons.envelope, size: 20, color: c.textMuted)),
              ),
              const SizedBox(height: 14),
              const FieldLabel('Şifre'),
              TextField(
                obscureText: _hide,
                decoration: InputDecoration(
                  hintText: 'Şifren',
                  prefixIcon: Icon(AppIcons.lock, size: 20, color: c.textMuted),
                  suffixIcon: IconButton(tooltip: _hide ? 'Şifreyi göster' : 'Şifreyi gizle', onPressed: () => setState(() => _hide = !_hide), icon: Icon(AppIcons.eye, size: 20, color: _hide ? c.textMuted : c.brandText)),
                ),
              ),
            ],
            const SizedBox(height: 22),
            FilledButton(
              onPressed: () => context.go('/ana-sayfa'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
              child: Text(_mode == 0 ? 'Kod Gönder' : 'Giriş Yap'),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(child: Divider(color: c.border)),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('veya', style: tt.caption.copyWith(color: c.textMuted))),
                Expanded(child: Divider(color: c.border)),
              ],
            ),
            const SizedBox(height: 18),
            OutlinedButton(
              onPressed: () => context.go('/ana-sayfa'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: const Text('Üye olmadan gezin'),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Hesabın yok mu?', style: tt.body.copyWith(color: c.textSecondary)),
                TextButton(onPressed: () => context.go('/kayit'), child: const Text('Hesap oluştur')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Text(text, style: context.tt.label.copyWith(color: context.c.text)),
      );
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  static const _roles = <(IconData, String, String)>[
    (AppIcons.barn, 'Bireysel Üretici', 'Çiftçi'),
    (AppIcons.buildings, 'Büyük Çiftlik', 'Kooperatif'),
    (AppIcons.handCoins, 'Alıcı', 'Tüccar, kasap'),
    (AppIcons.shepherd, 'Çoban', 'Tarım işçisi'),
    (AppIcons.vet, 'Veteriner', 'Klinik'),
    (AppIcons.truck, 'Nakliyeci', 'Lojistik'),
    (AppIcons.tractor, 'Bayi', 'Makine, yem'),
  ];

  int _role = 0;
  int _step = 0;
  bool _kvkk = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    return _AuthLayout(
      image: Img.alpine,
      maxWidth: 520,
      child: Reveal(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!context.isDesktop) ...[const Align(alignment: Alignment.centerLeft, child: TarimLogo(height: 42)), const SizedBox(height: 26)],
            Text(_step == 0 ? 'Seni tanıyalım' : 'Bilgilerini gir', style: tt.h1),
            const SizedBox(height: 6),
            Text(_step == 0 ? 'Platformu hangi rolle kullanacaksın?' : '${_roles[_role].$2} hesabı oluşturuyorsun.', style: tt.body.copyWith(color: c.textSecondary)),
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: ThRadius.brPill,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: _step == 0 ? 0.5 : 1),
                duration: ThMotion.slow,
                builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 6, backgroundColor: c.fill, color: c.brandText),
              ),
            ),
            const SizedBox(height: 22),
            if (_step == 0) ...[
              LayoutBuilder(
                builder: (context, k) {
                  final cols = k.maxWidth >= 474 ? 3 : 2;
                  final w = ((k.maxWidth - 12 * (cols - 1)) / cols).floorToDouble();
                  final free = cols - _roles.length % cols;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (var i = 0; i < _roles.length; i++)
                        SizedBox(width: w, height: 142, child: CategoryTile(icon: _roles[i].$1, label: _roles[i].$2, subtitle: _roles[i].$3, selected: i == _role, onTap: () => setState(() => _role = i))),
                      // Son satırda kalan boşluğu ipucu doldurur.
                      Container(
                        width: w * free + 12 * (free - 1),
                        height: 142,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: c.goldSoft, borderRadius: ThRadius.brMd, border: Border.all(color: c.gold.withValues(alpha: 0.35))),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(AppIcons.sparkle, size: 22, color: c.goldText),
                            const SizedBox(height: 8),
                            Text(free > 1 ? 'Emin değil misin? Sana en yakın rolü seç, sonra profilinden değiştirebilirsin.' : 'Rolünü sonra değiştirebilirsin.', style: tt.bodySm.copyWith(color: c.text)),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 22),
              FilledButton(onPressed: () => setState(() => _step = 1), style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)), child: const Text('Devam Et')),
            ] else ...[
              const FieldLabel('Ad soyad'),
              TextField(decoration: InputDecoration(hintText: 'Adın ve soyadın', prefixIcon: Icon(AppIcons.profile, size: 20, color: c.textMuted))),
              const SizedBox(height: 14),
              const FieldLabel('Telefon numarası'),
              TextField(keyboardType: TextInputType.phone, decoration: InputDecoration(hintText: '05XX XXX XX XX', prefixIcon: Icon(AppIcons.phone, size: 20, color: c.textMuted))),
              const SizedBox(height: 14),
              const FieldLabel('E-posta (isteğe bağlı)'),
              TextField(decoration: InputDecoration(hintText: 'ornek@eposta.com', prefixIcon: Icon(AppIcons.envelope, size: 20, color: c.textMuted))),
              const SizedBox(height: 16),
              CheckboxListTile(
                value: _kvkk,
                onChanged: (v) => setState(() => _kvkk = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: Text('KVKK aydınlatma metnini okudum, kişisel verilerimin işlenmesine onay veriyorum.', style: tt.bodySm.copyWith(color: c.textSecondary)),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  OutlinedButton(onPressed: () => setState(() => _step = 0), style: OutlinedButton.styleFrom(minimumSize: const Size(96, 54)), child: const Text('Geri')),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(onPressed: _kvkk ? () => context.go('/ana-sayfa') : null, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)), child: const Text('Hesap Oluştur')),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Zaten üye misin?', style: tt.body.copyWith(color: c.textSecondary)),
                TextButton(onPressed: () => context.go('/giris'), child: const Text('Giriş yap')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
