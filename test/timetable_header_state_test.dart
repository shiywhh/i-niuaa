import 'package:flutter_test/flutter_test.dart';
import 'package:nuaa_eams/core/timetable_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('没保存过课表筛选栏状态时默认展开', () async {
    SharedPreferences.setMockInitialValues({});
    final header = TimetableHeaderState(await SharedPreferences.getInstance());
    addTearDown(header.dispose);
    expect(header.value, isFalse);
  });

  test('重新读取本地设置后，分别恢复已保存的收起与展开状态', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final header = TimetableHeaderState(prefs);
    final notifications = <bool>[];
    header.addListener(() => notifications.add(header.value));
    final saving = header.setCollapsed(true);
    expect(notifications, [true]);
    expect(await saving, isTrue);
    header.dispose();

    await prefs.reload();
    final reopened = TimetableHeaderState(prefs);
    expect(reopened.value, isTrue);
    expect(await reopened.setCollapsed(false), isTrue);
    reopened.dispose();

    await prefs.reload();
    final restored = TimetableHeaderState(prefs);
    addTearDown(restored.dispose);
    expect(restored.value, isFalse);
  });
}
