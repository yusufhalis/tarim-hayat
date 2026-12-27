import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../kit/kit.dart';

/// Kiralık makine ve yem kartının altı: solda satıcının koşulu ("En az 3 gün"), sağda ilanı
/// açmadan yapılan iş. Düğme [sheet] sayfasını alttan açar.
class RequestFooter extends ConsumerWidget {
  const RequestFooter(
    this.listing, {
    super.key,
    required this.icon,
    required this.fact,
    required this.label,
    required this.ownLabel,
    required this.sheet,
  });

  final Listing listing;
  final IconData icon;
  final String fact;
  final String label;

  /// Kendi ilanındaki düğme; null ise düğme yerine "Senin ilanın" yazar.
  final String? ownLabel;
  final Widget sheet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final mine = listing.seller != null && listing.seller!.id == ref.watch(currentUserIdProvider);
    final text = mine ? ownLabel : label;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(height: 1, color: c.borderSoft),
        const SizedBox(height: 10),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: Padding(padding: const EdgeInsets.only(left: 4), child: IconLabel(icon, fact, maxLines: 2)),
            ),
            if (text == null)
              const AppBadge('Senin ilanın', tone: Tone.neutral)
            else
              FilledButton(
                onPressed: () => unawaited(showAppSheet<void>(context, (_) => sheet)),
                style: FilledButton.styleFrom(
                  backgroundColor: c.brandSoft,
                  foregroundColor: c.brandText,
                  minimumSize: const Size(0, 46),
                ),
                child: Text(text),
              ),
          ],
        ),
      ],
    );
  }
}
