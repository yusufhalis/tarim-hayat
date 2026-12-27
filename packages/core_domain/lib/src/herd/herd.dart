/// Sürü yönetimi.
library;

import '../common/enum_contracts.dart';
import '../common/fmt.dart';
import '../listing/listing_labels.dart';

/// Sürü grubu.
enum HerdGroup implements DbEnum, Labeled {
  /// Sağmal.
  milking('milking', 'Sağmal'),

  /// Kuru.
  dry('dry', 'Kuru'),

  /// Düve.
  heifer('heifer', 'Düve'),

  /// Besi.
  fattening('fattening', 'Besi'),

  /// Buzağı.
  calf('calf', 'Buzağı'),

  /// Diğer.
  other('other', 'Diğer');

  const HerdGroup(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Veritabanı değerinden.
  static HerdGroup fromDb(String? value) => values.byDb(value, orElse: other);
}

/// Hayvanın durumu.
enum HerdStatus implements DbEnum, Labeled {
  /// Sağlıklı.
  healthy('healthy', 'Sağlıklı'),

  /// Gebe.
  pregnant('pregnant', 'Gebe'),

  /// Kuruda.
  dry('dry', 'Kuruda'),

  /// Tedavide.
  treatment('treatment', 'Tedavide');

  const HerdStatus(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Veritabanı değerinden.
  static HerdStatus fromDb(String? value) => values.byDb(value, orElse: healthy);
}

/// Sürüden çıkış nedeni.
enum HerdExit implements DbEnum, Labeled {
  /// Satıldı.
  sold('sold', 'Satıldı'),

  /// Kesildi.
  slaughtered('slaughtered', 'Kesildi'),

  /// Öldü.
  died('died', 'Öldü'),

  /// Devredildi.
  transferred('transferred', 'Devredildi');

  const HerdExit(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Veritabanı değerinden; sürüdeki hayvanda `null`.
  static HerdExit? tryFromDb(String? value) => values.tryByDb(value);
}

/// Sağlık ve bakım işlemi türü.
enum HerdEventType implements DbEnum, Labeled {
  /// Aşı.
  vaccination('vaccination', 'Aşı'),

  /// Parazit ilacı.
  deworming('deworming', 'İç-dış parazit'),

  /// Hastalık.
  illness('illness', 'Hastalık'),

  /// Tedavi.
  treatment('treatment', 'Tedavi'),

  /// Muayene.
  exam('exam', 'Muayene'),

  /// Tohumlama.
  insemination('insemination', 'Tohumlama'),

  /// Gebelik kontrolü.
  pregnancyCheck('pregnancy_check', 'Gebelik kontrolü'),

  /// Doğum.
  birth('birth', 'Doğum'),

  /// Tartım.
  weighing('weighing', 'Tartım'),

  /// Tırnak bakımı.
  hoofCare('hoof_care', 'Tırnak bakımı'),

  /// Kırkım.
  shearing('shearing', 'Kırkım'),

  /// Diğer.
  other('other', 'Diğer');

  const HerdEventType(this.dbValue, this.label);

  @override
  final String dbValue;

  @override
  final String label;

  /// Gruba ya da bütün sürüye toptan yapılabilir mi? Sunucu, grup işi tamamlanınca
  /// yalnızca bu türleri hayvanların geçmişine yazar.
  bool get forGroups => const {vaccination, deworming, exam, hoofCare, shearing}.contains(this);

  /// Sonucu hayvanın kaydına da işlenir mi (durum, beklenen doğum, ağırlık)?
  bool get updatesAnimal => const {illness, pregnancyCheck, birth, weighing}.contains(this);

  /// Veritabanı değerinden.
  static HerdEventType fromDb(String? value) => values.byDb(value, orElse: other);
}

/// Gelir / gider kalemi.
enum HerdFinanceCategory implements DbEnum, Labeled {
  /// Yem gideri.
  feed('feed', 'Yem', false),

  /// İşçilik.
  labor('labor', 'İşçilik', false),

