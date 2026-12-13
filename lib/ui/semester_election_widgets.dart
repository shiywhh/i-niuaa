part of 'semester_election_screen.dart';

class _CourseName {
  const _CourseName(this.primary, this.secondary);

  factory _CourseName.parse(String input) {
    final separator = input.indexOf(RegExp(r'[|｜]'));
    if (separator < 0) return _CourseName(input.trim(), '');
    final primary = input.substring(0, separator).trim();
    final secondary = input.substring(separator + 1).trim();
    return primary.isEmpty
        ? _CourseName(secondary, '')
        : _CourseName(primary, secondary);
  }

  final String primary;
  final String secondary;
}

class _PageNotice extends StatelessWidget {
  const _PageNotice({
    required this.icon,
    required this.title,
    this.message,
    this.onRetry,
  });

  final IconData icon;
  final String title;
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                if (message case final detail?)
                  Text(detail, style: theme.textTheme.bodySmall),
                if (onRetry case final retry?)
                  TextButton(onPressed: retry, child: const Text('重试')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ElectionTag extends StatelessWidget {
  const _ElectionTag(this.label, {this.emphasized = false, this.error = false});

  final String label;
  final bool emphasized;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (background, foreground) = switch ((error, emphasized)) {
      (true, _) => (scheme.errorContainer, scheme.error),
      (_, true) => (scheme.primaryContainer, scheme.onPrimaryContainer),
      _ => (scheme.surfaceContainerHigh, scheme.onSurfaceVariant),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(color: foreground),
        ),
      ),
    );
  }
}

class _FactLine extends StatelessWidget {
  const _FactLine(this.icon, this.label, this.value, {this.warning});

  final IconData icon;
  final String label;
  final String value;
  final String? warning;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final warning = this.warning;
    final color = warning == null
        ? theme.colorScheme.onSurfaceVariant
        : theme.colorScheme.error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: warning == null
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(color: color),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: warning == null
                ? Text(value, style: theme.textTheme.bodySmall)
                : Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        value,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: color,
                        ),
                      ),
                      _ElectionTag(warning, error: true),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _TurnCountdown extends StatelessWidget {
  const _TurnCountdown({required this.turn, required this.now});

  final ElectionTurn turn;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final (label, target) = switch (turn) {
      _ when turn.selection.contains(now) => ('距选课结束', turn.selection.end!),
      _ when turn.drop.contains(now) => ('距退课结束', turn.drop.end!),
      _ when turn.selection.start?.isAfter(now) == true => (
        '距选课开始',
        turn.selection.start!,
      ),
      _ => ('距预览结束', turn.preview.end!),
    };
    final remaining = target.difference(now);
    final minutes = (remaining.inMicroseconds / Duration.microsecondsPerMinute)
        .ceil();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final caption = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    Widget group(int number, String unit) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            color: colors.primary,
            borderRadius: BorderRadius.circular(6),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Text(
            number.toString().padLeft(2, '0'),
            style: theme.textTheme.titleSmall?.copyWith(
              color: colors.onPrimary,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(unit, style: caption),
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: caption),
        const SizedBox(height: 5),
        Wrap(
          spacing: 7,
          runSpacing: 4,
          children: [
            group(minutes ~/ 1440, '天'),
            group(minutes ~/ 60 % 24, '时'),
            group(minutes % 60, '分'),
          ],
        ),
      ],
    );
  }
}

class _TurnBulletin extends StatelessWidget {
  const _TurnBulletin(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.campaign_outlined, color: colors.primary, size: 21),
            const SizedBox(width: 7),
            Text(
              '选课公告',
              style: theme.textTheme.titleSmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        for (final paragraph in text.split('\n'))
          if (paragraph.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                paragraph.trim(),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontSize: 13,
                  height: 1.6,
                ),
              ),
            ),
      ],
    );
  }
}

class _BatchSummary extends StatelessWidget {
  const _BatchSummary({
    required this.title,
    required this.status,
    required this.emphasized,
    this.onLimits,
  });

