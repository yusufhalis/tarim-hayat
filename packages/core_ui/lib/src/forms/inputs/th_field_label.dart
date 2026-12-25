import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Form alanı yükseklikleri: `sm` 40, `md` 48, `lg` 56 px.
enum ThFieldSize {
  sm(40),
  md(48),
  lg(56);

  const ThFieldSize(this.height);

  /// Alan çerçevesinin en az yüksekliği.
  final double height;
}

/// Alanın üstündeki etiket: zorunlu yıldızı, "isteğe bağlı" notu ve bilgi
/// ipucu ile.
///
/// ```dart
/// ThFieldLabel('Canlı ağırlık', isRequired: true, info: 'Tartı fişindeki değer')
/// ```
class ThFieldLabel extends StatelessWidget {
  const ThFieldLabel(
    this.text, {
    super.key,
    this.isRequired = false,
    this.optional = false,
    this.info,
    this.trailing,
    this.enabled = true,
  });

  final String text;

  /// Kırmızı yıldız gösterir.
  final bool isRequired;

  /// Etiketin yanına soluk "isteğe bağlı" notu ekler.
  final bool optional;

  /// Bilgi ikonunun ipucu metni.
  final String? info;

  /// Sağa yaslanan ek içerik (bağlantı, sayaç…).
  final Widget? trailing;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final style = tt.label.copyWith(
      fontSize: 13.5,
      fontWeight: FontWeight.w600,
      color: enabled ? c.text : c.textMuted,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text.rich(
            TextSpan(
              text: text,
              children: [
                if (isRequired)
                  TextSpan(
                    text: ' *',
                    style: TextStyle(color: c.danger),
                    semanticsLabel: ' (zorunlu)',
                  ),
                if (optional)
                  TextSpan(
                    text: '  isteğe bağlı',
                    style: tt.caption.copyWith(
                      color: c.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
            style: style,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (info != null) ...[
          const SizedBox(width: 6),
          Tooltip(
            message: info,
            child: Semantics(
              label: info,
              child: Icon(
                PhosphorIconsRegular.info,
                size: 15,
                color: c.textMuted,
              ),
            ),
          ),
        ],
        if (trailing != null) ...[
          const Spacer(),
          trailing!,
        ],
      ],
    );
  }
}

/// Başlıklı form grubu: başlık, açıklama ve alanlar arasında tutarlı boşluk.
///
/// ```dart
/// ThFormSection(
///   title: 'İlan Bilgileri',
///   description: 'Alıcıların ilk göreceği bilgiler.',
///   children: [ThTextField(label: 'Başlık'), ThFormRow(children: [...])],
/// )
/// ```
class ThFormSection extends StatelessWidget {
  const ThFormSection({
    super.key,
    required this.title,
    required this.children,
    this.description,
    this.overline,
    this.icon,
    this.trailing,
    this.gap = ThSpace.x5,
    this.aside = false,
    this.asideWidth = 280,
    this.boxed = false,
    this.divider = false,
  });

  final String title;
  final String? description;

  /// Başlığın üstündeki küçük BÜYÜK HARF etiket ("1. ADIM").
  final String? overline;
  final IconData? icon;

  /// Başlık satırının sağındaki eylem (ör. "Temizle").
  final Widget? trailing;
  final List<Widget> children;

  /// Alanlar arası dikey boşluk.
  final double gap;

  /// true ise geniş ekranda başlık solda sabit sütunda, alanlar sağda durur
  /// (ayarlar sayfası düzeni). Dar ekranda kendiliğinden alt alta dizilir.
  final bool aside;
  final double asideWidth;

  /// Grubu kart içine alır.
  final bool boxed;

  /// Grubun altına ince ayırıcı çizgi koyar.
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;

    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: c.brandSoft,
              borderRadius: ThRadius.brSm,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 19, color: c.brandText),
          ),
          const SizedBox(width: ThSpace.x3),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (overline != null) ...[
                Text(overline!, style: tt.overline),
                const SizedBox(height: 6),
              ],
              Text(title, style: tt.title),
              if (description != null) ...[
                const SizedBox(height: 4),
                Text(
                  description!,
                  style: tt.bodySm.copyWith(color: c.textSecondary),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: ThSpace.x3),
          trailing!,
        ],
      ],
    );

    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          children[i],
        ],
      ],
    );

    Widget body = LayoutBuilder(
      builder: (context, constraints) {
        final sideBySide =
            aside && constraints.maxWidth >= asideWidth + 360 + ThSpace.x8;
        if (sideBySide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: asideWidth, child: header),
              const SizedBox(width: ThSpace.x8),
              Expanded(child: fields),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            header,
            const SizedBox(height: ThSpace.x5),
            fields,
          ],
        );
      },
    );

    if (boxed) {
      body = Container(
        padding: EdgeInsets.all(
          context.responsive(mobile: ThSpace.x4, tablet: ThSpace.x6),
        ),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: ThRadius.brMd,
          border: Border.all(color: c.border),
        ),
        child: body,
      );
    }

    if (divider) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          body,
          const SizedBox(height: ThSpace.x6),
          Container(height: 1, color: c.border),
        ],
      );
    }

    return Semantics(container: true, label: title, child: body);
  }
}

/// Duyarlı alan satırı: geniş alanda yan yana, dar alanda alt alta.
///
/// ```dart
/// ThFormRow(children: [ThNumberField(label: 'Fiyat', unit: 'TL'), ThNumberField(label: 'Ağırlık', unit: 'kg')])
/// ```
class ThFormRow extends StatelessWidget {
  const ThFormRow({
    super.key,
    required this.children,
    this.flex,
    this.gap = ThSpace.x4,
    this.runGap = ThSpace.x5,
    this.minChildWidth = 200,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  final List<Widget> children;

  /// Yan yana dizilimde her çocuğun esneme oranı (verilmezse eşit).
  final List<int>? flex;

  /// Yan yana dizilimde yatay boşluk.
  final double gap;

  /// Alt alta dizilimde dikey boşluk.
  final double runGap;

  /// Çocuk başına düşen genişlik bunun altına inerse alt alta dizilir.
  final double minChildWidth;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    assert(flex == null || flex!.length == children.length);
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = children.length;
        final available = constraints.maxWidth;
        final perChild = count == 0
            ? available
            : (available - gap * (count - 1)) / count;
        final stacked = count > 1 &&
            available.isFinite &&
            perChild < minChildWidth;

        if (stacked || !available.isFinite) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < count; i++) ...[
                if (i > 0) SizedBox(height: runGap),
                children[i],
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: crossAxisAlignment,
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) SizedBox(width: gap),
              Expanded(flex: flex?[i] ?? 1, child: children[i]),
            ],
          ],
        );
      },
    );
  }
}

