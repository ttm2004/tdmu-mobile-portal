import 'package:flutter/material.dart';
import 'package:add_2_calendar/add_2_calendar.dart';

import '../../../services/api_client.dart';
import '../../../services/cache_service.dart';

class StudentExamScheduleScreen extends StatefulWidget {
  const StudentExamScheduleScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<StudentExamScheduleScreen> createState() => _StudentExamScheduleScreenState();
}

class _StudentExamScheduleScreenState extends State<StudentExamScheduleScreen> {
  List<Map<String, dynamic>> _exams = [];
  bool _loading = true;
  String? _error;
  bool _fromCache = false;
  String? _cacheLabel;

  Map<String, List<Map<String, dynamic>>> _bySemester = {};
  List<String> _semesterOrder = [];
  String? _selectedSemKey;
  int _ineligibleCount = 0;
  bool _tableView = false; // toggle bảng / card

  static const _dayNames = {
    1: 'Chủ nhật', 2: 'Thứ 2', 3: 'Thứ 3', 4: 'Thứ 4',
    5: 'Thứ 5', 6: 'Thứ 6', 7: 'Thứ 7',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; _fromCache = false; });
    try {
      // Dùng endpoint my-student: JOIN qua student_subjects (giống student/exam_schedule.php)
      final rows = await widget.apiClient.myStudentExamSchedules();
      final exams = rows.cast<Map<String, dynamic>>();

      // Lưu cache
      await CacheService.instance.set(CacheService.keyExamSchedule, exams);

      _applyExams(exams, fromCache: false);
    } catch (e) {
      // Thử load từ cache khi mất mạng
      final cached = await CacheService.instance.get<List<dynamic>>(
          CacheService.keyExamSchedule, CacheService.ttlExamSchedule);
      if (cached != null) {
        final exams = cached.data.cast<Map<String, dynamic>>();
        _applyExams(exams, fromCache: true, cacheLabel: cached.cachedAtLabel);
      } else {
        if (mounted) setState(() { _error = e.toString(); _loading = false; });
      }
    }
  }

  void _applyExams(List<Map<String, dynamic>> exams, {bool fromCache = false, String? cacheLabel}) {
    // Nhóm theo học kỳ (dùng semester_id để đảm bảo thứ tự đúng)
    final bySem = <String, List<Map<String, dynamic>>>{};
    final semOrder = <String>[];
    for (final e in exams) {
      final key = '${e['semester_name'] ?? ''} ${e['school_year'] ?? ''}'.trim();
      if (!bySem.containsKey(key)) semOrder.add(key);
      bySem.putIfAbsent(key, () => []).add(e);
    }

    // Đếm lịch thi bị hủy — đếm từ API trả về eligible_to_exam == 0
    final ineligibleCount = exams.where((e) =>
      e['eligible_to_exam'] == 0 || e['eligible_to_exam'] == false).length;

    if (mounted) {
      setState(() {
        _exams = exams;
        _bySemester = bySem;
        _semesterOrder = semOrder;
        _selectedSemKey = semOrder.isNotEmpty ? semOrder.first : null;
        _ineligibleCount = ineligibleCount;
        _loading = false;
        _fromCache = fromCache;
        _cacheLabel = cacheLabel;
      });
    }
  }

  /// Xuất một lịch thi ra Calendar hệ thống
  void _exportOneToCalendar(Map<String, dynamic> exam) {
    final examDateStr = '${exam['exam_date'] ?? ''}';
    final examDate = DateTime.tryParse(examDateStr);
    if (examDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Không có ngày thi để xuất lịch.'),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    final subjectName = '${exam['subject_name'] ?? 'Lịch thi'}';
    final room = '${exam['room'] ?? ''}';
    final shift = '${exam['exam_shift'] ?? ''}';

    // Tính giờ bắt đầu theo ca thi
    final startHour = switch (shift) {
      '1' || 'sang' => 7,
      '2' || 'chieu' => 13,
      '3' || 'toi' => 18,
      _ => 7,
    };
    final start = DateTime(examDate.year, examDate.month, examDate.day, startHour, 0);
    final end = start.add(const Duration(hours: 2));

    final event = Event(
      title: 'Thi: $subjectName',
      description: 'Môn: $subjectName\nPhòng: $room\nCa: $shift',
      location: room,
      startDate: start,
      endDate: end,
      allDay: false,
    );

    Add2Calendar.addEvent2Cal(event);
  }

  /// Xuất tất cả lịch thi của học kỳ đang chọn ra Calendar
  Future<void> _exportAllToCalendar() async {
    final currentExams = _selectedSemKey != null ? (_bySemester[_selectedSemKey] ?? []) : <Map<String, dynamic>>[];
    final validExams = currentExams.where((e) => DateTime.tryParse('${e['exam_date'] ?? ''}') != null).toList();

    if (validExams.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Không có lịch thi nào để xuất.'),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(children: [
          Icon(Icons.calendar_month_rounded, color: Color(0xFF1565C0)),
          SizedBox(width: 8),
          Text('Xuất lịch thi'),
        ]),
        content: Text('Xuất ${validExams.length} lịch thi vào ứng dụng Lịch trên điện thoại?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xuất tất cả'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    int count = 0;
    for (final exam in validExams) {
      _exportOneToCalendar(exam);
      count++;
      await Future.delayed(const Duration(milliseconds: 300));
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Row(children: [
          const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Text('Đã xuất $count lịch thi vào Calendar'),
        ]),
        backgroundColor: Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch thi cuối kỳ'),
        actions: [
          // Nút xuất tất cả lịch thi ra Calendar
          if (_exams.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.calendar_month_rounded),
              tooltip: 'Xuất tất cả ra lịch',
              onPressed: _exportAllToCalendar,
            ),
          IconButton(
            icon: Icon(_tableView ? Icons.grid_view_rounded : Icons.table_rows_rounded),
            tooltip: _tableView ? 'Dạng thẻ' : 'Dạng bảng',
            onPressed: () => setState(() => _tableView = !_tableView),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : Column(
                  children: [
                    // Banner cache offline
                    if (_fromCache)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        color: Colors.orange.shade50,
                        child: Row(children: [
                          Icon(Icons.offline_bolt_rounded, size: 16, color: Colors.orange.shade700),
                          const SizedBox(width: 8),
                          Expanded(child: Text(
                            'Đang xem dữ liệu offline (cập nhật $_cacheLabel). Kết nối mạng để làm mới.',
                            style: TextStyle(fontSize: 11, color: Colors.orange.shade800),
                          )),
                          TextButton(
                            onPressed: _load,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              minimumSize: Size.zero,
                              foregroundColor: Colors.orange.shade700,
                            ),
                            child: const Text('Làm mới', style: TextStyle(fontSize: 11)),
                          ),
                        ]),
                      ),
                    Expanded(child: _buildBody()),
                  ],
                ),
    );
  }

  Widget _buildBody() {
    final semKeys = _semesterOrder.isNotEmpty ? _semesterOrder : _bySemester.keys.toList();
    final currentExams = _selectedSemKey != null ? (_bySemester[_selectedSemKey] ?? []) : <Map<String, dynamic>>[];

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
        // Chọn học kỳ (dạng button giống PHP)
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
                    selected: _selectedSemKey == k,
                    onSelected: (_) => setState(() => _selectedSemKey = k),
                    selectedColor: const Color(0xFF1565C0),
                    labelStyle: TextStyle(
                      color: _selectedSemKey == k ? Colors.white : Colors.grey.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                )).toList(),
              ),
            ),
          ),

        // Thống kê nhanh (4 cards giống PHP)
        if (currentExams.isNotEmpty)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            color: const Color(0xFFF5F7FA),
            child: Row(
              children: [
                Expanded(child: _StatCard(label: 'Hôm nay', value: '$today', color: Colors.orange)),
                const SizedBox(width: 8),
                Expanded(child: _StatCard(label: 'Sắp thi', value: '$upcoming', color: const Color(0xFF1565C0))),
                const SizedBox(width: 8),
                Expanded(child: _StatCard(label: 'Đã thi', value: '$done', color: Colors.green)),
                const SizedBox(width: 8),
                Expanded(child: _StatCard(
                  label: _ineligibleCount > 0 ? 'Lịch bị hủy' : 'Đủ ĐK thi',
                  value: _ineligibleCount > 0 ? '$_ineligibleCount' : '✓',
                  color: _ineligibleCount > 0 ? Colors.red : Colors.green,
                )),
              ],
            ),
          ),

        // Danh sách lịch thi
        Expanded(
          child: currentExams.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.event_busy_rounded, size: 56, color: Colors.grey.shade300),
                      const SizedBox(height: 12),
                      Text('Chưa có lịch thi nào.',
                        style: TextStyle(color: Colors.grey.shade500)),
                      const SizedBox(height: 6),
                      Text('Lịch thi sẽ hiển thị khi nhà trường công bố.',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade400)),
                    ],
                  ),
                )
              : _tableView
                  ? _buildTableView(currentExams)
                  : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: currentExams.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _ExamCard(exam: currentExams[i], dayNames: _dayNames),
                ),
        ),
      ],
    );
  }

  // ── View bảng (giống PHP) ─────────────────────────────────────────────────
  Widget _buildTableView(List<Map<String, dynamic>> exams) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(const Color(0xFF1565C0).withOpacity(0.08)),
          columnSpacing: 16,
          columns: const [
            DataColumn(label: Text('#', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Môn học', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Ngày thi', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Giờ thi', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Phòng', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Hình thức', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('ĐK thi', style: TextStyle(fontWeight: FontWeight.bold))),
          ],
          rows: exams.asMap().entries.map((e) {
            final idx = e.key;
            final exam = e.value;
            final examDate = DateTime.tryParse('${exam['exam_date'] ?? ''}');
            final now = DateTime.now();
            final isToday = examDate != null &&
                examDate.year == now.year && examDate.month == now.month && examDate.day == now.day;
            final isPast = examDate != null && examDate.isBefore(DateTime(now.year, now.month, now.day));
            final startTime = '${exam['start_time'] ?? ''}';
            final endTime = '${exam['end_time'] ?? ''}';
            final timeStr = startTime.length >= 5
                ? '${startTime.substring(0, 5)}–${endTime.length >= 5 ? endTime.substring(0, 5) : endTime}'
                : '--';
            final eligible = exam['eligible_to_exam'] == 1 || exam['eligible_to_exam'] == true;
            final dayLabel = examDate != null
                ? (_dayNames[examDate.weekday == 7 ? 1 : examDate.weekday + 1] ?? '')
                : '';

            return DataRow(
              color: WidgetStateProperty.resolveWith((states) {
                if (isToday) return Colors.orange.shade50;
                if (isPast) return Colors.grey.shade50;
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
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF1565C0)))),
                DataCell(Text('${exam['exam_form'] ?? '--'}', style: const TextStyle(fontSize: 12))),
                DataCell(Icon(
                  eligible ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  color: eligible ? Colors.green : Colors.red,
                  size: 18,
                )),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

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
      child: Column(
        children: [
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        ],
      ),
    );
  }
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({required this.exam, required this.dayNames});
  final Map<String, dynamic> exam;
  final Map<int, String> dayNames;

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

    final (borderColor, bgColor) = isToday
        ? (Colors.orange, Colors.orange.shade50)
        : isPast
            ? (Colors.grey.shade400, Colors.grey.shade50)
            : (const Color(0xFF1565C0), const Color(0xFFE3F2FD));

    final startTime = '${exam['start_time'] ?? ''}';
    final endTime = '${exam['end_time'] ?? ''}';
    final timeStr = startTime.length >= 5
        ? '${startTime.substring(0, 5)} – ${endTime.length >= 5 ? endTime.substring(0, 5) : endTime}'
        : '--';

    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: borderColor, width: 4)),
        boxShadow: [BoxShadow(color: borderColor.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      padding: const EdgeInsets.all(14),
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
                _Badge('Đã thi', Colors.grey)
              else if (daysLeft != null)
                _Badge('Còn $daysLeft ngày', const Color(0xFF1565C0)),
            ],
          ),
          const SizedBox(height: 4),
          Text('${exam['section_code'] ?? ''} • ${exam['credits'] ?? ''} TC',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _InfoChip(Icons.calendar_today_rounded,
                examDate != null
                    ? '${dayNames[examDate.weekday == 7 ? 1 : examDate.weekday + 1] ?? ''}, ${examDate.day.toString().padLeft(2,'0')}/${examDate.month.toString().padLeft(2,'0')}/${examDate.year}'
                    : '--'),
              _InfoChip(Icons.access_time_rounded, timeStr),
              _InfoChip(Icons.room_rounded, '${exam['room'] ?? '--'}'),
              if ('${exam['exam_form'] ?? ''}'.isNotEmpty)
                _InfoChip(Icons.description_rounded, '${exam['exam_form']}'),
            ],
          ),
          if ('${exam['teacher_name'] ?? ''}'.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                Icon(Icons.person_outline, size: 13, color: Colors.grey.shade500),
                const SizedBox(width: 4),
                Text('GV: ${exam['teacher_name']}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ]),
            ),
          // Điều kiện thi (giống PHP student/exam_schedule.php)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: exam['eligible_to_exam'] == 1 || exam['eligible_to_exam'] == true
                        ? Colors.green.withOpacity(0.1)
                        : Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        exam['eligible_to_exam'] == 1 || exam['eligible_to_exam'] == true
                            ? Icons.check_circle_rounded
                            : Icons.cancel_rounded,
                        size: 12,
                        color: exam['eligible_to_exam'] == 1 || exam['eligible_to_exam'] == true
                            ? Colors.green.shade700
                            : Colors.red.shade700,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        exam['eligible_to_exam'] == 1 || exam['eligible_to_exam'] == true
                            ? 'Đủ điều kiện thi'
                            : 'Không đủ điều kiện',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: exam['eligible_to_exam'] == 1 || exam['eligible_to_exam'] == true
                              ? Colors.green.shade700
                              : Colors.red.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if ('${exam['note'] ?? ''}'.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Ghi chú: ${exam['note']}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontStyle: FontStyle.italic)),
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
