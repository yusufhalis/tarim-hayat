import 'dart:math' as math;

import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/services.dart';

import '../app/icons.dart';
import '../app/theme.dart';
import 'basics.dart';

/// Sayfa kenar boşluğu.
const double kGutter = 16;

// ───────────────────────────────────────────────────────────── Sayfa
/// Sayfa iskeleti: başlık çubuğu, aşağı çekince yenilenen içerik ve gerekiyorsa altta sabit düğmeler.
///
/// Formlar ve kısa sayfalar [children], uzun listeler [slivers] ile kurulur; ikisi birlikte de
/// verilebilir ([children] üstte kalır). [photo] verilirse başlık, kaydırınca küçülen fotoğraflı
/// bir alandır.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    this.subtitle,
    this.photo,
    this.photoAlignment = Alignment.center,
    this.actions = const [],
    this.header,
    this.children = const [],
    this.slivers = const [],
    this.spacing = 16,
    this.onRefresh,
    this.bottom,
    this.floating,
    this.controller,
    this.leading,
  });

  final String title;

  /// Fotoğraflı başlıkta, başlığın altındaki kısa açıklama.
  final String? subtitle;

  /// `Photos` içindeki fotoğraf.
  final String? photo;
  final Alignment photoAlignment;
  final List<Widget> actions;

  /// Başlığın altında, kaydırınca da yerinde kalan bölüm (sekmeler, arama).
  final Widget? header;
  final List<Widget> children;
  final List<Widget> slivers;

  /// [children] arasındaki boşluk.
  final double spacing;
  final Future<void> Function()? onRefresh;

  /// Altta sabit duran düğmeler; bkz. [BottomActions].
  final Widget? bottom;
  final Widget? floating;
  final ScrollController? controller;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final top = MediaQuery.paddingOf(context).top;
    final safe = bottom == null ? MediaQuery.paddingOf(context).bottom : 0.0;
    final scroll = CustomScrollView(
      controller: controller,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (photo != null)
          SliverPersistentHeader(
            pinned: true,
            delegate: _PhotoHeader(
              title: title,
              subtitle: subtitle,
              photo: photo!,
              alignment: photoAlignment,
              actions: actions,
              top: top,
              canPop: ModalRoute.canPopOf(context) ?? false,
            ),
          ),
        if (header != null)
          PinnedHeaderSliver(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(bottom: BorderSide(color: c.borderSoft)),
              ),
              child: header,
            ),
          ),
        if (children.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(kGutter, 16, kGutter, 0),
            // Form alanları ekran dışındayken de yaşasın diye tek parça kurulur.
            sliver: SliverToBoxAdapter(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: spacing, children: children),
            ),
          ),
        ...slivers,
        SliverToBoxAdapter(child: SizedBox(height: 24 + safe + (floating == null ? 0 : 64))),
      ],
    );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: photo == null ? AppBar(title: Text(title), actions: _spaced(actions), leading: leading) : null,
      body: onRefresh == null
          ? scroll
          : RefreshIndicator(
              onRefresh: onRefresh!,
              edgeOffset: photo == null ? 0 : top + kToolbarHeight,
              child: scroll,
            ),
      bottomNavigationBar: bottom,
      floatingActionButton: floating,
    );
  }

  static List<Widget> _spaced(List<Widget> actions) =>
      actions.isEmpty ? actions : [...actions, const SizedBox(width: 4)];
}

/// Kaydırınca düz başlık çubuğuna dönüşen fotoğraflı başlık.
class _PhotoHeader extends SliverPersistentHeaderDelegate {
  const _PhotoHeader({
    required this.title,
    required this.subtitle,
    required this.photo,
    required this.alignment,
    required this.actions,
    required this.top,
    required this.canPop,
  });

  final String title;
  final String? subtitle;
  final String photo;
  final Alignment alignment;
  final List<Widget> actions;
  final double top;
  final bool canPop;

  @override
  double get maxExtent => top + 188;
  @override
  double get minExtent => top + kToolbarHeight;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final c = context.c;
    final tt = context.tt;
    final t = (shrink / (maxExtent - minExtent)).clamp(0.0, 1.0);
    // Çubuk, fotoğraf kaybolmaya yaklaşınca belirir.
    final solid = Curves.easeIn.transform(((t - 0.55) / 0.45).clamp(0.0, 1.0));
    final fg = Color.lerp(Colors.white, c.textStrong, solid)!;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: solid > 0.5 && !context.isDark ? systemBars(dark: false) : barsOverPhoto(context),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: ClipRect(
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: -shrink * 0.3,
                height: maxExtent,
                child: AssetPhoto(photo, alignment: alignment),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x8006100A), Color(0x2606100A), Color(0xD906100A)],
                      stops: [0, 0.4, 1],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.surface.withValues(alpha: solid),
                    border: Border(
                      bottom: BorderSide(color: c.borderSoft.withValues(alpha: solid * c.borderSoft.a)),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: 18,
                child: Opacity(
                  opacity: (1 - t * 2).clamp(0.0, 1.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.h2.copyWith(color: Colors.white),
                      ),
                      if (subtitle != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: tt.bodySm.copyWith(color: Colors.white.withValues(alpha: 0.88)),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 4,
                right: 4,
                top: top,
                height: kToolbarHeight,
                child: IconButtonTheme(
                  data: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: fg, iconSize: 23)),
                  child: NavigationToolbar(
                    leading: canPop ? const BackButton() : null,
                    middle: ExcludeSemantics(
                      excluding: solid < 0.5,
                      child: Opacity(
                        opacity: solid,
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.title.copyWith(color: c.textStrong),
                        ),
                      ),
                    ),
                    trailing: actions.isEmpty ? null : Row(mainAxisSize: MainAxisSize.min, children: actions),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_PhotoHeader old) =>
      old.title != title ||
      old.subtitle != subtitle ||
      old.photo != photo ||
      old.top != top ||
      old.actions != actions ||
      old.canPop != canPop;
}

