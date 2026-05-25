import 'package:flutter/material.dart';

import '../../../services/api_client.dart';

class TeacherMyCoursesScreen extends StatefulWidget {
  const TeacherMyCoursesScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<TeacherMyCoursesScreen> createState() => _TeacherMyCoursesScreenState();
}

class _TeacherMyCoursesScreenState extends State<TeacherMyCoursesScreen> {
  List<Map<String, dynamic>> _courses = [];
  bool _loading = true;
  String? _error;

  List<String> _semesterKeys = [];
  String? _selectedSemKey;

  int? _viewingSectionId;
  String? _viewingSectionName;
  List<Map<String, dynamic>> _sectionStudents = [];
  bool _loadingStudents = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await widget.apiClient.myTeacherCourses();
      final courses = rows.cast<Map<String, dynamic>>();
      final semMap = <String, bool>{};
      for (final c in courses) {
        final key = '${c['school_year'] ?? ''} - ${c['semester_name'] ?? ''}';
        semMap[key] = true;
      }
      final semKeys = semMap.keys.toList();
      if (mounted) {
        setState(() {
          _courses = courses;
          _semesterKeys = semKeys;
          _selectedSemKey = semKeys.isNotEmpty ? semKeys.first : null;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _viewStudents(Map<String, dynamic> course) async {
    final sectionId = int.tryParse('${course['id']}') ?? 0;
    if (sectionId == 0) return;

    // Toggle off if same
    if (_viewingSectionId == sectionId) {
      setState(() { _viewingSectionId = null; _sectionStudents = []; });
      return;
    }

    setState(() {
      _viewingSectionId = sectionId;
      _viewingSectionName = '${course['section_code']} - ${course['subject_name']}';
      _loadingStudents = true;
      _sectionStudents = [];
    });
    try {
      final rows = await widget.apiClient.mySectionStudents(sectionId);
      if (mounted) setState(() { _sectionStudents = rows.cast<Map<String, dynamic>>(); _loadingStudents = false; });
    } catch (e) {
      if (mounted) setState(() { _loadingStudents = false; });
    }
  }

  List<Map<String, dynamic>> get _filteredCourses {
    if (_selectedSemKey == null) return _courses;
    return _courses.where((c) {
      final key = '${c['school_year'] ?? ''} - ${c['semester_name'] ?? ''}';
      return key == _selectedSemKey;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lớp của tôi'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _load)],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _ErrorView(message: _error!, onRetry: _load)
              : _buildBody(),
    );
  }

  Widget _buildBody() {
    final filtered = _filteredCourses;

    return Column(
      children: [
        // Semester filter
        if (_semesterKeys.isNotEmpty)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: DropdownButtonFormField<String>(
              value: _selectedSemKey,
              decoration: InputDecoration(
                labelText: 'Học kỳ',
                prefixIcon: const Icon(Icons.calendar_today_rounded),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              isExpanded: true,
              items: [
                const DropdownMenuItem(value: null, child: Text('Tất cả học kỳ')),
                ..._semesterKeys.map((k) => DropdownMenuItem(value: k, child: Text(k))),
              ],
              onChanged: (v) => setState(() {
                _selectedSemKey = v;
                _viewingSectionId = null;
                _sectionStudents = [];
              }),
            ),
          ),

        // Count
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: const Color(0xFFF5F7FA),
          child: Row(
            children: [
              Text('${filtered.length} lớp học phần',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            ],
          ),
        ),

        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.class_rounded, size: 56, color: Colors.grey.shade300),
                      const SizedBox(height: 12),
                      Text('Chưa được phân công lớp nào',
                        style: TextStyle(color: Colors.grey.shade500)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  itemBuilder: (context, i) {
                    final course = filtered[i];
                    final sectionId = int.tryParse('${course['id']}') ?? 0;
                    final isExpanded = _viewingSectionId == sectionId;

                    return Column(
                      children: [
                        _CourseCard(
                          course: course,
                          isExpanded: isExpanded,
                          onViewStudents: () => _viewStudents(course),
                        ),
                        if (isExpanded)
                          _StudentPanel(
                            sectionName: _viewingSectionName ?? '',
                            students: _sectionStudents,
                            loading: _loadingStudents,
                          ),
                        const SizedBox(height: 10),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.course,
    required this.isExpanded,
    required this.onViewStudents,
  });
  final Map<String, dynamic> course;
  final bool isExpanded;
  final VoidCallback onViewStudents;

  @override
  Widget build(BuildContext context) {
    final current = int.tryParse('${course['current_students'] ?? 0}') ?? 0;
    final max = int.tryParse('${course['max_students'] ?? 0}') ?? 0;
    final pct = max > 0 ? current / max : 0.0;
    final status = '${course['status'] ?? ''}';
    final ds = '${course['day_sessions'] ?? ''}';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(isExpanded ? 0 : 16),
          bottomRight: Radius.circular(isExpanded ? 0 : 16),
        ),
        boxShadow: isExpanded
            ? []
            : [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)],
        border: isExpanded
            ? Border.all(color: const Color(0xFF2E7D32).withOpacity(0.3))
            : null,
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF2E7D32).withOpacity(0.06),
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text('${course['subject_name'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: status == 'open'
                        ? Colors.green.withOpacity(0.1)
                        : Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status == 'open' ? 'Đang mở' : (status == 'closed' ? 'Đã đóng' : status),
                    style: TextStyle(
                      color: status == 'open' ? Colors.green.shade700 : Colors.grey.shade600,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Body
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              children: [
                _DetailLine(Icons.tag, '${course['section_code'] ?? ''} • ${course['semester_name'] ?? ''} ${course['school_year'] ?? ''}'),
                _DetailLine(Icons.room_outlined, 'Phòng: ${course['room'] ?? '-'}'),
                if (ds.isNotEmpty) ...[
                  _DetailLine(Icons.schedule_outlined, _formatDaySessions(ds)),
                ],
                // Ngày bắt đầu → kết thúc
                if ('${course['start_date'] ?? ''}'.isNotEmpty || '${course['end_date'] ?? ''}'.isNotEmpty)
                  _DetailLine(Icons.date_range_rounded,
                    '${_fmtDate('${course['start_date'] ?? ''}')} → ${_fmtDate('${course['end_date'] ?? ''}')}'),
                // Loại môn
                if ('${course['subject_type'] ?? ''}'.isNotEmpty)
                  _DetailLine(Icons.label_rounded, _subjectTypeLabel('${course['subject_type']}')),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: pct.clamp(0.0, 1.0),
                              backgroundColor: Colors.grey.shade200,
                              color: pct > 0.9 ? Colors.red : const Color(0xFF2E7D32),
                              minHeight: 5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text('$current/$max sinh viên',
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2E7D32).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('${course['credits'] ?? ''} TC',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF2E7D32),
                          fontWeight: FontWeight.bold,
                        )),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: onViewStudents,
                      icon: Icon(
                        isExpanded ? Icons.expand_less_rounded : Icons.people_rounded,
                        size: 16,
                      ),
                      label: Text(isExpanded ? 'Ẩn' : 'Xem SV',
                        style: const TextStyle(fontSize: 12)),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDaySessions(String ds) {
    const dayNames = {2: 'T2', 3: 'T3', 4: 'T4', 5: 'T5', 6: 'T6', 7: 'T7', 8: 'CN'};
    const sessionNames = {'sang': 'Sáng', 'chieu': 'Chiều', 'toi': 'Tối'};
    final labels = <String>[];
    for (final p in ds.split(',')) {
      final kv = p.trim().split(':');
      if (kv.length == 2) {
        final day = int.tryParse(kv[0]);
        if (day != null) labels.add('${dayNames[day] ?? 'N$day'} ${sessionNames[kv[1]] ?? kv[1]}');
      }
    }
    final count = labels.length;
    return '${labels.join(', ')}${count > 0 ? ' ($count buổi/tuần)' : ''}';
  }

  String _fmtDate(String d) {
    if (d.isEmpty) return '--';
    try {
      final dt = DateTime.parse(d);
      return '${dt.day.toString().padLeft(2,'0')}/${dt.month.toString().padLeft(2,'0')}/${dt.year}';
    } catch (_) { return d; }
  }

  String _subjectTypeLabel(String t) {
    return switch (t) {
      'required' => 'Loại: Bắt buộc',
      'elective'  => 'Loại: Tự chọn',
      'general'   => 'Loại: Đại cương',
      _           => 'Loại: $t',
    };
  }
}

class _StudentPanel extends StatelessWidget {
  const _StudentPanel({
    required this.sectionName,
    required this.students,
    required this.loading,
  });
  final String sectionName;
  final List<Map<String, dynamic>> students;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF0F7F0),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
        border: Border.all(color: const Color(0xFF2E7D32).withOpacity(0.3)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                const Icon(Icons.people_rounded, size: 16, color: Color(0xFF2E7D32)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Danh sách sinh viên',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF2E7D32))),
                ),
                if (!loading)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2E7D32).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('${students.length} SV',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF2E7D32), fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
          ),
          if (loading)
            const Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())
          else if (students.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Chưa có sinh viên nào đăng ký',
                style: TextStyle(color: Colors.grey.shade500)),
            )
          else
            ...students.asMap().entries.map((e) {
              final sv = e.value;
              final total = double.tryParse('${sv['total_score'] ?? ''}');
              final letter = '${sv['letter_grade'] ?? ''}';
              final passed = total != null && total >= 5;

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: Colors.green.shade100)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: const Color(0xFF2E7D32).withOpacity(0.1),
                      child: Text('${e.key + 1}',
                        style: const TextStyle(fontSize: 10, color: Color(0xFF2E7D32), fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${sv['full_name'] ?? ''}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                          Row(
                            children: [
                              Text('${sv['student_code'] ?? ''} • ${sv['class_name'] ?? ''}',
                                style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                              if ('${sv['gender'] ?? ''}'.isNotEmpty) ...[
                                Text(' • ', style: TextStyle(fontSize: 11, color: Colors.grey.shade400)),
                                Text('${sv['gender'] ?? ''}',
                                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                              ],
                            ],
                          ),
                          if ('${sv['register_date'] ?? ''}'.isNotEmpty)
                            Text('ĐK: ${_fmtRegDate('${sv['register_date']}')}',
                              style: TextStyle(fontSize: 10, color: Colors.grey.shade400)),
                        ],
                      ),
                    ),
                    if (total != null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(total.toStringAsFixed(2),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: passed ? Colors.green.shade700 : Colors.red.shade700,
                            )),
                          if (letter.isNotEmpty)
                            Text(letter,
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                        ],
                      )
                    else
                      Text('--', style: TextStyle(color: Colors.grey.shade400)),
                  ],
                ),
              );
            }),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  static String _fmtRegDate(String d) {
    if (d.isEmpty) return '';
    try {
      final dt = DateTime.parse(d);
      return '${dt.day.toString().padLeft(2,'0')}/${dt.month.toString().padLeft(2,'0')}/${dt.year}';
    } catch (_) { return d; }
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 14, color: Colors.grey.shade400),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: TextStyle(fontSize: 12, color: Colors.grey.shade700))),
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
            Icon(Icons.cloud_off_rounded, size: 56, color: Colors.grey.shade300),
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
