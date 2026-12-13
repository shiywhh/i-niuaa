typedef ElectionJson = Map<String, dynamic>;

enum ElectionAction { select, drop, updateWish }

class ElectionFailure implements Exception {
  const ElectionFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// The server might have accepted the operation. Do not automatically replay it.
class ElectionOutcomeUnknown extends ElectionFailure {
  const ElectionOutcomeUnknown() : super('暂未确认操作结果，请刷新已选课程后核对。');
}

class ElectionWindow {
  const ElectionWindow(this.start, this.end);

  factory ElectionWindow.fromJson(Object? value) {
    final data = electionMap(value);
    return ElectionWindow(
      electionDate(data['startDateTime']),
      electionDate(data['endDateTime']),
    );
  }

  final DateTime? start;
  final DateTime? end;

  bool contains(DateTime now) {
    final first = start;
    final last = end;
    return first != null &&
        last != null &&
        !now.isBefore(first) &&
        now.isBefore(last);
  }
}

class ElectionTurn {
  const ElectionTurn({
    required this.studentId,
    required this.id,
    required this.name,
    required this.preview,
    required this.selection,
    required this.drop,
    this.bulletin = '',
    this.allowEnter = true,
    this.preselection = false,
    this.usesWish = false,
    this.showCount = false,
  });

  factory ElectionTurn.fromJson(int studentId, ElectionJson data) {
    final mode = electionMap(data['turnMode']);
    return ElectionTurn(
      studentId: studentId,
      id: electionId(data['id']),
      name: electionText(data['name']),
      bulletin: electionText(data['bulletin']).replaceAll('\r\n', '\n'),
      preview: ElectionWindow.fromJson(data['openDateTimeRange']),
      selection: ElectionWindow.fromJson(data['selectDateTimeRange']),
      drop: ElectionWindow.fromJson(data['dropDateTimeRange']),
      allowEnter: data['allowEnter'] == true,
      preselection: mode['enablePreSelect'] == true,
      usesWish: mode['enableVirtualWallet'] == true,
      showCount: mode['showCount'] == true,
    );
  }

  final int studentId;
  final int id;
  final String name;
  final String bulletin;
  final ElectionWindow preview;
  final ElectionWindow selection;
  final ElectionWindow drop;
  final bool allowEnter;
  final bool preselection;
  final bool usesWish;
  final bool showCount;

  bool canEnter(DateTime now) =>
      allowEnter &&
      (preview.contains(now) || selection.contains(now) || drop.contains(now));

  bool allows(ElectionAction action, DateTime now) {
    if (!allowEnter) return false;
    return switch (action) {
      ElectionAction.select => selection.contains(now),
      ElectionAction.drop => drop.contains(now),
      ElectionAction.updateWish => usesWish && selection.contains(now),
    };
  }
}

class ElectionBatches {
  ElectionBatches(this.turns, this.serverNow);
  final List<ElectionTurn> turns;
  final DateTime serverNow;
  final _elapsed = Stopwatch()..start();

  DateTime get now => serverNow.add(_elapsed.elapsed);
}

class ElectionWallet {
  const ElectionWallet(this.total, this.spent);

  static ElectionWallet? fromJson(Object? value) {
    final data = electionMap(value);
    final total = electionInt(data['virtualCostTotal']);
    final spent = electionInt(data['virtualCostSpent']);
    return total == null || spent == null ? null : ElectionWallet(total, spent);
  }

  final int total;
  final int spent;
  int get remaining => (total - spent).clamp(0, total < 0 ? 0 : total);
}

class ElectionLesson {
  const ElectionLesson({
    required this.id,
    required this.courseId,
    required this.courseName,
    this.courseCode = '',
    this.code = '',
    this.teachers = '',
    this.schedule = '',
    this.capacity,
    this.count,
    this.wish,
    this.pending = false,
    this.coursePackId,
    this.groups = const [],
    this.schedulePublished,
    this.campus = '',
    this.department = '',
    this.courseType = '',
    this.credits,
    this.totalPeriod,
    this.examMode = '',
    this.grading = '',
    this.passFail,
    this.remark = '',
    this.scheduleRemark = '',
    this.classGroups = const [],
    this.lessonName = '',
    this.hasTeachingSyllabus = false,
    this.hasCourseSyllabus = false,
  });