/// Ekranın altında sabit duran düğme alanı.
class BottomActions extends StatelessWidget {
  const BottomActions({super.key, required this.children, this.above});

  /// Yan yana düğmeler; genişliği paylaşmaları için `Expanded` ile sarılabilir.
  final List<Widget> children;

  /// Düğmelerin üstündeki satır (toplam tutar gibi).
  final Widget? above;

  @override
  Widget build(BuildContext context) => Container(
    // Klavye açılınca düğmeler onun altında kalmaz.
    padding: EdgeInsets.fromLTRB(
      kGutter,
      10,
      kGutter,
      10 + MediaQuery.paddingOf(context).bottom + MediaQuery.viewInsetsOf(context).bottom,
    ),
    decoration: BoxDecoration(
      color: context.c.surface,
      border: Border(top: BorderSide(color: context.c.border)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (above != null) ...[above!, const SizedBox(height: 10)],
        Row(spacing: 10, children: children),
      ],
    ),
  );
}

/// Bölüm başlığı ve "Tümünü Gör" bağlantısı.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.subtitle, this.actionLabel, this.onAction});

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: context.tt.h3.copyWith(fontSize: 19)),
            if (subtitle != null) Text(subtitle!, style: context.tt.bodySm.copyWith(color: context.c.textSecondary)),
          ],
        ),
      ),
      if (actionLabel != null)
        TextButton(
          onPressed: onAction,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(actionLabel!, style: context.tt.label.copyWith(fontSize: 13.5, color: context.c.brandText)),
              const SizedBox(width: 2),
              const Icon(AppIcons.right, size: 13),
            ],
          ),
        ),
    ],
  );
}

// ───────────────────────────────────────────────────────────── Kartlar
/// Düz yüzey kartı; [onTap] verilirse dokunulabilir.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.title,
    this.icon,
    this.trailing,
    this.color,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final String? title;
  final IconData? icon;
  final Widget? trailing;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: ThRadius.brLg, boxShadow: c.shadowSm),
      child: Material(
        color: color ?? c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: ThRadius.brLg,
          side: BorderSide(color: borderColor ?? c.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: padding,
            child: title == null
                ? child
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          if (icon != null) ...[Icon(icon, size: 20, color: c.brandText), const SizedBox(width: 9)],
                          Expanded(child: Text(title!, style: context.tt.title)),
                          ?trailing,
                        ],
                      ),
                      const SizedBox(height: 14),
                      child,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Başlıklı menü grubu (profil, ayarlar, yardım).
class MenuGroup extends StatelessWidget {
  const MenuGroup({super.key, this.title, required this.children});

  final String? title;

  /// Genellikle [MenuTile]; aralarına çizgi konur.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (title != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Text(title!, style: context.tt.label.copyWith(color: context.c.textSecondary)),
        ),
      Panel(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) Divider(height: 1, indent: 72, color: context.c.borderSoft),
              child,
            ],
          ],
        ),
      ),
    ],
  );
}

/// Simge, başlık, açıklama ve ok işaretinden oluşan menü satırı.
class MenuTile extends StatelessWidget {
  const MenuTile({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.count = 0,
    this.tone = Tone.brand,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  /// Ok işareti yerine gösterilecek parça (anahtar, rozet).
  final Widget? trailing;

  /// Satır sonundaki sayı balonu; 0 ise görünmez.
  final int count;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            IconBox(icon, tone: tone),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.tt.subtitle.copyWith(color: tone == Tone.danger ? c.danger : c.textStrong),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.caption.copyWith(color: c.textSecondary),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (count > 0) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: c.brand, borderRadius: ThRadius.brPill),
                child: Text(
                  count > 99 ? '99+' : '$count',
                  style: context.tt.labelSm.copyWith(color: c.onBrand, fontSize: 11.5),
                ),
              ),
              const SizedBox(width: 8),
            ],
            trailing ?? (onTap == null ? const SizedBox.shrink() : Icon(AppIcons.right, size: 16, color: c.textMuted)),
          ],
        ),
      ),
    );
  }
}

