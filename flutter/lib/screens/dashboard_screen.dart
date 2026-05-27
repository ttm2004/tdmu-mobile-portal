import 'package:flutter/material.dart';

import '../modules/student/student_module.dart';
import '../modules/teacher/teacher_module.dart';
import '../models/app_user.dart';
import '../services/api_client.dart';
import 'login_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.apiClient,
    required this.user,
  });

  final ApiClient apiClient;
  final AppUser user;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // Môn học trong tuần này
  List<Map<String, dynamic>> _weekSubjects = [];
  bool _loadingWeek = false;

  @override
  void initState() {
    super.initState();
    _loadWeekSchedule();
  }

  Future<void> _loadWeekSchedule() async {
    setState(() => _loadingWeek = true);
    try {
      List<dynamic> rows = [];
      if (widget.user.role == 'student') {
        rows = await widget.apiClient.mySubjects();
      } else if (widget.user.role == 'teacher') {
        rows = await widget.apiClient.myTeacherCourses();
      }

      final now = DateTime.now();
      // Đầu tuần (Thứ 2)
      final weekStart = now.subtract(Duration(days: now.weekday - 1));
      final weekEnd = weekStart.add(const Duration(days: 6));

      final weekSubs = <Map<String, dynamic>>[];
      for (final r in rows.cast<Map<String, dynamic>>()) {
        // Kiểm tra trạng thái
        final st = '${r['enrollment_status'] ?? r['status'] ?? ''}';
        if (widget.user.role == 'student') {
          if (st != 'registered' && st != 'auto_enrolled' && st != 'completed') continue;
        }

        // Kiểm tra ngày học có trong tuần này không
        final start = DateTime.tryParse('${r['start_date'] ?? ''}');
        final end   = DateTime.tryParse('${r['end_date'] ?? ''}');
        if (start != null && weekEnd.isBefore(start)) continue;
        if (end   != null && weekStart.isAfter(end))  continue;

        // Kiểm tra có lịch trong tuần (day_sessions)
        final ds = '${r['day_sessions'] ?? ''}';
        if (ds.isEmpty) continue;

        weekSubs.add(r);
      }

      if (mounted) setState(() { _weekSubjects = weekSubs; _loadingWeek = false; });
    } catch (_) {
      if (mounted) setState(() => _loadingWeek = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final modules = _modulesForRole(widget.user.role);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Hero AppBar
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [cs.primary, const Color(0xFF0D47A1)],
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 48),
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: Colors.white.withOpacity(0.25),
                              child: Text(
                                widget.user.fullName.isNotEmpty
                                    ? widget.user.fullName.characters.first.toUpperCase()
                                    : 'U',
                                style: const TextStyle(
                                  fontSize: 22,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Xin chào,',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.8),
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    widget.user.fullName.isEmpty
                                        ? widget.user.username
                                        : widget.user.fullName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Container(
                                    margin: const EdgeInsets.only(top: 4),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      widget.user.roleLabel,
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Đăng xuất',
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Đăng xuất'),
                      content: const Text('Bạn có chắc muốn đăng xuất không?'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Hủy')),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          style: FilledButton.styleFrom(
                              minimumSize: const Size(80, 40)),
                          child: const Text('Đăng xuất'),
                        ),
                      ],
                    ),
                  );
                  if (confirm != true || !context.mounted) return;
                  await widget.apiClient.logout();
                  if (!context.mounted) return;
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(
                        builder: (_) =>
                            LoginScreen(apiClient: widget.apiClient)),
                    (_) => false,
                  );
                },
                icon: const Icon(Icons.logout),
              ),
            ],
          ),

          // Content
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 4),

                // ── Banner lịch học tuần này ──────────────────────────
                if (!_loadingWeek) _buildWeekBanner(context),
                if (_loadingWeek)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: LinearProgressIndicator(),
                  ),

                const SizedBox(height: 12),
                Text(
                  'Phân hệ chức năng',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade700,
                      ),
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: modules.length,
                  gridDelegate:
                      const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 240,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 160, // chiều cao cố định, không dùng ratio
                  ),
                  itemBuilder: (context, index) {
                    final m = modules[index];
                    return _ModuleCard(
                      module: m,
                      onTap: () => _openModule(context, m.key),
                    );
                  },
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  /// Banner lịch học tuần này — chỉ hiện khi có môn
  Widget _buildWeekBanner(BuildContext context) {
    if (_weekSubjects.isEmpty) return const SizedBox.shrink();

    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 6));

    // Nhóm theo ngày trong tuần
    final byDay = <int, List<Map<String, dynamic>>>{};
    for (final s in _weekSubjects) {
      final ds = '${s['day_sessions'] ?? ''}';
      for (final p in ds.split(',')) {
        final kv = p.trim().split(':');
        if (kv.length == 2) {
          final day = int.tryParse(kv[0]);
          if (day != null) byDay.putIfAbsent(day, () => []).add(s);
        }
      }
    }

    // Hôm nay có môn không
    final todayPhpDay = now.weekday + 1; // Mon=1→2, ..., Sun=7→8
    final todayPhpDayFixed = now.weekday == 7 ? 8 : now.weekday + 1;
    final todaySubs = byDay[todayPhpDayFixed] ?? [];
    final hasTodayClass = todaySubs.isNotEmpty;

    final isStudent = widget.user.role == 'student';
    final label = isStudent ? 'môn học' : 'lớp giảng dạy';
    final icon = isStudent ? Icons.menu_book_rounded : Icons.co_present_rounded;
    final color = hasTodayClass ? const Color(0xFF1565C0) : Colors.green.shade700;

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                hasTodayClass
                    ? 'Hôm nay bạn có ${todaySubs.length} $label'
                    : 'Tuần này có ${_weekSubjects.length} $label',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: color),
              ),
            ),
            // Số ngày có lịch trong tuần
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${byDay.length} ngày',
                style: TextStyle(
                    fontSize: 11,
                    color: color,
                    fontWeight: FontWeight.w600),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          // Danh sách môn hôm nay hoặc tóm tắt tuần
          if (hasTodayClass) ...[
            ...todaySubs.take(3).map((s) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                Container(
                  width: 6, height: 6,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${s['subject_name'] ?? s['subject_name'] ?? ''}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if ('${s['room'] ?? ''}'.isNotEmpty)
                  Text('P.${s['room']}',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
              ]),
            )),
            if (todaySubs.length > 3)
              Text('... và ${todaySubs.length - 3} môn khác',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
          ] else ...[
            // Tóm tắt các ngày có lịch trong tuần
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final phpDay in [2, 3, 4, 5, 6, 7, 8])
                  if (byDay.containsKey(phpDay))
                    _DayChip(
                      day: _phpDayLabel(phpDay),
                      count: byDay[phpDay]!.length,
                      isToday: phpDay == todayPhpDayFixed,
                      color: color,
                    ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Text(
            '${_fmtDate(weekStart)} – ${_fmtDate(weekEnd)}',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  String _phpDayLabel(int phpDay) {
    const m = {2: 'T2', 3: 'T3', 4: 'T4', 5: 'T5', 6: 'T6', 7: 'T7', 8: 'CN'};
    return m[phpDay] ?? 'N$phpDay';
  }

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  void _openModule(BuildContext context, String key) {
    final screen = switch (key) {
      'student' => StudentModuleScreen(apiClient: widget.apiClient),
      'teacher' => TeacherModuleScreen(apiClient: widget.apiClient),
      _ => StudentModuleScreen(apiClient: widget.apiClient),
    };
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  List<_ModuleItem> _modulesForRole(String role) {
    return switch (role) {
      'student' => const [
          _ModuleItem('student', Icons.school_rounded, 'Cổng sinh viên',
              'Hồ sơ, đăng ký học phần, điểm, học phí', Color(0xFF1565C0)),
        ],
      'teacher' => const [
          _ModuleItem('teacher', Icons.co_present_rounded, 'Cổng giảng viên',
              'Lớp giảng dạy, thời khóa biểu, nhập điểm', Color(0xFF2E7D32)),
        ],
      _ => const [
          _ModuleItem('student', Icons.school_rounded, 'Cổng sinh viên',
              'Hồ sơ, đăng ký học phần, điểm, học phí', Color(0xFF1565C0)),
          _ModuleItem('teacher', Icons.co_present_rounded, 'Cổng giảng viên',
              'Lớp giảng dạy, thời khóa biểu, nhập điểm', Color(0xFF2E7D32)),
        ],
    };
  }
}

// ── Widgets ───────────────────────────────────────────────────────────────────

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.day,
    required this.count,
    required this.isToday,
    required this.color,
  });
  final String day;
  final int count;
  final bool isToday;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isToday ? color : color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(
          day,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: isToday ? Colors.white : color,
          ),
        ),
        const SizedBox(width: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: BoxDecoration(
            color: isToday ? Colors.white.withOpacity(0.3) : color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: isToday ? Colors.white : color,
            ),
          ),
        ),
      ]),
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({required this.module, required this.onTap});
  final _ModuleItem module;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: module.color.withOpacity(0.12),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          // Dùng Column không có Spacer — tránh overflow khi title dài 2 dòng
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: module.color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(module.icon, size: 26, color: module.color),
              ),
              const SizedBox(height: 10),
              Text(
                module.title,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                module.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    'Truy cập',
                    style: TextStyle(
                        fontSize: 12,
                        color: module.color,
                        fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward_rounded,
                      size: 14, color: module.color),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModuleItem {
  const _ModuleItem(
      this.key, this.icon, this.title, this.description, this.color);
  final String key;
  final IconData icon;
  final String title;
  final String description;
  final Color color;
}
