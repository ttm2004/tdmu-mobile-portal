import 'package:flutter/material.dart';

import '../../../services/api_client.dart';
import '../../../widgets/tuition_lock_guard.dart';
import 'student_curriculum_screen.dart';
import 'student_evaluation_screen.dart';
import 'student_exam_schedule_screen.dart';
import 'student_grades_screen.dart';
import 'student_my_subjects_screen.dart';
import 'student_profile_screen.dart';
import 'student_register_subject_screen.dart';
import 'student_semester_timetable_screen.dart';
import 'student_timetable_screen.dart';
import 'student_tuition_screen.dart';
import '../../../screens/notifications_screen.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  Map<String, dynamic>? _student;
  Map<String, dynamic>? _stats;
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
      // Gọi song song: thông tin SV + stats dashboard
      final results = await Future.wait([
        widget.apiClient.studentMe(),
        widget.apiClient.studentDashboardStats().catchError((_) => <String, dynamic>{}),
      ]);
      if (mounted) {
        setState(() {
          _student = results[0] as Map<String, dynamic>;
          _stats = results[1] as Map<String, dynamic>;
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
        appBar: AppBar(title: const Text('Cổng sinh viên')),
        body: _ErrorView(message: _error!, onRetry: _load),
      );
    }

    final s = _student ?? {};
    final name = '${s['full_name'] ?? 'Sinh viên'}';
    final code = '${s['student_code'] ?? ''}';
    final major = '${s['major_name'] ?? ''}';
    final faculty = '${s['faculty_name'] ?? ''}';
    final cls = '${s['class_name'] ?? ''}';
    final status = '${s['academic_status'] ?? 'Đang học'}';

    // Stats
    final regCount = int.tryParse('${_stats?['reg_count'] ?? 0}') ?? 0;
    final doneCount = int.tryParse('${_stats?['done_count'] ?? 0}') ?? 0;
    final avgScore = _stats?['avg_score'];
    final semester = _stats?['semester'] as Map<String, dynamic>?;
    final regOpen = _stats?['reg_open'] == true;
    final regEnd = _stats?['reg_end']?.toString();
    final notifications = (_stats?['notifications'] as List? ?? []).cast<Map<String, dynamic>>();
    final totalCredits = int.tryParse('${s['total_credits'] ?? 0}') ?? 0;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // ── Hero Header ──────────────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF1565C0), Color(0xFF0D47A1)],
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
                            name.isNotEmpty ? name.characters.first.toUpperCase() : 'S',
                            style: const TextStyle(fontSize: 26, color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('Xin chào,',
                                style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12)),
                              Text(name,
                                style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                              if (code.isNotEmpty)
                                Text(code, style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 13)),
                              if (cls.isNotEmpty)
                                Text(cls, style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 12)),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.green.withOpacity(0.3),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: Colors.green.shade300),
                                ),
                                child: Text(status,
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            title: const Text('Cổng sinh viên'),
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

                // ── Thông tin khoa ───────────────────────────────────────
                if (faculty.isNotEmpty || major.isNotEmpty) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (faculty.isNotEmpty) _InfoChip(Icons.business, faculty),
                      if (major.isNotEmpty) _InfoChip(Icons.school_rounded, major),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],

                // ── Stats cards (giống PHP dashboard) ───────────────────
                Row(
                  children: [
                    Expanded(child: _StatCard(
                      label: 'Môn đang học', value: '$regCount',
                      icon: Icons.menu_book_rounded, color: const Color(0xFF1565C0))),
                    const SizedBox(width: 8),
                    Expanded(child: _StatCard(
                      label: 'Môn hoàn thành', value: '$doneCount',
                      icon: Icons.check_circle_rounded, color: Colors.green.shade700)),
                    const SizedBox(width: 8),
                    Expanded(child: _StatCard(
                      label: 'Điểm TB',
                      value: avgScore != null ? double.tryParse('$avgScore')?.toStringAsFixed(2) ?? '--' : '--',
                      icon: Icons.stars_rounded,
                      color: _gpaColor(avgScore))),
                  ],
                ),
                const SizedBox(height: 8),
                // Hàng 2: Tổng tín chỉ (giống PHP stat card thứ 4)
                if (totalCredits > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [BoxShadow(color: Colors.indigo.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 3))],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: Colors.indigo.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: const Icon(Icons.book_rounded, color: Colors.indigo, size: 18),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('$totalCredits TC',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo)),
                            const Text('Tổng tín chỉ chương trình', style: TextStyle(fontSize: 10, color: Colors.grey)),
                          ],
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),

                // ── Banner học kỳ + đăng ký (giống PHP) ─────────────────
                if (semester != null)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: regOpen ? Colors.green.shade50 : Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: regOpen ? Colors.green.shade200 : Colors.orange.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          regOpen ? Icons.lock_open_rounded : Icons.lock_rounded,
                          color: regOpen ? Colors.green.shade700 : Colors.orange.shade700,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${semester['semester_name'] ?? ''} ${semester['school_year'] ?? ''}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: regOpen ? Colors.green.shade800 : Colors.orange.shade800,
                                ),
                              ),
                              Text(
                                regOpen
                                    ? 'Đang mở đăng ký • Hạn: ${_fmtDate(regEnd ?? '')}'
                                    : 'Chưa mở đăng ký học phần',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: regOpen ? Colors.green.shade700 : Colors.orange.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (regOpen)
                          FilledButton(
                            onPressed: () => _push(StudentRegisterSubjectScreen(apiClient: widget.apiClient)),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.green.shade700,
                              minimumSize: const Size(80, 36),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            child: const Text('Đăng ký', style: TextStyle(fontSize: 12)),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),

                // ── Feature grid ─────────────────────────────────────────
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
                      color: const Color(0xFF1565C0),
                      onTap: () => _push(StudentProfileScreen(apiClient: widget.apiClient))),
                    _FeatureTile(icon: Icons.app_registration_rounded, label: 'Đăng ký HP',
                      color: const Color(0xFF6A1B9A),
                      onTap: () => _push(StudentRegisterSubjectScreen(apiClient: widget.apiClient),
                        requiresTuitionCheck: true)),
                    _FeatureTile(icon: Icons.menu_book_rounded, label: 'Môn của tôi',
                      color: const Color(0xFF00695C),
                      onTap: () => _push(StudentMySubjectsScreen(apiClient: widget.apiClient),
                        requiresTuitionCheck: true)),
                    _FeatureTile(icon: Icons.calendar_month_rounded, label: 'TKB tuần',
                      color: const Color(0xFFE65100),
                      onTap: () => _push(StudentTimetableScreen(apiClient: widget.apiClient),
                        requiresTuitionCheck: true)),
                    _FeatureTile(icon: Icons.view_week_rounded, label: 'TKB học kỳ',
                      color: const Color(0xFF558B2F),
                      onTap: () => _push(StudentSemesterTimetableScreen(apiClient: widget.apiClient),
                        requiresTuitionCheck: true)),
                    _FeatureTile(icon: Icons.event_available_rounded, label: 'Lịch thi',
                      color: const Color(0xFFC62828),
                      onTap: () => _push(StudentExamScheduleScreen(apiClient: widget.apiClient),
                        requiresTuitionCheck: true)),
                    _FeatureTile(icon: Icons.fact_check_rounded, label: 'Điểm',
                      color: const Color(0xFF1565C0),
                      onTap: () => _push(StudentGradesScreen(apiClient: widget.apiClient),
                        requiresTuitionCheck: true)),
                    _FeatureTile(icon: Icons.account_tree_rounded, label: 'CTĐT',
                      color: const Color(0xFF4527A0),
                      onTap: () => _push(StudentCurriculumScreen(apiClient: widget.apiClient))),
                    _FeatureTile(icon: Icons.payments_rounded, label: 'Học phí',
                      color: const Color(0xFF2E7D32),
                      onTap: () => _push(StudentTuitionScreen(apiClient: widget.apiClient))),
                    _FeatureTile(icon: Icons.rate_review_rounded, label: 'Đánh giá',
                      color: const Color(0xFFAD1457),
                      onTap: () => _push(StudentEvaluationScreen(apiClient: widget.apiClient))),
                  ],
                ),

                // ── Thông báo mới nhất (giống PHP dashboard) ─────────────
                if (notifications.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Thông báo mới nhất',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      TextButton(
                        onPressed: () {},
                        child: const Text('Xem tất cả'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...notifications.map((n) => _NotificationItem(notif: n)),
                ],

                const SizedBox(height: 16),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Color _gpaColor(dynamic v) {
    if (v == null) return Colors.grey;
    final d = double.tryParse('$v') ?? 0;
    if (d >= 7) return Colors.green.shade700;
    if (d >= 5) return Colors.orange.shade700;
    return Colors.red.shade700;
  }

  String _fmtDate(String d) {
    if (d.isEmpty) return '--';
    try {
      final dt = DateTime.parse(d);
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) { return d; }
  }

  // Màn hình cần kiểm tra khóa học phí (giống web)
  // Dùng boolean flag thay vì runtimeType.toString() để tránh vỡ khi build
  // release với --obfuscate (obfuscation đổi tên class thành A, B, C...).
  void _push(Widget screen, {bool requiresTuitionCheck = false}) {
    final tuitionScreen = StudentTuitionScreen(apiClient: widget.apiClient);

    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => requiresTuitionCheck
          ? TuitionLockGuard(
              apiClient: widget.apiClient,
              onViewTuition: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => tuitionScreen),
              ),
              child: screen,
            )
          : screen,
    ));
  }
}

// ── Widgets ──────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, required this.icon, required this.color});
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: color.withOpacity(0.12), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
          Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 6)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.grey.shade600),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
        ],
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({required this.icon, required this.label, required this.color, required this.onTap});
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
                decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, size: 24, color: color),
              ),
              const SizedBox(height: 8),
              Text(label, textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationItem extends StatelessWidget {
  const _NotificationItem({required this.notif});
  final Map<String, dynamic> notif;

  @override
  Widget build(BuildContext context) {
    final title = '${notif['title'] ?? ''}';
    final content = '${notif['content'] ?? ''}';
    final createdAt = notif['created_at']?.toString() ?? '';
    String dateStr = '';
    try {
      final dt = DateTime.parse(createdAt);
      dateStr = '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {}

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF1565C0).withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.notifications_rounded, size: 18, color: Color(0xFF1565C0)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  content.replaceAll(RegExp(r'<[^>]*>'), ''),
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                ),
                if (dateStr.isNotEmpty)
                  Text(dateStr, style: TextStyle(fontSize: 10, color: Colors.grey.shade400)),
              ],
            ),
          ),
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
