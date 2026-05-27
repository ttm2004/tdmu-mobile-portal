import 'package:flutter/material.dart';
import 'package:add_2_calendar/add_2_calendar.dart';

import '../../../services/api_client.dart';
import '../../../services/cache_service.dart';

class StudentTimetableScreen extends StatefulWidget {
  const StudentTimetableScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<StudentTimetableScreen> createState() => _StudentTimetableScreenState();
}

class _StudentTimetableScreenState extends State<StudentTimetableScreen> {
  List<Map<String, dynamic>> _subjects = [];
  bool _loading = true;
  String? _error;
  bool _fromCache = false;
  String? _cacheLabel;

  List<_SemInfo> _semesters = [];
  _SemInfo? _selectedSem;
  int _currentWeek = 0;
  int _totalWeeks = 20;
  DateTime? _semStart;

  // PHP day encoding: 2=T2, 3=T3, 4=T4, 5=T5, 6=T6, 7=T7, 8=CN
  static const _dayNames = {2: 'Thứ 2', 3: 'Thứ 3', 4: 'Thứ 4', 5: 'Thứ 5', 6: 'Thứ 6', 7: 'Thứ 7', 8: 'Chủ nhật'};
  static const _dayOrder = [2, 3, 4, 5, 6, 7, 8]; // T2→CN

