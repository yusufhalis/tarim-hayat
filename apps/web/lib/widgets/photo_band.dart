import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';

import 'ui.dart';

/// Fotoğraflı üst bant.
class PhotoBand extends StatelessWidget {
  const PhotoBand({super.key, required this.image, required this.title, required this.text, this.actions = const <Widget>[], this.badge, this.height = 230, this.alignment = Alignment.center});

  final String image;
  final String title;
  final String text;
  final List<Widget> actions;
  final Widget? badge;
  final double height;

  /// Fotoğrafın kadraj noktası (özne kesilmesin diye).
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return ClipRRect(
      borderRadius: ThRadius.brXl,
      child: Stack(
        children: [
          Positioned.fill(child: AppImage(image, alignment: alignment)),
          const Positioned.fill(
            child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xF206100A), Color(0xB306100A), Color(0x2606100A)], stops: [0, 0.5, 1]))),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: height, minWidth: double.infinity),
            child: Padding(
              padding: EdgeInsets.all(context.isMobile ? 22 : 34),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (badge != null) ...[badge!, const SizedBox(height: 12)],
                  Text(title, style: (context.isMobile ? tt.h2 : tt.displaySm.copyWith(fontSize: 38)).copyWith(color: Colors.white)),
                  const SizedBox(height: 8),
                  ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: Text(text, style: tt.bodyLg.copyWith(color: Colors.white.withValues(alpha: 0.85)))),
                  if (actions.isNotEmpty) ...[const SizedBox(height: 20), Wrap(spacing: 10, runSpacing: 10, children: actions)],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

ButtonStyle bandPrimary() => FilledButton.styleFrom(backgroundColor: const Color(0xFF2BC47A), foregroundColor: const Color(0xFF06100A));
ButtonStyle bandOutline() => OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: Colors.white.withValues(alpha: 0.5)));
