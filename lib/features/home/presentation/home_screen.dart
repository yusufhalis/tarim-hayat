import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/theme/theme_provider.dart';
import 'package:mobile/core/widgets/tarim_logo.dart';
import 'package:mobile/features/marketplace/domain/listing_model.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _selectedLocation = 'Türkiye Geneli';

  final List<String> _locations = const [
    'Türkiye Geneli',
    'Erzurum / Tümü',
    'Konya / Tümü',
    'Ankara / Tümü',
    'İzmir / Tümü',
    'Kars / Tümü',
    'Balıkesir / Tümü',
    'Şanlıurfa / Tümü',
  ];

  final List<_CategoryItem> _categories = const [
    _CategoryItem('Hayvan\nAlım-Satım', Icons.pets_rounded, '/livestock'),
    _CategoryItem(
        'Çoban\nİlanları', Icons.person_search_rounded, '/shepherd-jobs'),
    _CategoryItem(
        'Tarım Makinesi\nPazarı', Icons.agriculture_rounded, '/machinery'),
    _CategoryItem('Kiralama\nHizmetleri', Icons.key_rounded, '/rentals'),
    _CategoryItem('Yem ve Ürün\nPazarı', Icons.grass_rounded, '/feed-market'),
    _CategoryItem('Veteriner\nHizmetleri', Icons.medical_services_rounded,
        '/vet-services'),
    _CategoryItem('Nakliye Ağı', Icons.local_shipping_rounded, '/logistics'),
    _CategoryItem('Tüm\nKategoriler', Icons.grid_view_rounded, 'ALL'),
  ];

  void _pickLocation() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 16),
          itemCount: _locations.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (_, i) {
            final loc = _locations[i];
            final selected = loc == _selectedLocation;
            return ListTile(
              leading: Icon(
                Icons.location_on_outlined,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
              title: Text(
                loc,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.primary : AppColors.textPrimary,
                ),
              ),
              trailing: selected
                  ? Icon(Icons.check_circle, color: AppColors.primary)
                  : null,
              onTap: () {
                setState(() => _selectedLocation = loc);
                Navigator.pop(ctx);
              },
            );
          },
        );
      },
    );
  }

  void _openAllModulesSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tüm Modüller ve Hizmetler',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primarySoft,
                child: Icon(
                  Icons.health_and_safety_rounded,
                  color: AppColors.primary,
                ),
              ),
              title: const Text(
                'Hayvan Sağlık ve Kayıt Modülü',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text('Küpe no, aşı takvimi, süt verimi ve gider'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(ctx);
                context.push('/herd-health');
              },
            ),
            ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primarySoft,
                child: Icon(
                  Icons.account_balance_rounded,
                  color: AppColors.primary,
                ),
              ),
              title: const Text('Çiftçi Finansmanı'),
              subtitle: const Text('Kredi, hibe, tarım sigortası, maliyet'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(ctx);
                _showComingSoon('Çiftçi Finansmanı');
              },
            ),
            ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primarySoft,
                child: Icon(Icons.school_rounded, color: AppColors.primary),
              ),
              title: const Text('Eğitim ve Danışmanlık'),
              subtitle: const Text('Online eğitimler ve uzman desteği'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(ctx);
                _showComingSoon('Eğitim ve Danışmanlık');
              },
            ),
            ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primarySoft,
                child: Icon(
                  Icons.verified_user_rounded,
                  color: AppColors.primary,
                ),
              ),
              title: const Text('Güven Sistemi'),
              subtitle: const Text('Onaylı kullanıcı, emanet ödeme ve destek'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(ctx);
                _showComingSoon('Güven Sistemi');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showComingSoon(String title) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$title ekranı sıradaki aşamada eklenecek.'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF0E4529),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final featured = mockLivestockListings.take(4).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // Üst Logo, Tema Butonu, Bildirim ve Konum Çubuğu
            SliverToBoxAdapter(
              child: Container(
                color: AppColors.surface,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const TarimLogoMark(size: 32),
                        const SizedBox(width: 8),
                        const TarimWordmark(fontSize: 20),
                        const Spacer(),
                        InkWell(
                          onTap: () =>
                              ref.read(themeModeProvider.notifier).toggle(),
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.border,
                                width: 0.8,
                              ),
                            ),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              transitionBuilder: (child, anim) =>
                                  RotationTransition(
                                    turns: anim,
                                    child: FadeTransition(
                                      opacity: anim,
                                      child: child,
                                    ),
                                  ),
                              child: Icon(
                                isDark
                                    ? Icons.light_mode_rounded
                                    : Icons.dark_mode_rounded,
                                key: ValueKey(isDark),
                                size: 19,
                                color: isDark
                                    ? AppColors.warning
                                    : AppColors.primaryDark,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          onPressed: () => context.push('/herd-health'),
                          tooltip: 'Hayvan Sağlık Modülü',
                          icon: Icon(
                            Icons.health_and_safety_outlined,
                            color: AppColors.primaryDark,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        IconButton(
                          onPressed: () => _showComingSoon('Bildirimler'),
                          icon: Icon(
                            Icons.notifications_rounded,
                            color: AppColors.primaryDark,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    InkWell(
                      onTap: _pickLocation,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              size: 16,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _selectedLocation,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () => context.push('/livestock'),
                      child: Container(
                        height: 46,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: AppColors.inputFill,
                          borderRadius: BorderRadius.circular(12),
                          border: isDark
                              ? Border.all(color: AppColors.border, width: 0.8)
                              : null,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.search_rounded,
                              color: AppColors.textSecondary,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'İlan, ürün, hizmet veya kategori ara...',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Ana Vitrin Kartı (Hero Banner)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: GestureDetector(
                  onTap: () => context.push('/livestock'),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      height: 128,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CachedNetworkImage(
                            imageUrl:
                            'https://images.unsplash.com/photo-1500595046743-cd271d694d30?auto=format&fit=crop&w=900&q=80',
                            fit: BoxFit.cover,
                            errorWidget: (_, _, _) =>
                                Container(color: const Color(0xFF0E4529)),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                                  const Color(0xFF0B2416)
                                      .withValues(alpha: 0.92),
                                  const Color(0xFF0B2416)
                                      .withValues(alpha: 0.45),
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  'Hayvan Alım-Satımı',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Büyükbaş, küçükbaş, damızlık, süt hayvanı, besilik ve kurbanlık ilanları burada!',
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.90),
                                          fontSize: 12,
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(
                                      Icons.arrow_forward_rounded,
                                      color: Colors.white,
                                      size: 22,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // 8'li Kategori Izgarası
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _categories.length,
                    gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 6,
                      childAspectRatio: 0.84,
                    ),
                    itemBuilder: (context, index) {
                      final cat = _categories[index];
                      return InkWell(
                        onTap: () {
                          if (cat.route == 'ALL') {
                            _openAllModulesSheet();
                          } else if (cat.route != null) {
                            context.push(cat.route!);
                          } else {
                            _showComingSoon(cat.label.replaceAll('\n', ' '));
                          }
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(14),
                                border: isDark
                                    ? Border.all(
                                  color: AppColors.primary
                                      .withValues(alpha: 0.22),
                                )
                                    : null,
                              ),
                              child: Icon(
                                cat.icon,
                                color: isDark
                                    ? AppColors.primaryDark
                                    : AppColors.primary,
                                size: 24,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              cat.label,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                height: 1.2,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),

            // Öne Çıkan İlanlar Başlığı
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Öne Çıkan İlanlar',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => context.push('/livestock'),
                      child: Text(
                        'Tümünü Gör >',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Öne Çıkan İlan Kartları
            SliverToBoxAdapter(
              child: SizedBox(
                height: 214,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: featured.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final item = featured[index];
                    return GestureDetector(
                      onTap: () => context.push('/listing-detail', extra: item),
                      child: Container(
                        width: 172,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              height: 92,
                              width: double.infinity,
                              child: CachedNetworkImage(
                                imageUrl: item.images.first,
                                fit: BoxFit.cover,
                                errorWidget: (_, _, _) => Container(
                                  color: AppColors.primarySoft,
                                  child: Icon(
                                    Icons.image_outlined,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item.priceText,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.location_on_outlined,
                                        size: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                      const SizedBox(width: 2),
                                      Expanded(
                                        child: Text(
                                          item.location,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryItem {
  final String label;
  final IconData icon;
  final String? route;
  const _CategoryItem(this.label, this.icon, this.route);
}