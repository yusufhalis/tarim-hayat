import 'dart:math' as math;

import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../app/icons.dart';
import '../data/data.dart';

export '../data/data.dart' show fmtInt, fmtTl;

// ───────────────────────────────────────────────────────────── Tonlar
enum Tone { brand, gold, sky, danger, warning, success, neutral }

(Color bg, Color fg) toneColors(BuildContext context, Tone tone) {
  final c = context.c;
  return switch (tone) {
    Tone.brand => (c.brandSoft, c.brandText),
    Tone.gold => (c.goldSoft, c.goldText),
    Tone.sky => (c.skySoft, c.sky),
    Tone.danger => (c.dangerSoft, c.danger),
    Tone.warning => (c.warningSoft, c.warning),
    Tone.success => (c.successSoft, c.success),
    Tone.neutral => (c.fill, c.textSecondary),
  };
}

// ───────────────────────────────────────────────────────────── Sayfa iskeleti
/// Kaydırılabilir, ortalanmış sayfa gövdesi.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.maxWidth = ThBreakpoints.appMax});

  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final g = context.gutter;
    return SingleChildScrollView(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Padding(
            padding: EdgeInsets.fromLTRB(g, context.isMobile ? 16 : 28, g, 56),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      ),
    );
  }
}

/// Sayfa başlığı: ikon, başlık, açıklama ve sağda eylemler.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.icon, this.actions = const <Widget>[]});

  final String title;
  final String? subtitle;
  final IconData? icon;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final titleBlock = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: c.brandGradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: ThRadius.brMd,
              boxShadow: c.glow,
            ),
            child: Icon(icon, color: c.onBrand, size: 24),
          ),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.isMobile ? tt.h2 : tt.h1),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: tt.body.copyWith(color: c.textSecondary)),
              ],
            ],
          ),
        ),
      ],
    );
    if (actions.isEmpty) {
      return Padding(padding: const EdgeInsets.only(bottom: 22), child: titleBlock);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: context.isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [titleBlock, const SizedBox(height: 14), Wrap(spacing: 10, runSpacing: 10, children: actions)],
            )
          : Row(
              children: [
                Expanded(child: titleBlock),
                const SizedBox(width: 16),
                Wrap(spacing: 10, runSpacing: 10, children: actions),
              ],
            ),
    );
  }
}

/// Bölüm başlığı: üst yazı, başlık ve "Tümünü Gör" bağlantısı.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.overline, this.subtitle, this.actionLabel, this.onAction, this.center = false});

  final String title;
  final String? overline;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final texts = Column(
      crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        if (overline != null) ...[
          Text(overline!, style: tt.overline),
          const SizedBox(height: 8),
        ],
        Text(title, style: context.isMobile ? tt.h3 : tt.h2, textAlign: center ? TextAlign.center : TextAlign.start),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Text(
              subtitle!,
              style: tt.body.copyWith(color: c.textSecondary),
              textAlign: center ? TextAlign.center : TextAlign.start,
            ),
          ),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: center
          ? Center(child: texts)
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: texts),
                if (actionLabel != null)
                  TextButton(
                    onPressed: onAction,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [Text(actionLabel!), const SizedBox(width: 4), const Icon(AppIcons.arrowRight, size: 16)],
                    ),
                  ),
              ],
            ),
    );
  }
}

// ───────────────────────────────────────────────────────────── Küçük parçalar
class AppBadge extends StatelessWidget {
  const AppBadge(this.label, {super.key, this.tone = Tone.brand, this.icon, this.solid = false});

  final String label;
  final Tone tone;
  final IconData? icon;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    final background = solid ? fg : bg;
    final foreground = solid ? (context.isDark ? context.c.bg : Colors.white) : fg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(color: background, borderRadius: ThRadius.brPill),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12.5, color: foreground), const SizedBox(width: 4)],
          Text(label, style: context.tt.labelSm.copyWith(color: foreground, fontSize: 11.5, height: 1.1)),
        ],
      ),
    );
  }
}

