import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nuaa_eams/core/semester_election.dart';
import 'package:nuaa_eams/core/semester_election_client.dart';

const _api = '/course-selection-api/api/v1/student/course-select';
const _gate = '/portal-service/token/go/course-selection';
const _index = '/simplest-lessons//static/lessons/41';
const _testToken = 'test-portal-token';
const _course = ElectionLesson(id: 5, courseId: 11, courseName: '课程');

ElectionTurn _turn({bool preview = false, bool wish = false}) {
  const from = '2026-12-10 10:00:00';
  const to = '2026-12-14 16:00:00';
  return ElectionTurn(
    studentId: 12,
    id: 41,
    name: '批次',
    preview: ElectionWindow(electionDate(from), electionDate(to)),
    selection: ElectionWindow(
      electionDate(preview ? '2026-12-10 16:00:00' : from),
      electionDate(to),
    ),
    drop: ElectionWindow(electionDate(from), electionDate(to)),
    preselection: wish,
    usesWish: wish,
  );
}

class _Fixture {
  _Fixture(this.handler, {this.useCas = false}) {
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) {
            requests.add(r);
            final path = r.uri.path;
            final headers = Headers();
            var status = 200;
            Object? body;
            void redirect(String location) {
              headers.set('location', location);
              status = 302;
            }

            if (path == _gate) {
              final first =
                  requests.where((n) => n.uri.path == _gate).length == 1;
              redirect(
                useCas && first
                    ? '/login'
                    : '/course-selection/?token=$_testToken',
              );
            } else if (path == '/authserver/login') {
              expect(
                r.uri.queryParameters['service'],
                'https://jwsys.nuaa.edu.cn/sso/login',
              );
              expect(r.headers['Authorization'], isNull);
              redirect('https://jwsys.nuaa.edu.cn/sso/login?ticket=fixture');
            } else if (path == '/sso/login') {
              expect(r.headers['Authorization'], isNull);
              redirect('/home');
            } else if (path.startsWith(_api)) {
              expect(r.headers['Authorization'], _testToken);
              body = {'result': 0, 'message': null, 'data': handler(r)};
            } else {
              expect(r.headers['Authorization'], isNull);
              body = handler(r);
            }
            h.resolve(
              Response(
                requestOptions: r,
                statusCode: status,
                headers: headers,
                data: body,
              ),
            );
          },
        ),
      );
    client = SemesterElectionClient(
      dio,
      pollAttempts: 2,
      pollDelay: Duration.zero,
    );
  }

  final bool useCas;
  final Object? Function(RequestOptions) handler;
  final requests = <RequestOptions>[];
  late final SemesterElectionClient client;

  List<String> get paths => requests.map((r) => r.uri.path).toList();
  List<RequestOptions> get posts =>
      requests.where((r) => r.method == 'POST').toList();
}

