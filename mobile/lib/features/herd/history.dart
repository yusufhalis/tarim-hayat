// Hayvan sayfasının bölümleri: grafikler, soy ağacı ve sağlık geçmişi.
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../kit/kit.dart';
import 'animals.dart' show animalPath;
import 'fields.dart';

// ───────────────────────────────────────────────────────────── Grafikler
/// Doğumdan sonraki aylarda günlük süt; doğumu yazılmamışsa neyin eksik olduğu.
class LactationPanel extends StatelessWidget {
  const LactationPanel(this.detail, {super.key});

  final HerdAnimalDetail detail;

  /// Gösterilecek bir şey var mı?
  static bool useful(HerdAnimalDetail d) => d.lactation.length > 1 || _needsBirth(d);

  static bool _needsBirth(HerdAnimalDetail d) =>
      d.animal.exitType == null &&
      d.animal.isFemale &&
      d.animal.dailyMilk > 0 &&
      d.lactation.isEmpty &&
      !d.events.any((e) => e.type == HerdEventType.birth);

  @override
  Widget build(BuildContext context) => _needsBirth(detail)
      ? const Callout(
          title: 'Laktasyon eğrisi için doğum kaydı gerekiyor',
          text: 'Son doğumunu “İşlem Ekle” ile yaz; sütünün aylara göre değişimi burada çizilir.',
          icon: AppIcons.dairy,
        )
      : Panel(
          title: 'Laktasyon eğrisi (lt/gün)',
          icon: AppIcons.dairy,
          child: LineAreaChart(
            height: 170,
            color: context.c.sky,
            values: [for (final m in detail.lactation) m.liters],
            labels: [for (final (i, m) in detail.lactation.indexed) i == 0 ? '${m.month}. ay' : '${m.month}'],
          ),
        );
}

/// Tartım işlemlerine yazılan ağırlıklar, eskiden yeniye. Ağırlık, işlemin notunun başında durur.
List<({DateTime date, double kg})> weighings(List<HerdEvent> events) => [
  for (final e in events.reversed)
    if (e.type == HerdEventType.weighing)
      if (RegExp(r'^([\d.]+(?:,\d+)?) kg(?: •|$)').firstMatch(e.note ?? '')?[1] case final text?)
        if (herdNumber(text) case final kg?) (date: e.date, kg: kg),
];

/// İki ve daha çok tartımın çizgisi.
class WeightPanel extends StatelessWidget {
  const WeightPanel(this.weights, {super.key});

  final List<({DateTime date, double kg})> weights;

  @override
  Widget build(BuildContext context) => Panel(
    title: 'Ağırlık (kg)',
    icon: AppIcons.fattening,
    child: LineAreaChart(
      height: 170,
      values: [for (final w in weights) w.kg],
      labels: [for (final w in weights) Fmt.dateShort(w.date)],
    ),
  );
}

// ───────────────────────────────────────────────────────────── Soy ağacı
/// Anne ve baba, altlarında bilinen büyükanne ve büyükbabalar. Sürüdeki hayvana dokununca sayfası açılır.
class PedigreePanel extends StatelessWidget {
  const PedigreePanel(this.pedigree, {super.key});

  final Map<String, HerdParent> pedigree;

  @override
  Widget build(BuildContext context) => pedigree['mother'] == null && pedigree['father'] == null
      ? const Callout(
          title: 'Soy bilgisi yok',
          text: 'Anne ve babasını “Düzenle” ile ekleyebilirsin.',
          icon: AppIcons.tree,
        )
      : Panel(
          title: 'Soy ağacı',
          icon: AppIcons.tree,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (role, key, side) in const [
                ('Anne', 'mother', 'maternal'),
                ('Baba', 'father', 'paternal'),
              ]) ...[
                _Relative(role, pedigree[key], female: key == 'mother'),
                if ((pedigree['${side}_grandmother'], pedigree['${side}_grandfather'])
                    case (final grandmother, final grandfather) when grandmother != null || grandfather != null) ...[
                  _Relative('Nine', grandmother, female: true, branch: _Branch.middle),
                  _Relative('Dede', grandfather, female: false, branch: _Branch.last),
                ],
              ],
            ],
          ),
        );
}

enum _Branch { none, middle, last }

class _Relative extends StatelessWidget {
  const _Relative(this.role, this.parent, {required this.female, this.branch = _Branch.none});

  final String role;
  final HerdParent? parent;
  final bool female;

