import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuaa_eams/core/semester_election.dart';
import 'package:nuaa_eams/ui/edge_to_edge.dart';
import 'package:nuaa_eams/ui/election_page.dart';
import 'package:nuaa_eams/ui/semester_election_screen.dart';

const _old = ElectionLesson(
  id: 101,
  courseId: 11,
  courseName: '已选数学',
  code: 'M01',
  capacity: 30,
  count: 12,
  wish: 5,
  pending: true,
);
const _overLimit = ElectionLesson(
  id: 103,
  courseId: 13,
  courseName: '材料力学III',
  code: '01302250.014',
  teachers: '王老师',
  count: 89,
  capacity: 70,
  wish: 0,
);
const _new = ElectionLesson(
  id: 102,
  courseId: 12,
  courseName: '大学物理|College Physics',
  code: 'P01',
  schedule: '1~16周 星期一 1~2节 将军路 D1308',
  teachers: '王老师',
  capacity: 32,
  classGroups: ['1000001', '1000002', '1000003'],
);

class _TimedBatches extends ElectionBatches {
  _TimedBatches(ElectionTurn turn, this.now) : super([turn], now);

  @override
  DateTime now;
}

class _FakeGateway implements SemesterElectionGateway {
  _FakeGateway({this.preview = false, this.usesWish = true, this.many = false});

  final bool preview;
  final bool usesWish;
  final bool many;
  ElectionBatches? batchData;
  int batchReads = 0;
  ElectionFailure? changeError;
  final changes = <(ElectionAction, int, int?)>[];
  final _enrolled = <ElectionLesson>[_old];
  var reads = 0;

  DateTime get now => DateTime.utc(2026, 12, 10, 8);
  ElectionTurn get turn => ElectionTurn(
    studentId: 10,
    id: 20,
    name: '2026-2027-2  意愿值选课 · 第一轮完整批次标题',
    preview: ElectionWindow(
      now.subtract(const Duration(hours: 2)),
      now.add(const Duration(hours: 6)),
    ),
    selection: ElectionWindow(
      now.add(Duration(hours: preview ? 2 : -1)),
      now.add(const Duration(hours: 6)),
    ),
    drop: ElectionWindow(
      now.add(Duration(hours: preview ? 2 : -1)),
      now.add(const Duration(hours: 6)),
    ),
    preselection: usesWish,
    usesWish: usesWish,
  );

  @override
  Future<ElectionBatches> batches() async {
    batchReads++;
    return batchData ?? ElectionBatches([turn], now);
  }

  @override
  Future<ElectionCatalog> catalog(ElectionTurn turn) async {
    final courses = [
      const ElectionCourse(
        '大学物理|College Physics',
        '21101220',
        '通识必修',
        [_new],
        department: '物理学院',
        credits: 4.5,
        compulsory: true,
      ),
      if (many)
        for (var i = 1; i <= 12; i++)
          ElectionCourse(
            '线性代数 $i',
            '08101240',
            '通识必修',
            const [_new],
            department: '数学学院',
            credits: 2.5,
            compulsory: true,
          ),
    ];
    return ElectionCatalog(
      semesterId: 3,
      courses: courses,
      planGroups: [
        ElectionPlanGroup('one', '通识通修', [
          ElectionPlanGroup('two', '通识必修课', [
            ElectionPlanGroup('three', '数学与自然科学', const [], courses),
          ], const []),
        ], const []),
      ],
      enrollment: _enrollment,
    );
  }

  ElectionEnrollment get _enrollment => ElectionEnrollment(
    List.of(_enrolled),
    usesWish ? const ElectionWallet(400, 5) : null,
    limits: const ['外语课 0 / 1 门'],
  );

  @override
  Future<ElectionEnrollment> enrollment(ElectionTurn turn) async {
    reads++;
    return _enrollment;
  }

  @override
  Future<List<ElectionLesson>> lessonDetails(
    ElectionTurn turn,
    int semesterId,
    List<ElectionLesson> lessons,
  ) async => lessons;

