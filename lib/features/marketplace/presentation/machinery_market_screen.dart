import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_theme.dart';

class MachineryMarketScreen extends StatefulWidget {
  final int initialTab; // 0: Satılık, 1: Kiralık, 2: Tüm İlanlar
  const MachineryMarketScreen({super.key, this.initialTab = 0});

  @override
  State<MachineryMarketScreen> createState() => _MachineryMarketScreenState();
}

class _MachineryMarketScreenState extends State<MachineryMarketScreen> {
  late int _selectedTab;
  String _selectedType = 'Tümü';
  String _sortBy = 'Varsayılan';
  final Set<String> _starredIds = {};

  final List<String> _types = const [
    'Tümü',
    'Traktör',
    'Biçerdöver',
    'Römork',
    'Balya Makinesi',
  ];

  final List<_MachineryItem> _items = const [
    _MachineryItem(
      id: 'm1',
      title: 'Traktör (New Holland TD110)',
      type: 'Traktör',
      specs: '2018 • 6.000 saat',
      location: 'Ankara / Polatlı',
      distanceKm: 10,
      priceText: '1.250.000 TL',
      priceValue: 1250000,
      isRental: false,
      sellerName: 'Yılmaz Tarım Makine',
      phone: '0532 111 22 33',
      description:
      'Klimalı kabin, 4x4, lastikler %80, bakımları yetkili serviste yapılmıştır. Takas değerlendirilir.',
      imageUrl:
      'https://images.unsplash.com/photo-1592982537447-7440770cbfc9?auto=format&fit=crop&w=600&q=80',
    ),
    _MachineryItem(
      id: 'm2',
      title: 'Biçerdöver (Claas Tucano)',
      type: 'Biçerdöver',
      specs: '2016 • 2.500 saat',
      location: 'Konya / Cihanbeyli',
      distanceKm: 20,
      priceText: '4.500.000 TL',
      priceValue: 4500000,
      isRental: false,
      sellerName: 'Anadolu Hasat Ltd.',
      phone: '0533 222 33 44',
      description:
      'Sezona hazır, tablalı, tüm kayış ve elek bakımları yeni tamamlandı. Hububat ve mısır uyumlu.',
      imageUrl:
      'https://images.unsplash.com/photo-1625246333195-78d9c38ad449?auto=format&fit=crop&w=600&q=80',
    ),
    _MachineryItem(
      id: 'm3',
      title: 'Damperli Römork (10 Ton)',
      type: 'Römork',
      specs: '2020 • 10 ton',
      location: 'Erzurum / Pasinler',
      distanceKm: 25,
      priceText: '450.000 TL',
      priceValue: 450000,
      isRental: false,
      sellerName: 'Kaya Çiftlik Ekipman',
      phone: '0535 333 44 55',
      description:
      'Çift dingil, hidrolik frenli, ilaveli ve sızdırmaz kasa. Az kullanılmış temiz römork.',
      imageUrl:
      'https://images.unsplash.com/photo-1500937386664-56d1dfef3854?auto=format&fit=crop&w=600&q=80',
    ),
    _MachineryItem(
      id: 'm4',
      title: 'Kiralık John Deere 6120M',
      type: 'Traktör',
      specs: '2022 • Operatörlü / Günlük',
      location: 'Şanlıurfa / Viranşehir',
      distanceKm: 14,
      priceText: '6.500 TL / Gün',
      priceValue: 6500,
      isRental: true,
      sellerName: 'Güneydoğu Kiralama',
      phone: '0536 444 55 66',
      description:
      'Sürüm, ekim ve ağır çekim işleri için günlük veya haftalık kiralık yüksek güçlü traktör.',
      imageUrl:
      'https://images.unsplash.com/photo-1592982537447-7440770cbfc9?auto=format&fit=crop&w=600&q=80',
    ),
    _MachineryItem(
      id: 'm5',
      title: 'Kiralık Balya Makinesi (3 İpli)',
      type: 'Balya Makinesi',
      specs: '2021 • Sezonluk / Günlük',
      location: 'Balıkesir / Bandırma',
      distanceKm: 18,
      priceText: '4.200 TL / Gün',
      priceValue: 4200,
      isRental: true,
      sellerName: 'Marmara Tarım Hizmetleri',
      phone: '0537 555 66 77',
      description:
      'Yüksek sıkıştırma kapasiteli, bakımlı 3 ipli haşbaylı balya makinesi. Dönüm bazlı anlaşma yapılır.',
      imageUrl:
      'https://images.unsplash.com/photo-1500382017468-9049fed747ef?auto=format&fit=crop&w=600&q=80',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab;
  }

  List<_MachineryItem> get _filteredItems {
    final list = _items.where((item) {
      final matchesTab = _selectedTab == 2 ||
          (_selectedTab == 0 && !item.isRental) ||
          (_selectedTab == 1 && item.isRental);
      final matchesType = _selectedType == 'Tümü' || item.type == _selectedType;
      return matchesTab && matchesType;
    }).toList();

    if (_sortBy == 'Fiyat: Artan') {
      list.sort((a, b) => a.priceValue.compareTo(b.priceValue));
    } else if (_sortBy == 'Fiyat: Azalan') {
      list.sort((a, b) => b.priceValue.compareTo(a.priceValue));
    } else if (_sortBy == 'En Yakın') {
      list.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    }
    return list;
  }

  void _pickType() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => ListView.separated(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 12),
        itemCount: _types.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final t = _types[i];
          final active = t == _selectedType;
          return ListTile(
            title: Text(
              t,
              style: TextStyle(
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
            trailing: active
                ? Icon(Icons.check_circle, color: AppColors.primary)
                : null,
            onTap: () {
              setState(() => _selectedType = t);
              Navigator.pop(ctx);
            },
          );
        },
      ),
    );
  }

  void _pickSort() {
    final opts = ['Varsayılan', 'Fiyat: Artan', 'Fiyat: Azalan', 'En Yakın'];
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sırala',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...opts.map(
                  (o) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(o),
                trailing: _sortBy == o
                    ? Icon(Icons.check_circle, color: AppColors.primary)
                    : null,
                onTap: () {
                  setState(() => _sortBy = o);
                  Navigator.pop(ctx);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openDetail(_MachineryItem item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 170,
                width: double.infinity,
                child: CachedNetworkImage(
                  imageUrl: item.imageUrl,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    item.isRental ? 'Kiralık' : 'Satılık',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              item.priceText,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${item.specs}  •  ${item.location} (${item.distanceKm} km)',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              item.description,
              style: const TextStyle(fontSize: 14, height: 1.45),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '${item.sellerName} ile sohbet başlatıldı.',
                          ),
                          backgroundColor: const Color(0xFF0E4529),
                        ),
                      );
                    },
                    child: const Text('Mesaj Gönder'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('${item.phone} aranıyor...'),
                          backgroundColor: const Color(0xFF0E4529),
                        ),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                      foregroundColor: AppColors.primaryDark,
                      side: BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Ara'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredItems;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          _selectedTab == 1 ? 'Kiralama Hizmetleri' : 'Tarım Makinesi Pazarı',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    _PillTab(
                      label: 'Satılık',
                      active: _selectedTab == 0,
                      onTap: () => setState(() => _selectedTab = 0),
                    ),
                    const SizedBox(width: 8),
                    _PillTab(
                      label: 'Kiralık',
                      active: _selectedTab == 1,
                      onTap: () => setState(() => _selectedTab = 1),
                    ),
                    const SizedBox(width: 8),
                    _PillTab(
                      label: 'Tüm İlanlar',
                      active: _selectedTab == 2,
                      onTap: () => setState(() => _selectedTab = 2),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: _pickType,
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
                              Expanded(
                                child: Text(
                                  _selectedType,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const Icon(Icons.keyboard_arrow_down_rounded),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: _pickSort,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.filter_list_rounded, size: 18),
                            SizedBox(width: 6),
                            Text(
                              'Filtrele',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) {
                final item = items[index];
                final starred = _starredIds.contains(item.id);
                return InkWell(
                  onTap: () => _openDetail(item),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 104,
                            height: 92,
                            child: CachedNetworkImage(
                              imageUrl: item.imageUrl,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) => Container(
                                color: AppColors.primarySoft,
                                child: Icon(
                                  Icons.agriculture_rounded,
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
                                        if (starred) {
                                          _starredIds.remove(item.id);
                                        } else {
                                          _starredIds.add(item.id);
                                        }
                                      });
                                    },
                                    child: Icon(
                                      starred
                                          ? Icons.star_rounded
                                          : Icons.star_border_rounded,
                                      size: 21,
                                      color: starred
                                          ? AppColors.warning
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.specs,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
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
                                  const SizedBox(width: 3),
                                  Expanded(
                                    child: Text(
                                      '${item.location}  •  ${item.distanceKm} km',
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

class _PillTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _PillTab({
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

class _MachineryItem {
  final String id;
  final String title;
  final String type;
  final String specs;
  final String location;
  final int distanceKm;
  final String priceText;
  final int priceValue;
  final bool isRental;
  final String sellerName;
  final String phone;
  final String description;
  final String imageUrl;

  const _MachineryItem({
    required this.id,
    required this.title,
    required this.type,
    required this.specs,
    required this.location,
    required this.distanceKm,
    required this.priceText,
    required this.priceValue,
    required this.isRental,
    required this.sellerName,
    required this.phone,
    required this.description,
    required this.imageUrl,
  });
}