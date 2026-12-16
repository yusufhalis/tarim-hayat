import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_theme.dart';

class ShepherdJobsScreen extends StatefulWidget {
  const ShepherdJobsScreen({super.key});

  @override
  State<ShepherdJobsScreen> createState() => _ShepherdJobsScreenState();
}

class _ShepherdJobsScreenState extends State<ShepherdJobsScreen> {
  int _selectedTab = 0; // 0 = İş Arayan, 1 = İş Veren
  String _selectedLocation = 'Tümü';

  final List<_ShepherdJob> _allJobs = const [
    _ShepherdJob(
      title: 'Çoban Aranıyor',
      subtitle: '50 koyun, 20 büyükbaş',
      location: 'Erzurum / Aziziye',
      province: 'Erzurum',
      distance: '5 km',
      timeAgo: 'Dün',
      salary: '45.000 TL / Ay • Konaklama + SSK',
      isEmployer: true,
      details:
      'Yayla ve mera tecrübesi olan, ailece veya tek kalabilecek yatılı çoban aranıyor. Müstakil ev ve mutfak giderleri işletmemize aittir.',
    ),
    _ShepherdJob(
      title: 'Çoban İş Arıyorum',
      subtitle: 'Deneyim: 5 yıl',
      location: 'Konya / Ereğli',
      province: 'Konya',
      distance: '15 km',
      timeAgo: 'Bugün',
      salary: 'Aylık / Sezonluk Görüşülür',
      isEmployer: false,
      details:
      'Küçükbaş ve büyükbaş sürü yönetiminde 5 yıl deneyimliyim. Sağım, doğum takibi ve mera otlatma konusunda referanslıyım.',
    ),
    _ShepherdJob(
      title: 'Çoban Aranıyor',
      subtitle: '100 küçükbaş',
      location: 'Bayburt / Aydıntepe',
      province: 'Bayburt',
      distance: '30 km',
      timeAgo: '2 gün önce',
      salary: '42.000 TL / Ay • Yatılı',
      isEmployer: true,
      details:
      '100 başlık küçükbaş sürüsü için uzun dönem çalışacak, hayvan bakımından anlayan güvenilir çoban aranmaktadır.',
    ),
    _ShepherdJob(
      title: 'Çoban İş Arıyorum',
      subtitle: 'Deneyim: 8 yıl',
      location: 'Kars / Merkez',
      province: 'Kars',
      distance: '40 km',
      timeAgo: '3 gün önce',
      salary: 'Yatılı Aile / Çiftlik İşçisi',
      isEmployer: false,
      details:
      '8 yıllık büyükbaş besi ve süt çiftliği tecrübem vardır. Traktör kullanımına da hâkimim. Türkiye geneli değerlendirilir.',
    ),
  ];

  List<_ShepherdJob> get _filteredJobs {
    return _allJobs.where((job) {
      final matchesSide = _selectedTab == 0 ? !job.isEmployer : job.isEmployer;
      final matchesLoc =
          _selectedLocation == 'Tümü' || job.province == _selectedLocation;
      return matchesSide && matchesLoc;
    }).toList();
  }

  void _openJobDetail(_ShepherdJob job) {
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
                    job.title,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _RoleBadge(isEmployer: job.isEmployer),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${job.subtitle}  •  ${job.location}',
              style: TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                job.salary,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              job.details,
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('İlan sahibiyle iletişim talebi gönderildi.'),
                    backgroundColor: Color(0xFF0E4529),
                  ),
                );
              },
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
              label: const Text('Mesaj Gönder / Başvur'),
            ),
          ],
        ),
      ),
    );
  }

  void _pickLocation() {
    final locs = ['Tümü', 'Erzurum', 'Konya', 'Bayburt', 'Kars'];
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: locs
            .map(
              (l) => ListTile(
            title: Text(l),
            trailing: l == _selectedLocation
                ? Icon(Icons.check_circle, color: AppColors.primary)
                : null,
            onTap: () {
              setState(() => _selectedLocation = l);
              Navigator.pop(ctx);
            },
          ),
        )
            .toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final jobs = _filteredJobs;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Çoban İlanları',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            onPressed: () {},
            icon: Icon(
              Icons.notifications_rounded,
              color: AppColors.primaryDark,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _SegmentBtn(
                        label: 'İş Arayan',
                        active: _selectedTab == 0,
                        onTap: () => setState(() => _selectedTab = 0),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SegmentBtn(
                        label: 'İş Veren',
                        active: _selectedTab == 1,
                        onTap: () => setState(() => _selectedTab = 1),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: _pickLocation,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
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
                                      _selectedLocation,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.keyboard_arrow_down_rounded),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.filter_list_rounded, size: 19),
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
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: jobs.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) {
                final job = jobs[index];
                return InkWell(
                  onTap: () => _openJobDetail(job),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: job.isEmployer
                              ? AppColors.primarySoft
                              : (AppColors.isDark
                              ? const Color(0xFF172B44)
                              : const Color(0xFFE6F0FA)),
                          child: Icon(
                            job.isEmployer
                                ? Icons.agriculture_rounded
                                : Icons.person_rounded,
                            color: job.isEmployer
                                ? AppColors.primary
                                : (AppColors.isDark
                                ? const Color(0xFF60A5FA)
                                : const Color(0xFF1D4ED8)),
                            size: 26,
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
                                      job.title,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  _RoleBadge(isEmployer: job.isEmployer),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                job.subtitle,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${job.location} • ${job.distance}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Icon(
                                    Icons.access_time_rounded,
                                    size: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    job.timeAgo,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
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
        ],
      ),
    );
  }
}

class _SegmentBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _SegmentBtn({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? AppColors.primary : AppColors.inputFill,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  final bool isEmployer;
  const _RoleBadge({required this.isEmployer});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isEmployer
            ? AppColors.primarySoft
            : (AppColors.isDark
            ? const Color(0xFF172B44)
            : const Color(0xFFE6F0FA)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        isEmployer ? 'İşveren' : 'Çoban',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: isEmployer
              ? AppColors.primaryDark
              : (AppColors.isDark
              ? const Color(0xFF60A5FA)
              : const Color(0xFF1D4ED8)),
        ),
      ),
    );
  }
}

class _ShepherdJob {
  final String title;
  final String subtitle;
  final String location;
  final String province;
  final String distance;
  final String timeAgo;
  final String salary;
  final bool isEmployer;
  final String details;

  const _ShepherdJob({
    required this.title,
    required this.subtitle,
    required this.location,
    required this.province,
    required this.distance,
    required this.timeAgo,
    required this.salary,
    required this.isEmployer,
    required this.details,
  });
}