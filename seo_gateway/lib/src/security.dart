/// Her yanıtta bulunan güvenlik başlıkları.
Map<String, String> securityHeaders(String siteUrl) => {
      'x-content-type-options': 'nosniff',
      // Harita sunucusu (OpenStreetMap) isteğin hangi siteden geldiğini görmek ister; başka
      // sitelere yalnızca alan adı gider.
      'referrer-policy': 'strict-origin-when-cross-origin',
      if (siteUrl.startsWith('https:')) 'strict-transport-security': 'max-age=15552000',
    };

/// Uygulamanın bağlandığı adreslerin listesi (`Content-Security-Policy`): sayfaya yabancı bir
/// betik sızsa bile çalışamaz ve veriyi başka yere gönderemez.
///
/// Uygulama yeni bir dış adres kullanmaya başlarsa buraya da eklenmelidir.
String contentSecurityPolicy({required String backendUrl, required List<String> scriptHashes, required bool canvasKitFromGoogle}) {
  final google = canvasKitFromGoogle ? ' https://www.gstatic.com' : '';
  final live = backendUrl.replaceFirst('http', 'ws');
  const map = 'https://tile.openstreetmap.org';
  return [
    "default-src 'self'",
    // CanvasKit WebAssembly derler; `eval` açılmaz.
    "script-src 'self' 'wasm-unsafe-eval' ${scriptHashes.join(' ')}$google",
    "style-src 'self' 'unsafe-inline'",
    "img-src 'self' data: blob: $backendUrl $map",
    "font-src 'self' data:",
    // Uygulama görselleri ve yazı tiplerini de istek olarak indirir.
    "connect-src 'self' data: blob: $backendUrl $live $map https://fonts.gstatic.com$google",
    "worker-src 'self' blob:",
    "object-src 'none'",
    "base-uri 'self'",
    "form-action 'self'",
    "frame-ancestors 'none'",
  ].join('; ');
}
