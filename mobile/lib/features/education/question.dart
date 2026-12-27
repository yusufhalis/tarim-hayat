import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../admin/shared.dart' show CardSkeletons, pullToRefresh;
import 'compose.dart';
import 'questions.dart';

/// Bir soru ve yanıtları.
class QuestionScreen extends ConsumerWidget {
  const QuestionScreen({super.key, required this.id});

  final String id;

  void _leave(BuildContext context) => context.canPop() ? context.pop() : context.go('/egitim-danismanlik');

  void _refresh(WidgetRef ref) => ref
    ..invalidate(questionProvider(id))
    ..invalidate(questionPageProvider);

  Future<void> _answer(BuildContext context, WidgetRef ref) async {
    final draft = ref.read(draftProvider(id));
    final sent = await composeSheet(
      context,
      draft: draft,
      title: 'Yanıtın',
      subtitle: 'Yanıtın adınla herkese açık yayınlanır',
      hint: 'Yanıtını yaz',
      submit: 'Yanıtla',
      length: (min: 5, max: 3000),
      send: (body) => ref.read(educationRepositoryProvider).answer(id, body),
    );
    if (sent == null) return;
    draft.clear();
    if (!context.mounted) return;
    _refresh(ref);
    showToast(context, 'Yanıtın yayınlandı.');
  }

  Future<void> _deleteQuestion(BuildContext context, WidgetRef ref) async {
    final sure = await confirmSheet(
      context,
      title: 'Soru silinsin mi?',
      text: 'Yanıtlarıyla birlikte kalıcı olarak silinir.',
      action: 'Sil',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final deleted = await runAction(
      context,
      () => ref.read(educationRepositoryProvider).deleteQuestion(id),
      success: 'Soru silindi.',
    );
    if (!deleted || !context.mounted) return;
    ref.invalidate(questionPageProvider);
    _leave(context);
  }

  Future<void> _deleteAnswer(BuildContext context, WidgetRef ref, Answer a) async {
    final sure = await confirmSheet(
      context,
      title: 'Yanıtın silinsin mi?',
      text: 'Bu işlem geri alınamaz.',
      action: 'Sil',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final deleted = await runAction(
      context,
      () => ref.read(educationRepositoryProvider).deleteAnswer(a.id),
      success: 'Yanıt silindi.',
    );
    if (deleted && context.mounted) _refresh(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(questionProvider(id));
    final question = value.value;
    final signedIn = ref.watch(isSignedInProvider);
    return AppPage(
      title: 'Soru',
      actions: [
        if (question != null && question.isMine)
          IconButton(
            tooltip: 'Soruyu sil',
            onPressed: () => _deleteQuestion(context, ref),
            icon: const Icon(AppIcons.trash),
          )
        else if (question != null)
          IconButton(
            tooltip: 'Soruyu şikâyet et',
            onPressed: () => reportSheet(context, ref, target: 'question', id: id),
            icon: const Icon(AppIcons.flag),
          ),
      ],
      onRefresh: () => pullToRefresh(() => _refresh(ref), () => ref.read(questionProvider(id).future)),
      bottom: question == null || !signedIn
          ? null
          : BottomActions(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _answer(context, ref),
                    icon: const Icon(AppIcons.edit, size: 19),
                    label: const Text('Yanıtla'),
                  ),
                ),
              ],
            ),
      children: [
        if (value case AsyncValue(hasValue: false, isLoading: false, error: NotFoundFailure()))
          EmptyState(
            title: 'Bu soru bulunamadı',
            text: 'Soran kişi silmiş ya da yayından kaldırılmış olabilir.',
            icon: AppIcons.messages,
            action: FilledButton(onPressed: () => _leave(context), child: const Text('Geri Dön')),
          )
        else
          AsyncBody(
            value,
            onRetry: () => ref.invalidate(questionProvider(id)),
            loading: const CardSkeletons(count: 3),
            builder: (q) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _QuestionPanel(q),
                const SizedBox(height: 22),
                SectionHeader(q.answers.isEmpty ? 'Yanıtlar' : '${q.answers.length} yanıt'),
                const SizedBox(height: 12),
                if (q.answers.isEmpty)
                  Panel(
                    child: Text(
                      'Henüz yanıt yok. Bilgin varsa ilk yanıtı sen yaz.',
                      style: context.tt.body.copyWith(color: context.c.textSecondary),
                    ),
                  ),
                for (final a in q.answers)
                  Padding(
                    key: ValueKey(a.id),
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _AnswerCard(
                      a,
                      onDelete: () => _deleteAnswer(context, ref, a),
                      onReport: () => reportSheet(context, ref, target: 'answer', id: a.id),
                    ),
                  ),
                if (!signedIn)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: SignInPanel(
                      title: 'Yanıt yazmak için giriş yap',
                      text: 'Soruları herkes okuyabilir; yanıtları üyeler yazar.',
                      compact: true,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _QuestionPanel extends StatelessWidget {
  const _QuestionPanel(this.question);

  final Question question;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final q = question;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppBadge(q.topic.label, tone: topicTone(q.topic)),
          const SizedBox(height: 10),
          SelectableText(q.body, style: tt.h3.copyWith(color: c.textStrong, fontSize: 19)),
          const SizedBox(height: 10),
          Text(
            [?q.authorName, Fmt.relativeDay(q.createdAt, DateTime.now())].join('  •  '),
            style: tt.bodySm.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Yanıt; uzmanınki rozetiyle ayrılır.
class _AnswerCard extends StatelessWidget {
  const _AnswerCard(this.answer, {required this.onDelete, required this.onReport});

  final Answer answer;
  final VoidCallback onDelete;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final a = answer;
    final name = a.author?.displayName ?? 'Üye';
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      borderColor: a.isExpert ? c.success.withValues(alpha: 0.45) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InitialsAvatar(name, verified: a.author?.isVerified ?? false, photo: a.author?.avatarPath, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: tt.label.copyWith(color: c.textStrong)),
                    Text(
                      [?a.author?.roleLabel, Fmt.relativeDay(a.createdAt, DateTime.now())].join('  •  '),
                      style: tt.caption.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              if (a.isMine)
                IconButton(
                  tooltip: 'Yanıtı sil',
                  onPressed: onDelete,
                  icon: Icon(AppIcons.trash, size: 20, color: c.textMuted),
                )
              else
                IconButton(
                  tooltip: 'Yanıtı şikâyet et',
                  onPressed: onReport,
                  icon: Icon(AppIcons.flag, size: 20, color: c.textMuted),
                ),
            ],
          ),
          if (a.isExpert) ...[
            const SizedBox(height: 10),
            const AppBadge('Uzman yanıtı', tone: Tone.success, icon: AppIcons.verified),
          ],
          const SizedBox(height: 10),
          SelectableText(a.body, style: tt.body.copyWith(color: c.text, height: 1.55)),
        ],
      ),
    );
  }
}