  // Tiết theo ca
  static const _sessionPeriods = {
    'sang':  (start: 1,  end: 5,  label: 'Sáng',  color: Color(0xFF1565C0)),
    'chieu': (start: 6,  end: 10, label: 'Chiều', color: Color(0xFFF57C00)),
    'toi':   (start: 11, end: 15, label: 'Tối',   color: Color(0xFF6A1B9A)),
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; _fromCache = false; });
    try {
      final rows = await widget.apiClient.mySubjects();
      final subjects = rows
          .cast<Map<String, dynamic>>()
          .where((s) {
            final st = '${s['enrollment_status'] ?? s['status'] ?? ''}';
            return st == 'registered' || st == 'auto_enrolled' || st == 'completed';
          })
          .toList();

      // Lưu cache
      await CacheService.instance.set(CacheService.keyTimetable, subjects);

      _applySubjects(subjects, fromCache: false);
    } catch (e) {
      // Thử load từ cache khi mất mạng
      final cached = await CacheService.instance.get<List<dynamic>>(
          CacheService.keyTimetable, CacheService.ttlTimetable);
      if (cached != null) {
        final subjects = cached.data.cast<Map<String, dynamic>>();
        _applySubjects(subjects, fromCache: true, cacheLabel: cached.cachedAtLabel);
      } else {
        if (mounted) setState(() { _error = e.toString(); _loading = false; });
      }
    }
  }

  void _applySubjects(List<Map<String, dynamic>> subjects, {bool fromCache = false, String? cacheLabel}) {
    final semMap = <int, _SemInfo>{};
    for (final s in subjects) {
      final semId = int.tryParse('${s['semester_id'] ?? 0}') ?? 0;
      if (semId == 0 || semMap.containsKey(semId)) continue;
      semMap[semId] = _SemInfo(
        id: semId,
        label: '${s['semester_name'] ?? ''} - ${s['school_year'] ?? ''}',
        semStart: '${s['sem_start'] ?? ''}',
        semEnd: '${s['sem_end'] ?? ''}',
      );
    }
    if (mounted) {
      setState(() {
        _subjects = subjects;
        _semesters = semMap.values.toList();
        _loading = false;
        _fromCache = fromCache;
        _cacheLabel = cacheLabel;
      });
      if (_semesters.isNotEmpty) _selectSem(_semesters.first);
    }
  }

  void _selectSem(_SemInfo sem) {
    final start = _parseMonday(sem.semStart);
    final end = sem.semEnd.isNotEmpty ? DateTime.tryParse(sem.semEnd) : null;
    int weeks = 20;
    if (start != null && end != null) {
      weeks = ((end.difference(start).inDays + 1) / 7).ceil().clamp(1, 52);
    }
    int nowWeek = 0;
    if (start != null) {
      nowWeek = (DateTime.now().difference(start).inDays / 7).floor().clamp(0, weeks - 1);
    }
    setState(() {
      _selectedSem = sem;
      _semStart = start;
      _totalWeeks = weeks;
      _currentWeek = nowWeek;
    });
  }

  DateTime? _parseMonday(String s) {
    if (s.isEmpty) return null;
    final dt = DateTime.tryParse(s);
    if (dt == null) return null;
    final d = DateTime(dt.year, dt.month, dt.day);
    if (d.weekday == 1) return d;
    return d.add(Duration(days: 8 - d.weekday));
  }

  DateTime get _weekStart =>
      _semStart?.add(Duration(days: _currentWeek * 7)) ??
      (() {
        final n = DateTime.now();
        return n.subtract(Duration(days: n.weekday - 1));
      })();

  List<Map<String, dynamic>> get _semSubjects {
    if (_selectedSem == null) return [];
    return _subjects.where((s) =>
        int.tryParse('${s['semester_id'] ?? 0}') == _selectedSem!.id).toList();
  }

  /// Môn có lịch trong tuần hiện tại
  List<Map<String, dynamic>> get _weekSubjects {
    final ws = _weekStart;
    final we = ws.add(const Duration(days: 6));
    return _semSubjects.where((s) {
      final start = DateTime.tryParse('${s['start_date'] ?? ''}');
      final end   = DateTime.tryParse('${s['end_date'] ?? ''}');
      if (start != null && we.isBefore(start)) return false;
      if (end   != null && ws.isAfter(end))    return false;
      return true;
    }).toList();
  }

  /// Parse day_sessions → {phpDay: session}
  Map<int, String> _parseDaySessions(String ds) {
    final result = <int, String>{};
    for (final p in ds.split(',')) {
      final kv = p.trim().split(':');
      if (kv.length == 2) {
        final day = int.tryParse(kv[0]);
        if (day != null) result[day] = kv[1];
      }
    }
    return result;
  }

  String _fmtWeekLabel(int i) {
    if (_semStart == null) return 'Tuần ${i + 1}';
    final ws = _semStart!.add(Duration(days: i * 7));
    final we = ws.add(const Duration(days: 6));
    return 'Tuần ${i + 1}  (${ws.day}/${ws.month} – ${we.day}/${we.month})';
  }

  String _fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

  /// Xuất toàn bộ lịch học tuần hiện tại ra Calendar điện thoại
  Future<void> _exportWeekToCalendar() async {
    final weekSubs = _weekSubjects;
    final ws = _weekStart;

    // Lọc môn có day_sessions hợp lệ
    final events = <Map<String, dynamic>>[];
    for (final sub in weekSubs) {
      final ds = _parseDaySessions('${sub['day_sessions'] ?? ''}');
      for (final entry in ds.entries) {
        final phpDay = entry.key;
        final session = entry.value;
        // Tính ngày thực tế trong tuần (phpDay 2=T2...7=T7, 8=CN)
        final dayOffset = phpDay == 8 ? 6 : phpDay - 2;
        final date = ws.add(Duration(days: dayOffset));
        events.add({...sub, '_date': date, '_session': session});
      }
    }

    if (events.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Không có lịch học trong tuần này để xuất.'),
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
          Text('Xuất lịch học'),
        ]),
        content: Text(
          'Xuất ${events.length} buổi học tuần ${_currentWeek + 1} '
          '(${_fmtDate(ws)} – ${_fmtDate(ws.add(const Duration(days: 6)))}) '
          'vào ứng dụng Lịch trên điện thoại?',
        ),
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
    for (final e in events) {
      final date = e['_date'] as DateTime;
      final session = e['_session'] as String;
      final subjectName = '${e['subject_name'] ?? 'Môn học'}';
      final room = '${e['room'] ?? ''}';
      final teacher = '${e['teacher_name'] ?? ''}';

      // Giờ bắt đầu theo ca
      final startHour = switch (session) {
        'chieu' => 12,
        'toi'   => 17,
        _       => 7,   // sang
      };
      final start = DateTime(date.year, date.month, date.day, startHour, 0);
      final end = start.add(const Duration(hours: 5)); // 5 tiết ≈ ~2.5h, làm tròn 5h cho dễ nhìn

      final event = Event(
        title: subjectName,
        description: 'Môn: $subjectName\nPhòng: $room\nGV: $teacher',
        location: room,
        startDate: start,
        endDate: end,
        allDay: false,
      );

      Add2Calendar.addEvent2Cal(event);
      count++;
      await Future.delayed(const Duration(milliseconds: 300));
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Row(children: [
          const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Text('Đã xuất $count buổi học vào Calendar'),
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
        title: const Text('Thời khóa biểu'),
        actions: [
          if (_weekSubjects.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.calendar_month_rounded),
              tooltip: 'Xuất tuần này ra lịch',
              onPressed: _exportWeekToCalendar,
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
                    // Banner cache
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
    final ws = _weekStart;
    final we = ws.add(const Duration(days: 6));
    final weekSubs = _weekSubjects;

    // Build: {phpDay → [subjects]}
    final byDay = <int, List<Map<String, dynamic>>>{};
    for (final s in weekSubs) {
      final ds = _parseDaySessions('${s['day_sessions'] ?? ''}');
      for (final day in ds.keys) {
        byDay.putIfAbsent(day, () => []).add(s);
      }
    }

    return Column(
      children: [
        // ── Controls ──────────────────────────────────────────
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Column(
            children: [
              // Chọn học kỳ
              if (_semesters.length > 1)
                DropdownButtonFormField<int>(
                  value: _selectedSem?.id,
                  decoration: InputDecoration(
                    labelText: 'Học kỳ',
                    prefixIcon: const Icon(Icons.school_rounded, size: 18),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    isDense: true,
                  ),
                  items: _semesters.map((s) => DropdownMenuItem(
                    value: s.id,
                    child: Text(s.label, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                  )).toList(),
                  onChanged: (v) {
                    if (v != null) _selectSem(_semesters.firstWhere((s) => s.id == v));
                  },
                ),
              if (_semesters.length > 1) const SizedBox(height: 8),

              // Điều hướng tuần
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: _currentWeek > 0 ? () => setState(() => _currentWeek--) : null,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: _showWeekPicker,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F7FA),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Tuần ${_currentWeek + 1}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            Text(
                              '${_fmtDate(ws)} – ${_fmtDate(we)}',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.today_rounded),
                    tooltip: 'Tuần hiện tại',
                    onPressed: () {
                      if (_semStart != null) {
                        final w = (DateTime.now().difference(_semStart!).inDays / 7)
                            .floor().clamp(0, _totalWeeks - 1);
                        setState(() => _currentWeek = w);
                      }
                    },
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: _currentWeek < _totalWeeks - 1 ? () => setState(() => _currentWeek++) : null,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  ),
                ],
              ),
            ],
          ),
        ),

        // ── Danh sách theo ngày ────────────────────────────────
        Expanded(
          child: byDay.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.event_busy_rounded, size: 52, color: Colors.grey.shade300),
                      const SizedBox(height: 12),
                      Text('Không có môn học trong tuần này',
                        style: TextStyle(color: Colors.grey.shade500)),
                      const SizedBox(height: 4),
                      Text('Dùng < > để chuyển tuần',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade400)),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    for (final phpDay in _dayOrder)
                      if (byDay.containsKey(phpDay)) ...[
                        _DayHeader(
                          dayName: _dayNames[phpDay] ?? 'Ngày $phpDay',
                          date: ws.add(Duration(days: phpDay == 8 ? 6 : phpDay - 2)),
                        ),
                        for (final sub in byDay[phpDay]!)
                          _LessonCard(
                            subject: sub,
                            session: _parseDaySessions('${sub['day_sessions'] ?? ''}')[phpDay] ?? 'sang',
                            sessionInfo: _sessionPeriods,
                          ),
                        const SizedBox(height: 8),
                      ],
                  ],
                ),
        ),
      ],
    );
  }

  void _showWeekPicker() async {
    final picked = await showDialog<int>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Chọn tuần'),
        children: List.generate(_totalWeeks, (i) => SimpleDialogOption(
          onPressed: () => Navigator.pop(context, i),
          child: Text(_fmtWeekLabel(i),
            style: TextStyle(
              fontWeight: i == _currentWeek ? FontWeight.bold : FontWeight.normal,
              color: i == _currentWeek ? const Color(0xFF1565C0) : null,
            )),
        )),
      ),
    );
    if (picked != null) setState(() => _currentWeek = picked);
  }
}

