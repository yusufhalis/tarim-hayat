import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'requests.dart';

/// Sunucunun yorum ve yanıtta kabul ettiği uzunluk.
const _limit = 1000;

/// Üyenin aldığı değerlendirmeler. Üyeyle yazışmış olmayı sunucu arar; değilse nedenini söyler.
class MemberReviews extends ConsumerStatefulWidget {
  const MemberReviews(this.seller, {super.key, required this.isMe});

  final SellerSummary seller;
  final bool isMe;

  @override
  ConsumerState<MemberReviews> createState() => _MemberReviewsState();
}

class _MemberReviewsState extends ConsumerState<MemberReviews> {
  int _pages = 1;

  void _refresh() => ref
    ..invalidate(reviewsProvider)
    ..invalidate(publicProfileProvider(widget.seller.id));

  Future<void> _write([Review? old]) async {
    if (!requireSignIn(context, ref, 'Değerlendirme yazmak için önce giriş yapmalısın.')) return;
    final saved = await showAppSheet<bool>(context, (_) => _ReviewSheet(widget.seller, old: old));
    if (saved != true || !mounted) return;
    showToast(context, 'Değerlendirmen kaydedildi. Teşekkürler.');
    _refresh();
  }

  Future<void> _reply(Review review) async {
    final saved = await saveSheet(
      context,
      title: 'Değerlendirmeyi yanıtla',
      subtitle: 'Yanıtın herkese görünür',
      submit: 'Kaydet',
      fields: [
        FieldSpec(
          'yanit',
          'Yanıtın',
          initial: review.reply ?? '',
          lines: 4,
          validator: (v) => v.length > _limit ? 'En çok 1.000 karakter yazabilirsin' : null,
        ),
      ],
      onSave: (v, _) => ref.read(engagementRepositoryProvider).replyReview(review.id, v['yanit']!),
    );
    if (!saved || !mounted) return;
    showToast(context, 'Yanıtın yayınlandı.');
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final seller = widget.seller;
    final pages = [for (var i = 1; i <= _pages; i++) ref.watch(reviewsProvider((userId: seller.id, page: i)))];
    final reviews = {
      for (final p in pages)
        for (final r in p.value?.items ?? const <Review>[]) r.id: r,
    }.values.toList();
    // Sunucu ilan belirtilmeyen ikinci değerlendirmeyi ilkinin yerine yazar; form eskisiyle açılır.
    final mine = reviews.where((r) => r.isMine && r.listingId == null).firstOrNull;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          // Büyük yazıda düğme başlığın altına iner; [Panel] başlığı yan yana sığmayınca heceden bölünüyor.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 9,
                children: [
                  Icon(AppIcons.star, size: 20, color: context.c.brandText),
                  Flexible(child: Text('Değerlendirmeler', style: context.tt.title)),
                ],
              ),
              if (!widget.isMe) TextButton(onPressed: () => _write(mine), child: const Text('Değerlendir')),
            ],
          ),
          AsyncBody(
            pages.first,
            compact: true,
            onRetry: () => ref.invalidate(reviewsProvider((userId: seller.id, page: 1))),
            builder: (first) => first.items.isEmpty
                ? EmptyState(
                    compact: true,
                    title: 'Henüz değerlendirme yok',
                    text: widget.isMe
                        ? 'Alışveriş yaptığın üyeler seni burada değerlendirebilir.'
                        : 'Bu üyeyle yazıştıysan ilk değerlendirmeyi sen yazabilirsin.',
                    icon: AppIcons.starLine,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (seller.hasRating) _Summary(seller),
                      for (final (i, r) in reviews.indexed) ...[
                        if (i > 0 || seller.hasRating) Divider(height: i == 0 ? 28 : 16, color: context.c.borderSoft),
                        _ReviewTile(
                          r,
                          onEdit: r.isMine ? () => _write(r) : null,
                          onReply: widget.isMe ? () => _reply(r) : null,
                        ),
                      ],
                      ..._more(pages.last),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  List<Widget> _more(AsyncValue<Paged<Review>> last) => [
    if (last.isLoading && !last.hasValue)
      const LoadingBox(height: 62)
    else if (last.hasError)
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: OutlinedButton(
          onPressed: () => ref.invalidate(reviewsProvider((userId: widget.seller.id, page: _pages))),
          child: const Text('Devamını Yükle'),
        ),
      )
    else if (last.value?.hasMore ?? false)
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: OutlinedButton(onPressed: () => setState(() => _pages++), child: const Text('Daha Fazla Değerlendirme')),
      ),
  ];
}

