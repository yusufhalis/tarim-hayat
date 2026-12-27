/// Supabase bağlantı ayarları.
///
/// Değerler derleme sırasında verilir:
/// `--dart-define-from-file=config/uretim.json`
/// (`SUPABASE_URL`, `SUPABASE_KEY`). Buradaki anahtar herkese açık
/// (publishable / anon) anahtardır; gizli `service_role` anahtarı istemciye
/// ASLA konmaz.
class BackendConfig {
  /// Ayarları elle verir (testler).
  const BackendConfig({required this.url, required this.key});

  /// Derleme sabitlerinden okur.
  const BackendConfig.fromEnvironment()
      : url = const String.fromEnvironment('SUPABASE_URL'),
        key = const String.fromEnvironment('SUPABASE_KEY');

  /// Proje adresi; ör. `https://abcd.supabase.co`.
  final String url;

  /// Herkese açık anahtar.
  final String key;

  /// İki değer de verilmiş mi?
  bool get isConfigured => url.isNotEmpty && key.isNotEmpty;
}
