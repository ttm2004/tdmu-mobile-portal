import 'package:flutter/material.dart';

import '../../../services/api_client.dart';

class TeacherGradesScreen extends StatefulWidget {
  const TeacherGradesScreen({
    super.key,
    required this.apiClient,
    this.preselectedSectionId,
  });
  final ApiClient apiClient;
  final int? preselectedSectionId;

  @override
  State<TeacherGradesScreen> createState() => _TeacherGradesScreenState();
}

class _TeacherGradesScreenState extends State<TeacherGradesScreen> {
  List<Map<String, dynamic>> _courses = [];
  List<Map<String, dynamic>> _openWindows = []; // lớp đang mở nhập điểm
  bool _loadingCourses = true;
  String? _error;

  int? _selectedSectionId;
  String? _selectedSectionName;
  List<Map<String, dynamic>> _grades = [];
  bool _loadingGrades = false;

  @override
  void initState() {
    super.initState();
    _loadCourses();
  }

  Future<void> _loadCourses() async {
    setState(() { _loadingCourses = true; _error = null; });
    try {
      // Gọi song song: tất cả lớp + grade windows đang mở
      final results = await Future.wait([
        widget.apiClient.myTeacherCourses(),
        widget.apiClient.myGradeWindows().catchError((_) => <dynamic>[]),
      ]);
      if (mounted) {
        setState(() {
          _courses = (results[0] as List).cast<Map<String, dynamic>>();
          _openWindows = (results[1] as List).cast<Map<String, dynamic>>();
          _loadingCourses = false;
        });
        if (widget.preselectedSectionId != null) {
          final course = _courses.firstWhere(
            (c) => int.tryParse('${c['id']}') == widget.preselectedSectionId,
            orElse: () => {},
          );
          if (course.isNotEmpty) _selectSection(course);
        }
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loadingCourses = false; });
    }
  }

  /// Kiểm tra lớp có đang trong grade window không
  bool _isWindowOpen(int sectionId) {
    return _openWindows.any((w) => int.tryParse('${w['id']}') == sectionId);
  }

  /// Lấy thông tin grade window của lớp
  Map<String, dynamic>? _getWindow(int sectionId) {
    try {
      return _openWindows.firstWhere((w) => int.tryParse('${w['id']}') == sectionId);
    } catch (_) { return null; }
  }

  Future<void> _selectSection(Map<String, dynamic> course) async {
    final sectionId = int.tryParse('${course['id']}') ?? 0;
    if (sectionId == 0) return;
    setState(() {
      _selectedSectionId = sectionId;
      _selectedSectionName = '${course['section_code']} - ${course['subject_name']}';
      _loadingGrades = true;
      _grades = [];
    });
    try {
      final rows = await widget.apiClient.sectionGrades(sectionId);
      if (mounted) setState(() { _grades = rows.cast<Map<String, dynamic>>(); _loadingGrades = false; });
    } catch (e) {
      if (mounted) setState(() { _loadingGrades = false; });
    }
  }

  Future<void> _saveGrade(Map<String, dynamic> gradeRow) async {
    final ssId = int.tryParse('${gradeRow['student_subject_id']}') ?? 0;
    if (ssId == 0) return;

    final processCtrl = TextEditingController(text: '${gradeRow['process_score'] ?? ''}');
    final midtermCtrl = TextEditingController(text: '${gradeRow['midterm_score'] ?? ''}');
    final finalCtrl   = TextEditingController(text: '${gradeRow['final_score'] ?? ''}');
    final noteCtrl    = TextEditingController(text: '${gradeRow['note'] ?? ''}');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nhập điểm', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text('${gradeRow['full_name'] ?? ''}',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
            Text('${gradeRow['student_code'] ?? ''}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.normal)),
          ],
        ),
        content: StatefulBuilder(
          builder: (ctx, setS) {
            final p = double.tryParse(processCtrl.text);
            final m = double.tryParse(midtermCtrl.text);
            final f = double.tryParse(finalCtrl.text);
            final total = (p != null && m != null && f != null)
                ? p * 0.2 + m * 0.3 + f * 0.5
                : null;

            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(children: [
                    Expanded(child: TextField(
                      controller: processCtrl,
                      decoration: const InputDecoration(labelText: 'Quá trình (20%)', isDense: true),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setS(() {}),
                    )),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(
                      controller: midtermCtrl,
                      decoration: const InputDecoration(labelText: 'Giữa kỳ (30%)', isDense: true),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setS(() {}),
                    )),
                  ]),
                  const SizedBox(height: 10),
                  TextField(
                    controller: finalCtrl,
                    decoration: const InputDecoration(labelText: 'Cuối kỳ (50%)', isDense: true),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setS(() {}),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(labelText: 'Ghi chú', isDense: true),
                  ),
                  if (total != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: (total >= 5 ? Colors.green : Colors.red).withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: (total >= 5 ? Colors.green : Colors.red).withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Tổng kết: ${total.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: total >= 5 ? Colors.green.shade700 : Colors.red.shade700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: _letterColor(_calcLetter(total)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(_calcLetter(total),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(minimumSize: const Size(90, 38)),
            child: const Text('Lưu điểm'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await widget.apiClient.saveGrade(
        studentSubjectId: ssId,
        processScore: double.tryParse(processCtrl.text),
        midtermScore: double.tryParse(midtermCtrl.text),
        finalScore: double.tryParse(finalCtrl.text),
        note: noteCtrl.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(children: [
              Icon(Icons.check_circle, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Text('Lưu điểm thành công'),
            ]),
            backgroundColor: Colors.green.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        if (_selectedSectionId != null) {
          final rows = await widget.apiClient.sectionGrades(_selectedSectionId!);
          if (mounted) setState(() => _grades = rows.cast<Map<String, dynamic>>());
        }
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    }
  }

  String _calcLetter(double t) {
    if (t >= 8.5) return 'A';
    if (t >= 8.0) return 'B+';
    if (t >= 7.0) return 'B';
    if (t >= 6.0) return 'C+';
    if (t >= 5.0) return 'C';
    if (t >= 4.0) return 'D+';
    if (t >= 3.5) return 'D';
    return 'F';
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nhập điểm'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _loadCourses)],
      ),
      body: _loadingCourses
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : _buildBody(),
    );
  }

  Widget _buildBody() {
    // Chỉ hiện lớp đang trong grade window (giống PHP grades.php)
    final openCourses = _courses.where((c) {
      final sid = int.tryParse('${c['id']}') ?? 0;
      return _isWindowOpen(sid);
    }).toList();

    return Column(
      children: [
        // Dropdown chọn lớp — chỉ lớp đang mở nhập điểm
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(16),
          child: openCourses.isEmpty
              ? Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.visibility_off_rounded, color: Colors.grey.shade400, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Chưa có lớp nào trong thời gian nhập điểm',
                              style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                            Text(
                              'Bảng nhập điểm chỉ hiện sau khi môn học kết thúc và Phòng ĐT mở hạn nộp điểm.',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              : DropdownButtonFormField<int>(
                  value: _selectedSectionId,
                  decoration: InputDecoration(
                    labelText: 'Chọn lớp học phần (đang mở nhập điểm)',
                    prefixIcon: const Icon(Icons.class_rounded),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  hint: const Text('-- Chọn lớp để nhập điểm --'),
                  isExpanded: true,
                  items: openCourses.map((c) {
                    final id = int.tryParse('${c['id']}') ?? 0;
                    final window = _getWindow(id);
                    final deadline = window?['effective_open_until']?.toString() ?? '';
                    String deadlineStr = '';
                    if (deadline.isNotEmpty) {
                      try {
                        final dt = DateTime.parse(deadline);
                        deadlineStr = ' - hạn ${dt.day}/${dt.month} ${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
                      } catch (_) {}
                    }
                    return DropdownMenuItem(
                      value: id,
                      child: Text(
                        '${c['section_code']} - ${c['subject_name']} (${c['semester_name'] ?? ''})$deadlineStr',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    );
                  }).toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    final course = openCourses.firstWhere(
                      (c) => int.tryParse('${c['id']}') == v, orElse: () => {});
                    if (course.isNotEmpty) _selectSection(course);
                  },
                ),
        ),

        if (_selectedSectionId == null)
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.edit_note_rounded, size: 64, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  Text(
                    openCourses.isEmpty
                        ? 'Chưa có lớp nào trong thời gian nhập điểm'
                        : 'Chọn lớp học phần để nhập điểm',
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 15)),
                  const SizedBox(height: 8),
                  Text(
                    'Bảng điểm chỉ hiện sau khi môn học kết thúc\nvà Phòng ĐT mở hạn nộp điểm.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
                  ),
                ],
              ),
            ),
          )
        else if (_loadingGrades)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else
          Expanded(child: _buildGradeList()),
      ],
    );
  }

  Widget _buildGradeList() {
    if (_grades.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.people_outline_rounded, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text('Chưa có sinh viên nào đăng ký lớp này',
              style: TextStyle(color: Colors.grey.shade500)),
          ],
        ),
      );
    }

    // Stats
    final graded = _grades.where((g) => g['final_score'] != null).length;
    final passed = _grades.where((g) {
      final t = double.tryParse('${g['total_score'] ?? ''}');
      return t != null && t >= 5;
    }).length;
    return Column(
      children: [
        // Grade window notice
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: Colors.blue.shade50,
          child: Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 15, color: Colors.blue.shade700),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Điểm chỉ có thể nhập trong thời hạn Phòng ĐT cho phép. '
                  'Nếu bị từ chối, liên hệ Phòng Đào tạo.',
                  style: TextStyle(fontSize: 11, color: Colors.blue.shade700),
                ),
              ),
            ],
          ),
        ),
        // Info bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          color: const Color(0xFF2E7D32).withOpacity(0.07),
          child: Row(
            children: [
              Expanded(
                child: Text(_selectedSectionName ?? '',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
              _MiniStat('${_grades.length}', 'SV', Colors.blue),
              const SizedBox(width: 12),
              _MiniStat('$graded', 'Có điểm', Colors.orange),
              const SizedBox(width: 12),
              _MiniStat('$passed', 'Đạt', Colors.green),
            ],
          ),
        ),
        // Column headers
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          color: Colors.grey.shade100,
          child: Row(
            children: [
              const SizedBox(width: 36),
              const Expanded(child: Text('Sinh viên', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey))),
              SizedBox(width: 36, child: Text('QT', style: TextStyle(fontSize: 10, color: Colors.grey.shade500), textAlign: TextAlign.center)),
              SizedBox(width: 36, child: Text('GK', style: TextStyle(fontSize: 10, color: Colors.grey.shade500), textAlign: TextAlign.center)),
              SizedBox(width: 36, child: Text('CK', style: TextStyle(fontSize: 10, color: Colors.grey.shade500), textAlign: TextAlign.center)),
              SizedBox(width: 44, child: Text('Tổng', style: TextStyle(fontSize: 10, color: Colors.grey.shade500), textAlign: TextAlign.center)),
              const SizedBox(width: 32),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: _grades.length,
            separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade100),
            itemBuilder: (context, i) {
              final g = _grades[i];
              final total = double.tryParse('${g['total_score'] ?? ''}');
              final letter = '${g['letter_grade'] ?? ''}';
              final passed = total != null && total >= 5;

              return Container(
                color: i.isEven ? Colors.white : Colors.grey.shade50,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: const Color(0xFF2E7D32).withOpacity(0.1),
                      child: Text('${i + 1}',
                        style: const TextStyle(fontSize: 10, color: Color(0xFF2E7D32), fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${g['full_name'] ?? ''}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          Text('${g['student_code'] ?? ''}',
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                        ],
                      ),
                    ),
                    SizedBox(width: 36, child: Text('${g['process_score'] ?? '-'}',
                      style: const TextStyle(fontSize: 12), textAlign: TextAlign.center)),
                    SizedBox(width: 36, child: Text('${g['midterm_score'] ?? '-'}',
                      style: const TextStyle(fontSize: 12), textAlign: TextAlign.center)),
                    SizedBox(width: 36, child: Text('${g['final_score'] ?? '-'}',
                      style: const TextStyle(fontSize: 12), textAlign: TextAlign.center)),
                    SizedBox(
                      width: 44,
                      child: Column(
                        children: [
                          Text(
                            total != null ? total.toStringAsFixed(1) : '--',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: total == null ? Colors.grey : (passed ? Colors.green.shade700 : Colors.red.shade700),
                            ),
                            textAlign: TextAlign.center,
                          ),
                          if (letter.isNotEmpty)
                            Text(letter,
                              style: TextStyle(fontSize: 10, color: _letterColor(letter), fontWeight: FontWeight.bold),
                              textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.edit_rounded, size: 18,
                        color: const Color(0xFF2E7D32).withOpacity(0.8)),
                      onPressed: () => _saveGrade(g),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.value, this.label, this.color);
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: color)),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ],
    );
  }
}
