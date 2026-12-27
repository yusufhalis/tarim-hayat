import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../kit/kit.dart';

/// Kapanan hesapta karşı tarafın adı; sunucu da bu adı yollar.
const goneName = 'Ayrılmış üye';

extension TalkInfo on Conversation {
  String get name => other?.displayName ?? goneName;

  /// Karşı tarafın hesabı kapanmış mı?
  bool get isGone => name == goneName;

  bool get canOffer => listing?.status == ListingStatus.active && !blocked && !isGone;

  /// İlanın sahibi sohbette karşı teklif verir, öteki taraf teklif verir.
  String get offerLabel => isListingOwner ? 'Karşı Teklif Ver' : 'Teklif Ver';
}

/// Hangi sohbet listesi: arama metni ve arşiv.
typedef TalkBox = ({String query, bool archived});

/// Sohbet listesinin ilk sayfadan sonrası. İlk sayfa canlı yenilenir, eskiler kaydırdıkça eklenir.
///
/// İlk sayfanın o günkü hâli de içindedir ki yeni mesajla aşağı kayan sohbet kaybolmasın.
class OlderTalks extends Notifier<CursorPage<Conversation>?> {
  OlderTalks(this.box);

  final TalkBox box;

  @override
  CursorPage<Conversation>? build() {
    ref.watch(currentUserIdProvider);
    return null;
  }

  Future<void> load(CursorPage<Conversation> first) async {
    final before = state ?? first;
    final next = await ref
        .read(messagingRepositoryProvider)
        .conversations(query: box.query.isEmpty ? null : box.query, archived: box.archived, before: before.nextCursor);
    if (!ref.mounted) return;
    final known = {for (final x in before.items) x.id};
    final fresh = [
      for (final x in next.items)
        if (!known.contains(x.id)) x,
    ];
    state = CursorPage(items: [...before.items, ...fresh], nextCursor: fresh.isEmpty ? null : next.nextCursor);
  }
}

/// Bkz. [OlderTalks].
final olderTalksProvider = NotifierProvider.autoDispose.family<OlderTalks, CursorPage<Conversation>?, TalkBox>(
  OlderTalks.new,
);

/// Sohbeti arşivler ya da arşivden çıkarır; ardından [reloadTalks] çağrılmalıdır.
Future<bool> toggleArchive(BuildContext context, WidgetRef ref, Conversation talk) => runAction(
  context,
  () => ref.read(messagingRepositoryProvider).archive(talk.id, archived: !talk.archived),
  success: talk.archived ? 'Sohbet arşivden çıkarıldı.' : 'Sohbet arşivlendi.',
);

/// Sohbet bir listeden ötekine geçince ikisi de baştan okunur.
void reloadTalks(WidgetRef ref) => ref
  ..invalidate(conversationsProvider)
  ..invalidate(archivedConversationsProvider)
  ..invalidate(olderTalksProvider);
