import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// Gönderilecek fotoğraf ya da belge.
typedef OutgoingFile = ({Uint8List bytes, String name, String extension, String contentType});

/// Karşı tarafa henüz ulaşmamış mesaj: yüklenen dosya ya da gönderilemeyen yazı.
class Unsent {
  const Unsent(this.id, {this.text, this.file, this.error});

  /// Mesajın sunucuya giden kimliğidir. Yanıtı yolda kaybolan mesaj ulaşmış olabilir;
  /// sohbette aynı kimlikle görünürse burada gösterilmez.
  final String id;
  final String? text;
  final OutgoingFile? file;

  /// Gönderilemediyse nedeni; dosya yüklenirken null.
  final String? error;
}

/// Bir sohbetin gönderilmemişleri. Sohbetten çıkınca da durur, uygulama kapanınca silinir.
class Outbox extends Notifier<List<Unsent>> {
  Outbox(this.chatId);

  final String chatId;

  /// Yazı kutusunda kalan metin; sohbete dönünce yerindedir.
  String draft = '';

  /// Dosyalar seçildikleri sırayla, tek tek yüklenir.
  Future<void> _uploads = Future.value();

  @override
  List<Unsent> build() {
    // Hesap değişince önceki kullanıcının yazdıkları kalmaz.
    ref.watch(currentUserIdProvider);
    draft = '';
    return const [];
  }

  /// Yazıyı gönderir; giderken sohbette görünür, gönderilemezse nedeniyle burada bekler. Gönderilemeyen yazı
  /// yeniden yazılırsa ikinci mesaj olmaz, bekleyen yeniden gönderilir.
  Future<void> sendText(String text) {
    final waiting = state.where((u) => u.text == text).firstOrNull;
    return waiting == null ? _send(const Uuid().v4(), text) : retry(waiting);
  }

  Future<void> _send(String id, String text) async {
    final error = await _problem(ref.read(chatProvider(chatId).notifier).send(text, clientId: id));
    if (error != null && ref.mounted) state = [...state, Unsent(id, text: text, error: error)];
  }

  /// Dosyayı yükleyip gönderir; bitene kadar burada görünür.
  Future<void> sendFile(OutgoingFile file) async {
    if (ref.mounted) await _upload(Unsent(const Uuid().v4(), file: file));
  }

  /// Aynı kimlikle gider: ilk deneme ulaştıysa sunucu ikinci kez yazmaz.
  Future<void> retry(Unsent item) {
    discard(item);
    return item.file == null ? _send(item.id, item.text!) : _upload(Unsent(item.id, file: item.file));
  }

  void discard(Unsent item) => state = [
    for (final u in state)
      if (u.id != item.id) u,
  ];

  Future<void> _upload(Unsent item) {
    state = [...state, item];
    return _uploads = _uploads.then((_) async {
      if (!ref.mounted) return;
      final (:bytes, :name, :extension, :contentType) = item.file!;
      final chat = ref.read(chatProvider(chatId).notifier);
      final error = await _problem(
        chat.sendFile(bytes, name: name, extension: extension, contentType: contentType, clientId: item.id),
      );
      if (!ref.mounted) return;
      if (error == null) return discard(item);
      state = [for (final u in state) u.id == item.id ? Unsent(u.id, file: u.file, error: error) : u];
    });
  }

  /// Gönderimin bitmesini bekler; olmadıysa nedenini döndürür.
  static Future<String?> _problem(Future<void> sending) async {
    try {
      await sending;
      return null;
    } on Object catch (e, st) {
      if (e is! AppFailure) FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st));
      return AppFailure.from(e).message;
    }
  }
}

/// Bkz. [Outbox]; parametre sohbetin kimliğidir.
final outboxProvider = NotifierProvider.family<Outbox, List<Unsent>, String>(Outbox.new);
