import 'package:flutter/material.dart';

import '../../../services/api_client.dart';

class StudentMySubjectsScreen extends StatefulWidget {
  const StudentMySubjectsScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<StudentMySubjectsScreen> createState() => _StudentMySubjectsScreenState();
}

class _StudentMySubjectsScreenState extends State<StudentMySubjectsScreen> {
  List<Map<String, dynamic>> _subjects = [];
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
      final rows = await widget.apiClient.mySubjects();
      if (mounted) {
        setState(() {
          // Chỉ hiện môn đang đăng ký, bỏ qua môn đã hủy
          _subjects = rows
              .cast<Map<String, dynamic>>()
              .where((s) {
                final st = '${s['enrollment_status'] ?? s['status'] ?? ''}';
                return st == 'registered' || st == 'auto_enrolled' || st == 'completed';
              })
              .toList();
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
        title: const Text('Học phần của tôi'),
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
    if (_subjects.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.menu_book_rounded, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text('Chưa đăng ký học phần nào',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 15)),
          ],
        ),
      );
    }

    int totalCredits = 0;
    double totalFee = 0;
    for (final s in _subjects) {
      totalCredits += int.tryParse('${s['credits'] ?? 0}') ?? 0;
      totalFee += double.tryParse('${s['tuition_fee'] ?? 0}') ?? 0;
    }
    final activeCount = _subjects.length;

    return Column(
      children: [
        // Summary bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8)],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _SummaryItem(label: 'Số môn', value: '$activeCount', icon: Icons.menu_book_rounded, color: const Color(0xFF1565C0)),
              Container(width: 1, height: 36, color: Colors.grey.shade200),
              _SummaryItem(label: 'Tín chỉ', value: '$totalCredits TC', icon: Icons.school_rounded, color: const Color(0xFF2E7D32)),
              Container(width: 1, height: 36, color: Colors.grey.shade200),
              _SummaryItem(label: 'Học phí', value: _money(totalFee), icon: Icons.payments_rounded, color: Colors.orange.shade700),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: _subjects.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => _SubjectCard(
              item: _subjects[i],
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({required this.label, required this.value, required this.icon, required this.color});
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
      ],
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final status = '${item['enrollment_status'] ?? item['status'] ?? ''}';

    final (statusLabel, statusColor) = switch (status) {
      'registered' => ('Đã đăng ký', const Color(0xFF1565C0)),
      'auto_enrolled' => ('Tự động', const Color(0xFF2E7D32)),
      'completed' => ('Hoàn thành', const Color(0xFF00695C)),
      'cancelled' => ('Đã hủy', Colors.grey),
      _ => (status, Colors.grey),
    };

    final credits = '${item['credits'] ?? ''}';
    final teacher = '${item['teacher_name'] ?? 'Chưa phân công'}';
    final room = '${item['room'] ?? '-'}';
    final ds = '${item['day_sessions'] ?? ''}';
    final semName = '${item['semester_name'] ?? ''} ${item['school_year'] ?? ''}'.trim();
    final startDate = '${item['start_date'] ?? ''}';
    final endDate = '${item['end_date'] ?? ''}';
    final tuitionFee = double.tryParse('${item['tuition_fee'] ?? 0}') ?? 0;

    // Số buổi/tuần
    int sessionCount = 0;
    if (ds.isNotEmpty) {
      sessionCount = ds.split(',').length;
    }

    // Điểm nếu có
    final total = double.tryParse('${item['total_score'] ?? ''}');
    final letter = '${item['letter_grade'] ?? ''}';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)],
      ),
      child: Column(
        children: [
          // Header strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.07),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text('${item['subject_name'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(statusLabel,
                    style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
          // Body
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              children: [
                _DetailLine(Icons.tag, '${item['section_code'] ?? ''} • $semName'),
                _DetailLine(Icons.person_outline, 'GV: $teacher'),
                _DetailLine(Icons.room_outlined, 'Phòng: $room'),
                if (ds.isNotEmpty)
                  _DetailLine(Icons.schedule_outlined,
                    '${_formatDaySessions(ds)}${sessionCount > 0 ? ' ($sessionCount buổi/tuần × 5 tiết)' : ''}'),
                if (startDate.isNotEmpty || endDate.isNotEmpty)
                  _DetailLine(Icons.date_range_rounded,
                    '${_fmtDate(startDate)} → ${_fmtDate(endDate)}'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1565C0).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('$credits TC',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF1565C0),
                          fontWeight: FontWeight.bold,
                        )),
                    ),
                    if (tuitionFee > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(_money(tuitionFee),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.orange.shade700,
                            fontWeight: FontWeight.bold,
                          )),
                      ),
                    ],
                    if (total != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: (total >= 5 ? Colors.green : Colors.red).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${total.toStringAsFixed(2)}${letter.isNotEmpty ? ' ($letter)' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: total >= 5 ? Colors.green.shade700 : Colors.red.shade700,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _fmtDate(String d) {
    if (d.isEmpty) return '--';
    try {
      final dt = DateTime.parse(d);
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) { return d; }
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
    return labels.join(', ');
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
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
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

String _money(double value) {
  if (value == 0) return '0đ';
  final s = value.toStringAsFixed(0);
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return '${buf}đ';
}
