import 'dart:convert';

import 'package:dio/dio.dart';

import 'eams_client.dart' show SessionExpired;
import 'semester_election.dart';

class _ElectionRejected extends ElectionFailure {
  const _ElectionRejected(super.message);
}

class SemesterElectionClient implements SemesterElectionGateway {
  SemesterElectionClient(
    this._dio, {
    this.pollDelay = const Duration(seconds: 2),
    this.pollAttempts = 8,
  });

  final Dio _dio;
  final Duration pollDelay;
  final int pollAttempts;
  String? _token;
  Future<String>? _login;

  static const _host = 'jwsys.nuaa.edu.cn';
  static const _casHost = 'authserver.nuaa.edu.cn';
  static const _root = '/course-selection-api/api/v1/student/course-select';
  static const _gateway = '/portal-service/token/go/course-selection';

  Uri _uri(String path, [Map<String, String>? params]) =>
      Uri.https(_host, path, params);

  Future<String> _ensureToken() async {
    if (_token case final String token) return token;
    final task = _login ??= _bootstrap();
    try {
      return _token = await task;
    } finally {
      if (identical(_login, task)) _login = null;
    }
  }

  Future<String> _bootstrap() async {
    // A live new-portal session can issue the module token directly. Otherwise,
    // authenticate for this CAS service using the app's existing cookie jar.
    final current = await _request(_uri(_gateway));
    final direct = _gatewayToken(current);
    if (direct != null) return direct;
    if (current.statusCode case final int status when status >= 500) {
      throw const ElectionFailure('新教务登录服务暂时不可用。');
    }
    var target = Uri.https(_casHost, '/authserver/login', {
      'service': _uri('/sso/login').toString(),
    });
    for (var hop = 0; hop < 10; hop++) {
      final response = await _request(target);
      final next = _redirect(response, target);
      if (next == null) {
        if (target.host == _casHost || target.path == '/login') {
          throw SessionExpired();
        }
        throw const ElectionFailure('新教务登录未返回选课入口。');
      }
      if (next.host == _host &&
          (next.path == '/home' || next.path == '/home/')) {
        final gate = await _request(_uri(_gateway));
        final value = _gatewayToken(gate);
        if (value != null) return value;
        if (gate.statusCode case final int status when status >= 500) {
          throw const ElectionFailure('新教务登录服务暂时不可用。');
        }
        throw SessionExpired();
      }
      target = next;
    }
    throw const ElectionFailure('新教务登录跳转未完成。');
  }

  Uri? _redirect(Response<dynamic> response, Uri from) {
    final status = response.statusCode ?? 0;
    final location = response.headers.value('location');
    if (status < 300 || status >= 400 || location == null) return null;
    final to = from.resolve(location);
    if (to.scheme != 'https' ||
        to.userInfo.isNotEmpty ||
        to.port != 443 ||
        (to.host != _host && to.host != _casHost)) {
      throw const ElectionFailure('新教务登录返回了非预期的跳转地址。');
    }
    return to;
  }

  String? _gatewayToken(Response<dynamic> response) {
    final to = _redirect(response, _uri(_gateway));
    if (to?.host != _host || to?.path != '/course-selection/') return null;
    final token = to?.queryParameters['token'];
    return token != null && token.isNotEmpty ? token : null;
  }

  Future<Response<dynamic>> _request(
    Uri uri, {
    String? token,
    Object? body,
  }) async {
    try {
      return await _dio.requestUri<dynamic>(
        uri,
        data: body,
        options: Options(
          method: body == null ? 'GET' : 'POST',
          followRedirects: false,
          validateStatus: (_) => true,
          contentType: body == null ? null : Headers.jsonContentType,
          headers: {
            'Accept': 'application/json, text/html',
            'Authorization': ?token,
          },
        ),
      );
    } on DioException {
      // DioException embeds request URLs and may contain a CAS ticket.
      throw const ElectionFailure('连接新教务系统失败，请检查网络后重试。');
    }
  }

  static Object? _json(Object? body) {
    if (body is! String) return body;
    try {
      return jsonDecode(body);
    } on FormatException {
      throw const ElectionFailure('新教务系统返回了无法识别的数据。');
    }
  }

  Future<Object?> _api(String path, {ElectionJson? body, String? token}) async {
    final credential = token ?? await _ensureToken();
    final response = await _request(
      _uri('$_root$path'),
      token: credential,
      body: body,
    );
    final status = response.statusCode ?? 0;
    if (status == 401 || (status >= 300 && status < 400)) {
      _token = null;
      throw SessionExpired();
    }
    if (status != 200) {
      throw ElectionFailure('新教务请求失败（HTTP $status）。');
    }
    final result = electionMap(_json(response.data));
    if (result['result'] != 0) {
      final reason = electionText(result['message']);
      throw _ElectionRejected(reason.isEmpty ? '新教务未接受此请求。' : reason);
    }
    return result['data'];
  }

