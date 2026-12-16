import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_theme.dart';

class HerdHealthScreen extends StatefulWidget {
  const HerdHealthScreen({super.key});

  @override
  State<HerdHealthScreen> createState() => _HerdHealthScreenState();
}

class _HerdHealthScreenState extends State<HerdHealthScreen> {
  int _selectedTab = 0; // 0: Hayvan Bilgileri, 1: Sağlık Kayıtları
  int _selectedAnimalIndex = 0;

  final List<_AnimalRecord> _animals = [
    const _AnimalRecord(
      earTag: 'TR420089412345',
      breed: 'Simental',
      gender: 'Dişi',
      age: '2 yaş',
      photoUrl:
      'https://images.unsplash.com/photo-1546445317-29f4545e9d53?auto=format&fit=crop&w=400&q=80',
      lastVaccine: 'Son aşı: 10.05.2026',
      nextVaccine: 'Gelecek: 10.11.2026',
      birthInfo: 'Doğum: 15.04.2024',
      diseaseHistory: 'Mastit • 12.05.2025',
      milkYield: 'Günlük: 28 L',
      pedigree: 'Baba: Simental • Anne: Simental',
      expenseSummary: 'Yem, veteriner, ilaç vb. (14.250 TL)',
    ),
    const _AnimalRecord(
      earTag: 'TR250047589102',
      breed: 'Holstein',
      gender: 'Dişi',
      age: '3 yaş',
      photoUrl:
      'https://images.unsplash.com/photo-1500595046743-cd271d694d30?auto=format&fit=crop&w=400&q=80',
      lastVaccine: 'Son aşı: 02.09.2026',
      nextVaccine: 'Gelecek: 02.03.2027',
      birthInfo: 'Doğum: 20.06.2023',
      diseaseHistory: 'Kayıtlı hastalık yok',
      milkYield: 'Günlük: 31 L',
      pedigree: 'Baba: Holstein • Anne: Holstein',
      expenseSummary: 'Yem, veteriner, ilaç vb. (18.400 TL)',
    ),
  ];

  final List<_HealthLog> _healthLogs = [
    const _HealthLog(
      title: 'Şap Aşısı Uygulandı',
      date: '10.05.2026',
      type: 'Aşı',
      note: 'Dr. Ahmet Yılmaz • Sonraki hatırlatma: 10.11.2026',
    ),
    const _HealthLog(
      title: 'Brucella Aşısı & Kontrol',
      date: '18.02.2026',
      type: 'Aşı',
      note: 'Genel sağlık durumu normal, ateş ölçümü normal.',
    ),
    const _HealthLog(
      title: 'Mastit Tedavisi Tamamlandı',
      date: '12.05.2025',
      type: 'Tedavi',
      note: '5 günlük antibiyotik protokolü tamamlandı, süt verimi normale döndü.',
    ),
    const _HealthLog(
      title: 'Aylık Yem & Vitamin Gideri',
      date: '01.12.2026',
      type: 'Gider',
      note: '4.850 TL • Süt yemi + mineral takviyesi',
    ),
  ];

