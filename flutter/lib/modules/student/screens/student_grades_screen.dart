import 'package:flutter/material.dart';

import '../../../services/api_client.dart';

class StudentGradesScreen extends StatefulWidget {
  const StudentGradesScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<StudentGradesScreen> createState() => _StudentGradesScreenState();
}

class _StudentGradesScreenState extends State<StudentGradesScreen> {
  Map<String, dynamic>? _data;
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
      // Dùng endpoint mới: my-grades kèm exam_date (giống student/grades.php)
      final data = await widget.apiClient.myGradesWithExamStatus();
      if (mounted) setState(() { _data = data; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kết quả học tập'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _ErrorView(message: _error!, onRetry: _load)
              : _buildBody(),
    );
  }

  Widget _buildBody() {
    final grades = (_data?['grades'] as List? ?? []).cast<Map<String, dynamic>>();
    final gpa = _data?['gpa'];
    final totalCredits = _data?['total_credits'] ?? 0;
    final passCredits = _data?['pass_credits'] ?? 0;

    final Map<String, List<Map<String, dynamic>>> bySemester = {};
    for (final g in grades) {
      final key = '${g['school_year'] ?? ''} - ${g['semester_name'] ?? ''}';
      bySemester.putIfAbsent(key, () => []).add(g);
    }

    final gpaVal = gpa != null ? double.tryParse('$gpa') : null;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Summary cards
        Row(
          children: [
            Expanded(
              child: _SummaryCard(
                label: 'GPA tích lũy',
                value: gpaVal != null ? gpaVal.toStringAsFixed(2) : '--',
                icon: Icons.stars_rounded,
                color: _gpaColor(gpaVal),
                subtitle: _gpaRank(gpaVal),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SummaryCard(
                label: 'TC tích lũy',
                value: '$totalCredits',
                icon: Icons.school_rounded,
                color: const Color(0xFF1565C0),
                subtitle: '$passCredits TC đạt',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SummaryCard(
                label: 'Số môn',
                value: '${grades.length}',
                icon: Icons.menu_book_rounded,
                color: const Color(0xFF00695C),
                subtitle: '${bySemester.length} học kỳ',
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        if (grades.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Column(
                children: [
                  Icon(Icons.fact_check_rounded, size: 56, color: Colors.grey.shade300),
                  const SizedBox(height: 12),
                  Text('Chưa có kết quả học tập',
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 15)),
                ],
              ),
            ),
          )
        else
          ...bySemester.entries.map((e) => _SemesterBlock(semKey: e.key, grades: e.value)),
      ],
    );
  }

  Color _gpaColor(double? v) {
    if (v == null) return Colors.grey;
    if (v >= 8.5) return const Color(0xFF1B5E20);
    if (v >= 7.0) return Colors.green;
    if (v >= 5.0) return Colors.orange;
    return Colors.red;
  }

  String _gpaRank(double? v) {
    if (v == null) return '';
    if (v >= 8.5) return 'Xuất sắc';
    if (v >= 8.0) return 'Giỏi';
    if (v >= 7.0) return 'Khá';
    if (v >= 5.0) return 'Trung bình';
    return 'Yếu';
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.subtitle,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: color.withOpacity(0.12), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 8),
          Text(value,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
          Text(label,
            style: const TextStyle(fontSize: 10, color: Colors.grey),
            textAlign: TextAlign.center),
          if (subtitle.isNotEmpty)
            Text(subtitle,
              style: TextStyle(fontSize: 10, color: color.withOpacity(0.8), fontWeight: FontWeight.w500),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _SemesterBlock extends StatelessWidget {
  const _SemesterBlock({required this.semKey, required this.grades});
  final String semKey;
  final List<Map<String, dynamic>> grades;

  @override
  Widget build(BuildContext context) {
    double weighted = 0;
    int credits = 0;
    for (final g in grades) {
      final score = double.tryParse('${g['total_score'] ?? ''}');
      final cr = int.tryParse('${g['credits'] ?? 0}') ?? 0;
      if (score != null) { weighted += score * cr; credits += cr; }
    }
    final semGpa = credits > 0 ? weighted / credits : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)],
      ),
      child: Column(
        children: [
          // Semester header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF1565C0).withOpacity(0.08),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_rounded, size: 15, color: Color(0xFF1565C0)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(semKey,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1565C0))),
                ),
                if (semGpa != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: _gpaColor(semGpa),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('GPA ${semGpa.toStringAsFixed(2)}',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
          ),
          // Grade rows
          ...grades.asMap().entries.map((e) => _GradeRow(index: e.key + 1, grade: e.value, isLast: e.key == grades.length - 1)),
        ],
      ),
    );
  }

  Color _gpaColor(double v) {
    if (v >= 8.5) return const Color(0xFF1B5E20);
    if (v >= 7.0) return Colors.green;
    if (v >= 5.0) return Colors.orange;
    return Colors.red;
  }
}

class _GradeRow extends StatelessWidget {
  const _GradeRow({required this.index, required this.grade, required this.isLast});
  final int index;
  final Map<String, dynamic> grade;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final total = double.tryParse('${grade['total_score'] ?? ''}');
    final letter = '${grade['letter_grade'] ?? ''}';
    final passed = total != null && total >= 5.0;
    final examDate = DateTime.tryParse('${grade['exam_date'] ?? ''}');
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Trạng thái thi (giống student/grades.php)
    Widget? examBadge;
    if (total != null) {
      examBadge = _Badge('Có kết quả', Colors.green.shade600, Icons.check_circle_rounded);
    } else if (examDate != null && examDate.isBefore(today)) {
      examBadge = _Badge('Chờ điểm', Colors.orange.shade700, Icons.hourglass_top_rounded);
    } else if (examDate != null) {
      examBadge = _Badge('Chưa thi', Colors.blue.shade600, Icons.event_rounded);
    } else {
      examBadge = _Badge('Chưa có lịch', Colors.grey, Icons.schedule_rounded);
    }

    return Container(
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: Colors.grey.shade100)),
        color: index.isEven ? Colors.grey.shade50 : Colors.white,
        borderRadius: isLast ? const BorderRadius.vertical(bottom: Radius.circular(16)) : null,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text('$index', style: TextStyle(color: Colors.grey.shade400, fontSize: 12)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${grade['subject_name'] ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 2),
                Text(
                  '${grade['section_code'] ?? ''} • ${grade['credits'] ?? ''} TC',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                ),
                Text(
                  'QT: ${grade['process_score'] ?? '-'}  GK: ${grade['midterm_score'] ?? '-'}  CK: ${grade['final_score'] ?? '-'}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                ),
                if (grade['note'] != null && '${grade['note']}'.isNotEmpty)
                  Text('Ghi chú: ${grade['note']}',
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade400, fontStyle: FontStyle.italic)),
                const SizedBox(height: 4),
                examBadge,
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                total != null ? total.toStringAsFixed(2) : '--',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                  color: total == null
                      ? Colors.grey
                      : (passed ? Colors.green.shade700 : Colors.red.shade700),
                ),
              ),
              if (letter.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: _letterColor(letter),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(letter,
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Color _letterColor(String l) {
    return switch (l) {
      'A' => const Color(0xFF1B5E20),
      'B+' || 'B' => const Color(0xFF1565C0),
      'C+' || 'C' => Colors.orange.shade700,
      'D+' || 'D' => Colors.grey,
      _ => Colors.red.shade700,
    };
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.label, this.color, this.icon);
  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 3),
          Text(label, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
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
