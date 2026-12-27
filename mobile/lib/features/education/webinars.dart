import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/device.dart';
import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'course_parts.dart';

/// Yaklaşan canlı seminerler.
class WebinarList extends ConsumerWidget {
  const WebinarList({super.key, required this.onCourses});

  /// Seminer yokken derslere götüren düğme.
  final VoidCallback onCourses;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncBody(
    ref.watch(webinarsProvider),
    onRetry: () => ref.invalidate(webinarsProvider),
    loading: Shimmer(
      child: Column(spacing: 14, children: [for (var i = 0; i < 3; i++) const SkeletonBox(height: 188, radius: 18)]),
    ),
    builder: (list) => list.isEmpty
        ? EmptyState(
            title: 'Yaklaşan seminer yok',
            text: 'Yeni bir canlı seminer planlandığında tarihi burada göreceksin.',
            icon: AppIcons.calendar,
            action: FilledButton(onPressed: onCourses, child: const Text('Derslere Göz At')),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [for (final w in list) WebinarCard(w, key: ValueKey(w.id))],
          ),
  );
}

/// Üyenin kayıtlı olduğu, başlamak üzere olan ya da süren seminer. Hatırlatma bildirimi de
/// başlamasına yaklaşık bir saat kala gelir ve bu sayfayı açar.
Webinar? startingWebinar(List<Webinar> list) {
  final soon = DateTime.now().add(const Duration(minutes: 65));
  return list.where((w) => w.registered && w.startsAt.isBefore(soon)).firstOrNull;
}

/// Seminerin günü, konusu, anlatanı ve katılma düğmeleri.
class WebinarCard extends ConsumerWidget {
  const WebinarCard(this.webinar, {super.key});

  final Webinar webinar;

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    if (!requireSignIn(context, ref, 'Seminere katılmak için önce giriş yapmalısın.')) return;
    final w = webinar;
    if (w.registered) {
      final sure = await confirmSheet(
        context,
        title: 'Seminerden vazgeçiyor musun?',
        text: '“${w.title}” için yerin boşalır, hatırlatma da gelmez.',
        action: 'Kaydımı Sil',
        danger: true,
      );
      if (!sure || !context.mounted) return;
    }
    final saved = await runAction(
      context,
      () => ref.read(educationRepositoryProvider).registerWebinar(w.id, on: !w.registered),
      success: w.registered ? 'Kaydın silindi.' : 'Yerin ayrıldı. Başlamadan önce hatırlatacağız.',
    );
    if (saved && context.mounted) ref.invalidate(webinarsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final w = webinar;
    final at = w.startsAt;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 54, minHeight: 56),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(color: c.goldSoft, borderRadius: ThRadius.brSm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${at.day}'.padLeft(2, '0'), style: tt.h3.copyWith(color: c.goldText, height: 1.1)),
                    Text(
                      Fmt.monthsShort[at.month - 1],
                      style: tt.caption.copyWith(color: c.goldText, fontWeight: FontWeight.w600, height: 1.2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(w.title, style: tt.subtitle.copyWith(color: c.textStrong, height: 1.3)),
                    const SizedBox(height: 5),
                    Text(
                      '${Fmt.weekday(at)} ${Fmt.time(at)}  •  ${durationText(w.minutes)}',
                      style: tt.bodySm.copyWith(color: c.text, fontWeight: FontWeight.w600),
                    ),
                    if (w.host case final host?) Text(host, style: tt.bodySm.copyWith(color: c.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
          if (w.description case final text?) ...[const SizedBox(height: 12), _Expandable(text)],
          const SizedBox(height: 14),
          if (w.registered) ...[
            const Align(
              alignment: Alignment.centerLeft,
              child: AppBadge('Katılıyorsun', tone: Tone.success, icon: AppIcons.checkCircle),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (w.joinUrl case final url?)
                  FilledButton.icon(
                    onPressed: () => runAction(context, () => openLink(url)),
                    icon: const Icon(AppIcons.video, size: 19),
                    label: const Text('Yayını Aç'),
                  ),
                ActionButton(label: 'Kaydımı Sil', outlined: true, onPressed: () => _toggle(context, ref)),
              ],
            ),
          ] else
            ActionButton(label: 'Katıl', onPressed: () => _toggle(context, ref)),
        ],
      ),
    );
  }
}

/// Üç satırı aşan açıklama; dokununca bütünü görünür.
class _Expandable extends StatefulWidget {
  const _Expandable(this.text);

  final String text;

  @override
  State<_Expandable> createState() => _ExpandableState();
}

class _ExpandableState extends State<_Expandable> {
  static const _lines = 3;
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final style = context.tt.bodySm.copyWith(color: c.textSecondary);
    return LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: DefaultTextStyle.of(context).style.merge(style)),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: _lines,
        )..layout(maxWidth: box.maxWidth);
        final long = painter.didExceedMaxLines;
        painter.dispose();
        final text = Text(
          widget.text,
          maxLines: _open ? null : _lines,
          overflow: _open ? null : TextOverflow.ellipsis,
          style: style,
        );
        if (!long) return text;
        return InkWell(
          onTap: () => setState(() => _open = !_open),
          borderRadius: ThRadius.brSm,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              text,
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(_open ? 'Kısalt' : 'Devamını oku', style: context.tt.label.copyWith(color: c.brandText)),
              ),
            ],
          ),
        );
      },
    );
  }
}
