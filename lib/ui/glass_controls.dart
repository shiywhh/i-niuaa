import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'appearance.dart';

const glassSky = BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFCEE6FF), Color(0xFFF3F8FF), Color(0xFFD6F2F5)],
    stops: [0, .52, 1],
  ),
);

GlassQuality _quality(AppearanceMode mode) =>
    mode.refracts ? GlassQuality.premium : GlassQuality.standard;

class GlassPanel extends StatelessWidget {
  const GlassPanel({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    // 滚动区域用单层材质，避免为每张卡片重复捕获背景。
    return GlassContainer(
      quality: GlassQuality.standard,
      settings: const LiquidGlassSettings(glassColor: Color(0x91FFFFFF)),
      padding: padding,
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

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
        selectedIndex: index,
        onDestinationSelected: onSelected,
        destinations: _destinations,
      );
    }
    final primary = Theme.of(context).colorScheme.primary;
    final quality = _quality(mode);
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
              glassColor: Color(0xB3FFFFFF),
              blur: 12,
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

class GlassWeekSelector extends StatelessWidget {
  const GlassWeekSelector({
    super.key,
    required this.week,
    required this.onChanged,
  });

  final int week;
  final ValueChanged<int> onChanged;

  String _label(int value) => value == 0 ? '全部' : '第$value周';

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        PopupMenuButton<int>(
          tooltip: '教学周',
          initialValue: week,
          onSelected: onChanged,
          itemBuilder: (_) => [
            for (var w = 0; w <= 20; w++)
              PopupMenuItem(value: w, child: Text(_label(w))),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Text(
                  _label(week),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const Icon(Icons.arrow_drop_down, size: 18),
              ],
            ),
          ),
        ),
        Expanded(
          child: GlassSlider(
            value: week.toDouble(),
            max: 20,
            divisions: 20,
            activeColor: Theme.of(context).colorScheme.primary,
            quality: _quality(Appearance.of(context).value),
            semanticFormatterCallback: (value) => _label(value.round()),
            onChanged: (value) {
              if (value.round() != week) onChanged(value.round());
            },
          ),
        ),
      ],
    );
  }
}