  /// Büyükanne ve büyükbaba, çocuklarının altına çizgiyle bağlanır.
  final _Branch branch;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final id = parent?.id;
    final deep = branch != _Branch.none;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          IconBox(
            female ? AppIcons.female : AppIcons.male,
            tone: parent == null ? Tone.neutral : (female ? Tone.gold : Tone.sky),
            size: deep ? 34 : 42,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(role, style: tt.caption.copyWith(color: c.textMuted)),
                Text(
                  parent?.name ?? 'Yazılmamış',
                  style: tt.label.copyWith(color: parent == null ? c.textMuted : c.textStrong),
                ),
              ],
            ),
          ),
          if (id != null) Icon(AppIcons.right, size: 16, color: c.textMuted),
        ],
      ),
    );
    return InkWell(
      onTap: id == null ? null : () => context.push(animalPath(id)),
      borderRadius: ThRadius.brSm,
      child: deep
          ? CustomPaint(
              painter: _BranchPainter(c.borderStrong, last: branch == _Branch.last),
              child: Padding(padding: const EdgeInsets.only(left: 42), child: row),
            )
          : row,
    );
  }
}

/// Üstteki hayvandan inen ve satıra bağlanan dal çizgisi.
class _BranchPainter extends CustomPainter {
  const _BranchPainter(this.color, {required this.last});

  final Color color;
  final bool last;

  @override
  void paint(Canvas canvas, Size size) {
    const x = 21.0;
    final y = size.height / 2;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    canvas
      ..drawLine(const Offset(x, 0), Offset(x, last ? y : size.height), paint)
      ..drawLine(Offset(x, y), Offset(x + 14, y), paint);
  }

  @override
  bool shouldRepaint(_BranchPainter old) => old.color != color || old.last != last;
}

// ───────────────────────────────────────────────────────────── Sağlık geçmişi
/// Yapılan işlemler, yeniden eskiye. Satıra dokununca notun tamamı ve silme açılır.
class HistoryPanel extends StatefulWidget {
  const HistoryPanel(this.events, {super.key});

  final List<HerdEvent> events;

  @override
  State<HistoryPanel> createState() => _HistoryPanelState();
}

class _HistoryPanelState extends State<HistoryPanel> {
  static const _shown = 6;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final events = _all ? widget.events : widget.events.take(_shown).toList();
    return Panel(
      title: 'Sağlık geçmişi',
      icon: AppIcons.firstAid,
      child: events.isEmpty
          ? const EmptyState(
              compact: true,
              title: 'Henüz kayıt yok',
              text: 'Aşı, muayene, tedavi ve tartımları “İşlem Ekle” ile yaz.',
              icon: AppIcons.syringe,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, e) in events.indexed) _EventRow(e, key: ValueKey(e.id), last: i == events.length - 1),
                if (events.length < widget.events.length)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: OutlinedButton(
                      onPressed: () => setState(() => _all = true),
                      child: Text('Tümünü Göster (${widget.events.length})'),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _EventRow extends ConsumerWidget {
  const _EventRow(this.event, {super.key, required this.last});

  final HerdEvent event;
  final bool last;

  static (IconData, Tone) _look(HerdEventType type) => switch (type) {
    HerdEventType.vaccination || HerdEventType.deworming => (AppIcons.syringe, Tone.brand),
    HerdEventType.illness => (AppIcons.illness, Tone.danger),
    HerdEventType.treatment || HerdEventType.hoofCare => (AppIcons.firstAid, Tone.warning),
    HerdEventType.exam => (AppIcons.vet, Tone.brand),
    HerdEventType.insemination => (AppIcons.breeding, Tone.sky),
    HerdEventType.pregnancyCheck || HerdEventType.birth => (AppIcons.birth, Tone.sky),
    HerdEventType.weighing => (AppIcons.fattening, Tone.neutral),
    HerdEventType.shearing || HerdEventType.other => (AppIcons.note, Tone.neutral),
  };

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final sure = await confirmSheet(
      context,
      title: 'Kayıt silinsin mi?',
      text: 'Bu işlem geri alınamaz.',
      action: 'Sil',
      danger: true,
    );
    if (sure && context.mounted) await runAction(context, () => writeHerd(ref, (r) => r.deleteEvent(event.id)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final tt = context.tt;
    final (icon, tone) = _look(event.type);
    final type = event.type.label;
    final about = [if (type != event.title) type, ?event.note];
    return InkWell(
      borderRadius: ThRadius.brSm,
      onTap: () => showActions(
        context,
        title: event.title,
        subtitle: [
          [Fmt.dateLongWithDay(event.date), if (type != event.title) type].join(' • '),
          ?event.note,
        ].join('\n'),
        actions: [SheetAction('Kaydı Sil', AppIcons.trash, () => _delete(context, ref), danger: true)],
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              children: [
                IconBox(icon, tone: tone, size: 38, round: true),
                if (!last) Expanded(child: Container(width: 1.5, color: c.border)),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 2, bottom: last ? 4 : 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(event.title, style: tt.label.copyWith(color: c.textStrong)),
                    Text(Fmt.dateLong(event.date), style: tt.caption.copyWith(color: c.textMuted)),
                    if (about.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          about.join(' • '),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: tt.bodySm.copyWith(color: c.textSecondary),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: Icon(AppIcons.more, size: 22, color: c.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
