import 'package:http/http.dart' as http;

/// Veritabanı sunucusuna giden istekler.
///
/// Sunucu art arda yanıt vermezse kısa bir süre hiç sorulmaz: ziyaretçi her sayfada sürenin
/// dolmasını beklemez, toparlanmaya çalışan sunucuya da yük binmez.
class BackendClient extends http.BaseClient {
  /// [inner] üzerinden gönderir.
  BackendClient(http.Client inner, {DateTime Function()? now}) : _inner = inner, _now = now ?? DateTime.now;

  /// Bu kadar istek üst üste yanıtsız kalınca ara verilir.
  static const maxFailures = 5;

  /// Aranın süresi. Sonrasında ilk yanıtsız istek arayı yeniden başlatır.
  static const pause = Duration(seconds: 5);

  final http.Client _inner;
  final DateTime Function() _now;
  var _failures = 0;
  DateTime? _pausedUntil;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (_pausedUntil case final until? when _now().isBefore(until)) {
      throw http.ClientException('Sunucu yanıt vermiyor, birazdan yeniden sorulacak', request.url);
    }
    try {
      final response = await _inner.send(request);
      _failures = 0;
      return response;
    } on Exception {
      if (++_failures >= maxFailures) _pausedUntil = _now().add(pause);
      rethrow;
    }
  }

  @override
  void close() => _inner.close();
}
