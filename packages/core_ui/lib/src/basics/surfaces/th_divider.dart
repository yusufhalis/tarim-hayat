import 'package:core_theme/core_theme.dart';
import 'package:flutter/widgets.dart';

/// 1 px ayırıcı çizgi (yatay ya da dikey).
///
/// ```dart
/// const ThDivider()                      // yatay
/// const ThDivider.vertical(height: 20)   // satır içi dikey
/// ```
class ThDivider extends StatelessWidget {
  const ThDivider({
    super.key,
    this.space = 0,
    this.indent = 0,
    this.soft = false,
    this.color,
  })  : _vertical = false,
        height = null;

  const ThDivider.vertical({
    super.key,
    this.height,
    this.space = 0,
    this.soft = false,
    this.color,
  })  : _vertical = true,
        indent = 0;

  final bool _vertical;

  /// Çizginin iki yanındaki (yatayda üst + alt) toplam boşluk.
  final double space;

  /// Yatay çizgide soldan ve sağdan girinti.
  final double indent;

  /// Dikey çizginin yüksekliği (`null` ise ebeveyni doldurur).
  final double? height;

  /// Daha silik çizgi (`borderSoft`).
  final bool soft;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final line = color ?? (soft ? context.c.borderSoft : context.c.border);
    if (_vertical) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: space / 2),
        child: SizedBox(
          width: 1,
          height: height,
          child: ColoredBox(color: line),
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.symmetric(vertical: space / 2, horizontal: indent),
      child: SizedBox(
        height: 1,
        width: double.infinity,
        child: ColoredBox(color: line),
      ),
    );
  }
}

/// Ortasında etiket olan ayırıcı ("veya").
///
/// ```dart
/// const ThLabeledDivider('veya')
/// ```
class ThLabeledDivider extends StatelessWidget {
  const ThLabeledDivider(this.label, {super.key, this.space = ThSpace.x4});

  final String label;

  /// Üst + alt toplam boşluk.
  final double space;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final line = Expanded(
      child: SizedBox(height: 1, child: ColoredBox(color: c.border)),
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: space / 2),
      child: Row(
        children: [
          line,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ThSpace.x3),
            child: Text(
              label,
              style: context.tt.caption.copyWith(color: c.textMuted),
            ),
          ),
          line,
        ],
      ),
    );
  }
}