  @override
  Future<ElectionBatches> batches() async {
    final ids = electionList(await _api('/students')).map(electionId);
    final turns = <ElectionTurn>[];
    for (final id in ids) {
      final data = electionList(await _api('/open-turns/$id'));
      turns.addAll(
        data.map((turn) => ElectionTurn.fromJson(id, electionMap(turn))),
      );
    }
    return ElectionBatches(turns, await _serverNow());
  }

  Future<DateTime> _serverNow() async {
    final decoded = electionDate(await _api('/getCurrentDateTime'));
    if (decoded == null) throw const ElectionFailure('无法确认教务服务器时间。');
    return decoded;
  }

  @override
  Future<ElectionCatalog> catalog(ElectionTurn turn) async {
    final id = turn.id;
    final student = turn.studentId;
    final config = electionMap(await _api('/$student/turn/$id/select'));
    final semesterId = electionId(electionMap(config['semester'])['id']);
    final responses = await Future.wait<Object?>([
      _api('/bind-major-plan/$id/$student'),
      _api('/selectable-course-ids/$student/$id'),
      _lessonIndex(id),
      enrollment(turn),
    ]);
    final allowed = electionList(responses[1]).map(electionId).toSet();
    final candidates = <int>[
      for (final value in electionList(responses[2]))
        if (allowed.contains(electionInt(electionMap(value)['courseId'])))
          electionId(electionMap(value)['id']),
    ];
    final selectable = await _selectableRows(turn, semesterId, candidates);
    final grouped = <int, List<ElectionLesson>>{};
    for (final row in selectable.values) {
      final lesson = ElectionLesson.fromJson(row);
      if (allowed.contains(lesson.courseId)) {
        (grouped[lesson.courseId] ??= []).add(lesson);
      }
    }
    final primaryPlan = <int, ElectionCourse>{};
    List<ElectionPlanGroup> visit(
      Object? entries,
      String parentId,
      String parent,
    ) {
      final result = <ElectionPlanGroup>[];
      for (final (index, value) in electionList(entries).indexed) {
        final node = electionMap(value);
        final id = '$parentId/${electionInt(node['id']) ?? 'module'}:$index';
        final type = electionText(node['typeNameZh'] ?? node['typeNameEn']);
        final name = type.isEmpty ? '培养方案模块' : type;
        final path = parent.isEmpty ? name : '$parent · $name';
        final courses = <ElectionCourse>[];
        for (final row in electionList(node['planCourses'])) {
          final plan = electionMap(row);
          final courseId = electionInt(plan['id']);
          final lessons = grouped[courseId];
          if (courseId == null || lessons == null) continue;
          final credits = plan['credits'];
          final compulsory = plan['compulsory'];
          final course = ElectionCourse(
            lessons.first.courseName,
            lessons.first.courseCode,
            path,
            lessons,
            credits: credits is num
                ? credits
                : num.tryParse(electionText(credits)),
            compulsory: compulsory is bool ? compulsory : null,
            department: electionText(plan['department']),
          );
          courses.add(course);
          primaryPlan.putIfAbsent(courseId, () => course);
        }
        final children = visit(node['children'], id, path);
        if (courses.isNotEmpty || children.isNotEmpty) {
          result.add(ElectionPlanGroup(id, name, children, courses));
        }
      }
      return result;
    }

    final planGroups = visit(
      electionMap(responses[0])['courseModules'],
      '',
      '',
    );
    final courses = [
      for (final entry in grouped.entries)
        primaryPlan[entry.key] ??
            ElectionCourse(
              entry.value.first.courseName,
              entry.value.first.courseCode,
              null,
              entry.value,
            ),
    ]..sort((a, b) => a.name.compareTo(b.name));
    final tabs = electionMap(electionMap(config['turn'])['turnTab']);
    return ElectionCatalog(
      semesterId: semesterId,
      courses: courses,
      enrollment: responses[3] as ElectionEnrollment,
      showAll: tabs['showAllCourseTab'] == true,
      planGroups: planGroups,
      teachingSyllabusBase: electionText(config['tsUrl']),
      courseSyllabusBase: electionText(config['csUrl']),
    );
  }

