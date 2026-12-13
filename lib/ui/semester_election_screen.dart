import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/eams_client.dart' show SessionExpired;
import '../core/semester_election.dart';
import '../core/session.dart';
import 'edge_to_edge.dart';

part 'semester_election_widgets.dart';

class SemesterElectionScreen extends StatefulWidget {
  const SemesterElectionScreen({super.key, this.gateway, this.active = true});

  final SemesterElectionGateway? gateway;
  final bool active;

  @override
  State<SemesterElectionScreen> createState() => _SemesterElectionScreenState();
}

class _ElectionAccess {
  const _ElectionAccess(this.override);
  final SemesterElectionGateway? override;

  Future<T> read<T>(Future<T> Function(SemesterElectionGateway) load) {
    if (override case final gateway?) return load(gateway);
    return Session.I.guard(() => load(Session.I.semesterElection));
  }

  // The session guard retries on expiry. Mutations must never be replayed.
  SemesterElectionGateway get writer => override ?? Session.I.semesterElection;
}

String _errorText(Object error) => switch (error) {
  ElectionFailure() => error.message,
  SessionExpired() => '新教务会话已过期，请重新登录 i泥航后重试。',
  _ => '加载新教务数据失败，请检查网络和登录状态后重试。',
};

class _SemesterElectionScreenState extends State<SemesterElectionScreen>
    with AutomaticKeepAliveClientMixin<SemesterElectionScreen> {
  ElectionBatches? _batches;
  Timer? _tick;
  bool _loading = false;
  String? _error;
  _ElectionAccess get _access => _ElectionAccess(widget.gateway);

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant SemesterElectionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _scheduleTick();
    if (!oldWidget.active &&
        widget.active &&
        _batches == null &&
        _error == null) {
      _load();
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  // Wake at the next displayed minute or window boundary, without polling.
  void _scheduleTick() {
    _tick?.cancel();
    final batches = _batches;
    if (!widget.active || batches == null) return;
    final now = batches.now;
    Duration? next;
    for (final turn in batches.turns) {
      for (final window in [turn.preview, turn.selection, turn.drop]) {
        for (final time in [window.start, window.end]) {
          if (time == null || !time.isAfter(now)) continue;
          final remaining = time.difference(now);
          final delay = remaining - Duration(minutes: remaining.inMinutes);
          final wait = delay == Duration.zero
              ? const Duration(minutes: 1)
              : delay;
          if (next == null || wait < next) next = wait;
        }
      }
    }
    if (next == null) return;
    _tick = Timer(next + const Duration(milliseconds: 1), () {
      setState(() {});
      _scheduleTick();
    });
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final batches = await _access.read((api) => api.batches());
      if (!mounted) return;
      setState(() => _batches = batches);
      _scheduleTick();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _errorText(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _open(ElectionTurn turn, ElectionBatches batches) {
    if (!turn.canEnter(batches.now)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('当前批次尚未开放或已结束，请刷新批次时间。')));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            _BatchPage(access: _access, turn: turn, now: () => batches.now),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final batches = _batches;
    if (!widget.active && batches == null && _error == null) {
      return const SizedBox.shrink();
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              16, 12, 16, 24 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '选课批次',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: _loading ? null : _load,
                    tooltip: '刷新批次',
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              if (_loading) const LinearProgressIndicator(),
              if (_error case final error?)
                _PageNotice(
                  icon: Icons.cloud_off_outlined,
                  title: '批次加载失败',
                  message: error,
                  onRetry: _load,
                )
              else if (batches == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('正在加载选课批次…'),
                )
              else if (batches.turns.isEmpty)
                const _PageNotice(
                  icon: Icons.event_busy_outlined,
                  title: '暂无选课批次',
                  message: '有新批次后会在这里显示，可下拉刷新。',
                ),
              if (batches != null)
                for (final turn in batches.turns)
                  _TurnCard(
                    turn: turn,
                    now: batches.now,
                    onOpen: () => _open(turn, batches),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TurnCard extends StatelessWidget {
  const _TurnCard({
    required this.turn,
    required this.now,
    required this.onOpen,
  });

  final ElectionTurn turn;
  final DateTime now;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final select = turn.allows(ElectionAction.select, now);
    final drop = turn.allows(ElectionAction.drop, now);
    final enter = turn.canEnter(now);
    final label = select
        ? '开始选课'
        : drop
        ? '进入退课'
        : enter
        ? '进入预览'
        : '未开放';
    return Card.outlined(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  turn.name.replaceAll(RegExp(r'\s+'), ' '),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                _ElectionTag(
                  select
                      ? '选课已开放'
                      : drop
                      ? '退课时段'
                      : enter
                      ? '仅可预览'
                      : turn.preview.end?.isAfter(now) == false
                      ? '已结束'
                      : '未开放',
                  emphasized: select || drop,
                ),
              ],
            ),
            const Divider(height: 23),
            _FactLine(Icons.visibility_outlined, '开放', _window(turn.preview)),
            _FactLine(
              Icons.playlist_add_outlined,
              '选课',
              _window(turn.selection),
            ),
            _FactLine(Icons.playlist_remove_outlined, '退课', _window(turn.drop)),
            if (enter) ...[
              const SizedBox(height: 14),
              OverflowBar(
                alignment: MainAxisAlignment.spaceBetween,
                overflowAlignment: OverflowBarAlignment.start,
                spacing: 8,
                overflowSpacing: 8,
                children: [
                  _TurnCountdown(turn: turn, now: now),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                    ),
                    onPressed: onOpen,
                    child: Text(label),
                  ),
                ],
              ),
            ],
            if (turn.bulletin.isNotEmpty) ...[
              const Divider(height: 28),
              _TurnBulletin(turn.bulletin),
            ],
          ],
        ),
      ),
    );
  }
}

