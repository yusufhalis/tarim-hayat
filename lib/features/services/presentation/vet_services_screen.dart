import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_theme.dart';

class VetServicesScreen extends StatefulWidget {
  const VetServicesScreen({super.key});

  @override
  State<VetServicesScreen> createState() => _VetServicesScreenState();
}

class _VetServicesScreenState extends State<VetServicesScreen> {
  int _selectedTab = 0; // 0: Veterinerler, 1: Hizmetler

  final List<_VetProfile> _vets = const [
    _VetProfile(
      name: 'Dr. Ahmet Yılmaz',
      role: 'Veteriner Hekim • Büyükbaş & Doğum',
      location: 'Konya / Meram • 5 km',
      rating: '4.8',
      reviews: 32,
      phone: '0532 410 10 20',
      emergency: true,
    ),
    _VetProfile(
      name: 'VetLife Hayvan Kliniği',
      role: 'Muayene • Aşı • Tedavi • Ultrason',
      location: 'Erzurum / Yakutiye • 15 km',
      rating: '4.6',
      reviews: 18,
      phone: '0533 420 20 30',
      emergency: true,
    ),
    _VetProfile(
      name: 'Dr. Selin Kaya',
      role: 'Veteriner Hekim • Sürü Sağlığı & Aşı',
      location: 'Balıkesir / Altıeylül • 30 km',
      rating: '4.9',
      reviews: 44,
      phone: '0535 430 30 40',
      emergency: false,
    ),
    _VetProfile(
      name: 'Anadolu Veteriner Polikliniği',
      role: 'Suni Tohumlama • Cerrahi • Laboratuvar',
      location: 'Ankara / Polatlı • 12 km',
      rating: '4.7',
      reviews: 27,
      phone: '0536 440 40 50',
      emergency: true,
    ),
  ];

  final List<_VetServiceType> _serviceTypes = const [
    _VetServiceType(
      title: 'Toplu Sürü Aşılama',
      desc: 'Şap, Brucella, Çiçek ve karma aşı programları',
      icon: Icons.vaccines_rounded,
    ),
    _VetServiceType(
      title: '7/24 Acil Doğum Müdahalesi',
      desc: 'Güç doğum ve gece acil saha veteriner desteği',
      icon: Icons.emergency_rounded,
    ),
    _VetServiceType(
      title: 'Ultrason & Gebelik Muayenesi',
      desc: 'Erken dönem gebelik tespiti ve verimlilik kontrolü',
      icon: Icons.monitor_heart_rounded,
    ),
    _VetServiceType(
      title: 'Suni Tohumlama',
      desc: 'Yüksek verimli sertifikalı ırk tohumlama hizmetleri',
      icon: Icons.biotech_rounded,
    ),
  ];

  void _openVetAction(_VetProfile vet) {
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
            Row(
              children: [
                Expanded(
                  child: Text(
                    vet.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (vet.emergency)
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '7/24 Acil',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              vet.role,
              style: TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${vet.location}  •  ★ ${vet.rating} (${vet.reviews} değerlendirme)',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${vet.name} (${vet.phone}) aranıyor...'),
                    backgroundColor: const Color(0xFF0E4529),
                  ),
                );
              },
              icon: const Icon(Icons.phone_in_talk_rounded, size: 19),
              label: Text('Hemen Ara (${vet.phone})'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Veteriner Hizmetleri',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Row(
              children: [
                _UnderlineTab(
                  label: 'Veterinerler',
                  active: _selectedTab == 0,
                  onTap: () => setState(() => _selectedTab = 0),
                ),
                _UnderlineTab(
                  label: 'Hizmetler',
                  active: _selectedTab == 1,
                  onTap: () => setState(() => _selectedTab = 1),
                ),
              ],
            ),
          ),
          Expanded(
            child: _selectedTab == 0
                ? ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: _vets.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) {
                final vet = _vets[index];
                return InkWell(
                  onTap: () => _openVetAction(vet),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 27,
                          backgroundColor: AppColors.primarySoft,
                          child: Icon(
                            Icons.medical_services_rounded,
                            color: AppColors.primary,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                vet.name,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                vet.role,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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
                                  const SizedBox(width: 2),
                                  Expanded(
                                    child: Text(
                                      vet.location,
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
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    Icons.star_rounded,
                                    size: 15,
                                    color: AppColors.warning,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${vet.rating} (${vet.reviews})',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => _openVetAction(vet),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.phone_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            )
                : ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: _serviceTypes.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) {
                final svc = _serviceTypes[index];
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          svc.icon,
                          color: AppColors.primary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              svc.title,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              svc.desc,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() => _selectedTab = 0);
                        },
                        child: const Text('Bul'),
                      ),
                    ],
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

class _UnderlineTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _UnderlineTab({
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
          padding: const EdgeInsets.symmetric(vertical: 12),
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

class _VetProfile {
  final String name;
  final String role;
  final String location;
  final String rating;
  final int reviews;
  final String phone;
  final bool emergency;

  const _VetProfile({
    required this.name,
    required this.role,
    required this.location,
    required this.rating,
    required this.reviews,
    required this.phone,
    required this.emergency,
  });
}

class _VetServiceType {
  final String title;
  final String desc;
  final IconData icon;

  const _VetServiceType({
    required this.title,
    required this.desc,
    required this.icon,
  });
}