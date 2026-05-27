import 'package:flutter/material.dart';

import '../../../services/api_client.dart';

class StudentCurriculumScreen extends StatefulWidget {
  const StudentCurriculumScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<StudentCurriculumScreen> createState() => _StudentCurriculumScreenState();
}

class _StudentCurriculumScreenState extends State<StudentCurriculumScreen> {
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
      final data = await widget.apiClient.myCurriculum();
      if (mounted) setState(() { _data = data; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chương trình đào tạo'),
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
    final student = (_data?['student'] as Map? ?? {}).cast<String, dynamic>();
    final subjects = (_data?['subjects'] as List? ?? []).cast<Map<String, dynamic>>();
    final progress = (_data?['progress'] as List? ?? []).cast<Map<String, dynamic>>();

    // Dedup subjects theo id (phòng khi API trả về trùng)
    final seen = <int>{};
    final uniqueSubjects = subjects.where((s) {
      final id = int.tryParse('${s['id'] ?? 0}') ?? 0;
      return id > 0 && seen.add(id);
    }).toList();

    // Build progress map: subject_id → điểm tốt nhất
    final progressMap = <int, Map<String, dynamic>>{};
    for (final p in progress) {
      final id = int.tryParse('${p['subject_id'] ?? 0}') ?? 0;
      if (id <= 0) continue;
      if (!progressMap.containsKey(id)) {
        progressMap[id] = p;
      } else {
        final existing = double.tryParse('${progressMap[id]!['total_score'] ?? ''}') ?? -1;
        final incoming = double.tryParse('${p['total_score'] ?? ''}') ?? -1;
        if (incoming > existing) progressMap[id] = p;
      }
    }

    // Tính tiến độ
    final totalCredits = int.tryParse('${student['total_credits'] ?? 120}') ?? 120;
    int completedCredits = 0;
    for (final s in uniqueSubjects) {
      final id = int.tryParse('${s['id'] ?? 0}') ?? 0;
      final p = progressMap[id];
      if (p != null) {
        final score = double.tryParse('${p['total_score'] ?? ''}');
        if (score != null && score >= 4) {
          completedCredits += int.tryParse('${s['credits'] ?? 0}') ?? 0;
        }
      }
    }
    final progressPct = totalCredits > 0 ? completedCredits / totalCredits : 0.0;

    // Nhóm theo học kỳ
    final bySemester = <String, List<Map<String, dynamic>>>{};
    for (final s in uniqueSubjects) {
      final yearLabel = '${s['year_label'] ?? ''}';
      final semLabel = '${s['semester_label'] ?? 'Học kỳ ${s['semester_order'] ?? ''}'}';
      final key = yearLabel.isNotEmpty ? '$yearLabel | $semLabel' : semLabel;
      bySemester.putIfAbsent(key, () => []).add(s);
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // Header ngành
        Card(
          color: Theme.of(context).colorScheme.primary,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${student['major_name'] ?? 'Ngành đào tạo'}',
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                Text('${student['faculty_name'] ?? ''}',
                  style: const TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 6),
                // Mã ngành + MSSV + Lớp
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    if ('${student['major_code'] ?? ''}'.isNotEmpty)
                      _InfoChip('Mã ngành: ${student['major_code']}'),
                    if ('${student['student_code'] ?? ''}'.isNotEmpty)
                      _InfoChip('MSSV: ${student['student_code']}'),
                    if ('${student['class_name'] ?? ''}'.isNotEmpty)
                      _InfoChip('Lớp: ${student['class_name']}'),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Tiến độ: $completedCredits / $totalCredits TC',
                            style: const TextStyle(color: Colors.white, fontSize: 12)),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: progressPct.clamp(0.0, 1.0),
                              backgroundColor: Colors.white30,
                              valueColor: const AlwaysStoppedAnimation<Color>(Colors.amber),
                              minHeight: 8,
                            ),
                          ),
                          Text('${(progressPct * 100).toStringAsFixed(0)}% hoàn thành',
                            style: const TextStyle(color: Colors.white70, fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Chú thích
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            _Legend(color: Colors.green.shade100, label: 'Đã hoàn thành'),
            _Legend(color: Colors.orange.shade100, label: 'Đang học'),
            _Legend(color: Colors.red.shade100, label: 'Không đạt'),
            _Legend(color: Colors.white, label: 'Chưa học'),
          ],
        ),
        const SizedBox(height: 12),

        // Từng học kỳ
        ...bySemester.entries.map((entry) {
          final semSubjects = entry.value;
          final semCredits = semSubjects.fold<int>(0, (s, sub) => s + (int.tryParse('${sub['credits'] ?? 0}') ?? 0));
          int semDone = 0;
          for (final s in semSubjects) {
            final id = int.tryParse('${s['id'] ?? 0}') ?? 0;
            final p = progressMap[id];
            if (p != null) {
              final score = double.tryParse('${p['total_score'] ?? ''}');
              if (score != null && score >= 4) semDone++;
            }
          }

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ExpansionTile(
              initiallyExpanded: true,
              title: Text(entry.key, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              subtitle: Text('$semCredits TC • ${semSubjects.length} môn • $semDone/${semSubjects.length} hoàn thành',
                style: const TextStyle(fontSize: 11)),
              children: semSubjects.map((sub) => _SubjectRow(
                sub: sub,
                progressMap: progressMap,
              )).toList(),
            ),
          );
        }),
      ],
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 11)),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 14, height: 14,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3),
            border: Border.all(color: Colors.grey.shade300))),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }
}

