/// Uygulamayla gelen fotoğraflar. Telefon boyuna küçültülmüştür; asılları web sitesinin paketindedir.
abstract final class Photos {
  static const _dir = 'assets/images';

  /// Karşılama ekranı (dikey).
  static const welcome = '$_dir/karsilama.jpg';

  // Ana sayfanın üstü; günün saatine göre değişir.
  static const morning = '$_dir/sabah.jpg';
  static const day = '$_dir/gunduz.jpg';
  static const evening = '$_dir/aksam.jpg';

  // Bölümler
  static const animals = '$_dir/hayvan.jpg';
  static const machinery = '$_dir/makine.jpg';
  static const rental = '$_dir/kiralama.jpg';
  static const feed = '$_dir/yem.jpg';
  static const shepherd = '$_dir/coban.jpg';
  static const vet = '$_dir/veteriner.jpg';
  static const transport = '$_dir/nakliye.jpg';
  static const herd = '$_dir/suru.jpg';
  static const finance = '$_dir/finans.jpg';
  static const market = '$_dir/piyasa.jpg';
  static const education = '$_dir/egitim.jpg';
  static const trust = '$_dir/guven.jpg';

  /// Şu saate uyan ana sayfa fotoğrafı ve selamlama.
  static ({String photo, String greeting}) forHour(int hour) => switch (hour) {
    >= 5 && < 11 => (photo: morning, greeting: 'Günaydın'),
    >= 11 && < 17 => (photo: day, greeting: 'İyi günler'),
    >= 17 && < 22 => (photo: evening, greeting: 'İyi akşamlar'),
    _ => (photo: evening, greeting: 'İyi geceler'),
  };
}