  Future<List<dynamic>> _lessonIndex(int turn) async {
    final path = '/simplest-lessons//static/lessons/$turn';
    Future<ElectionJson> get(String file) async {
      final response = await _request(_uri('$path/$file'));
      if (response.statusCode != 200) {
        throw const ElectionFailure('教学班索引暂时不可用。');
      }
      return electionMap(_json(response.data));
    }

    try {
      final index = await get('version.json');
      if (index['itemList'] is! List) throw const FormatException();
      final items = <dynamic>[];
      for (final part in electionList(index['itemList'])) {
        if (part is! String || !RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(part)) {
          throw const FormatException();
        }
        final block = await get('$part.json');
        final content = _json(block['data']);
        if (content is! List) throw const FormatException();
        items.addAll(content);
      }
      return items;
    } on ElectionFailure {
      return electionList(await _api('/simplest-lessons/$turn'));
    } on FormatException {
      return electionList(await _api('/simplest-lessons/$turn'));
    }
  }

  @override
  Future<ElectionEnrollment> enrollment(ElectionTurn turn) async {
    final path = '/${turn.id}/${turn.studentId}';
    final values = await Future.wait([
      _api('/selected-lessons$path'),
      _api('/status$path'),
      if (turn.usesWish) _api('/virtual-cost$path'),
    ]);
    final status = electionMap(values[1]);
    final limits = <String>[];
    void add(String name, String actual, String maximum) {
      if (status[maximum] != null) {
        limits.add('$name ${status[actual] ?? 0} / ${status[maximum]}');
      }
    }

    add('学期门数', 'semesterAmountActual', 'semesterAmountUpperLimit');
    add('学期学分', 'semesterCreditActual', 'semesterCreditUpperLimit');
    add('全程门数', 'totalAmountActual', 'totalAmountUpperLimit');
    add('全程学分', 'totalCreditActual', 'totalCreditUpperLimit');
    for (final row in electionList(status['courseSpecificFlagAmountLimits'])) {
      final item = electionMap(row);
      final label = electionText(item['courseSpecificFlag']);
      if (label.isNotEmpty && item['amountUpperLimit'] != null) {
        limits.add(
          '$label ${item['amountActual'] ?? 0} / ${item['amountUpperLimit']} 门',
        );
      }
    }
    final selected = electionList(values.first).map((entry) {
      final row = electionMap(entry);
      return (row, ElectionLesson.fromJson(row));
    }).toList();
    final counts = await _studentCounts(selected.map((entry) => entry.$2.id));
    return ElectionEnrollment(
      [
        for (final (row, lesson) in selected)
          if (counts[lesson.id] case final count?)
            ElectionLesson.fromJson(row, liveCount: count)
          else
            lesson,
      ],
      values.length < 3 ? null : ElectionWallet.fromJson(values[2]),
      limits: limits,
    );
  }

  @override
  Future<List<ElectionLesson>> lessonDetails(
    ElectionTurn turn,
    int semesterId,
    List<ElectionLesson> lessons,
  ) async {
    if (lessons.isEmpty) return const [];
    final details = await _selectableRows(
      turn,
      semesterId,
      lessons.map((lesson) => lesson.id).toList(),
    );
    // The official detail table loads counts even in a preview round.
    final counts = await _studentCounts(details.keys);
    return [
      for (final lesson in lessons)
        if (details[lesson.id] case final row?)
          ElectionLesson.fromJson(row, liveCount: counts[lesson.id]),
    ];
  }

  Future<Map<int, int>> _studentCounts(Iterable<int> lessonIds) async {
    final ids = lessonIds.toSet().toList();
    final counts = <int, int>{};
    for (var offset = 0; offset < ids.length; offset += 100) {
      final chunk = ids.skip(offset).take(100).toList();
      try {
        final response = electionMap(
          await _api('/std-count', body: {'lessonIds': chunk}),
        );
        for (final id in chunk) {
          if (electionInt(response['$id']?.toString().split('-').first)
              case final int count when count >= 0) {
            counts[id] = count;
          }
        }
      } on ElectionFailure {
        // Counts are optional; keep enrollment and any other available counts.
      }
    }
    return counts;
  }

  Future<Map<int, ElectionJson>> _selectableRows(
    ElectionTurn turn,
    int semesterId,
    List<int> lessonIds,
  ) async {
    final ids = lessonIds.toSet().toList();
    final rows = <int, ElectionJson>{};
    for (var offset = 0; offset < ids.length; offset += 250) {
      final chunk = ids.skip(offset).take(250).toList();
      final candidates = chunk.toSet();
      var totalPages = 1;
      for (var page = 1; page <= totalPages; page++) {
        final data = electionMap(
          await _api(
            '/query-lesson/${turn.studentId}/${turn.id}',
            body: {
              'studentId': turn.studentId,
              'turnId': turn.id,
              'semesterId': semesterId,
              'ids': chunk,
              'canSelect': true,
              'pageNo': page,
              'pageSize': 100,
            },
          ),
        );
        if (data['lessons'] is! List) {
          throw const ElectionFailure('教务未返回可选教学班列表。');
        }
        final info = electionMap(data['pageInfo']);
        final reported = electionInt(info['totalPages']);
        if (reported != null) totalPages = reported.clamp(1, chunk.length);
        for (final item in electionList(data['lessons'])) {
          final row = electionMap(item);
          final id = electionInt(row['id']);
          if (id != null &&
              candidates.contains(id) &&
              row['canSelect'] != false) {
            rows[id] = row;
          }
        }
      }
    }
    return rows;
  }

