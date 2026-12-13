import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'appearance.dart';

class HomeNavigation extends StatelessWidget {
  const HomeNavigation({
    super.key,
    required this.index,
    required this.onSelected,
  });

  final int index;
  final ValueChanged<int> onSelected;

  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.calendar_month_outlined),
      selectedIcon: Icon(Icons.calendar_month),
      label: '课表',
    ),
    NavigationDestination(
      icon: Icon(Icons.how_to_reg_outlined),
      selectedIcon: Icon(Icons.how_to_reg),
      label: '选课',
    ),
    NavigationDestination(
      icon: Icon(Icons.grade_outlined),
      selectedIcon: Icon(Icons.grade),
      label: '成绩',
    ),
    NavigationDestination(
      icon: Icon(Icons.event_outlined),
      selectedIcon: Icon(Icons.event),
      label: '考试',
    ),
    NavigationDestination(
      icon: Icon(Icons.badge_outlined),
      selectedIcon: Icon(Icons.badge),
      label: '校园卡',
    ),
    NavigationDestination(
      icon: Icon(Icons.info_outline),
      selectedIcon: Icon(Icons.info),
      label: '关于',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final mode = Appearance.of(context).value;
    if (!mode.glass) {
      return NavigationBar(
        backgroundColor: Theme.of(context)
            .colorScheme
            .surfaceContainer
            .withValues(alpha: 0.92),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        selectedIndex: index,
        onDestinationSelected: onSelected,
        destinations: _destinations,
      );
    }
    final primary = Theme.of(context).colorScheme.primary;
    final quality = mode.refracts
        ? GlassQuality.premium
        : GlassQuality.standard;
    return SafeArea(
      top: false,
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: GlassTabBar.bottom(
            selectedIndex: index,
            onTabSelected: onSelected,
            horizontalPadding: 10,
            verticalPadding: 10,
            quality: quality,
            backgroundQuality: quality,
            selectedIconColor: primary,
            selectedLabelColor: primary,
            unselectedIconColor: const Color(0xFF354862),
            unselectedLabelColor: const Color(0xFF354862),
            settings: const LiquidGlassSettings(
              glassColor: Color(0x80FFFFFF),
              blur: 7,
              thickness: 24,
            ),
            tabs: [
              for (final item in _destinations)
                GlassTab(
                  icon: item.icon,
                  activeIcon: item.selectedIcon,
                  label: item.label,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