String _window(ElectionWindow window) {
  String fmt(DateTime? value) {
    if (value == null) return '—';
    final local = value.toUtc().add(const Duration(hours: 8));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.month}/${local.day} ${two(local.hour)}:${two(local.minute)}';
  }

  return '${fmt(window.start)} — ${fmt(window.end)}';
}

class _BatchPage extends StatefulWidget {
  const _BatchPage({
    required this.access,
    required this.turn,
    required this.now,
  });
  final _ElectionAccess access;
  final ElectionTurn turn;
  final DateTime Function() now;

  @override
  State<_BatchPage> createState() => _BatchPageState();
}

class _BatchPageState extends State<_BatchPage> {
  ElectionCatalog? _catalog;
  ElectionEnrollment? _enrollment;
  String? _error;
  String _query = '';
  bool _selected = false;
  bool _mainPlan = true;
  bool _loading = true;
  bool _changing = false;
  bool _needsReconcile = false;
  final _search = TextEditingController();
  final _groupOverrides = <String, bool>{};
  int _expandedDepth = 3;
  int _animationRevision = 0;
  Timer? _clock;

  ElectionTurn get _turn => widget.turn;
  bool _allows(ElectionAction action) => _turn.allows(action, widget.now());

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) setState(() {});
    });
    _load();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final catalog = await widget.access.read((api) => api.catalog(_turn));
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _enrollment = catalog.enrollment;
        _needsReconcile = false;
      });
    } catch (error) {
      if (mounted) setState(() => _error = _errorText(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _openCourse(ElectionCourse course) async {
    final catalog = _catalog!;
    final details = widget.access.read(
      (api) => api.lessonDetails(_turn, catalog.semesterId, course.lessons),
    );
    final selectedIds = _enrollment!.lessons.map((l) => l.id).toSet();
    final lesson = await showModalBottomSheet<ElectionLesson>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 720),
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: _LessonSheet(
          course: course,
          details: details,
          materialUri: catalog.materialUri,
          selectedIds: selectedIds,
          selecting: _allows(ElectionAction.select) && !_needsReconcile,
        ),
      ),
    );
    if (!mounted || lesson == null) return;
    await _change(ElectionAction.select, lesson);
  }

  Future<void> _change(ElectionAction action, ElectionLesson lesson) async {
    if (_changing || _loading || _needsReconcile || !_allows(action)) return;
    final answer = await showDialog<_ChangeInput>(
      context: context,
      builder: (_) => _ActionDialog(
        action: action,
        turn: _turn,
        lesson: lesson,
        wallet: _enrollment?.wallet,
      ),
    );
    if (!mounted || answer == null || _changing || _needsReconcile) return;
    if (!_allows(action)) {
      _toast('此操作时段已结束，请刷新批次。');
      return;
    }
    setState(() => _changing = true);
    String message;
    var reconcile = false;
    try {
      await widget.access.writer.change(
        _turn,
        action,
        lesson,
        wish: answer.wish,
        scheduleGroupId: answer.groupId,
      );
      reconcile = true;
      message = switch (action) {
        ElectionAction.select => _turn.preselection ? '选课完成，待筛选' : '选课成功',
        ElectionAction.drop => '退课成功',
        ElectionAction.updateWish => '意愿值修改成功',
      };
    } on ElectionOutcomeUnknown catch (error) {
      message = error.message;
      reconcile = true;
      if (mounted) setState(() => _needsReconcile = true);
    } catch (error) {
      message = _errorText(error);
    }
    if (reconcile && mounted) {
      try {
        final enrolled = await widget.access.read(
          (api) => api.enrollment(_turn),
        );
        if (mounted) setState(() => _enrollment = enrolled);
      } catch (_) {
        if (mounted) setState(() => _needsReconcile = true);
        message = '$message 已选课程未刷新，请手动刷新后再操作。';
      }
    }
    if (!mounted) return;
    setState(() => _changing = false);
    _toast(message);
  }

  bool _matches(ElectionCourse course) =>
      _query.isEmpty ||
      '${course.name} ${course.code} ${course.department}'
          .toLowerCase()
          .contains(_query) ||
      course.lessons.any(
        (lesson) => lesson.teachers.toLowerCase().contains(_query),
      );

  void _setDepth(int depth) => setState(() {
    _expandedDepth = depth;
    _groupOverrides.clear();
    _animationRevision++;
  });

  void _toggleGroup(_PlanRow row) => setState(() {
    _groupOverrides[row.group!.id] = !row.expanded;
    _animationRevision++;
  });

  Iterable<_PlanRow> _groupRows(ElectionPlanGroup group, int level) sync* {
    final direct = group.courses.where(_matches).toList();
    final nested = [
      for (final child in group.children) ..._groupRows(child, level + 1),
    ];
    if (direct.isEmpty && nested.isEmpty) return;
    final open =
        _query.isNotEmpty ||
        (_groupOverrides[group.id] ??
            (_expandedDepth < 0 || level <= _expandedDepth));
    yield _PlanRow(
      id: 'group/${group.id}',
      level: level,
      group: group,
      expanded: open,
    );
    if (!open) return;
    for (final (index, course) in direct.indexed) {
      yield _PlanRow(
        id: 'course/${group.id}/${course.lessons.first.courseId}:$index',
        level: level + 1,
        course: course,
      );
    }
    yield* nested;
  }

  void _showLimits(List<String> limits) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('选课限制'),
      content: SingleChildScrollView(child: Text(limits.join('\n'))),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final catalog = _catalog;
    final data = _enrollment;
    final selectedLessons = data?.lessons ?? const <ElectionLesson>[];
    final title = AppBar(
      title: const Text('课程选择'),
      actions: [
        IconButton(
          onPressed: _loading || _changing ? null : _load,
          tooltip: '刷新选课数据',
          icon: const Icon(Icons.refresh),
        ),
      ],
    );
    final grouped =
        catalog != null && _mainPlan && catalog.planGroups.isNotEmpty;
    final rows = [
      if (catalog != null && grouped)
        for (final group in catalog.planGroups) ..._groupRows(group, 1)
      else if (catalog != null)
        for (final course in catalog.courses)
          if ((!_mainPlan || course.category != null) && _matches(course))
            _PlanRow(
              id: 'course/${course.lessons.first.courseId}',
              level: 1,
              course: course,
            ),
    ];
    final enabled = !_loading && !_changing && !_needsReconcile;
    final canDrop = enabled && _allows(ElectionAction.drop);
    final canWish = enabled && _allows(ElectionAction.updateWish);
    final selecting = _allows(ElectionAction.select);
    final dropping = _allows(ElectionAction.drop);

    return EdgeToEdgeScaffold(
      appBar: title,
      bodyBuilder: (context) {
        final insets = MediaQuery.paddingOf(context);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: CustomScrollView(
              key: const ValueKey('election-full-page-scroll'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                // 透明占位也参与吸顶，筛选栏始终停在实际标题栏下方。
                PinnedHeaderSliver(child: SizedBox(height: insets.top)),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  sliver: SliverToBoxAdapter(
                    child: _BatchSummary(
                      title: _turn.name,
                      status: selecting
                          ? '选课已开放'
                          : dropping
                          ? '退课时段'
                          : _turn.canEnter(widget.now())
                          ? '仅可预览'
                          : '已关闭',
                      emphasized: selecting || dropping,
                      onLimits: data == null || data.limits.isEmpty
                          ? null
                          : () => _showLimits(data.limits),
                    ),
                  ),
                ),
                if (_loading || _changing)
                  const SliverToBoxAdapter(child: LinearProgressIndicator()),
                if (_error case final error?)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _PageNotice(
                        icon: Icons.cloud_off_outlined,
                        title: '课程加载失败',
                        message: error,
                        onRetry: _load,
                      ),
                    ),
                  ),
                if (_needsReconcile)
                  const SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverToBoxAdapter(
                      child: _PageNotice(
                        icon: Icons.info_outline,
                        title: '请刷新并核对已选课程',
                        message: '核对操作结果后再继续。',
                      ),
                    ),
                  ),
                if (catalog != null && data != null) ...[
                  PinnedHeaderSliver(
                    child: _PinnedElectionBar(
                      selected: _selected,
                      selectedCount: data.lessons.length,
                      wallet: data.wallet,
                      showPlanSwitch: catalog.showAll,
                      grouped: grouped,
                      mainPlan: _mainPlan,
                      query: _query,
                      search: _search,
                      onSelected: (value) {
                        if (value) FocusScope.of(context).unfocus();
                        setState(() => _selected = value);
                      },
                      onQuery: (value) =>
                          setState(() => _query = value.trim().toLowerCase()),
                      onMainPlan: (value) => setState(() => _mainPlan = value),
                      onDepth: _setDepth,
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    sliver: _selected
                        ? data.lessons.isEmpty
                              ? const SliverToBoxAdapter(
                                  child: _PageNotice(
                                    icon: Icons.inbox_outlined,
                                    title: '暂无已选课程',
                                  ),
                                )
                              : SliverList.separated(
                                  itemCount: data.lessons.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (_, index) {
                                    final lesson = data.lessons[index];
                                    return _EnrolledCard(
                                      lesson: lesson,
                                      pending:
                                          _turn.preselection && lesson.pending,
                                      usesWish: _turn.usesWish,
                                      onWish: canWish
                                          ? () => _change(
                                              ElectionAction.updateWish,
                                              lesson,
                                            )
                                          : null,
                                      onDrop: canDrop
                                          ? () => _change(
                                              ElectionAction.drop,
                                              lesson,
                                            )
                                          : null,
                                    );
                                  },
                                )
                        : rows.isEmpty
                        ? SliverToBoxAdapter(
                            child: _PageNotice(
                              icon: Icons.search_off,
                              title: _query.isEmpty ? '本批次没有可选课程' : '没有找到匹配的课程',
                            ),
                          )
                        : _AnimatedPlanSliver(
                            rows: rows,
                            revision: _animationRevision,
                            selectedCourseIds: {
                              for (final lesson in selectedLessons)
                                if (lesson.courseId > 0) lesson.courseId,
                            },
                            selectedLessonIds: {
                              for (final lesson in selectedLessons) lesson.id,
                            },
                            onToggle: _query.isNotEmpty ? null : _toggleGroup,
                            onCourse: enabled ? _openCourse : null,
                          ),
                  ),
                ],
                SliverToBoxAdapter(child: SizedBox(height: insets.bottom)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ChangeInput {
  const _ChangeInput(this.wish, this.groupId);
  final int? wish;
  final int? groupId;
}

class _ActionDialog extends StatefulWidget {
  const _ActionDialog({
    required this.action,
    required this.turn,
    required this.lesson,
    this.wallet,
  });
  final ElectionAction action;
  final ElectionTurn turn;
  final ElectionLesson lesson;
  final ElectionWallet? wallet;

  @override
  State<_ActionDialog> createState() => _ActionDialogState();
}

class _ActionDialogState extends State<_ActionDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _wish;
  int? _group;
  bool get _needsWish =>
      widget.action == ElectionAction.updateWish ||
      (widget.action == ElectionAction.select && widget.turn.usesWish);

  @override
  void initState() {
    super.initState();
    _wish = TextEditingController(
      text: widget.action == ElectionAction.updateWish
          ? widget.lesson.wish?.toString()
          : null,
    );
    if (widget.action == ElectionAction.select &&
        widget.lesson.groups.length == 1) {
      _group = widget.lesson.groups.single.id;
    }
  }

  @override
  void dispose() {
    _wish.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.action) {
      ElectionAction.select => '确认选课',
      ElectionAction.drop => '确认退课',
      ElectionAction.updateWish => '修改意愿值',
    };
    final wallet = widget.wallet;
    final theme = Theme.of(context);
    final name = _CourseName.parse(widget.lesson.courseName);
    final allowed = wallet == null
        ? null
        : wallet.remaining +
              (widget.action == ElectionAction.updateWish
                  ? widget.lesson.wish ?? 0
                  : 0);
    return AlertDialog(
      title: Text(title),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name.primary, style: theme.textTheme.titleSmall),
                      if (widget.lesson.code.isNotEmpty)
                        Text(
                          '教学班 ${widget.lesson.code}',
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (widget.action == ElectionAction.drop)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('在预选批次退课会退还意愿值；在其他批次退掉预选课程则不退还。'),
                ),
              if (widget.action == ElectionAction.select &&
                  widget.lesson.groups.length > 1)
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '教学组'),
                  items: [
                    for (final group in widget.lesson.groups)
                      DropdownMenuItem(
                        value: group.id,
                        child: Text(
                          [
                            group.name,
                            group.schedule,
                          ].where((e) => e.isNotEmpty).join(' · '),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  validator: (value) => value == null ? '请选择教学组' : null,
                  onChanged: (value) => _group = value,
                ),
              if (_needsWish)
                TextFormField(
                  controller: _wish,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: '意愿值',
                    helperText: allowed == null ? null : '本次最多可填 $allowed',
                  ),
                  validator: (text) {
                    final value = int.tryParse(text ?? '');
                    if (value == null) return '请输入非负整数';
                    if (allowed != null && value > allowed) return '超过可用意愿值';
                    return null;
                  },
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(
              context,
              _ChangeInput(_needsWish ? int.parse(_wish.text) : null, _group),
            );
          },
          child: const Text('确认'),
        ),
      ],
    );
  }
}
