import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../admin/shared.dart' show PagedSliver;
import 'compose.dart';

Tone topicTone(QuestionTopic topic) => topic == QuestionTopic.vet ? Tone.sky : Tone.brand;

/// Soru sorma sayfasını açar; soru yayınlanırsa soruyu, vazgeçilirse null döndürür.
Future<Question?> askQuestion(BuildContext context, WidgetRef ref) async {
  final draft = ref.read(draftProvider(''));
  final asked = await composeSheet(
    context,
    draft: draft,
    title: 'Uzmana Sor',
    subtitle: 'Sorun herkese açık yayınlanır; kişisel bilgi yazma',
    hint: 'Örneğin: Gebe düveye hangi aşılar yapılır?',
    submit: 'Soruyu Yayınla',
    length: (min: 10, max: 1000),
    top: ValueListenableBuilder(
      valueListenable: draft.topic,
      builder: (_, topic, _) => PillTabs(
        labels: [for (final t in QuestionTopic.values) t.label],
        index: topic.index,
        onChanged: (i) => draft.topic.value = QuestionTopic.values[i],
      ),
    ),
    send: (body) => ref.read(educationRepositoryProvider).ask(draft.topic.value, body, clientId: draft.requestId),
  );
  if (asked != null) draft.clear();
  return asked;
}

/// Soruların sonsuz kayan listesi (sliver); alan verilirse yalnızca o alanın soruları.
class QuestionList extends StatelessWidget {
  QuestionList(this.topic) : super(key: ValueKey(topic));

  final QuestionTopic? topic;

  @override
  Widget build(BuildContext context) => PagedSliver<Question>(
    page: (page) => questionPageProvider((topic: topic, page: page)),
    idOf: (q) => q.id,
    card: _QuestionCard.new,
    empty: const EmptyState(
      title: 'Henüz soru yok',
      text: 'İlk soruyu sen sor; veteriner hekimler ve işi bilen üyeler yanıtlayabilir.',
      icon: AppIcons.messages,
    ),
  );
}

/// Soru listesindeki kart.
class _QuestionCard extends StatelessWidget {
  const _QuestionCard(this.question);

  final Question question;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final q = question;
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      onTap: () => context.push('/egitim/soru/${q.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppBadge(q.topic.label, tone: topicTone(q.topic)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  Fmt.relativeDay(q.createdAt, DateTime.now()),
                  textAlign: TextAlign.end,
                  style: tt.caption.copyWith(color: c.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            q.body,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: tt.subtitle.copyWith(color: c.textStrong, height: 1.35),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              IconLabel(
                AppIcons.messages,
                q.answerCount == 0 ? 'Yanıt bekliyor' : '${q.answerCount} yanıt',
                color: c.textSecondary,
              ),
              if (q.hasExpertAnswer) IconLabel(AppIcons.verified, 'Uzman yanıtladı', color: c.success),
            ],
          ),
        ],
      ),
    );
  }
}
