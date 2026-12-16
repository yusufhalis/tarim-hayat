import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/features/marketplace/domain/listing_model.dart';

class LivestockListScreen extends StatefulWidget {
  final bool showBackButton;
  const LivestockListScreen({super.key, this.showBackButton = true});

  @override
  State<LivestockListScreen> createState() => _LivestockListScreenState();
}

class _LivestockListScreenState extends State<LivestockListScreen> {
  String _selectedSubCat = 'Tümü';
  String _selectedProvince = 'Türkiye Geneli';
  String _sortBy = 'Varsayılan';
  final Set<String> _favoriteIds = {};

  final List<_SubCat> _subCategories = const [
    _SubCat('Büyükbaş', Icons.pets_rounded),
    _SubCat('Küçükbaş', Icons.cruelty_free_rounded),
    _SubCat('Damızlık', Icons.workspace_premium_rounded),
    _SubCat('Kurbanlık', Icons.verified_rounded),
    _SubCat('Süt Hayvanı', Icons.water_drop_rounded),
    _SubCat('Besilik', Icons.monitor_weight_rounded),
  ];

  final List<String> _provinces = const [
    'Türkiye Geneli',
    'Konya',
    'Erzurum',
    'Balıkesir',
    'Kars',
    'Ankara',
    'Afyonkarahisar',
  ];

  List<ListingModel> get _filteredListings {
    final list = mockLivestockListings.where((item) {
      final matchesCat =
          _selectedSubCat == 'Tümü' || item.subCategory == _selectedSubCat;
      final matchesLoc = _selectedProvince == 'Türkiye Geneli' ||
          item.province == _selectedProvince;
      return matchesCat && matchesLoc;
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

  void _openProvinceSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => ListView.separated(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 14),
        itemCount: _provinces.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final prov = _provinces[i];
          final active = prov == _selectedProvince;
          return ListTile(
            title: Text(
              prov,
              style: TextStyle(
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
            trailing: active
                ? Icon(Icons.check_circle, color: AppColors.primary)
                : null,
            onTap: () {
              setState(() => _selectedProvince = prov);
              Navigator.pop(ctx);
            },
          );
        },
      ),
    );
  }

  void _openFilterSheet() {
    final options = ['Varsayılan', 'Fiyat: Artan', 'Fiyat: Azalan', 'En Yakın'];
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
              'Sırala ve Filtrele',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            ...options.map((opt) {
              final active = _sortBy == opt;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(opt),
                trailing: active
                    ? Icon(Icons.check_circle, color: AppColors.primary)
                    : Icon(Icons.circle_outlined, color: AppColors.border),
                onTap: () {
                  setState(() => _sortBy = opt);
                  Navigator.pop(ctx);
                },
              );
            }),
            if (_selectedSubCat != 'Tümü' ||
                _selectedProvince != 'Türkiye Geneli')
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton(
                  onPressed: () {
                    setState(() {
                      _selectedSubCat = 'Tümü';
                      _selectedProvince = 'Türkiye Geneli';
                      _sortBy = 'Varsayılan';
                    });
                    Navigator.pop(ctx);
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 46),
                    foregroundColor: AppColors.primary,
                    side: BorderSide(color: AppColors.primary),
                  ),
                  child: const Text('Filtreleri Sıfırla'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listings = _filteredListings;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        centerTitle: true,
        title: const Text(
          'Hayvan Alım-Satım',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Column(
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: _subCategories.map((cat) {
                    final active = _selectedSubCat == cat.label;
                    return InkWell(
                      onTap: () {
                        setState(() {
                          _selectedSubCat = active ? 'Tümü' : cat.label;
                        });
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 78,
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 4,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.primarySoft
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: active
                                ? AppColors.primary
                                : Colors.transparent,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              cat.icon,
                              size: 22,
                              color: active
                                  ? AppColors.primary
                                  : AppColors.primaryDark,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              cat.label,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                                color: active
                                    ? AppColors.primary
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: _openProvinceSheet,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.inputFill,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Konum',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    Text(
                                      _selectedProvince,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: AppColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: _openFilterSheet,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 50,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.filter_list_rounded,
                              size: 19,
                              color: AppColors.textPrimary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Filtrele',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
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
            child: listings.isEmpty
                ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.search_off_rounded,
                    size: 48,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Seçili filtreye uygun ilan bulunamadı.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _selectedSubCat = 'Tümü';
                        _selectedProvince = 'Türkiye Geneli';
                      });
                    },
                    child: const Text('Tüm İlanları Göster'),
                  ),
                ],
              ),
            )
                : ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: listings.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = listings[index];
                final isFav = _favoriteIds.contains(item.id);
                return InkWell(
                  onTap: () =>
                      context.push('/listing-detail', extra: item),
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
                              imageUrl: item.images.first,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) => Container(
                                color: AppColors.primarySoft,
                                child: Icon(
                                  Icons.pets_rounded,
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
                                crossAxisAlignment:
                                CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        if (isFav) {
                                          _favoriteIds.remove(item.id);
                                        } else {
                                          _favoriteIds.add(item.id);
                                        }
                                      });
                                    },
                                    child: Icon(
                                      isFav
                                          ? Icons.favorite_rounded
                                          : Icons.favorite_border_rounded,
                                      size: 20,
                                      color: isFav
                                          ? AppColors.danger
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${item.ageLabel}  •  ${item.weightLabel}',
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

class _SubCat {
  final String label;
  final IconData icon;
  const _SubCat(this.label, this.icon);
}