// ── Hàng môn học — đầy đủ thông tin như PHP ──────────────────────────────────
class _SubjectRow extends StatelessWidget {
  const _SubjectRow({required this.sub, required this.progressMap});
  final Map<String, dynamic> sub;
  final Map<int, Map<String, dynamic>> progressMap;

  @override
  Widget build(BuildContext context) {
    final id = int.tryParse('${sub['id'] ?? 0}') ?? 0;
    final p = progressMap[id];
    final score = p != null ? double.tryParse('${p['total_score'] ?? ''}') : null;
    final letter = p != null ? '${p['letter_grade'] ?? ''}' : '';
    final regStatus = p != null ? '${p['registration_status'] ?? ''}' : '';

    // Màu nền theo trạng thái
    Color rowColor;
    String statusLabel;
    Color statusColor;
    if (score != null && score >= 4) {
      rowColor = Colors.green.shade50;
      statusLabel = 'Đạt';
      statusColor = Colors.green;
    } else if (score != null && score < 4) {
      rowColor = Colors.red.shade50;
      statusLabel = 'Không đạt';
      statusColor = Colors.red;
    } else if (regStatus == 'registered' || regStatus == 'auto_enrolled') {
      rowColor = Colors.orange.shade50;
      statusLabel = 'Đang học';
      statusColor = Colors.orange;
    } else {
      rowColor = Colors.white;
      statusLabel = 'Chưa học';
      statusColor = Colors.grey;
    }

    final typeLabel = switch ('${sub['subject_type'] ?? ''}') {
      'required' => 'Bắt buộc',
      'elective'  => 'Tự chọn',
      'general'   => 'Đại cương',
      _           => '${sub['subject_type'] ?? ''}',
    };

    // Thông tin tiết học
    final lt  = int.tryParse('${sub['theory_periods'] ?? 0}') ?? 0;
    final th  = int.tryParse('${sub['practice_periods'] ?? 0}') ?? 0;
    final tot = int.tryParse('${sub['total_periods'] ?? (lt + th)}') ?? (lt + th);

    // Bắt buộc
    final isMandatory = (sub['is_mandatory'] == true || sub['is_mandatory'] == 1 ||
        sub['is_mandatory'] == '1');

    // Mô tả môn học (tối đa 80 ký tự)
    final desc = '${sub['description'] ?? ''}';
    final shortDesc = desc.length > 80 ? '${desc.substring(0, 80)}…' : desc;

    return Container(
      color: rowColor,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Tên + mã môn
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${sub['subject_name'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 6,
                      runSpacing: 3,
                      children: [
                        _MiniTag('${sub['subject_code'] ?? ''}', Colors.blueGrey),
                        _MiniTag(typeLabel, _typeColor(sub['subject_type'])),
                        if (isMandatory)
                          _MiniTag('Bắt buộc', Colors.indigo)
                        else
                          _MiniTag('Không bắt buộc', Colors.grey),
                      ],
                    ),
                    // Tiết học LT / TH / Tổng
                    if (lt > 0 || th > 0) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          _PeriodChip('LT: $lt', Colors.blue.shade100, Colors.blue.shade700),
                          const SizedBox(width: 4),
                          _PeriodChip('TH: $th', Colors.teal.shade100, Colors.teal.shade700),
                          const SizedBox(width: 4),
                          _PeriodChip('Tổng: $tot tiết', Colors.grey.shade200, Colors.grey.shade700),
                        ],
                      ),
                    ],
                    // Mô tả ngắn
                    if (shortDesc.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(shortDesc,
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade500,
                          fontStyle: FontStyle.italic)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Điểm + trạng thái
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${sub['credits'] ?? ''} TC',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 4),
                  if (score != null)
                    Text(score.toStringAsFixed(2),
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14,
                        color: score >= 5 ? Colors.green.shade700 : Colors.red.shade700)),
                  const SizedBox(height: 2),
                  if (letter.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(letter,
                        style: const TextStyle(color: Colors.white, fontSize: 11,
                          fontWeight: FontWeight.bold)),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: statusColor.withOpacity(0.3)),
                      ),
                      child: Text(statusLabel,
                        style: TextStyle(color: statusColor, fontSize: 10,
                          fontWeight: FontWeight.bold)),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _typeColor(dynamic type) {
    return switch ('$type') {
      'required' => Colors.red.shade700,
      'elective'  => Colors.orange.shade700,
      'general'   => Colors.blue.shade700,
      _           => Colors.grey,
    };
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag(this.label, this.color);
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
    );
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip(this.label, this.bg, this.fg);
  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(label, style: TextStyle(fontSize: 10, color: fg, fontWeight: FontWeight.w500)),
    );
  }
}