/// Ortalama puan ve kaç kişinin verdiği.
class _Summary extends StatelessWidget {
  const _Summary(this.seller);

  final SellerSummary seller;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        Text(Fmt.rating(seller.ratingAvg), style: context.tt.priceLg.copyWith(color: c.textStrong)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              Row(
                spacing: 2,
                children: [
                  for (var i = 1; i <= 5; i++)
                    Icon(
                      i <= seller.ratingAvg.round() ? AppIcons.star : AppIcons.starLine,
                      size: 18,
                      color: i <= seller.ratingAvg.round() ? c.gold : c.textMuted,
                    ),
                ],
              ),
              Text(
                '${Fmt.count(seller.ratingCount)} değerlendirme',
                style: context.tt.caption.copyWith(color: c.textSecondary),
              ),
            ],
          ),
        ),
      ],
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
    final name = reviewer?.displayName ?? 'Eski üye';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InitialsAvatar(name, size: 40, verified: reviewer?.isVerified ?? false, photo: reviewer?.avatarPath),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tt.label.copyWith(color: c.textStrong, height: 1.3),
                  ),
                  Text(
                    [Fmt.dateLong(review.createdAt), ?review.listingTitle].join('  •  '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tt.caption.copyWith(color: c.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Stars(review.rating.toDouble(), size: 17),
          ],
        ),
        if (review.comment case final comment?) ...[const SizedBox(height: 10), Text(comment, style: tt.body)],
        if (review.reply case final reply?) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.fill, borderRadius: ThRadius.brMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Satıcının yanıtı', style: tt.labelSm.copyWith(color: c.textSecondary)),
                const SizedBox(height: 3),
                Text(reply, style: tt.bodySm),
              ],
            ),
          ),
        ],
        Align(
          alignment: Alignment.centerRight,
          child: switch ((onEdit, onReply)) {
            (final edit?, _) => TextButton(onPressed: edit, child: const Text('Düzenle')),
            (_, final reply?) => TextButton(
              onPressed: reply,
              child: Text(review.reply == null ? 'Yanıtla' : 'Yanıtı düzenle'),
            ),
            _ => TextButton(
              onPressed: () => reportSheet(context, ref, target: 'review', id: review.id),
              style: TextButton.styleFrom(foregroundColor: c.textSecondary),
              child: const Text('Şikâyet et'),
            ),
          },
        ),
      ],
    );
  }
}

/// Puan ve yorum. Ancak kayıt sunucuya ulaşınca kapanır; yazılan yorum hatada kaybolmaz.
class _ReviewSheet extends ConsumerStatefulWidget {
  const _ReviewSheet(this.seller, {this.old});

  final SellerSummary seller;
  final Review? old;

  @override
  ConsumerState<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<_ReviewSheet> {
  static const _labels = ['Çok kötü', 'Kötü', 'Orta', 'İyi', 'Çok iyi'];

  late int _rating = widget.old?.rating ?? 0;
  late final _comment = TextEditingController(text: widget.old?.comment);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final comment = _comment.text.trim();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(engagementRepositoryProvider)
          .review(
            userId: widget.seller.id,
            listingId: widget.old?.listingId,
            rating: _rating,
            comment: comment.isEmpty ? null : comment,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e, st) {
      if (e is! AppFailure) FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st));
      if (mounted) {
        setState(() {
          _saving = false;
          _error = AppFailure.from(e).message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SheetLock(
      locked: _saving,
      child: AppSheet(
        title: 'Değerlendir',
        subtitle: widget.seller.displayName,
        actions: [ActionButton(label: 'Kaydet', onPressed: _rating == 0 ? null : _save)],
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
                    isSelected: i <= _rating,
                    onPressed: _saving
                        ? null
                        : () {
                            unawaited(HapticFeedback.selectionClick());
                            setState(() => _rating = i);
                          },
                    icon: Icon(
                      i <= _rating ? AppIcons.star : AppIcons.starLine,
                      size: 40,
                      color: i <= _rating ? c.gold : c.textMuted,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _rating == 0 ? 'Puan vermek için bir yıldıza dokun' : _labels[_rating - 1],
              textAlign: TextAlign.center,
              style: context.tt.label.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 18),
            LabeledField(
              'Yorumun (isteğe bağlı)',
              child: TextField(
                controller: _comment,
                minLines: 3,
                maxLines: 6,
                maxLength: _limit,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Anlatılan ile gördüğün aynı mıydı, teslim nasıl geçti?'),
              ),
            ),
            if (_error != null) SheetError(_error!),
          ],
        ),
      ),
    );
  }
}
