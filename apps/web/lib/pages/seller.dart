import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/icons.dart';
import '../widgets/feedback.dart';
import '../widgets/form_dialog.dart';
import '../widgets/listing_results.dart';
import '../widgets/listing_widgets.dart';
import '../widgets/requests.dart';
import '../widgets/ui.dart';

/// Üyenin herkese açık sayfası: tanıtım, ilanlar ve değerlendirmeler.
class SellerPage extends ConsumerWidget {
  const SellerPage({super.key, required this.id, this.params = const {}});

  final String id;

  /// İlan listesinin sıralaması, görünümü ve sayfası.
  final Map<String, String> params;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(publicProfileProvider(id));
    final profile = value.value;
    if (profile == null) {
      final missing = value.hasError && AppFailure.from(value.error!) is NotFoundFailure;
      return PageTitle(
        missing ? 'Üye bulunamadı' : 'Üye',
        child: PageBody(
          children: [
            if (missing)
              EmptyState(
                title: 'Üye bulunamadı',
                text: 'Hesap kapatılmış ya da bağlantı hatalı olabilir.',
                icon: AppIcons.search,
                action: FilledButton(onPressed: () => context.go('/ilanlar/hayvan'), child: const Text('İlanlara Dön')),
              )
            else
              AsyncBody(value, onRetry: () => ref.invalidate(publicProfileProvider(id)), loading: const LoadingBox(height: 520), builder: (_) => const SizedBox.shrink()),
          ],
        ),
      );
    }

    final seller = profile.summary;
    final isMe = ref.watch(currentUserIdProvider) == id;
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SellerCard(seller, linked: false),
        const SizedBox(height: 16),
        _Facts(profile),
        const SizedBox(height: 16),
        if (isMe) FilledButton.icon(onPressed: () => context.go('/profil'), icon: const Icon(AppIcons.edit, size: 17), label: const Text('Profilimi Düzenle')) else if (!profile.isSuspended) _Actions(seller),
      ],
    );
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (profile.bio case final bio? when bio.isNotEmpty) ...[
          Panel(title: 'Hakkında', icon: AppIcons.info, child: Text(bio, style: context.tt.body)),
          const SizedBox(height: 26),
        ],
        SectionHeader(isMe ? 'Yayındaki ilanların' : 'Yayındaki ilanları'),
        ListingResults(
          params: params,
          saveName: '${seller.displayName} ilanları',
          query: ListingQuery(filters: {'seller_id': id}),
          empty: const EmptyState(title: 'Yayında ilan yok', text: 'Bu üyenin şu an yayında olan bir ilanı bulunmuyor.', icon: AppIcons.listings),
        ),
        const SizedBox(height: 26),
        _Reviews(seller, isMe: isMe),
      ],
    );
    return PageTitle(
      seller.displayName,
      child: PageBody(
        children: [
          // Telefonda da rozetlerden önce, sayfanın başında görünsün.
          if (profile.isSuspended) ...[
            const Callout(title: 'Bu hesap askıya alındı', text: 'İnceleme bitene kadar bu üyeyle alışveriş yapma.', icon: AppIcons.warning, tone: Tone.danger),
            const SizedBox(height: 18),
          ],
          if (context.isDesktop)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 340, child: side), const SizedBox(width: 24), Expanded(child: main)])
          else ...[
            side,
            const SizedBox(height: 24),
            main,
          ],
        ],
      ),
    );
  }
}

/// Konum, üyelik ve yanıt bilgileri.
class _Facts extends StatelessWidget {
  const _Facts(this.profile);

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final seller = profile.summary;
    final facts = <(IconData, String)>[
      if (profile.place case final place?) (AppIcons.pin, place.label),
      (AppIcons.calendar, Fmt.memberSince(seller.memberSince)),
      if (seller.lastSeenAt case final seen?) (AppIcons.clock, Fmt.lastSeen(seen, DateTime.now())),
      if (profile.responseTimeLabel case final label?) (AppIcons.messages, label),
      if (profile.responseRateLabel case final label?) (AppIcons.checkCircle, label),
    ];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, (icon, text)) in facts.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            IconLabel(icon, text),
          ],
        ],
      ),
    );
  }
}