class IconLabel extends StatelessWidget {
  const IconLabel(this.icon, this.text, {super.key, this.color, this.size = 15});

  final IconData icon;
  final String text;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final col = color ?? context.c.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: size, color: col),
        const SizedBox(width: 5),
        Flexible(
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySm.copyWith(color: col)),
        ),
      ],
    );
  }
}

class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.name, {super.key, this.size = 40, this.verified = false});

  final String name;
  final double size;
  final bool verified;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final parts = name.replaceAll('Vet. Hek. ', '').trim().split(RegExp(r'\s+'));
    final initials = parts.length == 1 ? parts.first.characters.take(2).toString() : '${parts.first.characters.first}${parts.last.characters.first}';
    final hue = c.chart[name.codeUnits.fold<int>(0, (a, b) => a + b) % c.chart.length];
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: hue.withValues(alpha: 0.18),
              border: Border.all(color: hue.withValues(alpha: 0.45)),
            ),
            child: Text(initials, style: context.tt.label.copyWith(color: hue, fontSize: size * 0.36, height: 1)),
          ),
          if (verified)
            Positioned(
              right: -3,
              bottom: -3,
              child: Container(
                decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
                padding: const EdgeInsets.all(1.5),
                child: Icon(AppIcons.verified, size: size * 0.38, color: c.brandText),
              ),
            ),
        ],
      ),
    );
  }
}

class Stars extends StatelessWidget {
  const Stars(this.rating, {super.key, this.count, this.size = 15});

  final double rating;
  final int? count;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(AppIcons.star, size: size, color: c.gold),
        const SizedBox(width: 4),
        Text(rating.toStringAsFixed(1).replaceAll('.', ','), style: context.tt.labelSm.copyWith(color: c.text)),
        if (count != null) ...[
          const SizedBox(width: 4),
          Text('($count)', style: context.tt.caption.copyWith(color: c.textMuted)),
        ],
      ],
    );
  }
}

/// Fareyle üzerine gelince hafifçe yükselen kart.
class HoverCard extends StatefulWidget {
  const HoverCard({super.key, required this.child, this.onTap, this.padding = EdgeInsets.zero, this.radius = ThRadius.md, this.color, this.lift = 3, this.borderColor, this.glow = false});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final double lift;
  final Color? borderColor;
  final bool glow;

  @override
  State<HoverCard> createState() => _HoverCardState();
}

class _HoverCardState extends State<HoverCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final interactive = widget.onTap != null;
    return MouseRegion(
      cursor: interactive ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: ThMotion.fast,
          curve: ThMotion.standard,
          transform: Matrix4.translationValues(0, _hover && interactive ? -widget.lift : 0, 0),
          padding: widget.padding,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: widget.color ?? c.surface,
            borderRadius: BorderRadius.circular(widget.radius),
            border: Border.all(color: _hover && interactive ? c.brandSoftBorder : (widget.borderColor ?? c.border)),
            boxShadow: _hover && interactive ? (widget.glow ? c.glow : c.shadowLg) : c.shadowSm,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Düz yüzey kartı.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.title, this.icon, this.trailing, this.color});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final String? title;
  final IconData? icon;
  final Widget? trailing;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: ThRadius.brMd,
        border: Border.all(color: c.border),
        boxShadow: c.shadowSm,
      ),
      child: Material(type: MaterialType.transparency, child: _content(context)),
    );
  }

  Widget _content(BuildContext context) => title == null
          ? child
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (icon != null) ...[Icon(icon, size: 19, color: context.c.brandText), const SizedBox(width: 8)],
                    Expanded(child: Text(title!, style: context.tt.title)),
                    ?trailing,
                  ],
                ),
                const SizedBox(height: 16),
                child,
              ],
            );
}

/// Paketlenmiş fotoğraf.
class AppImage extends StatelessWidget {
  const AppImage(this.path, {super.key, this.fit = BoxFit.cover, this.alignment = Alignment.center});

