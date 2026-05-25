import 'package:flutter/material.dart';

import '../../../services/api_client.dart';

class StudentSemesterTimetableScreen extends StatefulWidget {
  const StudentSemesterTimetableScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<StudentSemesterTimetableScreen> createState() => _StudentSemesterTimetableScreenState();
}

class _StudentSemesterTimetableScreenState extends State<StudentSemesterTimetableScreen> {
  List<Map<String, dynamic>> _subjects = [];
  bool _loading = true;
  String? _error;

  Map<String, List<Map<String, dynamic>>> _bySemester = {};
  String? _selectedSemKey;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await widget.apiClient.mySubjects();
      final subjects = rows
          .cast<Map<String, dynamic>>()
          .where((s) {
            final st = '${s['enrollment_status'] ?? s['status'] ?? ''}';
            return st == 'registered' || st == 'auto_enrolled' || st == 'completed';
          })
          .toList();

      final bySem = <String, List<Map<String, dynamic>>>{};
      for (final s in subjects) {
        final key = '${s['school_year'] ?? ''} - ${s['semester_name'] ?? ''}';
        bySem.putIfAbsent(key, () => []).add(s);
      }

      if (mounted) {
        setState(() {
          _subjects = subjects;
          _bySemester = bySem;
          _selectedSemKey = bySem.keys.isNotEmpty ? bySem.keys.first : null;
          _loading = false;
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
        title: const Text('Thời khóa biểu học kỳ'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _load)],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : _buildBody(),
    );
  }

  Widget _buildBody() {
    final semKeys = _bySemester.keys.toList();
    final currentList = _selectedSemKey != null ? (_bySemester[_selectedSemKey] ?? []) : <Map<String, dynamic>>[];
    final totalCredits = currentList.fold<int>(0, (sum, s) => sum + (int.tryParse('${s['credits'] ?? 0}') ?? 0));

    return Column(
      children: [
        // Chọn học kỳ
        if (semKeys.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: DropdownButtonFormField<String>(
              value: _selectedSemKey,
              decoration: const InputDecoration(labelText: 'Học kỳ', isDense: true),
              items: semKeys.map((k) => DropdownMenuItem(value: k, child: Text(k))).toList(),
              onChanged: (v) => setState(() => _selectedSemKey = v),
            ),
          ),

        // Thống kê
        if (_selectedSemKey != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _Chip(label: 'Số môn', value: '${currentList.length}'),
                _Chip(label: 'Tổng tín chỉ', value: '$totalCredits TC'),
              ],
            ),
          ),

        // Danh sách môn
        Expanded(
          child: currentList.isEmpty
              ? const Center(child: Text('Chưa có học phần trong học kỳ này.'))
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: currentList.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _CourseCard(item: currentList[i]),
                ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final ds = '${item['day_sessions'] ?? ''}';
    final startDate = '${item['start_date'] ?? ''}';
    final endDate = '${item['end_date'] ?? ''}';
    final status = '${item['enrollment_status'] ?? ''}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('${item['subject_name'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('${item['credits'] ?? ''} TC',
                    style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('${item['subject_code'] ?? ''} • ${item['section_code'] ?? ''}',
              style: const TextStyle(fontSize: 12, color: Colors.grey)),
            Text('GV: ${item['teacher_name'] ?? 'Chưa phân công'}',
              style: const TextStyle(fontSize: 12, color: Colors.grey)),
            if (item['room'] != null && '${item['room']}'.isNotEmpty)
              Text('Phòng: ${item['room']}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
            if (ds.isNotEmpty)
              Text('Lịch: ${_formatDaySessions(ds)}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
            if (startDate.isNotEmpty || endDate.isNotEmpty)
              Text('Thời gian: ${_fmtDate(startDate)} → ${_fmtDate(endDate)}',
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
            if (status == 'auto_enrolled')
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: Colors.green.shade100, borderRadius: BorderRadius.circular(8)),
                child: Text('Tự động HK1', style: TextStyle(fontSize: 11, color: Colors.green.shade800)),
              ),
          ],
        ),
      ),
    );
  }

  String _formatDaySessions(String ds) {
    final dayNames = {2: 'T2', 3: 'T3', 4: 'T4', 5: 'T5', 6: 'T6', 7: 'T7', 8: 'CN'};
    final sessionNames = {'sang': 'Sáng', 'chieu': 'Chiều', 'toi': 'Tối'};
    final parts = ds.split(',');
    final labels = <String>[];
    for (final p in parts) {
      final kv = p.trim().split(':');
      if (kv.length == 2) {
        final day = int.tryParse(kv[0]);
        final sess = kv[1];
        if (day != null) labels.add('${dayNames[day] ?? 'N$day'} ${sessionNames[sess] ?? sess}');
      }
    }
    return labels.join(', ');
  }

  String _fmtDate(String d) {
    if (d.isEmpty) return '--';
    try {
      final dt = DateTime.parse(d);
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return d;
    }
  }
}