/// Mesaj, şikâyet ve engelleme.
class _Actions extends ConsumerWidget {
  const _Actions(this.seller);

  final SellerSummary seller;

  Future<void> _block(BuildContext context, WidgetRef ref, {required bool blocked}) async {
    if (!requireSignIn(context, ref, 'Üye engellemek için önce giriş yapmalısın.')) return;
    if (blocked) {
      final sure = await confirmDialog(
        context,
        title: '${seller.displayName} engellensin mi?',
        text: 'Birbirinize mesaj ve teklif gönderemezsiniz. Engeli istediğin zaman kaldırabilirsin.',
        action: 'Engelle',
      );
      if (!sure || !context.mounted) return;
    }
    final ok = await runAction(context, () => ref.read(profileRepositoryProvider).block(seller.id, blocked: blocked), success: blocked ? 'Üye engellendi.' : 'Engel kaldırıldı.');
    if (ok && context.mounted) ref.invalidate(blockedUsersProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocked = ref.watch(blockedUsersProvider).value?.any((u) => u.id == seller.id) ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ActionButton(label: 'Mesaj Gönder', icon: AppIcons.messages, onPressed: blocked ? null : () => openChat(context, ref, userId: seller.id)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: TextButton(onPressed: () => reportDialog(context, ref, target: 'user', id: seller.id), child: const Text('Şikâyet et'))),
            Expanded(child: TextButton(onPressed: () => _block(context, ref, blocked: !blocked), child: Text(blocked ? 'Engeli kaldır' : 'Engelle'))),
          ],
        ),
      ],
    );
  }
}

/// Üyenin aldığı değerlendirmeler.
class _Reviews extends ConsumerStatefulWidget {
  const _Reviews(this.seller, {required this.isMe});

  final SellerSummary seller;
  final bool isMe;

  @override
  ConsumerState<_Reviews> createState() => _ReviewsState();
}

class _ReviewsState extends ConsumerState<_Reviews> {
  int _page = 1;

  void _refresh() => ref
    ..invalidate(reviewsProvider)
    ..invalidate(publicProfileProvider(widget.seller.id));

  Future<void> _write([Review? old]) async {
    if (!requireSignIn(context, ref, 'Değerlendirme yazmak için önce giriş yapmalısın.')) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _ReviewDialog(
        widget.seller.displayName,
        old: old,
        onSave: (rating, comment) => ref.read(engagementRepositoryProvider).review(userId: widget.seller.id, listingId: old?.listingId, rating: rating, comment: comment.isEmpty ? null : comment),
      ),
    );
    if (saved != true || !mounted) return;
    showToast(context, 'Değerlendirmen kaydedildi. Teşekkürler.');
    _refresh();
  }

  Future<void> _reply(Review review) async {
    final saved = await saveDialog(
      context,
      title: 'Değerlendirmeyi yanıtla',
      subtitle: 'Yanıtın herkese görünür',
      icon: AppIcons.messages,
      submit: 'Kaydet',
      fields: [FieldSpec('yanit', 'Yanıtın', initial: review.reply ?? '', lines: 4, validator: (v) => v.length > 1000 ? 'En çok 1.000 karakter yazabilirsin' : null)],
      onSave: (v, _) => ref.read(engagementRepositoryProvider).replyReview(review.id, v['yanit']!),
    );
    if (!saved || !mounted) return;
    showToast(context, 'Yanıtın yayınlandı.');
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final key = (userId: widget.seller.id, page: _page);
    return Panel(
      title: 'Değerlendirmeler',
      icon: AppIcons.star,
      trailing: widget.isMe ? null : TextButton(onPressed: _write, child: const Text('Değerlendir')),
      child: AsyncBody(
        ref.watch(reviewsProvider(key)),
        compact: true,
        onRetry: () => ref.invalidate(reviewsProvider(key)),
        builder: (page) => page.items.isEmpty
            ? EmptyState(
                compact: true,
                title: 'Henüz değerlendirme yok',
                text: widget.isMe ? 'Alışveriş yaptığın üyeler seni burada değerlendirebilir.' : 'Bu üyeyle yazıştıysan ilk değerlendirmeyi sen yazabilirsin.',
                icon: AppIcons.starLine,
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, r) in page.items.indexed) ...[
                    if (i > 0) const Divider(height: 28),
                    _ReviewTile(r, onEdit: r.isMine ? () => _write(r) : null, onReply: widget.isMe ? () => _reply(r) : null),
                  ],
                  if (page.total > page.pageSize) ...[
                    const SizedBox(height: 18),
                    Pager(page: page.page, last: (page.total / page.pageSize).ceil(), onPage: (p) => setState(() => _page = p)),
                  ],
                ],
              ),
      ),
    );
  }
}