  factory ElectionLesson.fromJson(ElectionJson raw, {int? liveCount}) {
    final nested = electionMap(raw['lesson']);
    final data = {...nested, ...raw};
    final course = electionMap(data['course']);
    final schedule = electionMap(data['dateTimePlace']);
    final published = data['schedulePublished'];
    final lessonName = electionText(
      data['nameZh'] ?? data['lessonName'] ?? data['nameEn'],
    );
    // The portal's teaching-class column shows lesson.nameZh under its code.
    // compulsorys contains course-nature enums; it never supplies class codes.
    final classNames = lessonName
        .split(RegExp(r'[;；、,，\s]+'))
        .where((entry) => entry.isNotEmpty)
        .toList();
    final hasClassCodes =
        classNames.isNotEmpty &&
        classNames.every((entry) => RegExp(r'^\d{5,12}$').hasMatch(entry));
    final name = electionText(
      course['nameZh'] ??
          data['courseName'] ??
          data['nameZh'] ??
          course['nameEn'] ??
          data['lessonName'],
    );
    final english = electionText(course['nameEn']);
    final credits = course['credits'];
    final teacherNames = electionList(
      data['teachers'],
    ).map(electionText).where((name) => name.isNotEmpty).join('、');
    return ElectionLesson(
      id: electionId(nested['id'] ?? data['lessonId'] ?? data['id']),
      courseId: electionInt(course['id'] ?? data['courseId']) ?? 0,
      courseName:
          english.isNotEmpty &&
              name != english &&
              !name.contains(RegExp(r'[|｜]'))
          ? '$name|$english'
          : name,
      courseCode: electionText(course['code'] ?? data['courseCode']),
      code: electionText(data['lessonCode'] ?? data['code']),
      teachers: teacherNames.isEmpty
          ? electionText(data['teacherName'])
          : teacherNames,
      schedule: published == false
          ? ''
          : electionText(
              schedule['textZh'] ?? schedule['text'] ?? data['dateTimePlace'],
            ),
      capacity: electionInt(data['limitCount']),
      count:
          liveCount ?? electionInt(data['stdCount'] ?? data['selectedCount']),
      wish: electionInt(data['virtualCost']),
      pending: data['pinned'] == true,
      coursePackId: electionInt(data['coursePackAssoc']),
      groups: electionList(data['scheduleGroups'])
          .whereType<Map>()
          .map(electionMap)
          .map(
            (group) => ElectionScheduleGroup.fromJson(
              published == false ? {...group, 'dateTimePlace': null} : group,
            ),
          )
          .toList(),
      schedulePublished: published is bool ? published : null,
      campus: electionText(data['campus']),
      department: electionText(data['openDepartment'] ?? course['department']),
      courseType: electionText(data['courseType']),
      credits: credits is num ? credits : num.tryParse(electionText(credits)),
      totalPeriod: electionInt(data['totalPeriod']),
      examMode: electionText(data['examMode']),
      grading: electionText(data['gradeCalcRuleName']),
      passFail: data['canApplyPassFail'] is bool
          ? data['canApplyPassFail']
          : null,
      remark: electionText(data['selectionRemark']),
      scheduleRemark: published == false
          ? ''
          : electionText(data['scheduleRemark']),
      classGroups: hasClassCodes ? classNames.toSet().toList() : const [],
      lessonName: hasClassCodes ? '' : lessonName,
      hasTeachingSyllabus: data['hasTs'] == true,
      hasCourseSyllabus: data['hasCs'] == true,
    );
  }

  final int id;
  final int courseId;
  final String courseName;
  final String courseCode;
  final String code;
  final String teachers;
  final String schedule;
  final int? capacity;
  final int? count;
  final int? wish;
  final bool pending;
  final int? coursePackId;
  final List<ElectionScheduleGroup> groups;
  final bool? schedulePublished;
  final String campus;
  final String department;
  final String courseType;
  final num? credits;
  final int? totalPeriod;
  final String examMode;
  final String grading;
  final bool? passFail;
  final String remark;
  final String scheduleRemark;
  final List<String> classGroups;
  final String lessonName;
  final bool hasTeachingSyllabus;
  final bool hasCourseSyllabus;
}

class ElectionScheduleGroup {
  const ElectionScheduleGroup(this.id, this.name, this.schedule);

