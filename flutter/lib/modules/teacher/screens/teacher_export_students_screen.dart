import 'dart:io';

import 'package:flutter/material.dart';

import '../../../services/api_client.dart';

class TeacherExportStudentsScreen extends StatefulWidget {
  const TeacherExportStudentsScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<TeacherExportStudentsScreen> createState() => _TeacherExportStudentsScreenState();
}

class _TeacherExportStudentsScreenState extends State<TeacherExportStudentsScreen> {
  List<Map<String, dynamic>> _courses = [];
  bool _loading = true;
  String? _error;

  int? _selectedSectionId;
  String? _selectedSectionName;
  List<Map<String, dynamic>> _students = [];
  bool _loadingStudents = false;
  bool _exporting = false;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await widget.apiClient.myTeacherCourses();
      if (mounted) {
        setState(() {
          _courses = rows.cast<Map<String, dynamic>>();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _loadStudents(Map<String, dynamic> course) async {
    final sectionId = int.tryParse('${course['id']}') ?? 0;
    if (sectionId == 0) return;
    setState(() {
      _selectedSectionId = sectionId;
      _selectedSectionName = '${course['section_code']} - ${course['subject_name']}';
      _loadingStudents = true;
      _students = [];
      _search = '';
    });
    try {
      final rows = await widget.apiClient.mySectionStudents(sectionId);
      if (mounted) setState(() { _students = rows.cast<Map<String, dynamic>>(); _loadingStudents = false; });
    } catch (e) {
      if (mounted) setState(() { _loadingStudents = false; });
    }
  }

  List<Map<String, dynamic>> get _filtered {
    if (_search.isEmpty) return _students;
    final q = _search.toLowerCase();
    return _students.where((s) =>
      '${s['full_name']}'.toLowerCase().contains(q) ||
      '${s['student_code']}'.toLowerCase().contains(q),
    ).toList();
  }

  Future<void> _exportCsv() async {
    if (_selectedSectionId == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final data = await widget.apiClient.exportSectionStudents(_selectedSectionId!);
      final section = data['section'] as Map<String, dynamic>? ?? {};
      final students = (data['students'] as List? ?? []).cast<Map<String, dynamic>>();

      // Tạo nội dung CSV (UTF-8 BOM để Excel đọc đúng tiếng Việt)
      final buf = StringBuffer();
      buf.writeln('Danh sách sinh viên lớp học phần');
      buf.writeln('Môn học,${section['subject_name'] ?? ''}');
      buf.writeln('Mã lớp HP,${section['section_code'] ?? ''}');
      buf.writeln('Học kỳ,${section['semester_name'] ?? ''} ${section['school_year'] ?? ''}');
      buf.writeln('Số sinh viên,${students.length}');
      buf.writeln();
      buf.writeln('STT,Mã SV,Họ tên,Giới tính,Email,Lớp,Điểm QT,Điểm GK,Điểm CK,Điểm TK,Xếp loại,Trạng thái,Ngày đăng ký');

      for (int i = 0; i < students.length; i++) {
        final s = students[i];
        final cols = [
          '${i + 1}',
          _csvCell('${s['student_code'] ?? ''}'),
          _csvCell('${s['full_name'] ?? ''}'),
          _csvCell('${s['gender'] ?? ''}'),
          _csvCell('${s['email'] ?? ''}'),
          _csvCell('${s['class_name'] ?? ''}'),
          '${s['process_score'] ?? ''}',
          '${s['midterm_score'] ?? ''}',
          '${s['final_score'] ?? ''}',
          '${s['total_score'] ?? ''}',
          _csvCell('${s['letter_grade'] ?? ''}'),
          _csvCell('${s['status'] ?? ''}'),
          _csvCell(_fmtDate('${s['register_date'] ?? ''}')),
        ];
        buf.writeln(cols.join(','));
      }

      // Lưu vào thư mục Downloads hoặc temp
      final safeCode = (section['section_code'] ?? 'export')
          .toString()
          .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'dsv_${safeCode}_$timestamp.csv';

      // Thử lưu vào /sdcard/Download (Android), fallback về temp
      String filePath;
      try {
        final dir = Directory('/storage/emulated/0/Download');
        if (await dir.exists()) {
          filePath = '${dir.path}/$fileName';
        } else {
          filePath = '${Directory.systemTemp.path}/$fileName';
        }
      } catch (_) {
        filePath = '${Directory.systemTemp.path}/$fileName';
      }

      // UTF-8 BOM + nội dung
      final file = File(filePath);
      await file.writeAsBytes([0xEF, 0xBB, 0xBF, ...buf.toString().codeUnits]);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã lưu file: $fileName'),
            backgroundColor: Colors.green.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            action: SnackBarAction(
              label: 'OK',
              textColor: Colors.white,
              onPressed: () {},
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi xuất file: $e'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// Bọc cell CSV — escape dấu phẩy và ngoặc kép
  String _csvCell(String v) {
    if (v.contains(',') || v.contains('"') || v.contains('\n')) {
      return '"${v.replaceAll('"', '""')}"';
    }
    return v;
  }

  static String _fmtDate(String d) {
    if (d.isEmpty) return '';
    try {
      final dt = DateTime.parse(d);
      return '${dt.day.toString().padLeft(2,'0')}/${dt.month.toString().padLeft(2,'0')}/${dt.year}';
    } catch (_) { return d; }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Danh sách sinh viên'),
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
    return Column(
      children: [
        // Class selector
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(16),
          child: DropdownButtonFormField<int>(
            value: _selectedSectionId,
            decoration: InputDecoration(
              labelText: 'Chọn lớp học phần',
              prefixIcon: const Icon(Icons.class_rounded),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            hint: const Text('-- Chọn lớp để xem danh sách SV --'),
            isExpanded: true,
            items: _courses.map((c) {
              final id = int.tryParse('${c['id']}') ?? 0;
              return DropdownMenuItem(
                value: id,
                child: Text(
                  '${c['section_code']} - ${c['subject_name']} (${c['semester_name'] ?? ''})',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              );
            }).toList(),
            onChanged: (v) {
              if (v == null) return;
              final course = _courses.firstWhere(
                (c) => int.tryParse('${c['id']}') == v, orElse: () => {});
              if (course.isNotEmpty) _loadStudents(course);
            },
          ),
        ),

        if (_selectedSectionId == null)
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.people_outline_rounded, size: 64, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  Text('Chọn lớp học phần để xem danh sách sinh viên',
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 15),
                    textAlign: TextAlign.center),
                ],
              ),
            ),
          )
        else if (_loadingStudents)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else
          Expanded(child: _buildStudentList()),
      ],
    );
  }

  Widget _buildStudentList() {
    final filtered = _filtered;
    final passed = _students.where((s) {
      final t = double.tryParse('${s['total_score'] ?? ''}');
      return t != null && t >= 5;
    }).length;

    return Column(
      children: [
        // Stats + search
        Container(
          color: const Color(0xFFF5F7FA),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            children: [
              Row(
                children: [
                  _MiniStat('${_students.length}', 'Tổng SV', const Color(0xFF2E7D32)),
                  const SizedBox(width: 16),
                  _MiniStat('$passed', 'Đạt', Colors.blue),
                  const SizedBox(width: 16),
                  _MiniStat('${_students.length - passed}', 'Chưa đạt', Colors.orange),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                decoration: InputDecoration(
                  hintText: 'Tìm tên, mã sinh viên...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _search = v),
              ),
            ],
          ),
        ),

        // Header row
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: const Color(0xFF2E7D32).withOpacity(0.08),
          child: Row(
            children: [
              const SizedBox(width: 36),
              const Expanded(child: Text('Sinh viên',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey))),
              SizedBox(width: 50, child: Text('Điểm',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade500), textAlign: TextAlign.center)),
            ],
          ),
        ),

        if (filtered.isEmpty)
          Expanded(
            child: Center(
              child: Text('Không tìm thấy sinh viên nào',
                style: TextStyle(color: Colors.grey.shade500)),
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade100),
              itemBuilder: (context, i) {
                final sv = filtered[i];
                final total = double.tryParse('${sv['total_score'] ?? ''}');
                final letter = '${sv['letter_grade'] ?? ''}';
                final passed = total != null && total >= 5;

                return Container(
                  color: i.isEven ? Colors.white : Colors.grey.shade50,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
                            Text('${sv['full_name'] ?? ''}',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            Text('${sv['student_code'] ?? ''} • ${sv['class_name'] ?? ''}',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                            if ('${sv['email'] ?? ''}'.isNotEmpty)
                              Text('${sv['email']}',
                                style: TextStyle(fontSize: 10, color: Colors.grey.shade400)),
                            // Giới tính + ngày đăng ký
                            if ('${sv['gender'] ?? ''}'.isNotEmpty || '${sv['register_date'] ?? ''}'.isNotEmpty)
                              Text(
                                [
                                  if ('${sv['gender'] ?? ''}'.isNotEmpty) '${sv['gender']}',
                                  if ('${sv['register_date'] ?? ''}'.isNotEmpty)
                                    'ĐK: ${_fmtDate('${sv['register_date']}')}',
                                ].join(' • '),
                                style: TextStyle(fontSize: 10, color: Colors.grey.shade400),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 50,
                        child: total != null
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(total.toStringAsFixed(2),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: passed ? Colors.green.shade700 : Colors.red.shade700,
                                    ),
                                    textAlign: TextAlign.center),
                                  if (letter.isNotEmpty)
                                    Text(letter,
                                      style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                                      textAlign: TextAlign.center),
                                ],
                              )
                            : Text('--',
                                style: TextStyle(color: Colors.grey.shade400),
                                textAlign: TextAlign.center),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

        // Export button
        if (_students.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: FilledButton.icon(
              icon: _exporting
                  ? const SizedBox(width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.download_rounded),
              label: Text(_exporting
                  ? 'Đang xuất...'
                  : 'Xuất CSV — ${_students.length} sinh viên'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                backgroundColor: const Color(0xFF2E7D32),
              ),
              onPressed: _exporting ? null : _exportCsv,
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
    return Row(
      children: [
        Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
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
