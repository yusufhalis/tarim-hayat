import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import '../admin/shared.dart' show pullToRefresh;
import 'courses.dart';
import 'questions.dart';
import 'webinars.dart';

/// Eğitim ve danışmanlık: dersler, canlı seminerler ve uzmana sorulan sorular.
class EducationScreen extends ConsumerStatefulWidget {
  const EducationScreen({super.key});

  @override
  ConsumerState<EducationScreen> createState() => _EducationScreenState();
}

enum _Tab {
  courses('Dersler'),
  webinars('Seminerler'),
  questions('Uzmana Sor');

  const _Tab(this.label);

  final String label;
}

class _EducationScreenState extends ConsumerState<EducationScreen> {
  final _scroll = ScrollController();
  _Tab _tab = _Tab.courses;
  String? _category;
  QuestionTopic? _topic;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _show(_Tab tab) {
    setState(() => _tab = tab);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _refresh() => switch (_tab) {
    _Tab.courses => pullToRefresh(
      () => ref
        ..invalidate(coursesProvider)
        ..invalidate(webinarsProvider),
      () => ref.read(coursesProvider.future),
    ),
    _Tab.webinars => pullToRefresh(() => ref.invalidate(webinarsProvider), () => ref.read(webinarsProvider.future)),
    _Tab.questions => pullToRefresh(
      () => ref.invalidate(questionPageProvider),
      () => ref.read(questionPageProvider((topic: _topic, page: 1)).future),
    ),
  };

  Future<void> _ask() async {
    if (!requireSignIn(context, ref, 'Soru sormak için önce giriş yapmalısın.')) return;
    final asked = await askQuestion(context, ref);
    if (asked == null || !mounted) return;
    ref.invalidate(questionPageProvider);
    showToast(context, 'Sorun yayınlandı. Yanıt gelince haber vereceğiz.');
    unawaited(context.push('/egitim/soru/${asked.id}'));
  }

  @override
  Widget build(BuildContext context) {
    final soon = startingWebinar(ref.watch(webinarsProvider).value ?? const []);
    return AppPage(
      title: 'Eğitim ve Danışmanlık',
      controller: _scroll,
      onRefresh: _refresh,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(kGutter, 8, kGutter, 12),
        child: PillTabs(
          labels: [for (final t in _Tab.values) t.label],
          index: _tab.index,
          onChanged: (i) => _show(_Tab.values[i]),
        ),
      ),
      bottom: _tab == _Tab.questions
          ? BottomActions(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _ask,
                    icon: const Icon(AppIcons.help, size: 19),
                    label: const Text('Soru Sor'),
                  ),
                ),
              ],
            )
          : null,
      slivers: [if (_tab == _Tab.questions) QuestionList(_topic)],
      children: switch (_tab) {
        _Tab.courses => [
          if (soon != null) WebinarCard(soon, key: ValueKey(soon.id)),
          CourseList(
            category: _category,
            onCategory: (k) => setState(() => _category = k),
            onAsk: () => _show(_Tab.questions),
          ),
        ],
        _Tab.webinars => [WebinarList(onCourses: () => _show(_Tab.courses))],
        _Tab.questions => [
          EdgeToEdge(
            child: PillRow(
              children: [
                for (final t in [null, ...QuestionTopic.values])
                  ChoicePill(label: t?.label ?? 'Tümü', selected: _topic == t, onTap: () => setState(() => _topic = t)),
              ],
            ),
          ),
        ],
      },
    );
  }
}