  factory ElectionScheduleGroup.fromJson(ElectionJson data) {
    final time = electionMap(data['dateTimePlace']);
    final name = electionText(data['name'] ?? data['no']);
    return ElectionScheduleGroup(
      electionId(data['id']),
      name.isEmpty ? '教学组' : name,
      electionText(time['textZh'] ?? time['text'] ?? data['dateTimePlace']),
    );
  }

  final int id;
  final String name;
  final String schedule;
}

class ElectionCourse {
  const ElectionCourse(
    this.name,
    this.code,
    this.category,
    this.lessons, {
    this.credits,
    this.compulsory,
    this.department = '',
  });
  final String name;
  final String code;
  final String? category; // Non-null if included in the main study plan.
  final List<ElectionLesson> lessons;
  final num? credits;
  final bool? compulsory;
  final String department;
}

class ElectionPlanGroup {
  const ElectionPlanGroup(this.id, this.name, this.children, this.courses);

  final String id;
  final String name;
  final List<ElectionPlanGroup> children;
  final List<ElectionCourse> courses;
}

class ElectionEnrollment {
  const ElectionEnrollment(this.lessons, this.wallet, {this.limits = const []});
  final List<ElectionLesson> lessons;
  final ElectionWallet? wallet;
  final List<String> limits;
}

class ElectionCatalog {
  const ElectionCatalog({
    required this.semesterId,
    required this.courses,
    required this.enrollment,
    this.showAll = false,
    this.planGroups = const [],
    this.teachingSyllabusBase = '',
    this.courseSyllabusBase = '',
  });
  final int semesterId;
  final List<ElectionCourse> courses;
  final ElectionEnrollment enrollment;
  final bool showAll;
  final List<ElectionPlanGroup> planGroups;
  final String teachingSyllabusBase;
  final String courseSyllabusBase;

  Uri? materialUri(ElectionLesson lesson) {
    final teaching = lesson.hasTeachingSyllabus;
    if (!teaching && !lesson.hasCourseSyllabus) return null;
    final id = teaching ? lesson.id : lesson.courseId;
    if (id <= 0) return null;
    final base = Uri.tryParse(
      teaching ? teachingSyllabusBase : courseSyllabusBase,
    );
    if (base == null ||
        base.scheme != 'https' ||
        base.host != 'jwsys.nuaa.edu.cn' ||
        base.port != 443 ||
        base.userInfo.isNotEmpty ||
        !base.path.startsWith('/student/for-std/lesson-search/')) {
      return null;
    }
    final path = base.path.endsWith('/') ? base.path : '${base.path}/';
    return Uri.https(base.host, '$path$id', {'jumpToPreview': 'true'});
  }
}

abstract interface class SemesterElectionGateway {
  Future<ElectionBatches> batches();
  Future<ElectionCatalog> catalog(ElectionTurn turn);
  Future<ElectionEnrollment> enrollment(ElectionTurn turn);
  Future<List<ElectionLesson>> lessonDetails(
    ElectionTurn turn,
    int semesterId,
    List<ElectionLesson> lessons,
  );
  Future<void> change(
    ElectionTurn turn,
    ElectionAction action,
    ElectionLesson lesson, {
    int? wish,
    int? scheduleGroupId,
  });
}

ElectionJson electionMap(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};
List<dynamic> electionList(Object? value) => value is List ? value : const [];
int? electionInt(Object? value) => switch (value) {
  int value => value,
  String value => int.tryParse(value),
  _ => null,
};
int electionId(Object? value) {
  final id = electionInt(value);
  if (id == null || id <= 0) throw const ElectionFailure('教务系统返回了无效编号。');
  return id;
}

String electionText(Object? value) => switch (value) {
  String value => value.trim(),
  num value => value.toString(),
  Map value => electionText(
    value['nameZh'] ??
        value['name'] ??
        value['textZh'] ??
        value['text'] ??
        value['nameEn'] ??
        value['textEn'],
  ),
  _ => '',
};

/// The portal sends zone-less timestamps in Asia/Shanghai, not device time.
DateTime? electionDate(Object? value) {
  if (value is! String) return null;
  final input = value.trim().replaceFirst(' ', 'T');
  if (input.isEmpty) return null;
  final hasZone = RegExp(r'(?:[zZ]|[+-]\d{2}:?\d{2})$').hasMatch(input);
  return DateTime.tryParse(hasZone ? input : '$input+08:00');
}
