import 'dart:async';
import 'dart:math' as math;

import 'package:supabase/supabase.dart';

import 'json.dart';

/// Kullanıcının özel kanalından gelen olay; ör. `message.new`.
typedef RealtimeEvent = ({String name, JsonMap payload});

/// Kullanıcının `user:<kimlik>` özel yayın kanalı.
///
/// Olay yükleri küçüktür (kimlikler); ayrıntı API'den yeniden okunur. Bağlantı
/// koparsa ya da sunucu kanalı geri çevirirse yeniden bağlanılır ve [reconnected]
/// tetiklenir; arada kaçan olaylar için dinleyenler verisini yenilemelidir.
class RealtimeHub {
  /// [_userId] kanalına bağlanır; sunucu geri çevirirse [_firstRetry] sonra yeniden dener.
  RealtimeHub(this._client, this._userId, {this._firstRetry = const Duration(seconds: 3)}) {
    _join();
  }

  static const _events = ['message.new', 'conversation.read', 'offer.updated', 'notification.new', 'emergency.updated'];

  final SupabaseClient _client;
  final String _userId;
  final Duration _firstRetry;
  final _controller = StreamController<RealtimeEvent>.broadcast();
  final _reconnected = StreamController<void>.broadcast();

  /// Kanal yenilenirken `null`.
  RealtimeChannel? _channel;
  Timer? _retry;
  int _refusals = 0;

  /// Bu ilk bağlanma değil: arada olay kaçmış olabilir.
  bool _again = false;

  /// Bütün olaylar.
  Stream<RealtimeEvent> get events => _controller.stream;

  /// Kopan bağlantı yeniden kuruldu.
  Stream<void> get reconnected => _reconnected.stream;

  void _join() {
    final channel = _channel = _client.channel('user:$_userId', opts: const RealtimeChannelConfig(private: true));
    for (final event in _events) {
      channel.onBroadcast(
        event: event,
        callback: (message) {
          if (!_controller.isClosed) _controller.add((name: event, payload: message.mapOrNull('payload') ?? message));
        },
      );
    }
    channel.subscribe((status, _) {
      if (_controller.isClosed || !identical(channel, _channel)) return;
      switch (status) {
        case RealtimeSubscribeStatus.subscribed:
          _retry?.cancel();
          _refusals = 0;
          if (_again) _reconnected.add(null);
        case RealtimeSubscribeStatus.channelError || RealtimeSubscribeStatus.closed:
          _joinLater();
        case RealtimeSubscribeStatus.timedOut:
          break; // Yanıt gelmeyince istemci kendisi yeniden dener.
      }
      _again = true;
    });
  }

  /// Uygulama uzun süre kapalı kaldıysa kanal, süresi dolmuş anahtarla istenir ve sunucu geri
  /// çevirir. İstemci bunu yeniden denemez; kanal burada, tazelenen anahtarla baştan istenir.
  /// Her geri çevrilmede bekleme iki katına, en çok bir dakikaya çıkar.
  void _joinLater() {
    _retry?.cancel();
    const longest = Duration(minutes: 1);
    final wait = _firstRetry * math.pow(2, math.min(_refusals++, 5)).toInt();
    _retry = Timer(wait < longest ? wait : longest, () async {
      // Hat kopuksa onu da kanalı da istemci geri getirir.
      if (!_client.realtime.isConnected) return _joinLater();
      final refused = _channel!;
      _channel = null;
      await _client.removeChannel(refused);
      if (!_controller.isClosed) _join();
    });
  }

  /// Kanaldan ayrılır.
  Future<void> dispose() async {
    _retry?.cancel();
    unawaited(_controller.close());
    unawaited(_reconnected.close());
    if (_channel case final channel?) await _client.removeChannel(channel);
  }
}