  final String path;
  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final bytes = uploadedImages[path];
    if (bytes != null) {
      return Image.memory(bytes, fit: fit, alignment: alignment, gaplessPlayback: true);
    }
    return Image.asset(
      'assets/images/$path',
      package: 'core_ui',
      fit: fit,
      alignment: alignment,
      gaplessPlayback: true,
      errorBuilder: (context, _, _) => ColoredBox(
        color: context.c.fill,
        child: Center(child: Icon(AppIcons.image, color: context.c.textMuted)),
      ),
    );
  }
}

/// Hap biçimli sekme (mobil tasarımdaki "İş Arayan | İş Veren").
class PillTabs extends StatelessWidget {
  const PillTabs({super.key, required this.labels, required this.index, required this.onChanged, this.expand = false});

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final items = <Widget>[
      for (var i = 0; i < labels.length; i++)
        _maybeExpand(
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: ThMotion.base,
                curve: ThMotion.standard,
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(horizontal: expand ? 6 : 20, vertical: 10),
                decoration: BoxDecoration(
                  color: i == index ? c.brand : Colors.transparent,
                  borderRadius: ThRadius.brPill,
                  boxShadow: i == index ? c.shadowSm : null,
                ),
                child: Text(
                  labels[i],
                  maxLines: 1,
                  style: context.tt.label.copyWith(color: i == index ? c.onBrand : c.textSecondary),
                ),
              ),
            ),
          ),
        ),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.fill, borderRadius: ThRadius.brPill, border: Border.all(color: c.borderSoft)),
      child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, children: items),
    );
  }

  Widget _maybeExpand(Widget w) => expand ? Expanded(child: w) : w;
}

/// Seçilebilir çip (kategori / filtre).
class ChoicePill extends StatelessWidget {
  const ChoicePill({super.key, required this.label, required this.selected, required this.onTap, this.icon});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: ThMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? c.brandSoft : c.surface,
            borderRadius: ThRadius.brPill,
            border: Border.all(color: selected ? c.brandText : c.border, width: selected ? 1.4 : 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 17, color: selected ? c.brandText : c.textSecondary),
                const SizedBox(width: 7),
              ],
              Text(label, style: context.tt.label.copyWith(color: selected ? c.brandText : c.text, fontSize: 13.5)),
            ],
          ),
        ),
      ),
    );
  }
}

/// İstatistik kutusu.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.icon, this.delta, this.tone = Tone.brand, this.footer});

  final String label;
  final String value;
  final IconData? icon;
  final double? delta;
  final Tone tone;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final (bg, fg) = toneColors(context, tone);
    return Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null)
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: bg, borderRadius: ThRadius.brSm),
                  child: Icon(icon, size: 20, color: fg),
                ),
              const Spacer(),
              if (delta != null) DeltaBadge(delta!),
            ],
          ),
          const SizedBox(height: 14),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: tt.h2.copyWith(color: c.textStrong))),
          const SizedBox(height: 2),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySm.copyWith(color: c.textSecondary)),
          if (footer != null) ...[const SizedBox(height: 10), footer!],
        ],
      ),
    );
  }
}

class DeltaBadge extends StatelessWidget {
  const DeltaBadge(this.delta, {super.key});

  final double delta;

  @override
  Widget build(BuildContext context) {
    final tone = delta > 0 ? Tone.success : (delta < 0 ? Tone.danger : Tone.neutral);
    final text = '%${delta.abs().toStringAsFixed(1).replaceAll('.', ',')}';
    return AppBadge(
      delta == 0 ? 'Sabit' : text,
      tone: tone,
      icon: delta > 0 ? AppIcons.trendUp : (delta < 0 ? AppIcons.trendDown : null),
    );
  }
}

/// Bilgi / uyarı notu.
class Callout extends StatelessWidget {
  const Callout({super.key, required this.title, required this.text, this.icon = AppIcons.info, this.tone = Tone.brand, this.action});

