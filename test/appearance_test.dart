import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:nuaa_eams/ui/appearance.dart';
import 'package:nuaa_eams/ui/glass_controls.dart';
import 'package:nuaa_eams/ui/login_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late AppearanceController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    controller = AppearanceController(prefs);
  });

  test('首次使用和无效配置均使用经典模式', () async {
    expect(controller.value, AppearanceMode.classic);
    for (final bad in ['unknown', 3]) {
      SharedPreferences.setMockInitialValues({'appearance_mode': bad});
      final settings = AppearanceController(
        await SharedPreferences.getInstance(),
      );
      expect(settings.value, AppearanceMode.classic);
    }
  });

  Widget host(Widget page) => Appearance(
    controller: controller,
    child: MaterialApp(home: page),
  );

  testWidgets('从外观设置依次切换、读取保存的模式并恢复经典导航', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(320, 720));
    await tester.pumpWidget(
      host(
        Scaffold(
          body: const AppearanceTile(),
          bottomNavigationBar: HomeNavigation(index: 5, onSelected: (_) {}),
        ),
      ),
    );
    expect(find.byType(NavigationBar), findsOneWidget);
    for (final mode in [
      AppearanceMode.lightGlass,
      AppearanceMode.liquidGlass,
      AppearanceMode.classic,
    ]) {
      await tester.tap(find.text('外观模式'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(mode.label));
      await tester.pumpAndSettle();
      expect(controller.value, mode);
      await prefs.reload();
      expect(AppearanceController(prefs).value, mode);
      if (mode.glass) {
        final bar = tester.widget<GlassTabBar>(find.byType(GlassTabBar));
        expect(bar.selectedIndex, 5);
        final premium =
            mode == AppearanceMode.liquidGlass &&
            ui.ImageFilter.isShaderFilterSupported;
        expect(
          bar.quality,
          premium ? GlassQuality.premium : GlassQuality.standard,
        );
      } else {
        expect(find.byType(GlassTabBar), findsNothing);
        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          5,
        );
      }
    }
  });

  testWidgets('窄屏与桌面六个入口均可切换，周次保留菜单选择', (tester) async {
    await controller.select(AppearanceMode.lightGlass);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var index = 0;
    var week = 20;
    for (final width in [320.0, 390.0, 1024.0]) {
      await tester.binding.setSurfaceSize(Size(width, 740));
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 80),
                child: GlassWeekSelector(
                  week: week,
                  onChanged: (w) => setState(() => week = w),
                ),
              ),
              bottomNavigationBar: HomeNavigation(
                index: index,
                onSelected: (i) => setState(() => index = i),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      const labels = ['课表', '选课', '成绩', '考试', '校园卡', '关于'];
      for (final i in [1, 2, 3, 4, 5, 0]) {
        await tester.tapAt(tester.getCenter(find.text(labels[i]).first));
        await tester.pumpAndSettle();
        expect(index, i);
      }
    }
    await tester.tap(find.byTooltip('教学周'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('第19周'));
    await tester.pumpAndSettle();
    expect(week, 19);
    // GlassSlider 跟随横向拖动，单击轨道不会改变周次。
    final middle = tester.getCenter(find.byType(GlassSlider));
    await tester.dragFrom(middle + const Offset(120, 0), const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(week, 10);
  });

  testWidgets('登录表单只在玻璃模式下显示玻璃面板', (tester) async {
    await tester.pumpWidget(host(const LoginPage()));
    expect(find.byType(GlassPanel), findsNothing);
    await controller.select(AppearanceMode.liquidGlass);
    await tester.pumpAndSettle();
    expect(find.byType(GlassPanel), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
  });
}
