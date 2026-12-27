import 'dart:async';
import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:supabase/supabase.dart';

import 'backend_client.dart';

/// Site haritasındaki ilan.
typedef ListedSlug = ({String slug, DateTime? updatedAt});

/// Aynı anda açılan en çok bağlantı; fazlası sırada bekler, süresi dolan hiç gönderilmez.
const _maxConnections = 32;

/// Ziyaretçinin görebildiği içerik; uygulamayla aynı depolardan, aynı yetkiyle okunur.
class SiteContent {
  /// [config] sunucusuna bağlanır. [timeout] içinde yanıt gelmezse istek iptal edilir.
  SiteContent(BackendConfig config, {http.Client? httpClient, this.timeout = const Duration(seconds: 2), DateTime Function()? now})
      : _http = BackendClient(
          httpClient ??
              IOClient(HttpClient()
                ..connectionTimeout = timeout
                ..maxConnectionsPerHost = _maxConnections),
          now: now,
        ) {
    _client = SupabaseClient(
      config.url,
      config.key,
      httpClient: _http,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      postgrestOptions: PostgrestClientOptions(retryEnabled: false, requestTimeout: timeout),
    );
  }

  /// Bir isteğin en uzun süresi.
  final Duration timeout;

  final http.Client _http;
  late final SupabaseClient _client;
  late final FileStore _files = FileStore(_client);

  /// İlanlar.
  late final ListingRepository listings = ListingRepository(_client, _files);

  /// Üyeler.
  late final ProfileRepository profiles = ProfileRepository(_client, _files);

  /// Kurslar ve webinarlar.
  late final EducationRepository education = EducationRepository(_client);

  /// Hibe ve sigorta kartları.
  late final FinanceRepository finance = FinanceRepository(_client);

  /// Piyasa fiyatları.
  late final MarketRepository market = MarketRepository(_client);

  /// Sık sorulan sorular ve site ayarları.
  late final SupportRepository support = SupportRepository(_client);

  /// Herkese açık dosyanın tam adresi.
  String fileUrl(FileBucket bucket, String path) => _files.publicUrl(bucket, path);

  /// Yayındaki bütün ilanlar (site haritası); 5.000'lik parçalarla okunur.
  Stream<ListedSlug> allListings() async* {
    num? after = 0;
    while (after != null) {
      final json = await guard(() async => await _client
          .rpc<Map<String, dynamic>>('sitemap_listings', params: {'p_after': after, 'p_limit': 5000})
          .retry(enabled: false, requestTimeout: const Duration(seconds: 15)));
      for (final item in (json['items'] as List<Object?>).cast<Map<String, Object?>>()) {
        yield (slug: item['slug']! as String, updatedAt: DateTime.tryParse('${item['updated_at']}'));
      }
      final next = json['next_after'] as num?;
      // İlerlemeyen bir yanıt sonsuz döngüye çevrilmesin.
      after = next == null || next <= after ? null : next;
    }
  }

  /// Bağlantıları kapatır.
  Future<void> close() async {
    await _client.dispose();
    _http.close();
  }
}