  /// Veteriner ve ilaç.
  vet('vet', 'Veteriner ve ilaç', false),

  /// Enerji.
  energy('energy', 'Enerji', false),

  /// Diğer gider.
  otherExpense('other_expense', 'Diğer gider', false),

  /// Süt satışı.
  milkSale('milk_sale', 'Süt satışı', true),

  /// Hayvan satışı.
  animalSale('animal_sale', 'Hayvan satışı', true),

  /// Destek / hibe.
  subsidy('subsidy', 'Destek ödemesi', true),

  /// Diğer gelir.
  otherIncome('other_income', 'Diğer gelir', true);

  const HerdFinanceCategory(this.dbValue, this.label, this.isIncome);

  @override
  final String dbValue;

  @override
  final String label;

  /// Gelir kalemi mi?
  final bool isIncome;

  /// Veritabanı değerinden.
  static HerdFinanceCategory fromDb(String? value) => values.byDb(value, orElse: otherExpense);
}

/// Sürüdeki hayvan.
class HerdAnimal {
  /// Hayvan oluşturur.
  const HerdAnimal({
    required this.id,
    required this.earTag,
    required this.species,
    required this.isFemale,
    required this.group,
    required this.status,
    this.name,
    this.breed,
    this.birthDate,
    this.birthApproximate = false,
    this.weightKg,
    this.dailyMilk = 0,
    this.expectedBirth,
    this.motherName,
    this.fatherName,
    this.notes,
    this.exitType,
    this.exitDate,
    this.lastVaccine,
    this.lastVaccineDate,
  });

  /// Kimlik.
  final String id;

  /// Küpe numarası (`TR250001448200`).
  final String earTag;

  /// Adı.
  final String? name;

  /// Türün veritabanı değeri (`cattle` …).
  final String species;

  /// Irk.
  final String? breed;

  /// Dişi mi?
  final bool isFemale;

  /// Doğum tarihi.
  final DateTime? birthDate;

  /// Doğum tarihi yaklaşık mı?
  final bool birthApproximate;

  /// Grup.
  final HerdGroup group;

  /// Durum.
  final HerdStatus status;

  /// Ağırlık (kg).
  final double? weightKg;

  /// Günlük süt (litre).
  final double dailyMilk;

  /// Beklenen doğum.
  final DateTime? expectedBirth;

  /// Anne.
  final String? motherName;

  /// Baba.
  final String? fatherName;

  /// Notlar.
  final String? notes;

  /// Sürüden çıkış nedeni.
  final String? exitType;

  /// Çıkış tarihi.
  final DateTime? exitDate;

  /// Son aşı.
  final String? lastVaccine;

  /// Son aşı tarihi.
  final DateTime? lastVaccineDate;

  /// `TR25 0001 4482`.
  String get tag {
    final rest = earTag.substring(2);
    final head = rest.substring(0, 2);
    final body = rest.substring(2);
    final cut = body.length - 4;
    return 'TR$head ${body.substring(0, cut)} ${body.substring(cut)}';
  }

  /// Adı yoksa küpe numarası.
  String get displayName => name ?? tag;

  /// `Dişi` / `Erkek`.
  String get genderLabel => isFemale ? 'Dişi' : 'Erkek';

  /// Gebe mi? Kuruya ayrılan ya da tedavideki gebe hayvanda beklenen doğum yazılıdır.
  bool get isPregnant => status == HerdStatus.pregnant || expectedBirth != null;

  /// Irk, yoksa tür.
  String get breedLabel => breed ?? ListingLabels.species[species] ?? 'Diğer';

  /// `4 yaş`, `8 ay`; doğum tarihi yoksa `—`.
  String ageLabel(DateTime now) {
    final born = birthDate;
    if (born == null) return Fmt.dash;
    final months = (now.year - born.year) * 12 + now.month - born.month - (now.day < born.day ? 1 : 0);
    return Fmt.ageShort(months);
  }

