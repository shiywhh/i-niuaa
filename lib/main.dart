// Engine | Flutter 3.x / Dart 3 | lib/main.dart
// Build: flutter pub get
// Run:   flutter run   (Windows 桌面 / Android / iOS)

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'core/session.dart';
import 'ui/appearance.dart';
import 'ui/edge_to_edge.dart';
import 'ui/home_shell.dart';
import 'ui/splash_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (defaultTargetPlatform == TargetPlatform.android) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }
  await Session.I.init();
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

  static final ColorScheme _scheme =
      ColorScheme.fromSeed(seedColor: const Color(0xFF0A3D8F));

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'i泥航',
      debugShowCheckedModeBanner: false,
      builder: (_, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemBarStyle,
        child: child!,
      ),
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
        appBarTheme: pageBarTheme(_scheme),
      ),
      home: const SplashPage(),
      routes: {'/home': (_) => const HomeShell()},
    );
  }
}
