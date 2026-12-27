import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/browser.dart';
import '../app/icons.dart';
import 'feedback.dart';
import 'form_dialog.dart';

/// 81 il ve ilçelerinden seçim yaptırır; vazgeçilirse null döner.
Future<PlaceRef?> pickPlace(BuildContext context, {String title = 'Konum seç', bool districts = true}) => showDialog<PlaceRef>(
      context: context,
      builder: (context) => _PlaceDialog(title: title, districts: districts),
    );

class _PlaceDialog extends ConsumerStatefulWidget {
  const _PlaceDialog({required this.title, required this.districts});

  final String title;
  final bool districts;

  @override
  ConsumerState<_PlaceDialog> createState() => _PlaceDialogState();
}

class _PlaceDialogState extends ConsumerState<_PlaceDialog> {
  final _search = TextEditingController();
  Province? _province;
  bool _locating = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(Province p) {
    if (!widget.districts) {
      Navigator.of(context).pop(PlaceRef.of(p));
      return;
    }
    setState(() {
      _province = p;
      _search.clear();
    });
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    final point = await currentPosition();
    PlaceRef? place;
    if (point != null && point.isInTurkey) {
      try {
        place = await ref.read(locationRepositoryProvider).nearest(point);
      } on AppFailure {
        place = null;
      }
    }
    if (!mounted) return;
    setState(() => _locating = false);
    if (_province != null) return; // Beklerken listeden seçmeye başladı.
    if (place == null) {
      showToast(
        context,
        point == null || point.isInTurkey ? 'Konumun alınamadı. Tarayıcı iznini kontrol et ya da listeden seç.' : 'Türkiye dışında görünüyorsun. Konumunu listeden seç.',
        icon: AppIcons.warning,
      );
    } else {
      Navigator.of(context).pop(widget.districts ? place : place.provinceOnly);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tt = context.tt;
    final province = _province;
    Widget row(String text, VoidCallback onTap, {IconData icon = AppIcons.pin}) => InkWell(
          onTap: onTap,
          borderRadius: ThRadius.brSm,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            child: Row(children: [Icon(icon, size: 18, color: c.textMuted), const SizedBox(width: 10), Expanded(child: Text(text, style: tt.body))]),
          ),
        );

    final Widget list;
    if (province == null) {
      final found = TurkeyProvinces.search(_search.text);
      list = ListView(children: [for (final p in found) row(p.name, () => _open(p))]);
    } else {
      list = AsyncBody(
        ref.watch(districtsProvider(province.id)),
        compact: true,
        onRetry: () => ref.invalidate(districtsProvider(province.id)),
        builder: (all) {
          final q = _search.text.trim().trNormalized;
          return ListView(
            children: [
              if (q.isEmpty) row('Tüm ${province.name}', () => Navigator.of(context).pop(PlaceRef.of(province)), icon: AppIcons.map),
              for (final d in all)
                if (q.isEmpty || d.name.trNormalized.contains(q)) row(d.name, () => Navigator.of(context).pop(PlaceRef.of(province, district: d))),
            ],
          );
        },
      );
    }
    return AppDialog(
      title: province?.name ?? widget.title,
      subtitle: province == null ? null : 'İlçe seç',
      icon: AppIcons.pin,
      width: 420,
      actions: [
        if (province != null)
          TextButton.icon(
            onPressed: () => setState(() {
              _province = null;
              _search.clear();
            }),
            icon: const Icon(AppIcons.arrowLeft, size: 16),
            label: const Text('İller'),
          )
        else
          TextButton.icon(onPressed: _locating ? null : _locate, icon: const Icon(AppIcons.navigation, size: 16), label: Text(_locating ? 'Konum alınıyor...' : 'Konumumu kullan')),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _search,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: province == null ? 'İl ara' : 'İlçe ara', prefixIcon: Icon(AppIcons.search, size: 19, color: c.textMuted)),
          ),
          const SizedBox(height: 10),
          SizedBox(height: 320, child: list),
        ],
      ),
    );
  }
}

/// Form alanı görünümünde konum seçici.
class PlaceField extends StatelessWidget {
  const PlaceField({super.key, required this.value, required this.onChanged, this.onClear, this.hint = 'İl ve ilçe seç', this.districts = true, this.title = 'Konum seç'});

  final PlaceRef? value;
  final ValueChanged<PlaceRef> onChanged;

  /// Verilirse seçim alanın içinden kaldırılabilir.
  final VoidCallback? onClear;
  final String hint;
  final bool districts;
  final String title;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      borderRadius: ThRadius.brSm,
      onTap: () async {
        final picked = await pickPlace(context, title: title, districts: districts);
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(AppIcons.pin, size: 20, color: c.textMuted),
          suffixIcon: value == null || onClear == null
              ? Icon(AppIcons.down, size: 16, color: c.textMuted)
              : IconButton(tooltip: 'Konum seçimini kaldır', onPressed: onClear, icon: Icon(AppIcons.close, size: 18, color: c.textMuted)),
        ),
        child: value == null ? null : Text(value!.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.body.copyWith(color: c.text)),
      ),
    );
  }
}