// ── Data ──────────────────────────────────────────────────────────────────────

class _SemInfo {
  const _SemInfo({required this.id, required this.label, required this.semStart, required this.semEnd});
  final int id;
  final String label;
  final String semStart;
  final String semEnd;
}

// ── Widgets ───────────────────────────────────────────────────────────────────

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.dayName, required this.date});
  final String dayName;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final isToday = date.year == today.year && date.month == today.month && date.day == today.day;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isToday ? const Color(0xFF1565C0) : const Color(0xFFE8EEF7),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            Icons.calendar_today_rounded,
            size: 14,
            color: isToday ? Colors.white : const Color(0xFF1565C0),
          ),
          const SizedBox(width: 8),
          Text(
            dayName,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: isToday ? Colors.white : const Color(0xFF1565C0),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${date.day}/${date.month}/${date.year}',
            style: TextStyle(
              fontSize: 12,
              color: isToday ? Colors.white70 : Colors.grey.shade600,
            ),
          ),
          if (isToday) ...[
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.25),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text('Hôm nay', style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ],
        ],
      ),
    );
  }
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({
    required this.subject,
    required this.session,
    required this.sessionInfo,
  });
  final Map<String, dynamic> subject;
  final String session;
  final Map<String, ({int start, int end, String label, Color color})> sessionInfo;

  @override
  Widget build(BuildContext context) {
    final info = sessionInfo[session] ?? sessionInfo['sang']!;
    final color = info.color;
    final subjectName = '${subject['subject_name'] ?? ''}';
    final sectionCode = '${subject['section_code'] ?? ''}';
    final teacher = '${subject['teacher_name'] ?? 'Chưa phân công'}';
    final room = '${subject['room'] ?? '-'}';
    final credits = '${subject['credits'] ?? ''}';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: color, width: 4)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Session badge
            Container(
              width: 48,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  Text(info.label,
                    style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text('${info.start}–${info.end}',
                    style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
                  Text('tiết', style: TextStyle(fontSize: 9, color: color.withOpacity(0.7))),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(subjectName,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(Icons.tag, size: 12, color: Colors.grey.shade400),
                      const SizedBox(width: 3),
                      Text(sectionCode, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                      if (credits.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text('$credits TC',
                            style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(Icons.person_outline, size: 12, color: Colors.grey.shade400),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(teacher,
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.room_outlined, size: 12, color: Colors.grey.shade400),
                      const SizedBox(width: 3),
                      Text('Phòng $room',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