class _ReviewTile extends ConsumerWidget {
  const _ReviewTile(this.review, {this.onEdit, this.onReply});

  final Review review;

  /// Kendi değerlendirmem.
  final VoidCallback? onEdit;

  /// Benim hakkımdaki değerlendirme.
  final VoidCallback? onReply;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final reviewer = review.reviewer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            InitialsAvatar(reviewer?.displayName ?? 'Eski üye', size: 40, verified: reviewer?.isVerified ?? false, photo: reviewer?.avatarPath),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(reviewer?.displayName ?? 'Eski üye', maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.label.copyWith(color: c.textStrong)),
                  Text([Fmt.dateLong(review.createdAt), ?review.listingTitle].join('  •  '), maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.caption.copyWith(color: c.textMuted)),
                ],
              ),
            ),
            Stars(review.rating.toDouble()),
          ],
        ),
        if (review.comment case final comment?) ...[const SizedBox(height: 10), Text(comment, style: tt.body)],
        if (review.reply case final reply?) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.fill, borderRadius: ThRadius.brSm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Text('Satıcının yanıtı', style: tt.labelSm.copyWith(color: c.textSecondary)), const SizedBox(height: 3), Text(reply, style: tt.bodySm)],
            ),
          ),
        ],
        Align(
          alignment: Alignment.centerRight,
          child: switch ((onEdit, onReply)) {
            (final edit?, _) => TextButton(onPressed: edit, child: const Text('Düzenle')),
            (_, final reply?) => TextButton(onPressed: reply, child: Text(review.reply == null ? 'Yanıtla' : 'Yanıtı düzenle')),
            _ => TextButton(onPressed: () => reportDialog(context, ref, target: 'review', id: review.id), child: const Text('Şikâyet et')),
          },
        ),
      ],
    );
  }
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog(this.name, {required this.onSave, this.old});

  final String name;
  final Review? old;

  /// Pencere ancak kayıt sunucuya ulaşınca kapanır; yazılan yorum hatada kaybolmaz.
  final Future<void> Function(int rating, String comment) onSave;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  static const _labels = ['Çok kötü', 'Kötü', 'Orta', 'İyi', 'Çok iyi'];

  late int _rating = widget.old?.rating ?? 0;
  late final _comment = TextEditingController(text: widget.old?.comment);
  String? _error;

  Future<void> _save() async {
    setState(() => _error = null);
    try {
      await widget.onSave(_rating, _comment.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppDialog(
      title: 'Değerlendir',
      subtitle: widget.name,
      icon: AppIcons.star,
      width: 440,
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
        ActionButton(label: 'Kaydet', onPressed: _rating == 0 ? null : _save),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: _labels[i - 1],
                  onPressed: () => setState(() => _rating = i),
                  icon: Icon(i <= _rating ? AppIcons.star : AppIcons.starLine, size: 34, color: i <= _rating ? c.gold : c.textMuted),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(_rating == 0 ? 'Puan vermek için bir yıldıza dokun' : _labels[_rating - 1], textAlign: TextAlign.center, style: context.tt.label.copyWith(color: c.textSecondary)),
          const SizedBox(height: 16),
          LabeledField('Yorumun (isteğe bağlı)', child: TextField(controller: _comment, minLines: 3, maxLines: 6, maxLength: 1000, decoration: const InputDecoration(hintText: 'Anlatılan ile gördüğün aynı mıydı, teslim nasıl geçti?'))),
          if (_error != null) DialogError(_error!),
        ],
      ),
    );
  }
}
