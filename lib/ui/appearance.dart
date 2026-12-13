import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppearanceMode {
  classic('经典模式', Icons.dashboard_outlined),
  lightGlass('轻量玻璃', Icons.blur_on_rounded),
  liquidGlass('完整液态玻璃', Icons.water_drop_outlined);

  const AppearanceMode(this.label, this.icon);
  final String label;
  final IconData icon;

  bool get glass => this != classic;
  bool get refracts =>
      this == liquidGlass && ui.ImageFilter.isShaderFilterSupported;

  String get description => switch (this) {
    classic => '默认外观，保留原有布局和配色',
    lightGlass => '半透明面板和悬浮导航，减少渲染开销',
    liquidGlass => refracts ? '悬浮导航加入实时折射和动态高光' : '当前渲染器不支持实时折射，将使用轻量玻璃',
  };
}

class AppearanceController extends ValueNotifier<AppearanceMode> {
  AppearanceController(this._prefs)
    : super(
        AppearanceMode.values.firstWhere(
          (mode) => mode.name == _prefs.get(_key),
          orElse: () => AppearanceMode.classic,
        ),
      );

  static const _key = 'appearance_mode';
  final SharedPreferences _prefs;

  Future<bool> select(AppearanceMode mode) async {
    if (mode == value) return true;
    value = mode;
    try {
      return await _prefs.setString(_key, mode.name);
    } on Exception {
      return false;
    }
  }
}

class Appearance extends InheritedNotifier<AppearanceController> {
  const Appearance({
    super.key,
    required AppearanceController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppearanceController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Appearance>()!.notifier!;
}

class AppearanceTile extends StatelessWidget {
  const AppearanceTile({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Appearance.of(context);
    final current = controller.value;
    return ListTile(
      leading: const Icon(Icons.palette_outlined),
      title: const Text('外观模式'),
      subtitle: Text(current.label),
      trailing: const Icon(Icons.chevron_right, color: Colors.black26),
      onTap: () async {
        final selected = await showDialog<AppearanceMode>(
          context: context,
          builder: (ctx) => SimpleDialog(
            title: const Text('外观模式'),
            children: [
              for (final mode in AppearanceMode.values)
                ListTile(
                  leading: Icon(mode.icon),
                  title: Text(mode.label),
                  subtitle: Text(mode.description),
                  selected: current == mode,
                  trailing: current == mode ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(ctx, mode),
                ),
            ],
          ),
        );
        if (selected == null || !context.mounted) return;
        final saved = await controller.select(selected);
        if (!saved && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('外观已切换，但未能保存，下次启动可能恢复原设置')),
          );
        }
      },
    );
  }
}