  final String title;
  final String status;
  final bool emphasized;
  final VoidCallback? onLimits;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title.trim().replaceAll(RegExp(r'\s+'), ' '),
              key: const ValueKey('election-batch-full-title'),
              softWrap: true,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _ElectionTag(status, emphasized: emphasized),
                  ),
                ),
                if (onLimits case final show?)
                  TextButton(onPressed: show, child: const Text('选课限制')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PinnedElectionBar extends StatelessWidget {
  const _PinnedElectionBar({
    required this.selected,
    required this.selectedCount,
    this.wallet,
    required this.showPlanSwitch,
    required this.grouped,
    required this.mainPlan,
    required this.query,
    required this.search,
    required this.onSelected,
    required this.onQuery,
    required this.onMainPlan,
    required this.onDepth,
  });

  final bool selected;
  final int selectedCount;
  final ElectionWallet? wallet;
  final bool showPlanSwitch;
  final bool grouped;
  final bool mainPlan;
  final String query;
  final TextEditingController search;
  final ValueChanged<bool> onSelected;
  final ValueChanged<String> onQuery;
  final ValueChanged<bool> onMainPlan;
  final ValueChanged<int> onDepth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      key: const ValueKey('election-pinned-toolbar'),
      color: theme.scaffoldBackgroundColor,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<bool>(
                    showSelectedIcon: false,
                    expandedInsets: EdgeInsets.zero,
                    style: SegmentedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 4,
                      ),
                    ),
                    segments: [
                      const ButtonSegment(
                        value: false,
                        label: Text('可选课程', textAlign: TextAlign.center),
                      ),
                      ButtonSegment(
                        value: true,
                        label: Text(
                          '已选课程 · $selectedCount',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                    selected: {selected},
                    onSelectionChanged: (value) => onSelected(value.single),
                  ),
                ),
                if (wallet case final points?) ...[
                  const SizedBox(width: 8),
                  _WalletBadge(points),
                ],
              ],
            ),
            if (!selected) ...[
              const SizedBox(height: 7),
              TextField(
                controller: search,
                onChanged: onQuery,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: '搜索课程名、代码或教师',
                  filled: true,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: '清空搜索',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            search.clear();
                            onQuery('');
                          },
                        ),
                ),
              ),
              if (showPlanSwitch)
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('只看主修培养方案'),
                  value: mainPlan,
                  onChanged: onMainPlan,
                ),
              if (grouped)
                Row(
                  children: [
                    Expanded(
                      child: Text('培养方案目录', style: theme.textTheme.titleSmall),
                    ),
                    if (query.isEmpty)
                      PopupMenuButton<int>(
                        tooltip: '展开层级',
                        onSelected: onDepth,
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 1, child: Text('展开一级')),
                          PopupMenuItem(value: 2, child: Text('展开二级')),
                          PopupMenuItem(value: 3, child: Text('展开三级')),
                          PopupMenuItem(value: -1, child: Text('展开全部')),
                          PopupMenuItem(value: 0, child: Text('收起全部')),
                        ],
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 11,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('展开层级'),
                              Icon(Icons.arrow_drop_down),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WalletBadge extends StatelessWidget {
  const _WalletBadge(this.wallet);
  final ElectionWallet wallet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: '已用 ${wallet.spent}，总意愿值 ${wallet.total}',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('意愿值', style: theme.textTheme.labelSmall),
              Text(
                '${wallet.spent}/${wallet.total}',
                key: const ValueKey('election-wallet-value'),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanRow {
  const _PlanRow({
    required this.id,
    required this.level,
    this.group,
    this.course,
    this.expanded = false,
  });

  final String id;
  final int level;
  final ElectionPlanGroup? group;
  final ElectionCourse? course;
  final bool expanded;
}

class _AnimatedPlanSliver extends StatefulWidget {
  const _AnimatedPlanSliver({
    required this.rows,
    required this.revision,
    required this.selectedCourseIds,
    required this.selectedLessonIds,
    this.onToggle,
    this.onCourse,
  });

  final List<_PlanRow> rows;
  final int revision;
  final Set<int> selectedCourseIds;
  final Set<int> selectedLessonIds;
  final ValueChanged<_PlanRow>? onToggle;
  final ValueChanged<ElectionCourse>? onCourse;

  @override
  State<_AnimatedPlanSliver> createState() => _AnimatedPlanSliverState();
}

class _AnimatedPlanSliverState extends State<_AnimatedPlanSliver> {
  GlobalKey<SliverAnimatedListState> _listKey = GlobalKey();
  late List<_PlanRow> _rows = widget.rows.toList();
  Duration get _duration => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 210);

  @override
  void didUpdateWidget(covariant _AnimatedPlanSliver oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.rows;
    final at = {for (final row in _rows) row.id};
    final target = {for (final row in next) row.id};
    final sameOrder =
        _rows.length == next.length &&
        Iterable<int>.generate(
          next.length,
        ).every((i) => _rows[i].id == next[i].id);
    if (sameOrder) {
      _rows = next.toList();
      return;
    }
    final list = _listKey.currentState;
    final commonBefore = _rows
        .where((row) => target.contains(row.id))
        .map((r) => r.id)
        .toList();
    final commonAfter = next
        .where((row) => at.contains(row.id))
        .map((r) => r.id)
        .toList();
    final reordered = Iterable<int>.generate(
      commonBefore.length,
    ).any((i) => commonBefore[i] != commonAfter[i]);
    if (list == null || reordered || oldWidget.revision == widget.revision) {
      _rows = next.toList();
      _listKey = GlobalKey<SliverAnimatedListState>();
      return;
    }
    for (var i = _rows.length - 1; i >= 0; i--) {
      if (target.contains(_rows[i].id)) continue;
      final removed = _rows.removeAt(i);
      list.removeItem(
        i,
        (_, animation) => _transition(removed, animation, removed: true),
        duration: _duration,
      );
    }
    for (final (i, row) in next.indexed) {
      if (at.contains(row.id)) {
        _rows[i] = row;
      } else {
        _rows.insert(i, row);
        list.insertItem(i, duration: _duration);
      }
    }
  }

  Widget _transition(
    _PlanRow row,
    Animation<double> animation, {
    bool removed = false,
  }) {
    final curved = animation.drive(CurveTween(curve: Curves.easeInOutCubic));
    final toggle = widget.onToggle;
    final open = widget.onCourse;
    final course = row.course;
    final Widget entry = row.group != null
        ? _GroupTile(
            row: row,
            onToggle: removed || toggle == null ? null : () => toggle(row),
          )
        : _CourseTile(
            course: course!,
            level: row.level,
            selected: course.lessons.any(
              (lesson) =>
                  widget.selectedCourseIds.contains(lesson.courseId) ||
                  widget.selectedLessonIds.contains(lesson.id),
            ),
            onTap: removed || open == null ? null : () => open(course),
          );
    return SizeTransition(
      key: ValueKey(removed ? 'removed:${row.id}' : row.id),
      sizeFactor: curved,
      child: FadeTransition(
        opacity: curved,
        child: Padding(padding: const EdgeInsets.only(bottom: 5), child: entry),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SliverAnimatedList(
    key: _listKey,
    initialItemCount: _rows.length,
    itemBuilder: (_, index, animation) => _transition(_rows[index], animation),
  );
}

double _indent(int level) => (level - 1).clamp(0, 4) * 9.0;

class _GroupTile extends StatelessWidget {
  const _GroupTile({required this.row, this.onToggle});

  final _PlanRow row;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.only(left: _indent(row.level)),
      child: Material(
        color: row.level == 1
            ? scheme.secondaryContainer
            : scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        child: Semantics(
          button: onToggle != null,
          expanded: row.expanded,
          child: InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 46),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                child: Row(
                  children: [
                    AnimatedRotation(
                      turns: row.expanded ? 0.25 : 0,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 200),
                      child: const Icon(Icons.chevron_right, size: 19),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        row.group!.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: row.level == 1
                              ? scheme.onSecondaryContainer
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '第${row.level}级',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: row.level == 1
                            ? scheme.onSecondaryContainer
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CourseTile extends StatelessWidget {
  const _CourseTile({
    required this.course,
    required this.level,
    required this.selected,
    this.onTap,
  });

  final ElectionCourse course;
  final int level;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final code = [
      if (course.code.isNotEmpty) course.code,
      if (course.credits case final credits?)
        '${credits.toString().replaceFirst(RegExp(r'\.0$'), '')} 学分',
      if (course.compulsory case final required?) required ? '必修' : '选修',
    ].join(' · ');
    return Padding(
      padding: EdgeInsets.only(left: _indent(level)),
      child: Material(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _CourseName.parse(course.name).primary,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (selected)
                            const _ElectionTag('已选', emphasized: true),
                        ],
                      ),
                      if (code.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          code,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (course.department.isNotEmpty)
                        Text(
                          course.department,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '可选 ${course.lessons.length} 班',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 19,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String? _capacity(ElectionLesson lesson) =>
    switch ((lesson.count, lesson.capacity)) {
      (final count, final int capacity) => '已选 ${count ?? '—'} / $capacity 人',
      (final int count, null) => '已选 $count 人',
      _ => null,
    };

class _LessonFacts extends StatelessWidget {
  const _LessonFacts(this.lesson);
  final ElectionLesson lesson;

  @override
  Widget build(BuildContext context) {
    final capacity = _capacity(lesson);
    final count = lesson.count;
    final limit = lesson.capacity;
    final overLimit = count != null && limit != null && count > limit;
    final lines = lesson.schedule
        .split(RegExp(r'<br\s*/?>|[\r\n;；]+', caseSensitive: false))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty);
    final timePlace = RegExp(
      r'^(.*?(?:第\s*)?\d+(?:\s*[~～—–\-、,，]\s*\d+)*\s*节)\s*(?:[·,，]\s*)?(.*)$',
    );
    final courseInfo = [
      if (lesson.credits case final credits?) '$credits 学分',
      if (lesson.totalPeriod case final hours?) '$hours 学时',
      if (lesson.examMode.isNotEmpty) lesson.examMode,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (capacity != null)
          _FactLine(
            Icons.people_outline,
            '人数',
            capacity,
            warning: overLimit ? '超限' : null,
          ),
        if (lesson.teachers.isNotEmpty)
          _FactLine(Icons.person_outline, '教师', lesson.teachers),
        if (lesson.campus.isNotEmpty)
          _FactLine(Icons.location_city_outlined, '校区', lesson.campus),
        if (lesson.schedulePublished == false)
          const _FactLine(Icons.schedule_outlined, '时间地点', '未发布')
        else
          for (final line in lines)
            if (timePlace.firstMatch(line) case final match?) ...[
              _FactLine(Icons.schedule_outlined, '时间', match[1]!.trim()),
              if (match[2]!.trim().isNotEmpty)
                _FactLine(Icons.place_outlined, '地点', match[2]!.trim()),
            ] else
              _FactLine(Icons.schedule_outlined, '安排', line),
        if (lesson.classGroups.isNotEmpty)
          _FactLine(Icons.groups_outlined, '行政班', lesson.classGroups.join('、'))
        else if (lesson.lessonName.isNotEmpty &&
            lesson.lessonName != _CourseName.parse(lesson.courseName).primary)
          _FactLine(Icons.groups_outlined, '教学班名称', lesson.lessonName),
        if (lesson.department.isNotEmpty)
          _FactLine(Icons.account_balance_outlined, '开课部门', lesson.department),
        if (lesson.courseType.isNotEmpty)
          _FactLine(Icons.category_outlined, '课程类型', lesson.courseType),
        if (courseInfo.isNotEmpty)
          _FactLine(Icons.school_outlined, '学分/考核', courseInfo),
        if (lesson.grading.isNotEmpty)
          _FactLine(Icons.rule_outlined, '成绩评定', lesson.grading),
        if (lesson.passFail case final available?)
          _FactLine(Icons.checklist_outlined, '可申请合格制', available ? '是' : '否'),
        if (lesson.remark.isNotEmpty)
          _FactLine(Icons.info_outline, '选课备注', lesson.remark),
        if (lesson.scheduleRemark.isNotEmpty)
          _FactLine(Icons.notes_outlined, '排课备注', lesson.scheduleRemark),
      ],
    );
  }
}

class _LessonSheet extends StatelessWidget {
  const _LessonSheet({
    required this.course,
    required this.details,
    required this.selectedIds,
    required this.selecting,
    required this.materialUri,
  });

  final ElectionCourse course;
  final Future<List<ElectionLesson>> details;
  final Set<int> selectedIds;
  final bool selecting;
  final Uri? Function(ElectionLesson) materialUri;

  Future<void> _openMaterial(BuildContext context, Uri destination) async {
    try {
      if (await launchUrl(destination, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      // Fall through to the local error if the platform has no browser.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('未能打开教务教学材料。')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = _CourseName.parse(course.name);
    return FutureBuilder<List<ElectionLesson>>(
      future: details,
      builder: (context, snapshot) => CustomScrollView(
        key: const ValueKey('lesson-sheet-scroll'),
        shrinkWrap: true,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('教学班', style: theme.textTheme.labelLarge),
                      ),
                      IconButton(
                        tooltip: '关闭教学班',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Text(
                    name.primary,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (name.secondary.isNotEmpty)
                    Text(
                      name.secondary,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (!selecting) ...[
                    const SizedBox(height: 10),
                    const _ElectionTag('预览期间不开放选课'),
                  ],
                ],
              ),
            ),
          ),
          if (snapshot.connectionState != ConnectionState.done)
            const SliverToBoxAdapter(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (snapshot.hasError || snapshot.data == null)
            SliverToBoxAdapter(
              child: _PageNotice(
                icon: Icons.cloud_off_outlined,
                title: '教学班加载失败',
                message: _errorText(snapshot.error ?? '无数据'),
              ),
            )
          else if (snapshot.data!.isEmpty)
            const SliverToBoxAdapter(
              child: _PageNotice(icon: Icons.inbox_outlined, title: '暂无可选教学班'),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              sliver: SliverList.separated(
                itemCount: snapshot.data!.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, index) {
                  final lesson = snapshot.data![index];
                  final selected = selectedIds.contains(lesson.id);
                  final packed = (lesson.coursePackId ?? 0) > 0;
                  final link = materialUri(lesson);
                  return Card.outlined(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lesson.code.isEmpty
                                ? '教学班 ${index + 1}'
                                : lesson.code,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _LessonFacts(lesson),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 8,
                            runSpacing: 3,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _ElectionTag(
                                selected
                                    ? '已选'
                                    : packed
                                    ? '打包课程'
                                    : '待选课',
                                emphasized: selected,
                              ),
                              if (link != null)
                                TextButton.icon(
                                  onPressed: () => _openMaterial(context, link),
                                  icon: const Icon(Icons.open_in_new, size: 16),
                                  label: const Text('查看教学材料'),
                                ),
                              if (selecting && !selected && !packed)
                                FilledButton.tonal(
                                  onPressed: () =>
                                      Navigator.pop(context, lesson),
                                  child: const Text('选课'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          SliverToBoxAdapter(
            child: SizedBox(height: MediaQuery.paddingOf(context).bottom),
          ),
        ],
      ),
    );
  }
}

class _EnrolledCard extends StatelessWidget {
  const _EnrolledCard({
    required this.lesson,
    required this.pending,
    required this.usesWish,
    this.onWish,
    this.onDrop,
  });

  final ElectionLesson lesson;
  final bool pending;
  final bool usesWish;
  final VoidCallback? onWish;
  final VoidCallback? onDrop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final single = (lesson.coursePackId ?? 0) == 0;
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _CourseName.parse(lesson.courseName).primary,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            if (lesson.code.isNotEmpty || pending || lesson.wish != null)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 3),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (lesson.code.isNotEmpty)
                      Text(lesson.code, style: theme.textTheme.bodySmall),
                    if (pending) const _ElectionTag('待筛选'),
                    if (lesson.wish case final value?)
                      _ElectionTag('意愿值 $value'),
                  ],
                ),
              ),
            _LessonFacts(lesson),
            if (single)
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 4,
                  children: [
                    if (usesWish)
                      TextButton(onPressed: onWish, child: const Text('修改意愿值')),
                    TextButton(
                      onPressed: onDrop,
                      style: TextButton.styleFrom(
                        foregroundColor: theme.colorScheme.error,
                      ),
                      child: const Text('退课'),
                    ),
                  ],
                ),
              )
            else
              const _ElectionTag('打包课程'),
          ],
        ),
      ),
    );
  }
}
