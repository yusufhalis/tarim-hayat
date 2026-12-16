import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/tarim_logo.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  void _openAuthSheet(BuildContext context, {required bool isRegister}) {
    final phoneController = TextEditingController();
    final passController = TextEditingController();
    final nameController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                isRegister ? 'Hesap Oluştur' : 'Giriş Yap',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isRegister
                    ? 'Türkiye genelinde güvenli tarım ve hayvancılık ağına katılın.'
                    : 'Telefon numaranız ve şifrenizle hesabınıza erişin.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              if (isRegister) ...[
                _AuthInput(
                  controller: nameController,
                  hint: 'Ad Soyad',
                  icon: Icons.person_outline,
                ),
                const SizedBox(height: 12),
              ],
              _AuthInput(
                controller: phoneController,
                hint: '05XX XXX XX XX',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 12),
              _AuthInput(
                controller: passController,
                hint: 'Şifre',
                icon: Icons.lock_outline,
                obscureText: true,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.go('/home');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0E6838),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: Text(isRegister ? 'Kayıt Ol ve Devam Et' : 'Giriş Yap'),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Bire bir gün doğumu mera ve iki inek arka planı
          Image.asset(
            'assets/images/welcome_bg.jpg',
            fit: BoxFit.cover,
            alignment: Alignment.center,
            errorBuilder: (_, _, _) => CachedNetworkImage(
              imageUrl:
              'https://images.unsplash.com/photo-1500595046743-cd271d694d30?auto=format&fit=crop&w=1080&q=80',
              fit: BoxFit.cover,
            ),
          ),

          // Üst gökyüzünü hafif aydınlatıp yazıyı netleştiren, en altta okunabilirlik sağlayan ince geçiş
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.28, 0.55, 0.82, 1.0],
                colors: [
                  const Color(0xFFEFF3F2).withValues(alpha: 0.42),
                  const Color(0xFFF6F6F2).withValues(alpha: 0.16),
                  Colors.transparent,
                  const Color(0xFF0A2414).withValues(alpha: 0.18),
                  const Color(0xFF071A0E).withValues(alpha: 0.52),
                ],
              ),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  const SizedBox(height: 30),

                  // Bire Bir Dairesel İnek & Yaprak Logosu (Giriş ekranında daima koyu yeşil)
                  const TarimLogoMark(size: 112, forceLight: true),
                  const SizedBox(height: 12),

                  // TarımHayat Başlık (Giriş ekranında daima koyu)
                  const TarimWordmark(fontSize: 38, forceLight: true),
                  const SizedBox(height: 6),

                  // Alt Slogan
                  const Text(
                    'Hayvancılık ve Tarımın\nDijital Buluşma Noktası',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16.5,
                      height: 1.32,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF1D241F),
                    ),
                  ),

                  const Spacer(),

                  // Yeşil Hap Şeklinde Giriş Yap Butonu
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () =>
                          _openAuthSheet(context, isRegister: false),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0E6838),
                        foregroundColor: Colors.white,
                        elevation: 2,
                        shadowColor: Colors.black.withValues(alpha: 0.25),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: const Text('Giriş Yap'),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Beyaz Hap Şeklinde Hesap Oluştur Butonu
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () =>
                          _openAuthSheet(context, isRegister: true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF0E6838),
                        elevation: 2,
                        shadowColor: Colors.black.withValues(alpha: 0.20),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: const Text('Hesap Oluştur'),
                    ),
                  ),
                  const SizedBox(height: 26),

                  // En Alt Slogan (Misafir Hızlı Geçiş)
                  GestureDetector(
                    onTap: () => context.go('/home'),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Text(
                        'Tarım, hayvancılık, gelecek...',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthInput extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final bool obscureText;
  final TextInputType? keyboardType;

  const _AuthInput({
    required this.controller,
    required this.hint,
    required this.icon,
    this.obscureText = false,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: AppColors.textSecondary, size: 20),
        filled: true,
        fillColor: AppColors.inputFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
      ),
    );
  }
}