  @override
  Future<void> change(
    ElectionTurn turn,
    ElectionAction action,
    ElectionLesson lesson, {
    int? wish,
    int? scheduleGroupId,
  }) async {
    if (!turn.allows(action, await _serverNow())) {
      throw const ElectionFailure('当前不在该操作的开放时段。');
    }
    if (lesson.coursePackId != null && lesson.coursePackId! > 0) {
      throw const ElectionFailure('这是打包课程，请在学校网页按整组选退。');
    }
    if ((action == ElectionAction.updateWish ||
            (action == ElectionAction.select && turn.usesWish)) &&
        (wish == null || wish < 0)) {
      throw const ElectionFailure('请填写有效的意愿值。');
    }
    if (action == ElectionAction.select &&
        lesson.groups.length > 1 &&
        !lesson.groups.any((g) => g.id == scheduleGroupId)) {
      throw const ElectionFailure('请选择教学组。');
    }
    final token = await _ensureToken();
    final common = {
      'studentAssoc': turn.studentId,
      'courseSelectTurnAssoc': turn.id,
    };
    final select = {
      ...common,
      'requestMiddleDtos': [
        {
          'lessonAssoc': lesson.id,
          'virtualCost': turn.usesWish ? wish : 0,
          'scheduleGroupAssoc': ?scheduleGroupId,
        },
      ],
    };
    switch (action) {
      case ElectionAction.select:
        await _predicate(turn, lesson, '/add-predicate', select, token);
        await _commit(
          turn,
          '/add-request',
          '/add-drop-response',
          select,
          token,
        );
      case ElectionAction.drop:
        await _predicate(turn, lesson, '/drop-predicate', {
          ...common,
          'lessonAssocSet': [lesson.id],
        }, token);
        await _commit(turn, '/drop-request', '/add-drop-response', {
          ...common,
          'lessonAssocs': [lesson.id],
        }, token);
      case ElectionAction.updateWish:
        await _commit(turn, '/update-virtualcost', '/update-virtualcost', {
          ...common,
          'lessonAssoc': lesson.id,
          'virtualCost': wish,
        }, token);
    }
  }

  Future<void> _predicate(
    ElectionTurn turn,
    ElectionLesson lesson,
    String path,
    ElectionJson body,
    String token,
  ) async {
    final id = await _api(path, body: body, token: token);
    final result = await _poll(turn, '/predicate-response', id, token);
    if (result['success'] != true || result['result'] is! Map) {
      throw ElectionFailure(_failureReason(result, '未通过选退课预校验。'));
    }
    final flags = electionMap(result['result']);
    // The live preselection server returns an empty map when nothing blocks
    // the action. A nonempty map for a different lesson is still unexpected.
    if (flags.isNotEmpty && !flags.containsKey(lesson.id.toString())) {
      throw const ElectionFailure('预校验未返回该教学班的结果。');
    }
    final flag = flags[lesson.id.toString()];
    if (flag != null && flag != '') {
      throw ElectionFailure(
        electionText(flag).isEmpty ? '存在选课限制，请查看学校选课说明。' : electionText(flag),
      );
    }
  }

  Future<void> _commit(
    ElectionTurn turn,
    String path,
    String resultPath,
    ElectionJson body,
    String token,
  ) async {
    ElectionJson result;
    try {
      final id = await _api(path, body: body, token: token);
      result = await _poll(turn, resultPath, id, token);
    } on _ElectionRejected {
      rethrow;
    } catch (_) {
      // A transport error or lost response cannot prove the POST was rejected.
      throw const ElectionOutcomeUnknown();
    }
    if (result['success'] != true) {
      throw ElectionFailure(_failureReason(result, '教务系统未完成操作。'));
    }
  }

  Future<ElectionJson> _poll(
    ElectionTurn turn,
    String path,
    Object? requestId,
    String token,
  ) async {
    final id = electionText(requestId);
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id)) {
      throw const ElectionFailure('教务未返回有效的处理编号。');
    }
    for (var count = 0; count < pollAttempts; count++) {
      if (count > 0) await Future<void>.delayed(pollDelay);
      final data = await _api('$path/${turn.studentId}/$id', token: token);
      if (data != null) return electionMap(data);
    }
    throw const ElectionFailure('等候教务处理结果超时。');
  }

  String _failureReason(ElectionJson result, String fallback) {
    final message = electionText(result['errorMessage'] ?? result['message']);
    return message.isEmpty ? fallback : message;
  }
}
