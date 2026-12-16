import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_theme.dart';

class LogisticsNetworkScreen extends StatefulWidget {
  const LogisticsNetworkScreen({super.key});

  @override
  State<LogisticsNetworkScreen> createState() => _LogisticsNetworkScreenState();
}

class _LogisticsNetworkScreenState extends State<LogisticsNetworkScreen> {
  int _selectedTab = 0; // 0: Hayvan Nakli, 1: Ürün Nakli
  String _selectedProvince = 'Tümü';

  final List<String> _provinces = const [
    'Tümü',
    'Konya',
    'Erzurum',
    'Ankara',
    'Kars',
    'İzmir',
  ];

  final List<_TransportListing> _vehicles = const [
    _TransportListing(
      isAnimal: true,
      title: 'Kamyonet (1-10 büyükbaş)',
      province: 'Konya',
      location: 'Konya / Karatay • 12 km',
      priceText: 'Günlük 5.000 TL',
      driver: 'Murat Nakliyat',
      phone: '0532 600 10 20',
      features: 'Rampa sistemli, havalandırmalı canlı hayvan kasası',
      imageUrl:
      'https://images.unsplash.com/photo-1601584115197-04ecc0da31d7?auto=format&fit=crop&w=600&q=80',
    ),
    _TransportListing(
      isAnimal: true,
      title: 'Tır (Büyükbaş - Uzun Yol)',
      province: 'Erzurum',
      location: 'Erzurum / Yakutiye • 25 km',
      priceText: 'Günlük 12.000 TL',
      driver: 'Anadolu Canlı Hayvan Lojistik',
      phone: '0533 610 20 30',
      features: 'Çift katlı, su sistemli, 81 il arası belgeli nakliye',
      imageUrl:
      'https://images.unsplash.com/photo-1586528116311-ad8dd3c8310d?auto=format&fit=crop&w=600&q=80',
    ),
    _TransportListing(
      isAnimal: true,
      title: 'Kamyonet (Küçükbaş)',
      province: 'Kars',
      location: 'Kars / Merkez • 18 km',
      priceText: 'Günlük 3.500 TL',
      driver: 'Doğu Lojistik',
      phone: '0535 620 30 40',
      features: '60 başa kadar koyun/keçi taşıma kapasitesi',
      imageUrl:
      'https://images.unsplash.com/photo-1601584115197-04ecc0da31d7?auto=format&fit=crop&w=600&q=80',
    ),
    _TransportListing(
      isAnimal: false,
      title: 'Açık Kasa Kamyon (Yem & Balya)',
      province: 'Ankara',
      location: 'Ankara / Polatlı • 14 km',
      priceText: 'Günlük 6.000 TL',
      driver: 'Bereket Taşımacılık',
      phone: '0536 630 40 50',
      features: '500 balya veya 15 ton hububat/yem taşıma kapasitesi',
      imageUrl:
      'https://images.unsplash.com/photo-1586528116311-ad8dd3c8310d?auto=format&fit=crop&w=600&q=80',
    ),
    _TransportListing(
      isAnimal: false,
      title: 'Tenteli Tır (Tarımsal Ürün)',
      province: 'İzmir',
      location: 'İzmir / Kemalpaşa • 20 km',
      priceText: 'Günlük 11.500 TL',
      driver: 'Ege Tarım Lojistik',
      phone: '0537 640 50 60',
      features: '25 ton kapasiteli, sigortalı şehirler arası sevkiyat',
      imageUrl:
      'https://images.unsplash.com/photo-1601584115197-04ecc0da31d7?auto=format&fit=crop&w=600&q=80',
    ),
  ];

  void _pickProvince() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: _provinces
            .map(
              (p) => ListTile(
            title: Text(p),
            trailing: p == _selectedProvince
                ? Icon(Icons.check_circle, color: AppColors.primary)
                : null,
            onTap: () {
              setState(() => _selectedProvince = p);
              Navigator.pop(ctx);
            },
          ),
        )
            .toList(),
      ),
    );
  }

  void _openBookingSheet(_TransportListing v) {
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
              v.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              v.priceText,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${v.driver}  •  ${v.location}',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              v.features,
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${v.driver} (${v.phone}) aranıyor...'),
                    backgroundColor: const Color(0xFF0E4529),
                  ),
                );
              },
              icon: const Icon(Icons.phone_rounded, size: 19),
              label: Text('Nakliyeciyi Ara (${v.phone})'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _vehicles.where((v) {
      final matchesTab = _selectedTab == 0 ? v.isAnimal : !v.isAnimal;
      final matchesProv =
          _selectedProvince == 'Tümü' || v.province == _selectedProvince;
      return matchesTab && matchesProv;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Nakliye Ağı',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    _LogTab(
                      label: 'Hayvan Nakli',
                      active: _selectedTab == 0,
                      onTap: () => setState(() => _selectedTab = 0),
                    ),
                    _LogTab(
                      label: 'Ürün Nakli',
                      active: _selectedTab == 1,
                      onTap: () => setState(() => _selectedTab = 1),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: _pickProvince,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppColors.inputFill,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Konum:',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _selectedProvince,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Icon(Icons.keyboard_arrow_down_rounded),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) {
                final v = list[index];
                return InkWell(
                  onTap: () => _openBookingSheet(v),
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
                            height: 82,
                            child: CachedNetworkImage(
                              imageUrl: v.imageUrl,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) => Container(
                                color: AppColors.primarySoft,
                                child: Icon(
                                  Icons.local_shipping_rounded,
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
                              Text(
                                v.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 2),
                                  Expanded(
                                    child: Text(
                                      v.location,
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
                                v.priceText,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => _openBookingSheet(v),
                          icon: Icon(
                            Icons.phone_in_talk_rounded,
                            color: AppColors.primary,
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

class _LogTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _LogTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active ? AppColors.primary : Colors.transparent,
                width: 2.5,
              ),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _TransportListing {
  final bool isAnimal;
  final String title;
  final String province;
  final String location;
  final String priceText;
  final String driver;
  final String phone;
  final String features;
  final String imageUrl;

  const _TransportListing({
    required this.isAnimal,
    required this.title,
    required this.province,
    required this.location,
    required this.priceText,
    required this.driver,
    required this.phone,
    required this.features,
    required this.imageUrl,
  });
}