import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_theme.dart';

class FeedMarketScreen extends StatefulWidget {
  const FeedMarketScreen({super.key});

  @override
  State<FeedMarketScreen> createState() => _FeedMarketScreenState();
}

class _FeedMarketScreenState extends State<FeedMarketScreen> {
  int _selectedTab = 0; // 0: Yem, 1: Tarımsal Ürün, 2: Diğer
  final Set<String> _favorites = {};

  final List<_FeedProduct> _products = const [
    _FeedProduct(
      id: 'f1',
      category: 0,
      title: 'Süt Yemi (50 kg)',
      unitInfo: '21 Protein • Taze Üretim',
      location: 'Konya / Karatay • 5 km',
      priceText: '650 TL',
      seller: 'Bereket Yem Fabrikası',
      details:
      'Yüksek süt verimli inekler için dengeli enerji ve 21 ham protein oranlı 50 kg çuval yem. 20 çuval üzeri ücretsiz nakliye.',
      imageUrl:
      'https://images.unsplash.com/photo-1574323347407-f5e1ad6d020b?auto=format&fit=crop&w=600&q=80',
    ),
    _FeedProduct(
      id: 'f2',
      category: 0,
      title: 'Arpa (Toptan)',
      unitInfo: 'Toptan • 1 ton',
      location: 'Erzurum / Pasinler • 15 km',
      priceText: '9.500 TL',
      seller: 'Doğu Hububat',
      details:
      'Temiz elenmiş, yeni mahsul yerli yemlik arpa. Dökme veya çuvallı teslimat yapılır.',
      imageUrl:
      'https://images.unsplash.com/photo-1500382017468-9049fed747ef?auto=format&fit=crop&w=600&q=80',
    ),
    _FeedProduct(
      id: 'f3',
      category: 0,
      title: 'Mısır Silajı',
      unitInfo: 'Vakumlu Paket • 1 ton',
      location: 'İzmir / Ödemiş • 12 km',
      priceText: '3.000 TL',
      seller: 'Ege Silaj & Yem',
      details:
      'Yüksek daneli birinci sınıf süt mısırı silajı. 500 kg ve 1 tonluk vakumlu balya seçenekleriyle.',
      imageUrl:
      'https://images.unsplash.com/photo-1500937386664-56d1dfef3854?auto=format&fit=crop&w=600&q=80',
    ),
    _FeedProduct(
      id: 'f4',
      category: 1,
      title: 'Kuru Yonca Balyası (1. Biçim)',
      unitInfo: '25 kg Balya • Yaprağı Bol',
      location: 'Aksaray / Eskil • 18 km',
      priceText: '135 TL',
      seller: 'Orta Anadolu Çiftliği',
      details:
      'Yağmur yememiş, rengi yeşil, yüksek proteinli 1. biçim yonca balyası. Tır bazlı sevkiyat mevcuttur.',
      imageUrl:
      'https://images.unsplash.com/photo-1500382017468-9049fed747ef?auto=format&fit=crop&w=600&q=80',
    ),
    _FeedProduct(
      id: 'f5',
      category: 1,
      title: 'Sertifikalı Buğday Tohumu',
      unitInfo: '50 kg Çuval • İlaçlı',
      location: 'Ankara / Haymana • 22 km',
      priceText: '1.150 TL',
      seller: 'Polatlı Tohumculuk',
      details:
      'Soğuğa ve kuraklığa dayanıklı, yüksek verimli sertifikalı ekmeklik buğday tohumu.',
      imageUrl:
      'https://images.unsplash.com/photo-1574323347407-f5e1ad6d020b?auto=format&fit=crop&w=600&q=80',
    ),
    _FeedProduct(
      id: 'f6',
      category: 2,
      title: 'Organik Hayvan Gübresi (Yanmış)',
      unitInfo: '1 Ton • Elenmiş',
      location: 'Bursa / Karacabey • 9 km',
      priceText: '1.400 TL',
      seller: 'Yeşil Ova Çiftliği',
      details:
      'Tam fermente olmuş, yabancı ot tohumundan arındırılmış sera ve bahçe kullanımına uygun gübre.',
      imageUrl:
      'https://images.unsplash.com/photo-1500937386664-56d1dfef3854?auto=format&fit=crop&w=600&q=80',
    ),
  ];

  void _openProductDetail(_FeedProduct item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.title,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              item.priceText,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${item.seller}  •  ${item.location}',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              item.details,
              style: const TextStyle(fontSize: 14, height: 1.45),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${item.seller} ile iletişim kuruldu.'),
                    backgroundColor: const Color(0xFF0E4529),
                  ),
                );
              },
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
              label: const Text('Satıcıya Mesaj Gönder'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible =
    _products.where((p) => p.category == _selectedTab).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Yem ve Ürün Pazarı',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: Row(
              children: [
                _FeedTab(
                  label: 'Yem',
                  active: _selectedTab == 0,
                  onTap: () => setState(() => _selectedTab = 0),
                ),
                const SizedBox(width: 8),
                _FeedTab(
                  label: 'Tarımsal Ürün',
                  active: _selectedTab == 1,
                  onTap: () => setState(() => _selectedTab = 1),
                ),
                const SizedBox(width: 8),
                _FeedTab(
                  label: 'Diğer',
                  active: _selectedTab == 2,
                  onTap: () => setState(() => _selectedTab = 2),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: visible.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) {
                final item = visible[index];
                final fav = _favorites.contains(item.id);
                return InkWell(
                  onTap: () => _openProductDetail(item),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 96,
                            height: 86,
                            child: CachedNetworkImage(
                              imageUrl: item.imageUrl,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) => Container(
                                color: AppColors.primarySoft,
                                child: Icon(
                                  Icons.grass_rounded,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        if (fav) {
                                          _favorites.remove(item.id);
                                        } else {
                                          _favorites.add(item.id);
                                        }
                                      });
                                    },
                                    child: Icon(
                                      fav
                                          ? Icons.favorite_rounded
                                          : Icons.favorite_border_rounded,
                                      size: 20,
                                      color: fav
                                          ? AppColors.danger
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.unitInfo,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 3),
                                  Expanded(
                                    child: Text(
                                      item.location,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                item.priceText,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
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
        ],
      ),
    );
  }
}

class _FeedTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _FeedTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AppColors.primary : AppColors.inputFill,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: active ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedProduct {
  final String id;
  final int category;
  final String title;
  final String unitInfo;
  final String location;
  final String priceText;
  final String seller;
  final String details;
  final String imageUrl;

  const _FeedProduct({
    required this.id,
    required this.category,
    required this.title,
    required this.unitInfo,
    required this.location,
    required this.priceText,
    required this.seller,
    required this.details,
    required this.imageUrl,
  });
}