import 'package:core_data/core_data.dart';
import 'package:core_theme/core_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../kit/kit.dart';
import 'app_state.dart';
import 'icons.dart';

/// Alt menülü ana ekran. Sekmeler arasında geçerken her sekme kaldığı yerde durur.
class MainShell extends ConsumerWidget {
  const MainShell(this.tabs, {super.key});

  final StatefulNavigationShell tabs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(presenceProvider);
    final index = tabs.currentIndex;
    return PopScope(
      // Geri tuşu önce ana sayfaya döner, oradayken uygulamadan çıkar.
      canPop: index == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) tabs.goBranch(0);
      },
      child: Scaffold(
        extendBody: true,
        body: tabs,
        bottomNavigationBar: _BottomBar(
          index: index,
          onTap: (i) => tabs.goBranch(i, initialLocation: i == index),
        ),
      ),
    );
  }
}

class _BottomBar extends ConsumerWidget {
  const _BottomBar({required this.index, required this.onTap});

  final int index;
  final ValueChanged<int> onTap;

  /// Ortadaki düğmenin menüden yukarı taşan payı.
  static const _lift = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final unread = ref.watch(badgesProvider.select((b) => b.value?.unreadMessages ?? 0));
    Widget tab(int i, String label, IconData icon, IconData active, [int count = 0]) => Expanded(
      child: _Tab(
        label: label,
        icon: i == index ? active : icon,
        selected: i == index,
        count: count,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap(i);
        },
      ),
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: SizedBox(
        height: _lift + ThLayout.bottomNavHeight + MediaQuery.paddingOf(context).bottom,
        child: Stack(
          children: [
            Positioned.fill(
              top: _lift,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(top: BorderSide(color: c.border)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: context.isDark ? 0.3 : 0.06),
                      blurRadius: 18,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: _lift,
              height: ThLayout.bottomNavHeight,
              child: Material(
                type: MaterialType.transparency,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    tab(0, 'Ana Sayfa', AppIcons.home, AppIcons.homeFill),
                    tab(1, 'İlanlar', AppIcons.listings, AppIcons.listingsFill),
                    const Expanded(child: SizedBox.shrink()),
                    tab(2, 'Mesajlar', AppIcons.messages, AppIcons.messagesFill, unread),
                    tab(3, 'Profil', AppIcons.profile, AppIcons.profileFill),
                  ],
                ),
              ),
            ),
            const Align(
              alignment: Alignment.topCenter,
              child: FractionallySizedBox(
                widthFactor: 0.2,
                child: SizedBox(height: _lift + ThLayout.bottomNavHeight, child: _CreateButton()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final color = selected ? c.brandText : c.textMuted;
    return Semantics(
      selected: selected,
      button: true,
      label: count > 0 ? '$label, $count okunmamış' : label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        onTap: onTap,
        radius: 44,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CountBadge(count, child: Icon(icon, size: 25, color: color)),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              style: context.tt.caption.copyWith(
                color: color,
                fontSize: 11.5,
                height: 1.2,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ortadaki "İlan Ver" düğmesi.
class _CreateButton extends StatelessWidget {
  const _CreateButton();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      label: 'İlan ver',
      onTap: () {
        HapticFeedback.lightImpact();
        context.push('/ilan-ver');
      },
      child: ExcludeSemantics(
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
              padding: const EdgeInsets.all(4),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: c.brandGradient,
                  ),
                  boxShadow: [BoxShadow(color: c.brandGlow, blurRadius: 14, offset: const Offset(0, 5))],
                ),
                child: Icon(AppIcons.add, color: c.onBrand, size: 25),
              ),
            ),
            Text(
              'İlan Ver',
              maxLines: 1,
              style: context.tt.caption.copyWith(
                color: c.brandText,
                fontSize: 11.5,
                height: 1.2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