  final String title;
  final String text;
  final IconData icon;
  final Tone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: bg, borderRadius: ThRadius.brMd, border: Border.all(color: fg.withValues(alpha: 0.28))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.tt.label.copyWith(color: context.c.textStrong)),
                const SizedBox(height: 3),
                Text(text, style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
                if (action != null) ...[const SizedBox(height: 10), action!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Mobil tasarımdaki ikon + etiket kategori karosu.
class CategoryTile extends StatelessWidget {
  const CategoryTile({super.key, required this.icon, required this.label, required this.onTap, this.subtitle, this.selected = false});

  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return HoverCard(
      onTap: onTap,
      glow: true,
      color: selected ? c.brandSoft : null,
      borderColor: selected ? c.brandText : null,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: c.brandSoft, borderRadius: ThRadius.brMd, border: Border.all(color: c.brandSoftBorder)),
            child: Icon(icon, color: c.brandText, size: 26),
          ),
          const SizedBox(height: 12),
          Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.label.copyWith(color: c.textStrong)),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(subtitle!, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.caption.copyWith(color: c.textMuted)),
          ],
        ],
      ),
    );
  }
}

/// En az [minItemWidth] genişliğinde sütunlara bölen ızgara (kaydırmasız).
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({super.key, required this.children, this.minItemWidth = 260, this.gap = 16, this.maxColumns = 6});

  final List<Widget> children;
  final double minItemWidth;
  final double gap;
  final int maxColumns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final cols = math.max(1, math.min(maxColumns, ((width + gap) / (minItemWidth + gap)).floor()));
        final itemWidth = (width - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final child in children) SizedBox(width: itemWidth.floorToDouble(), child: child)],
        );
      },
    );
  }
}

/// Görünür olduğunda yumuşakça beliren sarmalayıcı.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child, this.delay = 0, this.dy = 18});

  final Widget child;
  final int delay;
  final double dy;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return child
        .animate(delay: Duration(milliseconds: delay))
        .fadeIn(duration: 520.ms, curve: Curves.easeOut)
        .moveY(begin: dy, end: 0, duration: 620.ms, curve: Curves.easeOutCubic);
  }
}

/// 0'dan hedef değere sayan sayı.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, required this.style, this.format, this.suffix = ''});

  final double value;
  final TextStyle style;
  final String Function(double v)? format;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value),
      duration: const Duration(milliseconds: 1600),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${format != null ? format!(v) : fmtInt(v)}$suffix', style: style),
    );
  }
}

// ───────────────────────────────────────────────────────────── Grafikler
Path _smoothPath(List<Offset> pts) {
  final p = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (var i = 0; i < pts.length - 1; i++) {
    final a = pts[i];
    final b = pts[i + 1];
    final mx = (a.dx + b.dx) / 2;
    p.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
  }
  return p;
}

class Sparkline extends StatelessWidget {
  const Sparkline(this.values, {super.key, this.color, this.width = 96, this.height = 34});

  final List<double> values;
  final Color? color;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(painter: _SparkPainter(values, color ?? context.c.brandText)),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) {
      return;
    }
    final lo = values.reduce(math.min);
    final hi = values.reduce(math.max);
    final span = (hi - lo).abs() < 1e-9 ? 1.0 : hi - lo;
    final pts = <Offset>[
      for (var i = 0; i < values.length; i++)
        Offset(size.width * i / (values.length - 1), size.height - 3 - (size.height - 6) * (values[i] - lo) / span),
    ];
    final line = _smoothPath(pts);
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) => old.values != values || old.color != color;
}

/// Alan dolgulu çizgi grafik (isteğe bağlı ikinci seri).
class LineAreaChart extends StatelessWidget {
  const LineAreaChart({super.key, required this.values, this.secondary, this.labels = const <String>[], this.height = 240, this.color, this.secondaryColor, this.unit = ''});

