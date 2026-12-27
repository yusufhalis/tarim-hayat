import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Alt menüdeki sayfalar: üst üste açılmaz, sekme değiştirir.
const tabPaths = ['/ana-sayfa', '/ilanlar', '/mesajlar', '/profil'];

/// Web sitesindeki adresin telefondaki karşılığı. Sunucu bildirimlerde ve kayıtlı aramalarda
/// sitenin adreslerini yollar (`/mesajlar?sohbet=…`, `/profil?sekme=ayarlar`).
String phoneAddress(String address) {
  final uri = Uri.parse(address);
  final q = uri.queryParameters;
  return switch (uri.path) {
    '' || '/' => '/ana-sayfa',
    '/ilanlar/hayvan' when q.isEmpty => '/ilanlar',
    '/mesajlar' when q.containsKey('sohbet') => '/sohbet/${q['sohbet']}',
    '/profil' when q.containsKey('sekme') => switch (q['sekme']) {
      'ilanlarim' => '/ilanlarim',
      'favoriler' => '/favorilerim',
      'ayarlar' => '/ayarlar',
      _ => '/profil',
    },
    '/egitim-danismanlik' when q.containsKey('soru') => '/egitim/soru/${q['soru']}',
    '/egitim-danismanlik' when q.containsKey('kurs') => '/egitim/kurs/${q['kurs']}',
    '/guven-sistemi' when q.containsKey('kayit') => '/uyusmazlik/${q['kayit']}',
    '/yardim' when q.containsKey('talep') => '/talep/${q['talep']}',
    _ => address,
  };
}

/// Sunucudan gelen adresi açar: alt menüdeyse o sekmeye geçer, değilse üstüne yeni sayfa açar.
void openAddress(BuildContext context, String address) {
  final to = phoneAddress(address);
  if (tabPaths.contains(Uri.parse(to).path)) {
    context.go(to);
  } else {
    context.push(to);
  }
}