  @override
  Future<void> change(
    ElectionTurn turn,
    ElectionAction action,
    ElectionLesson lesson, {
    int? wish,
    int? scheduleGroupId,
  }) async {
    changes.add((action, lesson.id, wish));
    if (changeError case final error?) throw error;
    if (action == ElectionAction.select) _enrolled.add(lesson);
    if (action == ElectionAction.drop) {
      _enrolled.removeWhere((saved) => saved.id == lesson.id);
    }
  }
}

Future<void> _open(WidgetTester tester, _FakeGateway api) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SemesterElectionScreen(gateway: api)),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.text('选课批次'), findsOneWidget);
  expect(find.text('查看选课批次'), findsNothing);
  await tester.tap(find.text(api.preview ? '进入预览' : '开始选课'));
  await tester.pumpAndSettle();
}

Future<void> _chooseLesson(WidgetTester tester) async {
  await tester.tap(find.text('大学物理'));
  await tester.pumpAndSettle();
}

Future<void> _selected(WidgetTester tester) async {
  await tester.tap(find.text('已选课程 · 1'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('公告在按钮下方，倒计时随时段切换且不轮询接口', (tester) async {
    final api = _FakeGateway();
    final start = api.now.add(const Duration(minutes: 1));
    final end = start.add(const Duration(days: 1, hours: 17, minutes: 57));
    final data = _TimedBatches(
      ElectionTurn(
        studentId: 10,
        id: 20,
        name: '意愿值选课',
        bulletin: '初选采用意愿值选课。\n请预留好意愿值。',
        preview: ElectionWindow(api.now, end),
        selection: ElectionWindow(start, end),
        drop: ElectionWindow(start, end.add(const Duration(minutes: 1))),
      ),
      api.now,
    );
    api.batchData = data;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SemesterElectionScreen(gateway: api)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('距选课开始'), findsOneWidget);
    expect(find.text('初选采用意愿值选课。'), findsOneWidget);
    expect(find.text('请预留好意愿值。'), findsOneWidget);
    final card = find.ancestor(
      of: find.text('进入预览'),
      matching: find.byType(Card),
    );
    expect(
      find.descendant(of: card, matching: find.text('选课公告')),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(find.text('选课公告')).dy,
      greaterThan(tester.getBottomLeft(find.text('进入预览')).dy),
    );

    Future<void> advance(DateTime time) async {
      data.now = time;
      await tester.pump(const Duration(seconds: 61));
    }

    await advance(start);
    expect(find.text('距选课结束'), findsOneWidget);
    expect(find.text('开始选课'), findsOneWidget);
    for (final number in ['01', '17', '57']) {
      expect(find.text(number), findsOneWidget);
    }
    await advance(start.add(const Duration(minutes: 1)));
    expect(find.text('56'), findsOneWidget);
    await advance(end);
    expect(find.text('距退课结束'), findsOneWidget);
    expect(find.text('进入退课'), findsOneWidget);
    await advance(data.turns.single.drop.end!);
    expect(find.text('已结束'), findsOneWidget);
    expect(find.text('进入退课'), findsNothing);
    expect(find.text('距退课结束'), findsNothing);
    expect(api.batchReads, 1);
  });

  testWidgets('预览可看教学班和已选课程，不开放写操作', (tester) async {
    final api = _FakeGateway(preview: true);
    await _open(tester, api);
    expect(find.text('仅可预览'), findsOneWidget);
    await _chooseLesson(tester);
    expect(find.text('1~16周 星期一 1~2节'), findsOneWidget);
    expect(find.text('将军路 D1308'), findsOneWidget);
    expect(find.text('已选 — / 32 人'), findsOneWidget);
    expect(find.text('超限'), findsNothing);
    expect(find.text('1000001、1000002、1000003'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('lesson-sheet-scroll'))).height,
      lessThan(430),
    );
    expect(find.text('预览期间不开放选课'), findsOneWidget);
    expect(find.text('选课'), findsNothing);
    await tester.tap(find.byTooltip('关闭教学班'));
    await tester.pumpAndSettle();
    await _selected(tester);
    expect(find.text('已选 12 / 30 人'), findsOneWidget);
    expect(find.text('超限'), findsNothing);
    expect(find.text('意愿值 5'), findsOneWidget);
    for (final label in ['退课', '修改意愿值']) {
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, label))
            .onPressed,
        isNull,
      );
    }
    expect(api.changes, isEmpty);
  });

  testWidgets('人数在教师前，超员时人数标红并紧跟超限标签', (tester) async {
    final api = _FakeGateway();
    api._enrolled[0] = _overLimit;
    await _open(tester, api);
    await _selected(tester);

    final count = find.text('已选 89 / 70 人');
    final tag = find.text('超限');
    final error = Theme.of(tester.element(count)).colorScheme.error;
    expect(find.text('意愿值 0'), findsOneWidget);
    expect(
      tester.getTopLeft(count).dy,
      lessThan(tester.getTopLeft(find.text('教师')).dy),
    );
    expect(
      tester.getTopLeft(tag).dx,
      greaterThan(tester.getTopRight(count).dx),
    );
    expect(tester.getCenter(tag).dy, closeTo(tester.getCenter(count).dy, 1));
    expect(tester.widget<Text>(count).style?.color, error);
    expect(tester.widget<Text>(tag).style?.color, error);
  });

  testWidgets('刚好满员不标红也不显示超限', (tester) async {
    final api = _FakeGateway();
    api._enrolled[0] = const ElectionLesson(
      id: 104,
      courseId: 14,
      courseName: '线性代数',
      count: 70,
      capacity: 70,
    );
    await _open(tester, api);
    await _selected(tester);

    final count = find.text('已选 70 / 70 人');
    final error = Theme.of(tester.element(count)).colorScheme.error;
    expect(tester.widget<Text>(count).style?.color, isNot(error));
    expect(find.text('超限'), findsNothing);
  });

  testWidgets('预选必须确认和填写意愿值，提交后刷新结果', (tester) async {
    final api = _FakeGateway();
    await _open(tester, api);
    await _chooseLesson(tester);
    await tester.tap(find.text('选课'));
    await tester.pumpAndSettle();
    expect(find.text('确认选课'), findsOneWidget);
    expect(api.changes, isEmpty);
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(find.text('请输入非负整数'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '12');
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(api.changes, [(ElectionAction.select, 102, 12)]);
    expect(api.reads, 1);
    expect(find.text('选课完成，待筛选'), findsOneWidget);
    expect(find.text('已选'), findsOneWidget);
  });

  testWidgets('同课程不同教学班也显示已选，确认退课后移除标识', (tester) async {
    const otherSection = ElectionLesson(
      id: 103,
      courseId: 12,
      courseName: '大学物理',
      code: 'P02',
      capacity: 89,
      count: 56,
    );
    final api = _FakeGateway();
    api._enrolled
      ..clear()
      ..add(otherSection);
    await _open(tester, api);
    final badge = find.text('已选');
    expect(badge, findsOneWidget);
    expect(
      tester.getTopLeft(badge).dx,
      greaterThan(tester.getTopRight(find.text('大学物理')).dx),
    );
    await _selected(tester);
    expect(find.text('已选 56 / 89 人'), findsOneWidget);
    await tester.tap(find.text('退课'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(api.changes, [(ElectionAction.drop, 103, null)]);
    await tester.tap(find.text('可选课程'));
    await tester.pumpAndSettle();
    expect(badge, findsNothing);
  });

  testWidgets('退课取消不提交，修改意愿值需单独确认', (tester) async {
    final api = _FakeGateway();
    await _open(tester, api);
    await _selected(tester);
    await tester.tap(find.text('退课'));
    await tester.pumpAndSettle();
    expect(find.text('确认退课'), findsOneWidget);
    expect(find.textContaining('不退还'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(api.changes, isEmpty);

    await tester.tap(find.text('修改意愿值'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '8');
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(api.changes, [(ElectionAction.updateWish, 101, 8)]);
    expect(api.reads, 1);
  });

  testWidgets('非意愿值选课不显示输入框，未知结果要求核对', (tester) async {
    final api = _FakeGateway(usesWish: false)
      ..changeError = const ElectionOutcomeUnknown();
    await _open(tester, api);
    await _chooseLesson(tester);
    await tester.tap(find.text('选课'));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNothing);
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(api.changes, [(ElectionAction.select, 102, null)]);
    expect(find.textContaining('请刷新并核对'), findsOneWidget);
    expect(api.reads, 1);
  });

  testWidgets('保留其他三个页签，浏览器跳转入口已移除', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ElectionsPage(active: false))),
    );
    expect(find.byType(SemesterElectionScreen), findsOneWidget);
    expect(find.text('打开新教务系统'), findsNothing);
    for (final title in ['学期选课', '补选/重修', '未中选', '大物实验']) {
      expect(find.widgetWithText(Tab, title), findsOneWidget);
    }
  });

  testWidgets('只在首次进入可见页签时加载，切回不重复请求', (tester) async {
    final api = _FakeGateway();
    Future<void> show(bool active) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SemesterElectionScreen(active: active, gateway: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(false);
    expect(api.batchReads, 0);
    await show(true);
    expect(find.text('选课批次'), findsOneWidget);
    expect(find.text('选课公告'), findsNothing);
    expect(api.batchReads, 1);
    await show(false);
    await show(true);
    expect(api.batchReads, 1);
  });

  testWidgets('保留三级目录，支持按层展开和搜索穿透折叠', (tester) async {
    final api = _FakeGateway();
    await _open(tester, api);
    expect(find.text('第1级'), findsOneWidget);
    expect(find.text('第2级'), findsOneWidget);
    expect(find.text('第3级'), findsOneWidget);
    expect(find.text('大学物理'), findsOneWidget);
    expect(find.text('College Physics'), findsNothing);
    await tester.tap(find.text('展开层级'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('展开一级'));
    await tester.pumpAndSettle();
    expect(find.text('通识必修课'), findsOneWidget);
    expect(find.text('数学与自然科学'), findsNothing);
    await tester.enterText(find.byType(TextField), 'College');
    await tester.pumpAndSettle();
    expect(find.text('数学与自然科学'), findsOneWidget);
    expect(find.text('大学物理'), findsOneWidget);
    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pumpAndSettle();
    expect(find.text('数学与自然科学'), findsNothing);
  });

  testWidgets('目录收起和展开时课程都有高度过渡', (tester) async {
    await _open(tester, _FakeGateway());
    final course = find.text('大学物理');
    final transition = find
        .ancestor(of: course, matching: find.byType(SizeTransition))
        .first;
    await tester.tap(find.text('数学与自然科学'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester.widget<SizeTransition>(transition).sizeFactor.value,
      inExclusiveRange(0, 1),
    );
    await tester.pumpAndSettle();
    expect(course, findsNothing);
    await tester.tap(find.text('数学与自然科学'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester.widget<SizeTransition>(transition).sizeFactor.value,
      inExclusiveRange(0, 1),
    );
    await tester.pumpAndSettle();
    expect(course, findsOneWidget);
  });

  testWidgets('课程选择视口延伸到两端，吸顶、末项和教学班操作避开系统栏', (tester) async {
    tester.view.physicalSize = const Size(390, 820);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 40, bottom: 34);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    await _open(tester, _FakeGateway(many: true));
    final scroll = find.byKey(const ValueKey('election-full-page-scroll'));
    final bar = find.byType(AppBar);
    expect(tester.getRect(scroll), const Rect.fromLTWH(0, 0, 390, 820));
    expect(tester.getBottomLeft(bar).dy, 40 + kToolbarHeight);
    final title = find.byKey(const ValueKey('election-batch-full-title'));
    expect(
      tester.getTopLeft(title).dy,
      greaterThan(tester.getBottomLeft(bar).dy),
    );
    await tester.drag(scroll, const Offset(0, -3000));
    await tester.pumpAndSettle();
    final toolbar = find.byKey(const ValueKey('election-pinned-toolbar'));
    expect(tester.getTopLeft(toolbar).dy, tester.getBottomLeft(bar).dy);
    final last = find.text('线性代数 12');
    final position = Scrollable.of(
      tester.element(last),
      axis: Axis.vertical,
    ).position;
    // 懒加载列表的最大范围会在末项完成布局后更新。
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(position.extentAfter, 0);
    final tile = find.ancestor(of: last, matching: find.byType(InkWell)).first;
    expect(tester.getBottomLeft(tile).dy, lessThan(820 - 34));
    await tester.tap(last);
    await tester.pumpAndSettle();
    final sheet = find.byKey(const ValueKey('lesson-sheet-scroll'));
    expect(tester.getBottomLeft(sheet).dy, 820);
    expect(tester.getBottomLeft(find.text('选课')).dy, lessThan(820 - 34));
  });

  testWidgets('窄屏大字可从正文标题开始滚动，导航栏不截断批次名', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = _FakeGateway(many: true);
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => MediaQuery(
          data: MediaQueryData.fromView(
            tester.view,
          ).copyWith(textScaler: const TextScaler.linear(1.35)),
          child: child!,
        ),
        home: Scaffold(body: SemesterElectionScreen(gateway: api)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始选课'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '课程选择'), findsOneWidget);
    final title = find.byKey(const ValueKey('election-batch-full-title'));
    expect(tester.widget<Text>(title).maxLines, isNull);
    expect(tester.widget<Text>(title).data, '2026-2027-2 意愿值选课 · 第一轮完整批次标题');
    final scrollable = find
        .descendant(
          of: find.byKey(const ValueKey('election-full-page-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.dragFrom(tester.getCenter(title), const Offset(0, -310));
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(scrollable).position.pixels,
      greaterThan(200),
    );
    expect(title.hitTestable(), findsNothing);
    final toolbar = find.byKey(const ValueKey('election-pinned-toolbar'));
    final pinned = tester.getTopLeft(toolbar).dy;
    final before = tester.state<ScrollableState>(scrollable).position.pixels;
    expect(pinned, closeTo(tester.getBottomLeft(find.byType(AppBar)).dy, 1));
    expect(find.text('培养方案目录').hitTestable(), findsOneWidget);
    expect(
      tester.getCenter(find.byKey(const ValueKey('election-wallet-value'))).dx,
      greaterThan(tester.getCenter(find.text('已选课程 · 1')).dx),
    );
    await tester.dragFrom(
      Offset(140, tester.getBottomLeft(toolbar).dy + 90),
      const Offset(0, -145),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(toolbar).dy, closeTo(pinned, 1));
    expect(
      tester.state<ScrollableState>(scrollable).position.pixels,
      greaterThan(before),
    );
    expect(tester.takeException(), isNull);
  });

  const previewDir = String.fromEnvironment('ELECTION_PREVIEW_DIR');
  if (previewDir.isNotEmpty) {
    testWidgets('渲染 Android 尺寸选课预览', (tester) async {
      tester.view.physicalSize = const Size(390, 820);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 38, bottom: 24);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(() async {
        final loader = FontLoader('HarmonyOS Sans SC')
          ..addFont(
            rootBundle.load('assets/fonts/HarmonyOS_SansSC_Regular.ttf'),
          )
          ..addFont(rootBundle.load('assets/fonts/HarmonyOS_SansSC_Bold.ttf'));
        final icons = FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
        await Future.wait([loader.load(), icons.load()]);
      });
      final key = GlobalKey();
      final api = _FakeGateway(preview: true, many: true);
      api._enrolled[0] = _overLimit;
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF495988),
              ),
              appBarTheme: pageBarTheme(ThemeData().colorScheme),
              fontFamily: 'HarmonyOS Sans SC',
            ),
            home: Scaffold(
              appBar: AppBar(title: const Text('学期选课')),
              body: SemesterElectionScreen(gateway: api),
            ),
          ),
        ),
      );

      Future<void> save(String name) async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final dir = await Directory(previewDir).create(recursive: true);
          final image = await boundary.toImage(pixelRatio: 1);
          try {
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            await File(
              '${dir.path}/$name.png',
            ).writeAsBytes(png!.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        });
      }

      await tester.pumpAndSettle();
      await save('batches');
      await tester.tap(find.text('进入预览'));
      await tester.pumpAndSettle();
      await save('catalog');
      await tester.tap(find.text('大学物理'));
      await tester.pumpAndSettle();
      await save('lessons');
      await tester.tap(find.byTooltip('关闭教学班'));
      await tester.pumpAndSettle();
      await tester.dragFrom(
        tester.getCenter(
          find.byKey(const ValueKey('election-batch-full-title')),
        ),
        const Offset(0, -255),
      );
      await tester.pumpAndSettle();
      await save('catalog-pinned');
      await _selected(tester);
      await save('enrolled-over-limit');
    });
  }
}