/// İstatistik kutusu.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.delta,
    this.tone = Tone.brand,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData? icon;
  final double? delta;
  final Tone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null || delta != null) ...[
            Row(
              children: [
                if (icon != null) IconBox(icon!, tone: tone, size: 36),
                Expanded(
                  child: delta == null
                      ? const SizedBox.shrink()
                      : Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(fit: BoxFit.scaleDown, child: DeltaBadge(delta!)),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 11),
          ],
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, maxLines: 1, style: context.tt.h3.copyWith(color: c.textStrong)),
          ),
          const SizedBox(height: 1),
          FitText(label, style: context.tt.bodySm.copyWith(color: c.textSecondary)),
        ],
      ),
    );
  }
}

/// Bilgi / uyarı notu.
class Callout extends StatelessWidget {
  const Callout({
    super.key,
    required this.title,
    required this.text,
    this.icon = AppIcons.info,
    this.tone = Tone.brand,
    this.action,
  });

  final String title;
  final String text;
  final IconData icon;
  final Tone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: ThRadius.brLg,
        border: Border.all(color: fg.withValues(alpha: 0.22)),
      ),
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
                if (action != null) ...[const SizedBox(height: 12), action!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Fotoğraflı, dokunulabilir tanıtım kartı.
class PhotoCard extends StatelessWidget {
  const PhotoCard({
    super.key,
    required this.photo,
    required this.title,
    required this.text,
    required this.onTap,
    this.height = 148,
    this.alignment = Alignment.center,
    this.badge,
  });

  final String photo;
  final String title;
  final String text;
  final VoidCallback onTap;
  final double height;
  final Alignment alignment;
  final Widget? badge;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: ClipRRect(
      borderRadius: ThRadius.brXl,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Positioned.fill(child: AssetPhoto(photo, alignment: alignment)),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xE606200F), Color(0x9906200F), Color(0x0D06200F)],
                    stops: [0, 0.5, 1],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (badge != null) ...[badge!, const SizedBox(height: 8)],
                        Text(title, style: context.tt.h3.copyWith(color: Colors.white, fontSize: 19)),
                        const SizedBox(height: 4),
                        Text(text, style: context.tt.bodySm.copyWith(color: Colors.white.withValues(alpha: 0.9))),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
                    child: const Icon(AppIcons.arrowRight, color: Colors.white, size: 19),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Üstte simge, altta iki satıra kadar ad: kategori karosu.
class CategoryTile extends StatelessWidget {
  const CategoryTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.tone = Tone.brand,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = toneColors(context, tone);
    return Pressable(
      onTap: onTap,
      child: Column(
        children: [
          AnimatedContainer(
            duration: ThMotion.fast,
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: selected ? c.brand : bg, borderRadius: BorderRadius.circular(18)),
            child: Icon(icon, color: selected ? c.onBrand : fg, size: 28),
          ),
          const SizedBox(height: 8),
          // Uzun sözcük bölünmez; sığmazsa yazı biraz küçülür.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 86,
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.1),
                style: context.tt.labelSm.copyWith(color: selected ? c.brandText : c.text, height: 1.25),
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

/// Eşit genişlikte sütunlara bölen ızgara (kaydırmasız); [columns] verilmezse genişliğe göre hesaplanır.
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children, this.columns, this.minItemWidth = 150, this.gap = 12});

  final List<Widget> children;
  final int? columns;
  final double minItemWidth;
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final cols = columns ?? math.max(1, ((box.maxWidth + gap) / (minItemWidth + gap)).floor());
      final rows = [
        for (var i = 0; i < children.length; i += cols) children.sublist(i, math.min(i + cols, children.length)),
      ];
      return Column(
        spacing: gap,
        children: [
          for (final row in rows)
            // Aynı satırdaki kutular eşit yükseklikte olsun.
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: gap,
                children: [
                  for (final child in row) Expanded(child: child),
                  for (var i = row.length; i < cols; i++) const Expanded(child: SizedBox.shrink()),
                ],
              ),
            ),
        ],
      );
    },
  );
}

/// Yatay kayan satır; kartlar ekranın kenarına kadar uzanır.
class Rail extends StatelessWidget {
  const Rail({super.key, required this.children, this.gap = 12});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: kGutter),
    // Gölgeler satırın altında kesilmesin.
    clipBehavior: Clip.none,
    child: IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: children),
    ),
  );
}

/// [AppPage.children] içindeki bir bölümü ekranın kenarlarına kadar genişletir (yatay kayan satırlar için).
class EdgeToEdge extends StatelessWidget {
  const EdgeToEdge({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => OverflowBox(
      fit: OverflowBoxFit.deferToChild,
      minWidth: box.maxWidth + 2 * kGutter,
      maxWidth: box.maxWidth + 2 * kGutter,
      child: child,
    ),
  );
}
