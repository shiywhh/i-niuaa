// Engine | Flutter 3.x / Dart 3 | lib/ui/election_page.dart
// 学期选课入口、补选/重修目录、未中选、大物实验

import 'package:flutter/material.dart';

import '../core/current_semester.dart';
import '../core/models.dart';
import '../core/session.dart';
import 'edge_to_edge.dart';
import 'phyexp_page.dart';
import 'semester_election_screen.dart';

class ElectionsPage extends StatelessWidget {
  const ElectionsPage({super.key, this.active = true});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              dividerColor: Colors.black12,
              labelColor: Theme.of(context).colorScheme.primary,
              unselectedLabelColor: Colors.black54,
              indicatorColor: Theme.of(context).colorScheme.primary,
              tabs: const [
                Tab(text: '学期选课'),
                Tab(text: '补选/重修'),
                Tab(text: '未中选'),
                Tab(text: '大物实验'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                SemesterElectionScreen(active: active),
                const ElectCatalogScreen(),
                const ElectBinScreen(),
                const PhyExpScreen(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// 补选/重修：全部通选课目录 + 搜索
// ============================================================

class ElectCatalogScreen extends StatefulWidget {
  const ElectCatalogScreen({super.key});

  @override
  State<ElectCatalogScreen> createState() => _ElectCatalogScreenState();
}

class _ElectCatalogScreenState extends State<ElectCatalogScreen> {
  List<ElectiveCourse>? _courses;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final c = await Session.I.guard(Session.I.eams.electCatalog);
      setState(() => _courses = c);
    } catch (e) {
      setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final courses = _courses;
    if (_error != null) return _retry(_error!, _load);
    if (courses == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final q = _query.trim();
    final filtered = q.isEmpty
        ? courses
        : courses
              .where(
                (c) =>
                    c.name.contains(q) ||
                    c.teachers.contains(q) ||
                    c.no.contains(q) ||
                    c.courseTypeName.contains(q),
              )
              .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            decoration: const InputDecoration(
              hintText: '搜索课程名 / 教师 / 课程序号 / 类别',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '共 ${filtered.length} 门',
              style: const TextStyle(fontSize: 12, color: Colors.black45),
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('没有匹配的课程'))
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                    10, 10, 10, 10 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) => _card(filtered[i]),
                ),
        ),
      ],
    );
  }

  Widget _card(ElectiveCourse c) => Card(
    margin: const EdgeInsets.symmetric(vertical: 4),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  c.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${c.credits} 学分',
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${c.no} · ${c.courseTypeName} · ${c.campusName}',
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
          if (c.teachers.isNotEmpty)
            Text(
              '教师：${c.teachers}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          if (c.teachClassName.isNotEmpty)
            Text(
              c.teachClassName,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          if (c.timeDigests.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                c.timeDigests.join('；'),
                style: const TextStyle(fontSize: 12, color: Color(0xFF0A66C2)),
              ),
            ),
          const SizedBox(height: 4),
          Text(
            '已选 ${c.stdCount} / 上限 ${c.limitCount}',
            style: TextStyle(
              fontSize: 12,
              color:
                  int.tryParse(c.stdCount) != null &&
                      int.tryParse(c.limitCount) != null &&
                      int.parse(c.stdCount) >= int.parse(c.limitCount)
                  ? Colors.red
                  : Colors.green,
            ),
          ),
        ],
      ),
    ),
  );
}

/// 未中选课程：stdCourseTakeBin!search.action 的真实网格数据
class ElectBinScreen extends StatefulWidget {
  const ElectBinScreen({super.key});

  @override
  State<ElectBinScreen> createState() => _ElectBinScreenState();
}

class _ElectBinScreenState extends State<ElectBinScreen> {
  List<CourseBinRecord>? _records;
  List<Semester> _semesters = const [];
  String? _semId; // null = 当前学期
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  /// 先拿学期列表并默认选当前学期，再查未中选
  Future<void> _init() async {
    await _loadSemesters();
    if (!mounted) return;
    // 默认选中当前学期（与课表页一致）；不在列表时回落第一项。
    // 最多等 8s：新装首启课表还没写入 tt_cur_sem
    final cur = await CurrentSemester.id(timeout: const Duration(seconds: 8));
    _semId ??= _semesters.isNotEmpty
        ? (_semesters.any((s) => s.id == cur) ? cur : _semesters.first.id)
        : null;
    await _load();
  }

  Future<void> _loadSemesters() async {
    try {
      final s = await Session.I.guard(Session.I.eams.semesters);
      if (mounted) setState(() => _semesters = s);
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final v = await Session.I.guard(
        () => Session.I.eams.courseTakeBin(semesterId: _semId),
      );
      if (mounted) setState(() => _records = v);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final records = _records;
    if (_error != null) return _retry(_error!, _load);
    if (records == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        if (_semesters.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: DropdownButtonFormField<String>(
              key: ValueKey(_semId),
              initialValue: _semId,
              decoration: const InputDecoration(
                labelText: '学年学期',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              isExpanded: true,
              items: _semesters
                  .map(
                    (s) => DropdownMenuItem(
                      value: s.id,
                      child: Text(s.name, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v == null || v == _semId) return;
                setState(() => _semId = v);
                _load();
              },
            ),
          ),
        Expanded(child: _buildList(records)),
      ],
    );
  }

  Widget _buildList(List<CourseBinRecord> records) {
    if (records.isEmpty) {
      return const Center(
        child: Text('当前学期没有未中选记录', style: TextStyle(color: Colors.black45)),
      );
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        10, 10, 10, 10 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: records.length,
      itemBuilder: (_, i) {
        final c = records[i];
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        c.courseName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3E0),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        c.status,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF8D5B00),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${c.courseNo} · ${c.courseCode}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                if (c.category.isNotEmpty)
                  Text(
                    '课程类别：${c.category}',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                Text(
                  '选课方式：${c.electWay} · 轮次 ${c.round}'
                  '${c.groupNo.isEmpty ? '' : ' · 组 ${c.groupNo}'}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                if (c.currency.isNotEmpty)
                  Text(
                    '货币值：${c.currency}',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

Widget _retry(String msg, Future<void> Function() load) => PageCenter(
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsets.all(24),
        child: Text(msg, textAlign: TextAlign.center),
      ),
      FilledButton.tonal(onPressed: load, child: const Text('重试')),
    ],
  ),
);