  void _openAddAnimalSheet() {
    final tagCtrl = TextEditingController();
    final breedCtrl = TextEditingController(text: 'Simental');
    final ageCtrl = TextEditingController(text: '1 yaş');
    String gender = 'Dişi';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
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
              const Text(
                'Yeni Hayvan Ekle',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: tagCtrl,
                decoration: InputDecoration(
                  labelText: 'Küpe No',
                  hintText: 'Örn: TR060012345678',
                  filled: true,
                  fillColor: AppColors.inputFill,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: breedCtrl,
                      decoration: InputDecoration(
                        labelText: 'Irk',
                        filled: true,
                        fillColor: AppColors.inputFill,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: ageCtrl,
                      decoration: InputDecoration(
                        labelText: 'Yaş',
                        filled: true,
                        fillColor: AppColors.inputFill,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: ['Dişi', 'Erkek'].map((g) {
                  final active = gender == g;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: g == 'Dişi' ? 8 : 0),
                      child: OutlinedButton(
                        onPressed: () => setModalState(() => gender = g),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: active
                              ? AppColors.primarySoft
                              : AppColors.surface,
                          foregroundColor: active
                              ? AppColors.primaryDark
                              : AppColors.textSecondary,
                          side: BorderSide(
                            color:
                            active ? AppColors.primary : AppColors.border,
                          ),
                        ),
                        child: Text(g),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: () {
                  if (tagCtrl.text.trim().isEmpty) return;
                  setState(() {
                    _animals.add(
                      _AnimalRecord(
                        earTag: tagCtrl.text.trim(),
                        breed: breedCtrl.text.trim().isEmpty
                            ? 'Simental'
                            : breedCtrl.text.trim(),
                        gender: gender,
                        age: ageCtrl.text.trim().isEmpty
                            ? '1 yaş'
                            : ageCtrl.text.trim(),
                        photoUrl:
                        'https://images.unsplash.com/photo-1527153857715-3908f2bae5e8?auto=format&fit=crop&w=400&q=80',
                        lastVaccine: 'Henüz kayıt yok',
                        nextVaccine: 'Takvim ekleyin',
                        birthInfo: 'Kayıt tarihi: Bugün',
                        diseaseHistory: 'Kayıtlı hastalık yok',
                        milkYield: 'Günlük: -',
                        pedigree: 'Belirtilmedi',
                        expenseSummary: 'Henüz gider girilmedi',
                      ),
                    );
                    _selectedAnimalIndex = _animals.length - 1;
                  });
                  Navigator.pop(ctx);
                },
                child: const Text('Hayvanı Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openAddLogSheet({String initialType = 'Aşı'}) {
    final titleCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String type = initialType;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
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
              Text(
                'Yeni $type Kaydı Ekle',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: ['Aşı', 'Tedavi', 'Süt Verimi', 'Gider'].map((t) {
                  final active = type == t;
                  return ChoiceChip(
                    label: Text(t),
                    selected: active,
                    selectedColor: AppColors.primarySoft,
                    onSelected: (_) => setModalState(() => type = t),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: 'İşlem Başlığı',
                  hintText: 'Örn: Şap Aşısı / 30 L Süt Ölçümü',
                  filled: true,
                  fillColor: AppColors.inputFill,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Not / Veteriner / Tutar',
                  filled: true,
                  fillColor: AppColors.inputFill,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  if (titleCtrl.text.trim().isEmpty) return;
                  setState(() {
                    _healthLogs.insert(
                      0,
                      _HealthLog(
                        title: titleCtrl.text.trim(),
                        date: '16.12.2026',
                        type: type,
                        note: noteCtrl.text.trim().isEmpty
                            ? 'Kayıt eklendi.'
                            : noteCtrl.text.trim(),
                      ),
                    );
                    _selectedTab = 1;
                  });
                  Navigator.pop(ctx);
                },
                child: const Text('Kaydı Ekle'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openRowDetail(String title, String content, String logType) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                content,
                style: const TextStyle(fontSize: 14, height: 1.5),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _openAddLogSheet(initialType: logType);
              },
              icon: const Icon(Icons.add_rounded, size: 19),
              label: const Text('Yeni Kayıt Ekle'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final animal = _animals[_selectedAnimalIndex];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Hayvan Sağlık ve Kayıt Modülü',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            onPressed: _openAddAnimalSheet,
            tooltip: 'Hayvan Ekle',
            icon: Icon(
              Icons.add_circle_outline_rounded,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: _HealthTabBtn(
                    label: 'Hayvan Bilgileri',
                    active: _selectedTab == 0,
                    onTap: () => setState(() => _selectedTab = 0),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _HealthTabBtn(
                    label: 'Sağlık Kayıtları',
                    active: _selectedTab == 1,
                    onTap: () => setState(() => _selectedTab = 1),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_animals.length > 1) ...[
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _animals.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final active = i == _selectedAnimalIndex;
                        return ChoiceChip(
                          label: Text(_animals[i].earTag),
                          selected: active,
                          selectedColor: AppColors.primarySoft,
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight:
                            active ? FontWeight.w700 : FontWeight.w500,
                            color: active
                                ? AppColors.primaryDark
                                : AppColors.textSecondary,
                          ),
                          onSelected: (_) =>
                              setState(() => _selectedAnimalIndex = i),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Container(
                  padding: const EdgeInsets.all(12),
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
                          width: 72,
                          height: 64,
                          child: CachedNetworkImage(
                            imageUrl: animal.photoUrl,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Küpe No: ${animal.earTag}',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${animal.breed}  •  ${animal.gender}  •  ${animal.age}',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (_selectedTab == 0)
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        _HealthInfoRow(
                          icon: Icons.vaccines_rounded,
                          title: 'Aşı Takvimi',
                          subtitle:
                          '${animal.lastVaccine}\n${animal.nextVaccine}',
                          onTap: () => _openRowDetail(
                            'Aşı Takvimi',
                            '${animal.lastVaccine}\n${animal.nextVaccine}\nKüpe: ${animal.earTag}',
                            'Aşı',
                          ),
                        ),
                        const Divider(height: 1, indent: 56),
                        _HealthInfoRow(
                          icon: Icons.calendar_month_rounded,
                          title: 'Doğum Bilgisi',
                          subtitle: animal.birthInfo,
                          onTap: () => _openRowDetail(
                            'Doğum Bilgisi',
                            '${animal.birthInfo}\nIrk: ${animal.breed} (${animal.gender})',
                            'Tedavi',
                          ),
                        ),
                        const Divider(height: 1, indent: 56),
                        _HealthInfoRow(
                          icon: Icons.medical_information_rounded,
                          title: 'Hastalık Geçmişi',
                          subtitle: animal.diseaseHistory,
                          onTap: () => _openRowDetail(
                            'Hastalık Geçmişi',
                            animal.diseaseHistory,
                            'Tedavi',
                          ),
                        ),
                        const Divider(height: 1, indent: 56),
                        _HealthInfoRow(
                          icon: Icons.water_drop_rounded,
                          title: 'Süt Verimi',
                          subtitle: animal.milkYield,
                          onTap: () => _openRowDetail(
                            'Süt Verimi',
                            '${animal.milkYield}\nSabah ve akşam sağım ortalamasına göre güncellenir.',
                            'Süt Verimi',
                          ),
                        ),
                        const Divider(height: 1, indent: 56),
                        _HealthInfoRow(
                          icon: Icons.account_tree_rounded,
                          title: 'Soy Bilgisi',
                          subtitle: animal.pedigree,
                          onTap: () => _openRowDetail(
                            'Soy Bilgisi',
                            animal.pedigree,
                            'Aşı',
                          ),
                        ),
                        const Divider(height: 1, indent: 56),
                        _HealthInfoRow(
                          icon: Icons.receipt_long_rounded,
                          title: 'Gider Takibi',
                          subtitle: animal.expenseSummary,
                          onTap: () => _openRowDetail(
                            'Gider Takibi',
                            animal.expenseSummary,
                            'Gider',
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  ..._healthLogs.map(
                        (log) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              log.type == 'Aşı'
                                  ? Icons.vaccines_rounded
                                  : log.type == 'Gider'
                                  ? Icons.receipt_long_rounded
                                  : Icons.healing_rounded,
                              color: AppColors.primary,
                              size: 20,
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
                                        log.title,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      log.date,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  log.note,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ElevatedButton.icon(
                    onPressed: () => _openAddLogSheet(),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Yeni Sağlık / Aşı Kaydı Ekle'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthTabBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _HealthTabBtn({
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

class _HealthInfoRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _HealthInfoRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.primary, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12.5,
          color: AppColors.textSecondary,
          height: 1.35,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: AppColors.textSecondary,
      ),
    );
  }
}

class _AnimalRecord {
  final String earTag;
  final String breed;
  final String gender;
  final String age;
  final String photoUrl;
  final String lastVaccine;
  final String nextVaccine;
  final String birthInfo;
  final String diseaseHistory;
  final String milkYield;
  final String pedigree;
  final String expenseSummary;

  const _AnimalRecord({
    required this.earTag,
    required this.breed,
    required this.gender,
    required this.age,
    required this.photoUrl,
    required this.lastVaccine,
    required this.nextVaccine,
    required this.birthInfo,
    required this.diseaseHistory,
    required this.milkYield,
    required this.pedigree,
    required this.expenseSummary,
  });
}

class _HealthLog {
  final String title;
  final String date;
  final String type;
  final String note;

  const _HealthLog({
    required this.title,
    required this.date,
    required this.type,
    required this.note,
  });
}