void main() {
  test('按中国时区解析批次，预览、选课和退课时段独立', () {
    final turn = _turn(preview: true, wish: true);
    final open = DateTime.utc(2026, 12, 10, 2);
    expect(turn.preview.start, open);
    expect(turn.canEnter(open), isTrue);
    expect(turn.allows(ElectionAction.select, open), isFalse);
    expect(turn.allows(ElectionAction.drop, open), isTrue);
    expect(turn.allows(ElectionAction.updateWish, open), isFalse);
    expect(turn.allows(ElectionAction.select, turn.selection.start!), isTrue);
    expect(turn.allows(ElectionAction.select, turn.selection.end!), isFalse);
    expect(ElectionWindow.fromJson({}).contains(open), isFalse);
  });

  test('通过 CAS 获取选课令牌，动态使用学生和批次 ID', () async {
    final f = _Fixture(
      (r) => switch (r.uri.path) {
        '$_api/students' => [12],
        '$_api/open-turns/12' => [
          {
            'id': 41,
            'name': '第一轮',
            'bulletin': ' 第一段\r\n第二段。\r\n',
            'allowEnter': true,
            'turnMode': {'enablePreSelect': true, 'enableVirtualWallet': true},
          },
        ],
        '$_api/getCurrentDateTime' => '2026-12-10 11:00:00',
        _ => throw StateError('Unexpected request: ${r.uri.path}'),
      },
      useCas: true,
    );
    final batches = await f.client.batches();
    expect(batches.serverNow, DateTime.utc(2026, 12, 10, 3));
    expect(batches.turns.single.studentId, 12);
    expect(batches.turns.single.id, 41);
    expect(batches.turns.single.bulletin, '第一段\n第二段。');
    expect(batches.turns.single.usesWish, isTrue);
    expect(f.paths.take(4), [_gate, '/authserver/login', '/sso/login', _gate]);
    expect(f.posts, isEmpty);
  });

  test('同课程不可选教学班不计入目录，详情尊重发布日期和真实人数', () async {
    final f = _Fixture(
      (r) => switch (r.uri.path) {
        '$_api/12/turn/41/select' => {
          'semester': {'id': 80},
          'csUrl':
              'https://jwsys.nuaa.edu.cn/student/for-std/lesson-search/course-syllabus/',
        },
        '$_api/bind-major-plan/41/12' => {
          'courseModules': [
            {
              'typeNameZh': '通识',
              'children': [
                {
                  'typeNameZh': '必修',
                  'planCourses': [
                    {'id': 11},
                  ],
                },
              ],
            },
          ],
        },
        '$_api/selectable-course-ids/12/41' => [11],
        '$_api/selected-lessons/41/12' => <Object>[],
        '$_api/status/41/12' => {
          'semesterAmountActual': 0,
          'semesterAmountUpperLimit': 10,
        },
        '$_api/virtual-cost/41/12' => {
          'virtualCostSpent': 10,
          'virtualCostTotal': 400,
        },
        '$_index/version.json' => {
          'itemList': ['v1'],
        },
        '$_index/v1.json' => {
          'data': jsonEncode([
            {'id': 5, 'courseId': 11, 'courseName': '课程', 'lessonCode': '01'},
            {'id': 7, 'courseId': 11, 'courseName': '课程', 'lessonCode': '02'},
            {'id': 6, 'courseId': 99, 'courseName': '不在可选目录'},
          ]),
        },
        '$_api/query-lesson/12/41' => {
          'lessons': [
            {
              'id': 5,
              'course': {'id': 11, 'nameZh': '课程', 'credits': 3},
              'nameZh': '1000001;1000002;1000003',
              'code': '01',
              'limitCount': 50,
              'dateTimePlace': {'textZh': '周一 1-2 节'},
              'schedulePublished': false,
              'campus': {'nameZh': '将军路'},
              'compulsorys': ['COMPULSORY'],
              'courseType': {'nameZh': '通识必修课'},
              'examMode': {'nameZh': '考试'},
              'totalPeriod': 42,
              'canApplyPassFail': false,
              'gradeCalcRuleName': '百分制',
              'selectionRemark': {'textZh': '选课说明'},
              'hasCs': true,
              'scheduleGroups': [
                {'id': 120, 'no': 'A'},
              ],
            },
            {'id': 7, 'canSelect': false},
          ],
        },
        '$_api/std-count' => {'5': '0-0-0-0-null-null'},
        _ => throw StateError('Unexpected request: ${r.uri.path}'),
      },
    );
    final turn = _turn(wish: true);
    final batch = await f.client.catalog(turn);
    final course = batch.courses.single;
    expect(course.category, '通识 · 必修');
    expect(batch.planGroups.single.name, '通识');
    final module = batch.planGroups.single.children.single;
    expect(module.name, '必修');
    expect(module.courses.single.lessons.single.id, 5);
    expect(course.lessons.single.id, 5);
    expect(batch.enrollment.wallet!.remaining, 390);
    expect(batch.enrollment.limits, ['学期门数 0 / 10']);
    final lesson = (await f.client.lessonDetails(
      turn,
      batch.semesterId,
      course.lessons,
    )).single;
    expect(lesson.capacity, 50);
    expect(lesson.count, 0);
    expect(lesson.schedule, isEmpty);
    expect(lesson.schedulePublished, isFalse);
    expect(lesson.totalPeriod, 42);
    expect(lesson.credits, 3);
    expect(lesson.examMode, '考试');
    expect(lesson.grading, '百分制');
    expect(lesson.passFail, isFalse);
    expect(lesson.campus, '将军路');
    expect(lesson.classGroups, ['1000001', '1000002', '1000003']);
    expect(lesson.lessonName, isEmpty);
    expect(lesson.remark, '选课说明');
    expect(
      batch.materialUri(lesson).toString(),
      'https://jwsys.nuaa.edu.cn/student/for-std/lesson-search/course-syllabus/11?jumpToPreview=true',
    );
    expect(lesson.groups.single.id, 120);
    expect(f.posts.first.data['ids'], [5, 7]);
    expect(f.posts.first.data['canSelect'], isTrue);
    expect(f.posts[1].data, {
      'studentId': 12,
      'turnId': 41,
      'semesterId': 80,
      'ids': [5],
      'canSelect': true,
      'pageNo': 1,
      'pageSize': 100,
    });
    expect(f.posts.last.data, {
      'lessonIds': [5],
    });
  });

  test('已选课程查询实时人数，保留真实的零和缺失值', () async {
    final f = _Fixture(
      (r) => switch (r.uri.path) {
        '$_api/selected-lessons/41/12' => [
          {
            'id': 70,
            'virtualCost': 5,
            'lesson': {'id': 5, 'courseId': 11, 'limitCount': 89},
          },
          {'lessonId': 6, 'limitCount': 30},
          {'lessonId': 7, 'limitCount': 32},
          {'lessonId': 8, 'limitCount': 22, 'selectedCount': 4},
        ],
        '$_api/status/41/12' => {},
        '$_api/std-count' => {'5': '56-0-0', '6': '0-0-0', '7': 'null-0-0'},
        _ => throw StateError('Unexpected request: ${r.uri.path}'),
      },
    );
    final enrollment = await f.client.enrollment(_turn());
    expect(f.posts.single.data, {
      'lessonIds': [5, 6, 7, 8],
    });
    expect(enrollment.lessons.map((lesson) => lesson.count), [56, 0, null, 4]);
    expect(enrollment.lessons.first.capacity, 89);
    expect(enrollment.lessons.first.wish, 5);
  });

  test('普通教学班名不标成行政班，课程性质不作为班名兜底', () {
    final named = ElectionLesson.fromJson({
      'id': 5,
      'nameZh': '周末研讨班',
      'compulsorys': ['COMPULSORY'],
    });
    final unnamed = ElectionLesson.fromJson({
      'id': 6,
      'nameZh': null,
      'compulsorys': ['COMPULSORY'],
    });
    expect(named.classGroups, isEmpty);
    expect(named.lessonName, '周末研讨班');
    expect(unnamed.classGroups, isEmpty);
    expect(unnamed.lessonName, isEmpty);
  });

  test('实测空预校验结果可继续选退课，意愿值使用独立接口', () async {
    final f = _Fixture(
      (r) => switch (r.uri.path) {
        '$_api/getCurrentDateTime' => '2026-12-10 12:00:00',
        '$_api/add-predicate' || '$_api/drop-predicate' => 'check-1',
        '$_api/predicate-response/12/check-1' => {
          'success': true,
          'result': <String, dynamic>{},
        },
        '$_api/add-request' || '$_api/drop-request' => 'change-1',
        '$_api/add-drop-response/12/change-1' => {'success': true},
        '$_api/update-virtualcost' => 'wish-1',
        '$_api/update-virtualcost/12/wish-1' => {'success': true},
        _ => throw StateError(r.uri.path),
      },
    );
    final turn = _turn(wish: true);
    await f.client.change(
      turn,
      ElectionAction.select,
      _course,
      wish: 9,
      scheduleGroupId: 120,
    );
    await f.client.change(turn, ElectionAction.drop, _course);
    await f.client.change(turn, ElectionAction.updateWish, _course, wish: 3);
    expect(f.posts.map((r) => r.uri.path), [
      '$_api/add-predicate',
      '$_api/add-request',
      '$_api/drop-predicate',
      '$_api/drop-request',
      '$_api/update-virtualcost',
    ]);
    expect(f.posts[1].data, {
      'studentAssoc': 12,
      'courseSelectTurnAssoc': 41,
      'requestMiddleDtos': [
        {'lessonAssoc': 5, 'virtualCost': 9, 'scheduleGroupAssoc': 120},
      ],
    });
    expect(f.posts[2].data['lessonAssocSet'], [5]);
    expect(f.posts[3].data['lessonAssocs'], [5]);
    expect(f.posts.last.data['virtualCost'], 3);
  });

  test('时段或预校验失败时没有提交请求', () async {
    final f = _Fixture(
      (r) => switch (r.uri.path) {
        '$_api/getCurrentDateTime' => '2026-12-10 12:00:00',
        '$_api/add-predicate' => 'p',
        '$_api/predicate-response/12/p' => {
          'success': true,
          'result': {
            '5': {'textZh': '课程冲突'},
          },
        },
        _ => throw StateError(r.uri.path),
      },
    );
    await expectLater(
      f.client.change(_turn(preview: true), ElectionAction.select, _course),
      throwsA(isA<ElectionFailure>()),
    );
    expect(f.posts, isEmpty);
    await expectLater(
      f.client.change(_turn(), ElectionAction.select, _course),
      throwsA(
        isA<ElectionFailure>().having((e) => e.message, 'message', '课程冲突'),
      ),
    );
    expect(f.posts.map((r) => r.uri.path), ['$_api/add-predicate']);
  });

  test('异步结果超时不重复提交，也不判定为成功', () async {
    final f = _Fixture(
      (r) => switch (r.uri.path) {
        '$_api/getCurrentDateTime' => '2026-12-10 12:00:00',
        '$_api/add-predicate' => 100,
        '$_api/predicate-response/12/100' => {
          'success': true,
          'result': {'5': null},
        },
        '$_api/add-request' => 101,
        '$_api/add-drop-response/12/101' => null,
        _ => throw StateError(r.uri.path),
      },
    );
    await expectLater(
      f.client.change(_turn(), ElectionAction.select, _course),
      throwsA(isA<ElectionOutcomeUnknown>()),
    );
    expect(f.paths.where((p) => p == '$_api/add-request'), hasLength(1));
    expect(
      f.paths.where((p) => p == '$_api/add-drop-response/12/101'),
      hasLength(2),
    );
    expect(f.posts.last.data['requestMiddleDtos'].single['virtualCost'], 0);
  });
}
