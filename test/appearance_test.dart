import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:nuaa_eams/ui/appearance.dart';
import 'package:nuaa_eams/ui/course_settings_page.dart';
import 'package:nuaa_eams/ui/edge_to_edge.dart';
import 'package:nuaa_eams/ui/period_times_page.dart';
import 'package:nuaa_eams/ui/glass_controls.dart';
import 'package:nuaa_eams/core/session.dart';
import 'package:nuaa_eams/ui/home_shell.dart';
import 'package:package_info_plus/package_info_plus.dart';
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
    child: MaterialApp(
      theme: ThemeData(appBarTheme: pageBarTheme(ThemeData().colorScheme)),
      home: page,
    ),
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
      await tester.tap(find.text('导航栏样式'));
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

  testWidgets('窄屏与桌面六个导航入口均可切换', (tester) async {
    await controller.select(AppearanceMode.lightGlass);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var index = 0;
    for (final width in [320.0, 390.0, 1024.0]) {
      await tester.binding.setSurfaceSize(Size(width, 740));
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) => Scaffold(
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
  });

  testWidgets('设置和节次列表铺满视口，首尾内容避开系统栏和标题栏', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 36, bottom: 32);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    for (final (page, first, last) in [
      (const CourseSettingsPage(), '节次时间', '行高（像素）'),
      (const PeriodTimesPage(), '第1节', '第11节'),
    ]) {
      await tester.pumpWidget(host(page));
      await tester.pumpAndSettle();
      final list = find.byType(ListView);
      final bar = find.byType(AppBar);
      expect(tester.getRect(list), tester.getRect(find.byType(Scaffold)));
      expect(
        tester.getTopLeft(find.text(first)).dy,
        greaterThan(tester.getBottomLeft(bar).dy),
      );
      await tester.drag(list, const Offset(0, -1800));
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.text(last)).dy,
        lessThan(tester.getBottomLeft(list).dy - 32),
      );
    }
  });

  testWidgets('三种导航下六页均铺满上下栏，课表末节能滚出导航区域', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.padding = const FakeViewPadding(top: 32, bottom: 24);
    addTearDown(tester.view.resetPadding);
    PackageInfo.setMockInitialValues(
      appName: 'i泥航',
      packageName: 'com.eleven.nuaa',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    await prefs.setBool('update_auto_check_v1', false);
    await prefs.setString('tt_cur_sem', 'mock');
    await prefs.setString(
      'tt_cache_v3_mock',
      jsonEncode({
        'sem': '测试学期',
        'curWeek': 1,
        'spans': [
          {'n': '末节', 'd': 1, 's': 12},
        ],
      }),
    );
    await Session.I.init();
    await tester.pumpWidget(host(const HomeShell()));
    await tester.pumpAndSettle();

    final stack = find.byType(IndexedStack).first;
    final nav = find.byType(HomeNavigation);
    final screenBottom = tester.getBottomLeft(find.byType(Scaffold).first).dy;
    const labels = ['课表', '选课', '成绩', '考试', '校园卡', '关于'];
    for (final mode in AppearanceMode.values) {
      await controller.select(mode);
      await tester.pumpAndSettle();
      for (final i in [1, 2, 3, 4, 5, 0]) {
        final label = labels[i];
        final tab = find.descendant(of: nav, matching: find.text(label)).first;
        await tester.tapAt(tester.getCenter(tab));
        await tester.pumpAndSettle();
        expect(tester.widget<IndexedStack>(stack).index, i);
        expect(tester.getTopLeft(stack).dy, 0, reason: label);
        expect(tester.getBottomLeft(stack).dy, screenBottom, reason: label);
        final padding = MediaQuery.paddingOf(tester.element(stack));
        expect(padding.top, tester.getSize(find.byType(AppBar)).height);
        expect(padding.bottom, tester.getSize(nav).height, reason: label);
        if (i == 1) {
          expect(tester.getTopLeft(find.byType(TabBar).first).dy, padding.top);
        }
      }
    }

    final grid = find.byWidgetPredicate(
      (w) => w is SingleChildScrollView && w.scrollDirection == Axis.vertical,
    );
    expect(tester.getBottomLeft(grid).dy, screenBottom);
    final last = find.text('第11节');
    final scroll = Scrollable.of(tester.element(last), axis: Axis.vertical);
    final barCenterY = tester.getCenter(find.byType(GlassTabBar)).dy;
    scroll.position.jumpTo(tester.getCenter(last).dy - barCenterY);
    await tester.pump();
    expect(tester.getCenter(last).dy, closeTo(barCenterY, 1));
    await tester.drag(grid, const Offset(0, -1400));
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.text('第11节')).dy,
      lessThanOrEqualTo(tester.getTopLeft(nav).dy),
    );
    expect(find.byKey(const ValueKey('week')), findsOneWidget);

    await controller.select(AppearanceMode.classic);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(grid).dy, screenBottom);
    expect(
      tester.getBottomLeft(last).dy,
      lessThanOrEqualTo(tester.getTopLeft(nav).dy),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
