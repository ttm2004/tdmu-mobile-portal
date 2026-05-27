import 'package:flutter/material.dart';

import '../../../services/api_client.dart';
import '../../../screens/notifications_screen.dart';
import 'teacher_evaluation_screen.dart';
import 'teacher_exam_schedule_screen.dart';
import 'teacher_export_students_screen.dart';
import 'teacher_grades_screen.dart';
import 'teacher_my_courses_screen.dart';
import 'teacher_profile_screen.dart';
import 'teacher_timetable_screen.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  Map<String, dynamic>? _teacher;
  List<Map<String, dynamic>> _courses = [];
  List<Map<String, dynamic>> _gradeWindows = []; // lớp đang mở nhập điểm
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        widget.apiClient.teacherMe(),
        widget.apiClient.myTeacherCourses(),
        widget.apiClient.myGradeWindows().catchError((_) => <dynamic>[]),
      ]);
      if (mounted) {
        setState(() {
          _teacher = results[0] as Map<String, dynamic>;
          _courses = (results[1] as List).cast<Map<String, dynamic>>();
          _gradeWindows = (results[2] as List).cast<Map<String, dynamic>>();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cổng giảng viên')),
        body: _ErrorView(message: _error!, onRetry: _load),
      );
    }

    final t = _teacher ?? {};
    final name = '${t['full_name'] ?? 'Giảng viên'}';
    final code = '${t['teacher_code'] ?? ''}';
    final degree = '${t['degree'] ?? ''}';
    final faculty = '${t['faculty_name'] ?? ''}';
    final specialization = '${t['specialization'] ?? ''}';
    final email = '${t['email'] ?? ''}';

    final totalCourses = _courses.length;
    final totalStudents = _courses.fold<int>(
        0, (sum, c) => sum + (int.tryParse('${c['current_students'] ?? 0}') ?? 0));

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Header
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF2E7D32), Color(0xFF1B5E20)],
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 60, 20, 16),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 36,
                          backgroundColor: Colors.white.withOpacity(0.2),
                          child: Text(
                            name.isNotEmpty ? name.characters.first.toUpperCase() : 'T',
                            style: const TextStyle(fontSize: 26, color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(name,
                                style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                              if (code.isNotEmpty)
                                Text(code, style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 13)),
                              if (degree.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(degree,
                                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                                ),
                              ],
                              if (faculty.isNotEmpty)
                                Text(faculty, style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 12),
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                              if (email.isNotEmpty)
                                Text(email, style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 11),
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            backgroundColor: const Color(0xFF2E7D32),
            title: const Text('Cổng giảng viên'),
            actions: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined),
                tooltip: 'Thông báo',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => NotificationsScreen(apiClient: widget.apiClient)),
                ),
              ),
              IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
            ],
          ),

          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // ── Grade window alert (giống PHP teacher/index.php) ─────
                if (_gradeWindows.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.lock_open_rounded, color: Colors.green, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Phòng ĐT đang mở nhập điểm cho ${_gradeWindows.length} lớp học phần',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.green.shade800),
                              ),
                              if (_gradeWindows.isNotEmpty)
                                Text(
                                  'Hạn gần nhất: ${_fmtDate(_gradeWindows.first['effective_open_until']?.toString() ?? '')}',
                                  style: TextStyle(fontSize: 12, color: Colors.green.shade700),
                                ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => _push(TeacherGradesScreen(apiClient: widget.apiClient)),
                          style: TextButton.styleFrom(foregroundColor: Colors.green.shade700),
                          child: const Text('Nhập điểm'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Stats
                Row(
                  children: [
                    Expanded(child: _StatCard(
                      label: 'Lớp HP', value: '$totalCourses',
                      icon: Icons.class_rounded, color: const Color(0xFF1565C0))),
                    const SizedBox(width: 10),
                    Expanded(child: _StatCard(
                      label: 'Sinh viên', value: '$totalStudents',
                      icon: Icons.people_rounded, color: const Color(0xFF2E7D32))),
                    if (specialization.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Expanded(child: _StatCard(
                        label: 'Chuyên ngành', value: specialization,
                        icon: Icons.science_rounded, color: const Color(0xFF6A1B9A),
                        small: true)),
                    ],
                  ],
                ),
                const SizedBox(height: 16),

                // Features
                Text('Chức năng',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.9,
                  children: [
                    _FeatureTile(icon: Icons.person_rounded, label: 'Hồ sơ',
                      color: const Color(0xFF2E7D32),
                      onTap: () => _push(TeacherProfileScreen(apiClient: widget.apiClient))),
                    _FeatureTile(icon: Icons.school_rounded, label: 'Lớp của tôi',
                      color: const Color(0xFF1565C0),
                      onTap: () => _push(TeacherMyCoursesScreen(apiClient: widget.apiClient))),
                    _FeatureTile(icon: Icons.calendar_month_rounded, label: 'Thời khóa biểu',
                      color: const Color(0xFFE65100),
                      onTap: () => _push(TeacherTimetableScreen(apiClient: widget.apiClient))),
                    _FeatureTile(icon: Icons.event_available_rounded, label: 'Lịch thi',
                      color: const Color(0xFFC62828),
                      onTap: () => _push(TeacherExamScheduleScreen(apiClient: widget.apiClient))),
                    _FeatureTile(icon: Icons.edit_note_rounded, label: 'Nhập điểm',
                      color: const Color(0xFF4527A0),
                      onTap: () => _push(TeacherGradesScreen(apiClient: widget.apiClient))),
                    _FeatureTile(icon: Icons.rate_review_rounded, label: 'Đánh giá',
                      color: const Color(0xFFAD1457),
                      onTap: () => _push(TeacherEvaluationScreen(apiClient: widget.apiClient))),
                    _FeatureTile(icon: Icons.download_rounded, label: 'Xuất DS',
                      color: const Color(0xFF00695C),
                      onTap: () => _push(TeacherExportStudentsScreen(apiClient: widget.apiClient))),
                  ],
                ),

                // Recent courses
                if (_courses.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Lớp học phần hiện tại',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      TextButton(
                        onPressed: () => _push(TeacherMyCoursesScreen(apiClient: widget.apiClient)),
                        child: const Text('Xem tất cả'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ..._courses.take(5).map((c) {
                    final sectionId = int.tryParse('${c['id']}') ?? 0;
                    final gradeOpen = _gradeWindows.any(
                      (w) => int.tryParse('${w['id']}') == sectionId);
                    return _CourseCard(
                      course: c,
                      gradeWindowOpen: gradeOpen,
                      onGrade: () => _push(TeacherGradesScreen(
                        apiClient: widget.apiClient,
                        preselectedSectionId: sectionId,
                      )),
                    );
                  }),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }

  void _push(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  String _fmtDate(String d) {
    if (d.isEmpty) return '--';
    try {
      final dt = DateTime.parse(d);
      return '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) { return d; }
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.small = false,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: color.withOpacity(0.1), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                  style: TextStyle(
                    fontSize: small ? 12 : 20,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
                Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 24, color: color),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, required this.onGrade, this.gradeWindowOpen = false});
  final Map<String, dynamic> course;
  final VoidCallback onGrade;
  final bool gradeWindowOpen;

  @override
  Widget build(BuildContext context) {
    final current = int.tryParse('${course['current_students'] ?? 0}') ?? 0;
    final max = int.tryParse('${course['max_students'] ?? 0}') ?? 0;
    final pct = max > 0 ? current / max : 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)],
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFF2E7D32),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${course['subject_name'] ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 2),
                Text('${course['section_code'] ?? ''} • ${course['semester_name'] ?? ''}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: pct.clamp(0.0, 1.0),
                          backgroundColor: Colors.grey.shade200,
                          color: pct > 0.9 ? Colors.red : const Color(0xFF2E7D32),
                          minHeight: 5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('$current/$max SV',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Chỉ hiện nút nhập điểm khi grade window mở (giống PHP)
          if (gradeWindowOpen)
            TextButton(
              onPressed: onGrade,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                foregroundColor: const Color(0xFF2E7D32),
              ),
              child: const Text('Nhập điểm', style: TextStyle(fontSize: 12)),
            )
          else
            Text('Chưa mở điểm',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade400)),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600)),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
              style: FilledButton.styleFrom(minimumSize: const Size(140, 44)),
            ),
          ],
        ),
      ),
    );
  }
}
