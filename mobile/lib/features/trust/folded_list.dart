import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

/// Kısa tutulan liste: ilk [keep] satır görünür, kalanı dokununca açılır.
class FoldedList extends StatefulWidget {
  const FoldedList({super.key, required this.children, this.keep = 3, this.divided = false});

  final List<Widget> children;
  final int keep;

  /// Satırlar aynı kartın içindeyse aralarına çizgi konur; ayrı kartsa boşluk bırakılır.
  final bool divided;

  @override
  State<FoldedList> createState() => _FoldedListState();
}

class _FoldedListState extends State<FoldedList> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final items = widget.children;
    // Tek satır için ayrıca düğme koymaya değmez.
    final folds = items.length > widget.keep + 1;
    final shown = folds && !_all ? items.take(widget.keep) : items;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, item) in shown.indexed) ...[
          if (i > 0) widget.divided ? Divider(height: 1, color: context.c.borderSoft) : const SizedBox(height: 12),
          item,
        ],
        if (folds)
          TextButton(
            onPressed: () => setState(() => _all = !_all),
            child: Text(_all ? 'Daha az göster' : 'Tümünü göster (${items.length})'),
          ),
      ],
    );
  }
}