  /// `Şap • 12.11.2026`; kayıt yoksa `—`.
  String get lastVaccineLabel => lastVaccine == null ? Fmt.dash : '$lastVaccine${lastVaccineDate == null ? '' : ' • ${Fmt.date(lastVaccineDate!)}'}';
}

/// Soy ağacındaki ata.
typedef HerdParent = ({String? id, String name, String? earTag});

/// Hayvan sayfası.
class HerdAnimalDetail {
  /// Ayrıntı oluşturur.
  const HerdAnimalDetail({required this.animal, this.pedigree = const {}, this.offspringCount = 0, this.lactation = const [], this.events = const []});

  /// Hayvan.
  final HerdAnimal animal;

  /// `mother`, `father`, `maternal_grandmother` … → ata.
  final Map<String, HerdParent> pedigree;

  /// Yavru sayısı.
  final int offspringCount;

  /// Laktasyonun aylarına göre günlük süt ortalaması (1 = doğumdan sonraki ilk ay).
  final List<({int month, double liters})> lactation;

  /// Sağlık ve bakım geçmişi (yeniden eskiye).
  final List<HerdEvent> events;
}

/// Yapılmış işlem.
class HerdEvent {
  /// İşlem oluşturur.
  const HerdEvent({required this.id, required this.type, required this.title, required this.date, this.note});

  /// Kimlik.
  final String id;

  /// Tür.
  final HerdEventType type;

  /// Başlık.
  final String title;

  /// Tarih.
  final DateTime date;

  /// Not.
  final String? note;
}

/// Takvim görevi (aşı, kontrol …).
class HerdTask {
  /// Görev oluşturur.
  const HerdTask({
    required this.id,
    required this.type,
    required this.title,
    required this.dueDate,
    this.note,
    this.group,
    this.animalIds = const [],
    this.animalName,
    this.repeatDays,
    this.doneAt,
    this.targetCount = 0,
    this.daysLeft = 0,
  });

  /// Kimlik.
  final String id;

  /// Tür.
  final HerdEventType type;

  /// Başlık.
  final String title;

  /// Not.
  final String? note;

  /// Son gün.
  final DateTime dueDate;

  /// Hedef grup (boşsa bütün sürü).
  final HerdGroup? group;

  /// İş belirli hayvanlara planlandıysa kimlikleri; doluysa [group] geçersizdir.
  final List<String> animalIds;

  /// Tek hayvana planlanan işte hayvanın adı, yoksa küpesi.
  final String? animalName;

  /// Kaç günde bir yinelenir.
  final int? repeatDays;

  /// Yapılma zamanı.
  final DateTime? doneAt;

  /// Kapsanan hayvan sayısı.
  final int targetCount;

  /// Kalan gün (gecikmişse negatif).
  final int daysLeft;

  /// Yapıldı mı?
  bool get isDone => doneAt != null;

  /// `26`.
  String get day => dueDate.day.toString().padLeft(2, '0');

  /// `Ara`.
  String get month => Fmt.monthsShort[dueDate.month - 1];

  /// Tamamlanınca hedefteki hayvanların geçmişine yazılır mı? (Sunucudaki
  /// `complete_herd_task` ile aynı kural.)
  bool get writesHistory => targetCount > 0 && (type.forGroups || (animalIds.isNotEmpty && type != HerdEventType.other));

  /// `Sağmal grubu • 18 baş`; belirli bir hayvanın işinde `Sarıkız • Aç karnına`.
  String get detail => animalIds.isNotEmpty
      ? [animalName ?? 'Seçilen hayvan', ?note].join(' • ')
      : [
          note ?? (group == null ? 'Tüm sürü' : '${group!.label} grubu'),
          if (targetCount > 0) Fmt.heads(targetCount),
        ].join(' • ');

