// Engine | Flutter 3.x / Dart 3 | lib/main.dart
// Build: flutter pub get
// Run:   flutter run   (Windows 桌面 / Android / iOS)

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'core/session.dart';
import 'ui/appearance.dart';
import 'ui/home_shell.dart';
import 'ui/splash_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Session.I.init();
  // 仅桥接 Material 亮度；着色器由玻璃组件首次挂载时按需加载。
  runApp(
    LiquidGlassWidgets.wrap(
      brightnessResolver: Theme.maybeBrightnessOf,
      child: Appearance(
        controller: AppearanceController(Session.I.prefs),
        child: const NuaaEamsApp(),
      ),
    ),
  );
}

class NuaaEamsApp extends StatelessWidget {
  const NuaaEamsApp({super.key});

  static final ColorScheme _scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF0A3D8F),
  );

  @override
  Widget build(BuildContext context) {
    final glass = Appearance.of(context).value.glass;
    return MaterialApp(
      title: 'i泥航',
      debugShowCheckedModeBanner: false,
      // 只声明中文：时间选择器、对话框等 Material 文案固定中文，
      // 不随系统语言回退成英文
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('zh')],
      theme: ThemeData(
        colorScheme: _scheme,
        useMaterial3: true,
        fontFamily: 'HarmonyOS Sans SC',
        cardTheme: glass
            ? const CardThemeData(
                color: Color(0xBFFFFFFF),
                surfaceTintColor: Colors.transparent,
                elevation: 0,
              )
            : null,
        dialogTheme: glass
            ? const DialogThemeData(
                backgroundColor: Color(0xF5F7FBFF),
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(24)),
                  side: BorderSide(color: Colors.white),
                ),
              )
            : null,
        // 标题栏颜色钉死：显式背景色 + 无 tint + 滚动不升高程，
        // 三个都关掉后滚动时不再有任何变色/状态切换
        appBarTheme: AppBarTheme(
          backgroundColor: _scheme.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
      ),
      home: const SplashPage(),
      routes: {'/home': (_) => const HomeShell()},
    );
  }
}