  final List<double> values;
  final List<double>? secondary;
  final List<String> labels;
  final double height;
  final Color? color;
  final Color? secondaryColor;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      height: height,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1100),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => CustomPaint(
          size: Size.infinite,
          painter: _LinePainter(
            values: values,
            secondary: secondary,
            labels: labels,
            color: color ?? c.brandText,
            secondaryColor: secondaryColor ?? c.gold,
            grid: c.borderSoft,
            labelStyle: context.tt.caption.copyWith(color: c.textMuted, fontSize: 11),
            unit: unit,
            progress: t,
            dotFill: c.surface,
          ),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({required this.values, required this.secondary, required this.labels, required this.color, required this.secondaryColor, required this.grid, required this.labelStyle, required this.unit, required this.progress, required this.dotFill});

  final List<double> values;
  final List<double>? secondary;
  final List<String> labels;
  final Color color;
  final Color secondaryColor;
  final Color grid;
  final TextStyle labelStyle;
  final String unit;
  final double progress;
  final Color dotFill;

  void _text(Canvas canvas, String s, Offset at, {bool right = false, bool center = false}) {
    final tp = TextPainter(text: TextSpan(text: s, style: labelStyle), textDirection: TextDirection.ltr)..layout();
    var dx = at.dx;
    if (right) {
      dx -= tp.width;
    } else if (center) {
      dx -= tp.width / 2;
    }
    tp.paint(canvas, Offset(dx, at.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) {
      return;
    }
    const left = 46.0;
    const bottom = 24.0;
    const top = 8.0;
    final all = <double>[...values, ...?secondary];
    var lo = all.reduce(math.min);
    var hi = all.reduce(math.max);
    final pad = (hi - lo).abs() < 1e-9 ? 1.0 : (hi - lo) * 0.14;
    lo -= pad;
    hi += pad;
    final chart = Rect.fromLTRB(left, top, size.width - 6, size.height - bottom);

    // Izgara ve y ekseni etiketleri
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = chart.bottom - chart.height * i / 4;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
      final v = lo + (hi - lo) * i / 4;
      _text(canvas, '${fmtInt(v)}$unit', Offset(chart.left - 8, y), right: true);
    }
    // x ekseni etiketleri
    if (labels.isNotEmpty) {
      final step = math.max(1, (labels.length / 6).ceil());
      for (var i = 0; i < labels.length; i += step) {
        final x = chart.left + chart.width * i / (labels.length - 1);
        _text(canvas, labels[i], Offset(x, size.height - 8), center: true);
      }
    }

    List<Offset> points(List<double> v) => <Offset>[
          for (var i = 0; i < v.length; i++)
            Offset(chart.left + chart.width * i / (v.length - 1), chart.bottom - chart.height * (v[i] - lo) / (hi - lo)),
        ];

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, chart.left + chart.width * progress + 4, size.height));

    if (secondary != null && secondary!.length > 1) {
      canvas.drawPath(
        _smoothPath(points(secondary!)),
        Paint()
          ..color = secondaryColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
    }

    final pts = points(values);
    final line = _smoothPath(pts);
    final area = Path.from(line)
      ..lineTo(chart.right, chart.bottom)
      ..lineTo(chart.left, chart.bottom)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.30), color.withValues(alpha: 0.0)],
        ).createShader(chart),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    if (progress > 0.98) {
      final last = pts.last;
      canvas.drawCircle(last, 6.5, Paint()..color = color.withValues(alpha: 0.25));
      canvas.drawCircle(last, 4, Paint()..color = dotFill);
      canvas.drawCircle(
        last,
        4,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => old.progress != progress || old.values != values || old.color != color || old.grid != grid;
}

/// İki serili sütun grafik (ör. gelir / gider).
class DualBarChart extends StatelessWidget {
  const DualBarChart({super.key, required this.a, required this.b, required this.labels, this.height = 240, this.colorA, this.colorB});

  final List<double> a;
  final List<double> b;
  final List<String> labels;
  final double height;
  final Color? colorA;
  final Color? colorB;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      height: height,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => CustomPaint(
          size: Size.infinite,
          painter: _BarPainter(a, b, labels, colorA ?? c.brandText, colorB ?? c.gold, c.borderSoft, context.tt.caption.copyWith(color: c.textMuted, fontSize: 11), t),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.a, this.b, this.labels, this.colorA, this.colorB, this.grid, this.labelStyle, this.progress);

  final List<double> a;
  final List<double> b;
  final List<String> labels;
  final Color colorA;
  final Color colorB;
  final Color grid;
  final TextStyle labelStyle;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 40.0;
    const bottom = 24.0;
    final hi = [...a, ...b].reduce(math.max) * 1.12;
    final chart = Rect.fromLTRB(left, 6, size.width - 4, size.height - bottom);
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = chart.bottom - chart.height * i / 4;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
      final tp = TextPainter(text: TextSpan(text: fmtInt(hi * i / 4), style: labelStyle), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(chart.left - 8 - tp.width, y - tp.height / 2));
    }
    final n = a.length;
    final slot = chart.width / n;
    final bar = math.min(14.0, slot * 0.28);
    for (var i = 0; i < n; i++) {
      final cx = chart.left + slot * (i + 0.5);
      for (final (j, v, col) in [(0, a[i], colorA), (1, b[i], colorB)]) {
        final h = chart.height * (v / hi) * progress;
        final x = cx + (j == 0 ? -bar - 1.5 : 1.5);
        canvas.drawRRect(
          RRect.fromRectAndCorners(Rect.fromLTWH(x, chart.bottom - h, bar, h), topLeft: const Radius.circular(4), topRight: const Radius.circular(4)),
          Paint()..color = col,
        );
      }
      if (i < labels.length && (n <= 8 || i.isEven)) {
        final tp = TextPainter(text: TextSpan(text: labels[i], style: labelStyle), textDirection: TextDirection.ltr)..layout();
        tp.paint(canvas, Offset(cx - tp.width / 2, size.height - 16));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) => old.progress != progress || old.colorA != colorA || old.grid != grid;
}

class DonutSegment {
  const DonutSegment(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;
}

/// Halka grafik + açıklama listesi.
class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.segments, required this.centerLabel, required this.centerValue, this.size = 168});

  final List<DonutSegment> segments;
  final String centerLabel;
  final String centerValue;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final total = segments.fold<double>(0, (a, s) => a + s.value);
    final ring = SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1000),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => CustomPaint(painter: _DonutPainter(segments, total, t, c.fill), child: child),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(centerValue, style: context.tt.h3.copyWith(color: c.textStrong)),
              Text(centerLabel, style: context.tt.caption.copyWith(color: c.textMuted)),
            ],
          ),
        ),
      ),
    );
    final legend = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final s in segments)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: s.color, borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 8),
                Expanded(child: Text(s.label, style: context.tt.bodySm.copyWith(color: c.textSecondary))),
                Text('%${(s.value / total * 100).round()}', style: context.tt.labelSm.copyWith(color: c.text)),
              ],
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 360
          ? Column(children: [ring, const SizedBox(height: 16), legend])
          : Row(children: [ring, const SizedBox(width: 24), Expanded(child: legend)]),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segments, this.total, this.progress, this.track);

  final List<DonutSegment> segments;
  final double total;
  final double progress;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 20.0;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    var start = -math.pi / 2;
    const gap = 0.045;
    for (final s in segments) {
      final sweep = (s.value / total) * math.pi * 2 * progress;
      if (sweep > gap) {
        canvas.drawArc(
          rect,
          start + gap / 2,
          sweep - gap,
          false,
          Paint()
            ..color = s.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..strokeCap = StrokeCap.butt,
        );
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.progress != progress || old.track != track;
}

/// Grafik açıklaması (renkli nokta + etiket).
class LegendDot extends StatelessWidget {
  const LegendDot(this.label, this.color, {super.key});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: context.tt.caption.copyWith(color: context.c.textSecondary)),
      ],
    );
  }
}

/// Örnek içerik etiketi.
class SampleNote extends StatelessWidget {
  const SampleNote({super.key, this.text = 'Örnek veri'});

  final String text;

  @override
  Widget build(BuildContext context) => AppBadge(text, tone: Tone.neutral, icon: AppIcons.info);
}