  /// `Bugün`, `2 gün kaldı`, `3 gün gecikti`.
  String get dueLabel => isDone
      ? 'Yapıldı'
      : switch (daysLeft) {
          0 => 'Bugün',
          1 => 'Yarın',
          > 1 => '$daysLeft gün kaldı',
          _ => '${-daysLeft} gün gecikti',
        };
}

/// Takvim ayı.
typedef HerdCalendar = ({List<HerdTask> tasks, List<({String animalId, String name, DateTime date})> births});

/// Gelir / gider kaydı.
class HerdFinanceEntry {
  /// Kayıt oluşturur.
  const HerdFinanceEntry({required this.id, required this.category, required this.amount, required this.date, this.note});

  /// Kimlik.
  final String id;

  /// Kalem.
  final HerdFinanceCategory category;

  /// Tutar (TL).
  final double amount;

  /// Tarih.
  final DateTime date;

  /// Not.
  final String? note;
}

/// Sürü panosu.
class HerdOverview {
  /// Pano oluşturur.
  const HerdOverview({
    this.animalCount = 0,
    this.animalDeltaPct,
    this.milkToday,
    this.milkLastLiters,
    this.milkEstimated = 0,
    this.milkDeltaPct,
    this.milkDays = const [],
    this.animalMilkDays = const {},
    this.groupCounts = const {},
    this.pregnantCount = 0,
    this.nearBirthCount = 0,
    this.treatmentCount = 0,
    this.pedigreeCount = 0,
    this.upcomingVaccineCount = 0,
    this.tasks = const [],
    this.income = 0,
    this.expense = 0,
    this.net = 0,
    this.netDeltaPct,
    this.months = const [],
    this.expenseByCategory = const {},
  });

  /// Toplam hayvan.
  final int animalCount;

  /// 30 gün öncesine göre değişim (%).
  final double? animalDeltaPct;

  /// Bugün girilen süt (litre); girilmediyse `null`.
  final double? milkToday;

  /// Son girilen günün sütü.
  final double? milkLastLiters;

  /// Hayvan kayıtlarındaki günlük verim toplamı.
  final double milkEstimated;

  /// Süt değişimi (%).
  final double? milkDeltaPct;

  /// Son 30 günün girilen süt miktarları (eskiden yeniye).
  final List<({DateTime day, double liters})> milkDays;

  /// [milkDays] içinde sürü toplamı yazılmamış, miktarı tek tek hayvan
  /// kayıtlarının toplamı olan günler.
  final Set<DateTime> animalMilkDays;

  /// Gruba göre hayvan sayısı.
  final Map<HerdGroup, int> groupCounts;

  /// Gebe hayvan.
  final int pregnantCount;

  /// 30 gün içinde doğuracak.
  final int nearBirthCount;

  /// Tedavide.
  final int treatmentCount;

  /// Soy kaydı olan.
  final int pedigreeCount;

  /// 30 gün içindeki aşı görevi.
  final int upcomingVaccineCount;

  /// Bekleyen işler (en çok 50); bir haftadan çok gecikenler sondadır.
  final List<HerdTask> tasks;

  /// Bu ayki gelir.
  final double income;

  /// Bu ayki gider.
  final double expense;

  /// Net.
  final double net;

  /// Net değişim (%).
  final double? netDeltaPct;

  /// Son 12 ay.
  final List<({DateTime month, double income, double expense})> months;

  /// Bu ayın gider dağılımı.
  final Map<HerdFinanceCategory, double> expenseByCategory;

  /// Gösterilecek süt: bugün girildiyse o, yoksa son giriş, o da yoksa tahmin.
  double get milkShown => milkToday ?? milkLastLiters ?? milkEstimated;

  /// [milkShown] değerinin ne olduğunu söyler.
  String get milkLabel => milkToday != null || milkShown == 0 ? 'Bugünkü süt' : (milkLastLiters != null ? 'Son kayıtlı süt' : 'Tahmini günlük süt');

  /// Deftere henüz hiçbir şey yazılmamış mı?
  bool get isEmpty => animalCount == 0 && tasks.isEmpty && milkDays.isEmpty && months.every((m) => m.income == 0 && m.expense == 0);
}
