import 'package:flutter/material.dart';

import '../../../services/api_client.dart';

class TeacherExamScheduleScreen extends StatefulWidget {
  const TeacherExamScheduleScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<TeacherExamScheduleScreen> createState() => _TeacherExamScheduleScreenState();
}

class _TeacherExamScheduleScreenState extends State<TeacherExamScheduleScreen>
    with SingleTickerProviderStateMixin {

  // Tab 0: Lịch coi thi (my-teacher endpoint)
  List<Map<String, dynamic>> _proctorExams = [];
  // Tab 1: Lịch thi các lớp mình dạy (teacher_id endpoint)
  List<Map<String, dynamic>> _classExams = [];

  bool _loading = true;
  String? _error;

  Map<String, List<Map<String, dynamic>>> _proctorBySem = {};
  List<String> _proctorSemOrder = [];
  String? _proctorSelectedSem;

  Map<String, List<Map<String, dynamic>>> _classBySem = {};
  List<String> _classSemOrder = [];
  String? _classSelectedSem;

  bool _tableView = false;
  late final TabController _tabController;

  static const _dayNames = {
    1: 'Chủ nhật', 2: 'Thứ 2', 3: 'Thứ 3', 4: 'Thứ 4',
    5: 'Thứ 5', 6: 'Thứ 6', 7: 'Thứ 7',
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      // Gọi song song cả 2 endpoint
      final results = await Future.wait([
        widget.apiClient.myTeacherExamSchedules(),  // lịch coi thi
        widget.apiClient.teacherExamSchedules(),     // lịch thi lớp mình dạy
      ]);

      final proctorExams = results[0].cast<Map<String, dynamic>>();
      final classExams   = results[1].cast<Map<String, dynamic>>();

      if (mounted) {
        // Group proctor exams
        final pb = <String, List<Map<String, dynamic>>>{};
        final po = <String>[];
        for (final e in proctorExams) {
          final k = '${e['semester_name'] ?? ''} ${e['school_year'] ?? ''}'.trim();
          if (!pb.containsKey(k)) po.add(k);
          pb.putIfAbsent(k, () => []).add(e);
        }

        // Group class exams
        final cb = <String, List<Map<String, dynamic>>>{};
        final co = <String>[];
        for (final e in classExams) {
          final k = '${e['semester_name'] ?? ''} ${e['school_year'] ?? ''}'.trim();
          if (!cb.containsKey(k)) co.add(k);
          cb.putIfAbsent(k, () => []).add(e);
        }

        setState(() {
          _proctorExams       = proctorExams;
          _classExams         = classExams;
          _proctorBySem       = pb;
          _proctorSemOrder    = po;
          _proctorSelectedSem = po.isNotEmpty ? po.first : null;
          _classBySem         = cb;
          _classSemOrder      = co;
          _classSelectedSem   = co.isNotEmpty ? co.first : null;
          _loading            = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch thi'),
        actions: [
          IconButton(
            icon: Icon(_tableView ? Icons.grid_view_rounded : Icons.table_rows_rounded),
            tooltip: _tableView ? 'Dạng thẻ' : 'Dạng bảng',
            onPressed: () => setState(() => _tableView = !_tableView),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              icon: const Icon(Icons.assignment_ind_rounded, size: 18),
              text: 'Coi thi (${_proctorExams.length})',
            ),
            Tab(
              icon: const Icon(Icons.class_rounded, size: 18),
              text: 'Lớp phụ trách (${_classExams.length})',
            ),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildExamList(
                      bySem: _proctorBySem,
                      semOrder: _proctorSemOrder,
                      selectedSem: _proctorSelectedSem,
                      onSemChanged: (k) => setState(() => _proctorSelectedSem = k),
                      emptyText: 'Chưa có lịch coi thi nào.',
                      showStudentCount: true,
                    ),
                    _buildExamList(
                      bySem: _classBySem,
                      semOrder: _classSemOrder,
                      selectedSem: _classSelectedSem,
                      onSemChanged: (k) => setState(() => _classSelectedSem = k),
                      emptyText: 'Chưa có lịch thi nào cho các lớp bạn phụ trách.',
                      showStudentCount: false,
                    ),
                  ],
                ),
    );
  }

  Widget _buildExamList({
    required Map<String, List<Map<String, dynamic>>> bySem,
    required List<String> semOrder,
    required String? selectedSem,
    required ValueChanged<String> onSemChanged,
    required String emptyText,
    required bool showStudentCount,
  }) {
    final semKeys = semOrder.isNotEmpty ? semOrder : bySem.keys.toList();
    final currentExams = selectedSem != null ? (bySem[selectedSem] ?? []) : <Map<String, dynamic>>[];

    final now = DateTime.now();
    int upcoming = 0, today = 0, done = 0;
    for (final e in currentExams) {
      final examDate = DateTime.tryParse('${e['exam_date'] ?? ''}');
      if (examDate == null) continue;
      if (examDate.year == now.year && examDate.month == now.month && examDate.day == now.day) {
        today++;
      } else if (examDate.isAfter(now)) {
        upcoming++;
      } else {
        done++;
      }
    }

    return Column(
      children: [
        // Chọn học kỳ
        if (semKeys.isNotEmpty)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: semKeys.map((k) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(k, style: const TextStyle(fontSize: 12)),
                    selected: selectedSem == k,
                    onSelected: (_) => onSemChanged(k),
                    selectedColor: const Color(0xFF2E7D32),
                    labelStyle: TextStyle(
                      color: selectedSem == k ? Colors.white : Colors.grey.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                )).toList(),
              ),
            ),
          ),

        // Stat cards
        if (currentExams.isNotEmpty)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            color: const Color(0xFFF5F7FA),
            child: Row(
              children: [
                Expanded(child: _StatCard(label: 'Hôm nay', value: '$today', color: Colors.orange)),
                const SizedBox(width: 8),
                Expanded(child: _StatCard(label: 'Sắp thi', value: '$upcoming', color: const Color(0xFF2E7D32))),
                const SizedBox(width: 8),
                Expanded(child: _StatCard(label: 'Đã thi', value: '$done', color: Colors.grey)),
              ],
            ),
          ),

        // Danh sách
        Expanded(
          child: currentExams.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.event_busy_rounded, size: 56, color: Colors.grey.shade300),
                      const SizedBox(height: 12),
                      Text(emptyText, style: TextStyle(color: Colors.grey.shade500),
                        textAlign: TextAlign.center),
                    ],
                  ),
                )
              : _tableView
                  ? _buildTableView(currentExams, showStudentCount: showStudentCount)
                  : ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: currentExams.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, i) => _ExamCard(
                        exam: currentExams[i],
                        dayNames: _dayNames,
                        showStudentCount: showStudentCount,
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildTableView(List<Map<String, dynamic>> exams, {required bool showStudentCount}) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(const Color(0xFF2E7D32).withOpacity(0.08)),
          columnSpacing: 14,
          columns: [
            const DataColumn(label: Text('#', style: TextStyle(fontWeight: FontWeight.bold))),
            const DataColumn(label: Text('Môn học / Lớp HP', style: TextStyle(fontWeight: FontWeight.bold))),
            const DataColumn(label: Text('Ngày thi', style: TextStyle(fontWeight: FontWeight.bold))),
            const DataColumn(label: Text('Giờ thi', style: TextStyle(fontWeight: FontWeight.bold))),
            const DataColumn(label: Text('Phòng', style: TextStyle(fontWeight: FontWeight.bold))),
            const DataColumn(label: Text('Hình thức', style: TextStyle(fontWeight: FontWeight.bold))),
            if (showStudentCount)
              const DataColumn(label: Text('Sĩ số', style: TextStyle(fontWeight: FontWeight.bold))),
          ],
          rows: exams.asMap().entries.map((e) {
            final idx  = e.key;
            final exam = e.value;
            final examDate = DateTime.tryParse('${exam['exam_date'] ?? ''}');
            final now = DateTime.now();
            final isToday = examDate != null &&
                examDate.year == now.year && examDate.month == now.month && examDate.day == now.day;
            final isPast = examDate != null && examDate.isBefore(DateTime(now.year, now.month, now.day));
            final startTime = '${exam['start_time'] ?? ''}';
            final endTime   = '${exam['end_time'] ?? ''}';
            final timeStr = startTime.length >= 5
                ? '${startTime.substring(0, 5)}–${endTime.length >= 5 ? endTime.substring(0, 5) : endTime}'
                : '--';
            final current  = exam['current_students'] ?? exam['student_count'] ?? 0;
            final max      = exam['max_students'] ?? 0;
            final dayLabel = examDate != null
                ? (_dayNames[examDate.weekday == 7 ? 1 : examDate.weekday + 1] ?? '')
                : '';

            return DataRow(
              color: WidgetStateProperty.resolveWith((_) {
                if (isToday) return Colors.orange.shade50;
                if (isPast)  return Colors.grey.shade50;
                return null;
              }),
              cells: [
                DataCell(Text('${idx + 1}', style: TextStyle(color: Colors.grey.shade500, fontSize: 12))),
                DataCell(Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${exam['subject_name'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    Text('${exam['section_code'] ?? ''} • ${exam['credits'] ?? ''} TC',
                      style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
                  ],
                )),
                DataCell(Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(examDate != null
                        ? '${examDate.day.toString().padLeft(2,'0')}/${examDate.month.toString().padLeft(2,'0')}/${examDate.year}'
                        : '--',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    Text(dayLabel, style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
                  ],
                )),
                DataCell(Text(timeStr, style: const TextStyle(fontSize: 12))),
                DataCell(Text('${exam['room'] ?? '--'}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF2E7D32)))),
                DataCell(Text('${exam['exam_form'] ?? '--'}', style: const TextStyle(fontSize: 12))),
                if (showStudentCount)
                  DataCell(Text('$current/$max', style: const TextStyle(fontSize: 12))),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

// ── Widgets ───────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: color.withOpacity(0.12), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: Column(children: [
        Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ]),
    );
  }
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({
    required this.exam,
    required this.dayNames,
    required this.showStudentCount,
  });
  final Map<String, dynamic> exam;
  final Map<int, String> dayNames;
  final bool showStudentCount;

  @override
  Widget build(BuildContext context) {
    final examDate = DateTime.tryParse('${exam['exam_date'] ?? ''}');
    final now = DateTime.now();
    final isToday = examDate != null &&
        examDate.year == now.year && examDate.month == now.month && examDate.day == now.day;
    final isPast = examDate != null && examDate.isBefore(DateTime(now.year, now.month, now.day));
    final daysLeft = examDate != null
        ? examDate.difference(DateTime(now.year, now.month, now.day)).inDays
        : null;

    final Color borderColor = isToday ? Colors.orange : (isPast ? Colors.grey : const Color(0xFF2E7D32));
    final Color bgColor     = isToday ? Colors.orange.shade50 : (isPast ? Colors.grey.shade50 : Colors.green.shade50);

    final startTime = '${exam['start_time'] ?? ''}';
    final endTime   = '${exam['end_time'] ?? ''}';
    final timeStr = startTime.length >= 5
        ? '${startTime.substring(0, 5)} – ${endTime.substring(0, endTime.length >= 5 ? 5 : endTime.length)}'
        : '--';
    final current  = exam['current_students'] ?? exam['student_count'] ?? 0;
    final max      = exam['max_students'] ?? 0;
    final dayLabel = examDate != null
        ? (dayNames[examDate.weekday == 7 ? 1 : examDate.weekday + 1] ?? '')
        : '';

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: borderColor, width: 4)),
        boxShadow: [BoxShadow(color: borderColor.withOpacity(0.1), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${exam['subject_name'] ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              ),
              if (isToday)
                _Badge('Hôm nay!', Colors.orange)
              else if (!isPast && daysLeft != null && daysLeft <= 7)
                _Badge('Còn $daysLeft ngày', daysLeft <= 3 ? Colors.red : Colors.orange)
              else if (isPast)
                _Badge('Đã thi', Colors.grey),
            ],
          ),
          const SizedBox(height: 4),
          Text('${exam['section_code'] ?? ''} • ${exam['credits'] ?? ''} TC',
            style: const TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              _InfoChip(Icons.calendar_today,
                examDate != null
                    ? '$dayLabel, ${examDate.day.toString().padLeft(2,'0')}/${examDate.month.toString().padLeft(2,'0')}/${examDate.year}'
                    : '--'),
              _InfoChip(Icons.access_time, timeStr),
              _InfoChip(Icons.room, '${exam['room'] ?? '--'}'),
              if ('${exam['exam_form'] ?? ''}'.isNotEmpty)
                _InfoChip(Icons.description, '${exam['exam_form']}'),
              if (showStudentCount && max != 0)
                _InfoChip(Icons.people, '$current/$max SV'),
            ],
          ),
          if ('${exam['note'] ?? ''}'.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Ghi chú: ${exam['note']}',
                style: const TextStyle(fontSize: 12, color: Colors.grey, fontStyle: FontStyle.italic)),
            ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: Colors.grey),
        const SizedBox(width: 3),
        Text(text, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
