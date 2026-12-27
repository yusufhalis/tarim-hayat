/// Veritabanı değer → Türkçe etiket sözlükleri (ilan ayrıntıları).
///
/// Form seçenekleri, süzgeçler ve ilan özellikleri aynı sözlükleri kullanır;
/// sıra, arayüzdeki sıradır.
abstract final class ListingLabels {
  /// Hayvan türü.
  static const species = {'cattle': 'Sığır', 'buffalo': 'Manda', 'sheep': 'Koyun', 'goat': 'Keçi', 'other': 'Diğer'};

  /// Büyükbaş / küçükbaş.
  static const animalClass = {'large_ruminant': 'Büyükbaş', 'small_ruminant': 'Küçükbaş', 'other': 'Diğer'};

  /// Kullanım amacı.
  static const purpose = {'breeding': 'Damızlık', 'dairy': 'Süt Hayvanı', 'fattening': 'Besilik', 'sacrificial': 'Kurbanlık', 'general': 'Genel'};

  /// Cinsiyet.
  static const gender = {'female': 'Dişi', 'male': 'Erkek'};

  /// Makine kategorisi.
  static const machinery = {
    'tractor': 'Traktör', 'combine': 'Biçerdöver', 'trailer': 'Römork', 'baler': 'Balya Makinesi', 'seeder': 'Ekim Makinesi', //
    'plough': 'Pulluk', 'sprayer': 'İlaçlama', 'irrigation': 'Sulama', 'milking': 'Sağım', 'other': 'Ekipman',
  };

  /// Makine durumu.
  static const condition = {'brand_new': 'Sıfır', 'used': 'İkinci El'};

  /// Çekiş.
  static const driveType = {'4wd': '4 çeker', '2wd': '2 çeker'};

  /// Kiralama dönemi.
  static const rentalPeriod = {'daily': 'Günlük', 'weekly': 'Haftalık', 'monthly': 'Aylık', 'seasonal': 'Sezonluk'};

  /// Yem sekmesi.
  static const feedGroup = {'feed': 'Yem', 'crop': 'Tarımsal Ürün', 'other': 'Diğer'};

  /// Yem / ürün türü.
  static const feedType = {
    'dairy_feed': 'Süt Yemi', 'fattening_feed': 'Besi Yemi', 'calf_feed': 'Buzağı Yemi', 'barley': 'Arpa', 'wheat': 'Buğday', //
    'corn': 'Mısır', 'corn_silage': 'Mısır Silajı', 'alfalfa': 'Yonca', 'straw': 'Saman', 'hay': 'Kuru Ot', 'seed': 'Tohum', //
    'fertilizer': 'Gübre', 'other': 'Diğer',
  };

  /// Yem satış birimi.
  static const feedUnit = {'ton': 'ton', 'bag': 'çuval', 'bale': 'balya', 'kg': 'kg'};

  /// İş ilanının tarafı.
  static const jobSide = {'employer': 'İş Veren', 'seeker': 'İş Arayan'};

  /// Pozisyon.
  static const jobPosition = {
    'shepherd': 'Çoban', 'farm_worker': 'Çiftlik İşçisi', 'milker': 'Sağımcı', 'tractor_operator': 'Traktör Operatörü', //
    'herd_manager': 'Sürü Sorumlusu', 'seasonal_worker': 'Mevsimlik İşçi', 'other': 'Diğer',
  };

  /// Veteriner hizmetleri.
  static const vetService = {
    'examination': 'Muayene', 'vaccination': 'Aşı', 'treatment': 'Tedavi', 'mass_vaccination': 'Toplu Aşılama', //
    'emergency_birth': 'Acil Doğum', 'ultrasound': 'Ultrason', 'insemination': 'Suni Tohumlama', 'surgery': 'Operasyon', //
    'hoof_care': 'Tırnak Bakımı', 'lab_test': 'Laboratuvar',
  };

  /// Hekim / klinik.
  static const vetProvider = {'vet': 'Veteriner Hekim', 'clinic': 'Klinik'};

  /// Nakliye türü.
  static const transportType = {'livestock': 'Hayvan Nakli', 'produce': 'Ürün Nakli'};

  /// Araç türü.
  static const vehicle = {'pickup': 'Kamyonet', 'truck': 'Kamyon', 'semi': 'Tır', 'double_deck': 'Çift Katlı Tır'};

  /// Etiketten veritabanı değerine; bulunamazsa `null`.
  static String? keyOf(Map<String, String> labels, String? label) {
    for (final e in labels.entries) {
      if (e.value == label) return e.key;
    }
    return null;
  }
}
