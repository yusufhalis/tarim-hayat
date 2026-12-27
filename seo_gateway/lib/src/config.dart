import 'dart:convert';

import 'package:core_data/core_data.dart' show BackendConfig;

/// Ayarlarda hata: iletisi olduğu gibi ekrana yazılır ve geçit başlamaz.
class ConfigException implements Exception {
  /// [message]: neyin yanlış olduğu ve nasıl düzeltileceği.
  const ConfigException(this.message);

  /// Açıklama.
  final String message;

  @override
  String toString() => message;
}

/// Geçidin ayarları.
///
/// Öncelik sırası: komut satırı, `--config` dosyası, ortam değişkenleri, varsayılanlar.
class GatewayConfig {
  /// Ayarları elle verir (testler).
  const GatewayConfig({
    required this.webRoot,
    required this.siteUrl,
    this.backend = const BackendConfig(url: '', key: ''),
    this.host = '127.0.0.1',
    this.port = 8080,
  });

  /// Komut satırını, ayar dosyasını ve ortam değişkenlerini birleştirir.
  /// Hatalı ya da eksik değerde [ConfigException] atar.
  factory GatewayConfig.parse(List<String> args, {Map<String, String> env = const {}, required String Function(String path) readFile}) {
    final positional = <String>[];
    var file = const <String, String>{};
    for (final arg in args) {
      if (arg.startsWith('--config=')) {
        file = _readConfigFile(arg.substring('--config='.length), readFile);
      } else if (arg.startsWith('-')) {
        throw ConfigException('Bilinmeyen seçenek: $arg\n\n$usage');
      } else {
        positional.add(arg);
      }
    }
    if (positional.length > 2) throw ConfigException('Fazladan değer: ${positional[2]}\n\n$usage');

    String value(String name) => (file[name] ?? env[name] ?? '').trim();
    String orElse(String text, String fallback) => text.isEmpty ? fallback : text;

    final portText = positional.length > 1 ? positional[1] : orElse(value('PORT'), '8080');
    final port = int.tryParse(portText);
    if (port == null || port < 0 || port > 65535) throw ConfigException('Port 0 ile 65535 arasında bir sayı olmalı: "$portText"');

    final url = value('SUPABASE_URL');
    final key = value('SUPABASE_KEY');
    if (url.isEmpty != key.isEmpty) throw ConfigException('SUPABASE_URL ve SUPABASE_KEY birlikte verilmeli; ${url.isEmpty ? 'SUPABASE_URL' : 'SUPABASE_KEY'} eksik.');
    if (_isSecretKey(key)) {
      throw const ConfigException('SUPABASE_KEY gizli (secret / service_role) bir anahtar. Geçide yalnızca herkese açık (publishable / anon) anahtar verilir.');
    }

    final host = orElse(value('HOST'), '127.0.0.1');
    final site = value('SITE_URL');
    // Yanlış adres arama sonuçlarına ve paylaşımlara yazılırdı; yayındaki sunucu tahminle başlamaz.
    if (site.isEmpty && !_isLoopback(host)) {
      throw ConfigException('SITE_URL eksik. Dışarıya açılan sunucuda (HOST=$host) sitenin ziyaretçiye görünen adresini ver, ör. SITE_URL=https://ornek.com');
    }
    return GatewayConfig(
      webRoot: positional.isNotEmpty ? positional[0] : orElse(value('WEB_ROOT'), 'apps/web/build/web'),
      siteUrl: site.isEmpty ? 'http://localhost:$port' : _origin('SITE_URL', site),
      backend: BackendConfig(url: url.isEmpty ? '' : _origin('SUPABASE_URL', url), key: key),
      host: host,
      port: port,
    );
  }

  /// Yardım metni.
  static const usage = '''
Kullanım: dart run seo_gateway/bin/server.dart [<web klasörü> [<port>]] [--config=<dosya.json>]

Ortam değişkenleri:
  SUPABASE_URL  Supabase proje adresi
  SUPABASE_KEY  Herkese açık (publishable) anahtar
  SITE_URL      Sitenin ziyaretçiye görünen adresi, ör. https://ornek.com (yayında zorunlu)
  WEB_ROOT      Derlenmiş uygulama klasörü (apps/web/build/web)
  PORT          Dinlenecek port (8080)
  HOST          Dinlenecek ağ adresi (127.0.0.1; dışarıya açmak için 0.0.0.0)

--config dosyası aynı adlarla değer verir ve ortam değişkenlerinden önce gelir
(ör. apps/web/config/uretim.json).''';

  /// Derlenmiş uygulamanın klasörü (`index.html` burada).
  final String webRoot;

  /// Sitenin ziyaretçiye görünen adresi, sonunda `/` olmadan. İstekteki `Host`
  /// başlığı bilerek kullanılmaz: önbelleğe başkasının adresi yazdırılabilirdi.
  final String siteUrl;

  /// Sunucu bağlantısı; boşsa sayfalar yalnızca sabit metinlerle sunulur.
  final BackendConfig backend;

  /// Dinlenecek ağ adresi.
  final String host;

  /// Dinlenecek port.
  final int port;
}

Map<String, String> _readConfigFile(String path, String Function(String path) readFile) {
  final Object? json;
  try {
    json = jsonDecode(readFile(path));
  } on FormatException {
    throw ConfigException('Ayar dosyası geçerli JSON değil: $path');
  } on Exception {
    throw ConfigException('Ayar dosyası okunamadı: $path');
  }
  if (json is! Map<String, Object?>) throw ConfigException('Ayar dosyası {"AD": "değer"} biçiminde olmalı: $path');
  return {for (final e in json.entries) if (e.value != null) e.key: '${e.value}'};
}

/// `https://ornek.com/` → `https://ornek.com`; alt klasör, sorgu ve başka şema kabul edilmez.
String _origin(String name, String text) {
  final uri = Uri.tryParse(text);
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http')) || uri.host.isEmpty || !(uri.path.isEmpty || uri.path == '/') || uri.hasQuery || uri.hasFragment) {
    throw ConfigException('$name "https://ornek.com" biçiminde olmalı (alt klasör olmadan): "$text"');
  }
  return uri.origin;
}

/// Yalnızca bu bilgisayardan erişilen adres mi?
bool _isLoopback(String host) => host == 'localhost' || host == '::1' || host.startsWith('127.');

bool _isSecretKey(String key) {
  if (key.startsWith('sb_secret_')) return true;
  final parts = key.split('.');
  if (parts.length != 3) return false;
  try {
    final claims = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
    return claims is Map && claims['role'] == 'service_role';
  } on FormatException {
    return false;
  }
}
