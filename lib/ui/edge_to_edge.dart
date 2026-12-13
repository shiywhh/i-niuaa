import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const systemBarStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarBrightness: Brightness.light,
  statusBarIconBrightness: Brightness.dark,
  systemStatusBarContrastEnforced: false,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarDividerColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.dark,
  systemNavigationBarContrastEnforced: false,
);

AppBarTheme pageBarTheme(ColorScheme colors) => AppBarTheme(
  backgroundColor: colors.surface.withValues(alpha: 0.90),
  surfaceTintColor: Colors.transparent,
  elevation: 0,
  scrolledUnderElevation: 0,
  systemOverlayStyle: systemBarStyle,
);

/// Scaffold 按实际栏高更新 MediaQuery。只在外层避开左右切口，
/// 上下间距由滚动内容或固定控件消费，避免裁掉视口的上下边缘。
class EdgeToEdgeScaffold extends StatelessWidget {
  const EdgeToEdgeScaffold({
    super.key,
    required this.appBar,
    required this.bodyBuilder,
    this.bottomNavigationBar,
  });

  final PreferredSizeWidget appBar;
  final WidgetBuilder bodyBuilder;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    extendBody: true,
    appBar: appBar,
    bottomNavigationBar: bottomNavigationBar,
    body: SafeArea(
      top: false,
      bottom: false,
      child: Builder(builder: bodyBuilder),
    ),
  );
}

EdgeInsets pagePadding(BuildContext context, EdgeInsets spacing) =>
    MediaQuery.paddingOf(context) + spacing;

/// 登录、启动和重试内容在小屏或键盘弹出时仍可滚动到安全区域。
class PageCenter extends StatelessWidget {
  const PageCenter({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: MediaQuery.paddingOf(context),
      child: child,
    ),
  );
}
