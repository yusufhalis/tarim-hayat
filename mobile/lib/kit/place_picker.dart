import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_state.dart';
import '../app/device.dart';
import '../app/icons.dart';
import 'controls.dart';
import 'feedback.dart';
import 'sheets.dart';

/// 81 il ve ilçelerinden seçim yaptırır; vazgeçilirse null döner.
Future<PlaceRef?> pickPlace(BuildContext context, {String title = 'Konum seç', bool districts = true}) =>
    showAppSheet<PlaceRef>(context, (context) => _PlaceSheet(title: title, districts: districts));

/// Kullanıcının uygulamadaki konumunu sorar ve hatırlar.
Future<void> chooseMyPlace(BuildContext context, WidgetRef ref) async {
  final picked = await pickPlace(context, title: 'Neredesin?');
  if (picked != null && context.mounted) ref.read(placeProvider.notifier).select(picked);
}

class _PlaceSheet extends ConsumerStatefulWidget {
  const _PlaceSheet({required this.title, required this.districts});

  final String title;
  final bool districts;

  @override
  ConsumerState<_PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends ConsumerState<_PlaceSheet> {
  final _search = TextEditingController();
  Province? _province;
  bool _locating = false;
  String? _problem;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(Province p) {
    if (!widget.districts) return Navigator.of(context).pop(PlaceRef.of(p));
    setState(() {
      _province = p;
      _search.clear();
    });
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _problem = null;
    });
    var (:point, :problem) = await currentPosition();
    PlaceRef? place;
    if (point != null) {
      if (!point.isInTurkey) {
        problem = 'Türkiye dışında görünüyorsun. Konumunu listeden seç.';
      } else {
        try {
          place = await ref.read(locationRepositoryProvider).nearest(point);
        } on AppFailure catch (e) {
          problem = e.message;
        }
      }
    }
    if (!mounted) return;
    if (place != null && _province == null) {
      return Navigator.of(context).pop(widget.districts ? place : place.provinceOnly);
    }
    setState(() {
      _locating = false;
      _problem = place == null ? problem ?? 'Konumun alınamadı. Listeden seç.' : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final province = _province;
    final Widget list;
    if (province == null) {
      final found = TurkeyProvinces.search(_search.text);
      list = ListView.builder(
        itemCount: found.length,
        itemBuilder: (context, i) => OptionRow(found[i].name, icon: AppIcons.pin, onTap: () => _open(found[i])),
      );
    } else {
      list = AsyncBody(
        ref.watch(districtsProvider(province.id)),
        compact: true,
        onRetry: () => ref.invalidate(districtsProvider(province.id)),
        builder: (all) {
          final q = _search.text.trim().trNormalized;
          return ListView(
            children: [
              if (q.isEmpty)
                OptionRow(
                  'Tüm ${province.name}',
                  icon: AppIcons.map,
                  onTap: () => Navigator.of(context).pop(PlaceRef.of(province)),
                ),
              for (final d in all)
                if (q.isEmpty || d.name.trNormalized.contains(q))
                  OptionRow(
                    d.name,
                    icon: AppIcons.pin,
                    onTap: () => Navigator.of(context).pop(PlaceRef.of(province, district: d)),
                  ),
            ],
          );
        },
      );
    }
    return AppSheet(
      title: province?.name ?? widget.title,
      subtitle: province == null ? null : 'İlçe seç',
      scroll: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.62,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SearchField(
              controller: _search,
              hint: province == null ? 'İl ara' : 'İlçe ara',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 6),
            if (province == null)
              OptionRow(
                _locating ? 'Konum alınıyor…' : 'Bulunduğum yeri kullan',
                icon: AppIcons.navigation,
                detail: _problem,
                onTap: _locating ? () {} : _locate,
              )
            else
              OptionRow(
                'Başka il seç',
                icon: AppIcons.arrowLeft,
                onTap: () => setState(() {
                  _province = null;
                  _search.clear();
                }),
              ),
            Divider(height: 9, color: context.c.borderSoft),
            Expanded(child: list),
          ],
        ),
      ),
    );
  }
}

/// Form alanı görünümünde konum seçici.
class PlaceField extends StatelessWidget {
  const PlaceField({
    super.key,
    required this.value,
    required this.onChanged,
    this.onClear,
    this.hint = 'İl ve ilçe seç',
    this.districts = true,
    this.title = 'Konum seç',
    this.validator,
  });

  final PlaceRef? value;
  final ValueChanged<PlaceRef> onChanged;

  /// Verilirse seçim alanın içinden kaldırılabilir.
  final VoidCallback? onClear;
  final String hint;
  final bool districts;
  final String title;
  final String? Function(PlaceRef? value)? validator;

  @override
  Widget build(BuildContext context) => FormField<PlaceRef>(
    key: ValueKey(value?.label),
    initialValue: value,
    validator: validator,
    builder: (field) => TapField(
      text: value?.label,
      hint: hint,
      icon: AppIcons.pin,
      onClear: onClear,
      errorText: field.errorText,
      onTap: () async {
        final picked = await pickPlace(context, title: title, districts: districts);
        if (picked != null) onChanged(picked);
      },
    ),
  );
}
