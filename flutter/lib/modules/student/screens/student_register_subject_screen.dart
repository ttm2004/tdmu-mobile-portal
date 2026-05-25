import 'package:flutter/material.dart';

import '../../../services/api_client.dart';

class StudentRegisterSubjectScreen extends StatefulWidget {
  const StudentRegisterSubjectScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<StudentRegisterSubjectScreen> createState() => _StudentRegisterSubjectScreenState();
}

class _StudentRegisterSubjectScreenState extends State<StudentRegisterSubjectScreen> {
  List<Map<String, dynamic>> _sections = [];
  List<Map<String, dynamic>> _registeredSections = []; // đã đăng ký trong HK
  int _totalCredits = 0;
  double _totalFee = 0;
  bool _loading = true;
  String? _error;
  String _search = '';
  String _filter = 'all'; // all | conflict | available | registered

  // Trạng thái nghiệp vụ
  Map<String, dynamic>? _regStatus;
  bool _loadingStatus = true;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() { _loading = true; _loadingStatus = true; _error = null; });
    // Gọi song song: danh sách lớp + trạng thái đăng ký
    await Future.wait([_loadSections(), _loadStatus()]);
  }

  Future<void> _loadSections() async {
    try {
      // Dùng endpoint mới: lọc theo CTĐT, kèm trùng lịch/trùng môn
      final result = await widget.apiClient.mySectionsForRegister();
      if (mounted) {
        setState(() {
          _sections = (result['sections'] as List? ?? []).cast<Map<String, dynamic>>();
          _registeredSections = (result['registered'] as List? ?? []).cast<Map<String, dynamic>>();
          _totalCredits = int.tryParse('${result['total_credits'] ?? 0}') ?? 0;
          _totalFee = double.tryParse('${result['total_fee'] ?? 0}') ?? 0;
          _loading = false;
        });
        // Cập nhật regStatus từ semester info
        final semester = result['semester'] as Map<String, dynamic>?;
        final regOpen = result['reg_open'] == true;
        if (semester != null && mounted) {
          setState(() {
            _regStatus = {
              ..._regStatus ?? {},
              'semester': semester,
              'semester_open': semester != null,
              'in_register_window': regOpen,
              'reg_message': result['reg_message'] ?? '',
              'register_end': semester['register_end'],
            };
            _loadingStatus = false;
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _loadStatus() async {
    try {
      final status = await widget.apiClient.checkRegistrationStatus();
      if (mounted) setState(() { _regStatus = status; _loadingStatus = false; });
    } catch (_) {
      if (mounted) setState(() { _loadingStatus = false; });
    }
  }

  Future<void> _register(Map<String, dynamic> item) async {
    // Kiểm tra nợ học phí trước khi cho đăng ký
    final hasDebt = _regStatus?['has_debt'] == true;
    if (hasDebt) {
      final overdueCount = _regStatus?['overdue_count'] ?? _regStatus?['debt_count'] ?? 0;
      final remaining = _regStatus?['total_remaining'] ?? 0;
      final academicStatus = _regStatus?['academic_status'] ?? '';
      final isStatusBlock = academicStatus == 'suspended' || academicStatus == 'debt';
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(children: [
            const Icon(Icons.lock_rounded, color: Colors.red, size: 22),
            const SizedBox(width: 8),
            const Text('Bị khóa đăng ký', style: TextStyle(color: Colors.red)),
          ]),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isStatusBlock
                  ? 'Tài khoản của bạn đang bị khóa do trạng thái học vụ.'
                  : 'Bạn có $overdueCount hóa đơn học phí đã quá hạn chưa thanh toán.'),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(children: [
                  const Icon(Icons.payments_rounded, color: Colors.red, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Còn nợ: ${_money(remaining)}',
                    style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                  ),
                ]),
              ),
              const SizedBox(height: 10),
              const Text(
                'Vui lòng đóng học phí trước khi đăng ký học phần.',
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                minimumSize: const Size(100, 38),
              ),
              child: const Text('Đã hiểu'),
            ),
          ],
        ),
      );
      return;
    }

    // Kiểm tra cửa sổ đăng ký
    final inWindow = _regStatus?['in_register_window'] == true;
    final semesterOpen = _regStatus?['semester_open'] == true;
    if (!semesterOpen) {
      if (!mounted) return;
      _showWarning('Hiện không có học kỳ nào đang mở đăng ký.');
      return;
    }
    if (!inWindow) {
      final regStart = _regStatus?['register_start'];
      final regEnd = _regStatus?['register_end'];
      final msg = (regStart != null && regEnd != null)
          ? 'Thời gian đăng ký: ${_fmtDate(regStart)} – ${_fmtDate(regEnd)}'
          : 'Chưa trong thời gian đăng ký học phần.';
      if (!mounted) return;
      _showWarning(msg);
      return;
    }

    final sectionId = int.tryParse('${item['id']}') ?? 0;
    final ds = '${item['day_sessions'] ?? ''}';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Xác nhận đăng ký'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${item['subject_name'] ?? ''}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 10),
            _ConfirmRow(Icons.tag, '${item['section_code'] ?? ''}'),
            _ConfirmRow(Icons.person_outline, '${item['teacher_name'] ?? 'Chưa phân công'}'),
            _ConfirmRow(Icons.room_outlined, '${item['room'] ?? '-'}'),
            if (ds.isNotEmpty)
              _ConfirmRow(Icons.schedule_outlined, _formatDaySessions(ds)),
            _ConfirmRow(Icons.school_rounded, '${item['credits'] ?? ''} tín chỉ'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(minimumSize: const Size(90, 38)),
            child: const Text('Đăng ký'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await widget.apiClient.registerCourseSection(sectionId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text('Đăng ký "${item['subject_name']}" thành công')),
            ]),
            backgroundColor: Colors.green.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        _loadSections(); // reload danh sách
      }
    } on ApiException catch (e) {
      if (mounted) {
        if (e.message.toLowerCase().contains('học phí') ||
            e.message.toLowerCase().contains('no hoc phi')) {
          _loadStatus();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(children: [
              const Icon(Icons.error_outline, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(e.message)),
            ]),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e, st) {
      debugPrint('REGISTER ERROR: $e\n$st');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(children: [
              const Icon(Icons.error_outline, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text('Lỗi: $e')),
            ]),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    }
  }

  void _showWarning(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(children: [
          const Icon(Icons.warning_rounded, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(msg)),
        ]),
        backgroundColor: Colors.orange.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  List<Map<String, dynamic>> get _filtered {
    var list = _sections;
    // Lọc theo filter mode
    switch (_filter) {
      case 'conflict':
        list = list.where((s) => s['has_schedule_conflict'] == true).toList();
        break;
      case 'available':
        final current = int.tryParse('${list.first['current_students'] ?? 0}') ?? 0;
        list = list.where((s) {
          final cur = int.tryParse('${s['current_students'] ?? 0}') ?? 0;
          final max = int.tryParse('${s['max_students'] ?? 0}') ?? 0;
          return max == 0 || cur < max;
        }).toList();
        break;
      case 'registered':
        list = list.where((s) => s['my_status'] == 'registered' || s['my_status'] == 'auto_enrolled').toList();
        break;
      default:
        break;
    }
    // Tìm kiếm
    if (_search.isEmpty) return list;
    final q = _search.toLowerCase();
    return list.where((s) =>
      '${s['subject_name']}'.toLowerCase().contains(q) ||
      '${s['section_code']}'.toLowerCase().contains(q) ||
      '${s['teacher_name']}'.toLowerCase().contains(q) ||
      '${s['subject_code']}'.toLowerCase().contains(q),
    ).toList();
  }

  @override
  Widget build(BuildContext context) {
    final hasDebt = _regStatus?['has_debt'] == true;
    final inWindow = _regStatus?['in_register_window'] == true;
    final semesterOpen = _regStatus?['semester_open'] == true;
    final semester = _regStatus?['semester'] as Map<String, dynamic>?;
    final regEnd = _regStatus?['register_end']?.toString();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Đăng ký học phần'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAll)],
      ),
      body: Column(
        children: [
          // ── Banner nghiệp vụ ──────────────────────────────────────
          if (!_loadingStatus) ...[
            if (hasDebt)
              _StatusBanner(
                icon: Icons.lock_rounded, color: Colors.red,
                title: _regStatus?['academic_status'] == 'suspended' || _regStatus?['academic_status'] == 'debt'
                    ? 'Bị khóa đăng ký do trạng thái học vụ'
                    : 'Bị khóa đăng ký do nợ học phí quá hạn',
                subtitle: 'Còn nợ ${_money(_regStatus?['total_remaining'])} • ${_regStatus?['overdue_count'] ?? _regStatus?['debt_count']} hóa đơn quá hạn',
              )
            else if (!semesterOpen)
              const _StatusBanner(
                icon: Icons.event_busy_rounded, color: Colors.grey,
                title: 'Chưa có học kỳ mở đăng ký',
                subtitle: 'Liên hệ Phòng Đào tạo để biết thêm thông tin',
              )
            else if (!inWindow)
              _StatusBanner(
                icon: Icons.schedule_rounded, color: Colors.orange,
                title: 'Chưa trong thời gian đăng ký',
                subtitle: regEnd != null ? 'Hạn đăng ký: ${_fmtDate(regEnd)}' : 'Xem lịch tại Phòng Đào tạo',
              )
            else if (semester != null)
              _StatusBanner(
                icon: Icons.check_circle_rounded, color: Colors.green,
                title: 'Đang trong thời gian đăng ký',
                subtitle: '${semester['semester_name'] ?? ''} • Hạn: ${_fmtDate(regEnd ?? '')}',
              ),
          ],

          // ── Search + Filter bar ───────────────────────────────────
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Tìm mã môn, tên môn, mã lớp, giảng viên...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _search.isNotEmpty
                        ? IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _search = ''))
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF5F7FA),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
                const SizedBox(height: 8),
                // Filter chips (giống PHP courseFilter)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterChip(label: 'Tất cả', value: 'all', current: _filter, onTap: (v) => setState(() => _filter = v)),
                      _FilterChip(label: 'Đã đăng ký', value: 'registered', current: _filter, onTap: (v) => setState(() => _filter = v)),
                      _FilterChip(label: 'Còn chỗ', value: 'available', current: _filter, onTap: (v) => setState(() => _filter = v)),
                      _FilterChip(label: '⚠ Trùng lịch', value: 'conflict', current: _filter, onTap: (v) => setState(() => _filter = v), color: Colors.orange),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Count bar
          if (!_loading && _error == null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              color: const Color(0xFFF5F7FA),
              child: Row(
                children: [
                  Text('${_filtered.length} lớp học phần',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  const Spacer(),
                  if (_registeredSections.isNotEmpty)
                    Text('Đã đăng ký: $_totalCredits TC • ${_money(_totalFee)}',
                      style: TextStyle(fontSize: 12, color: Colors.green.shade700, fontWeight: FontWeight.w600)),
                ],
              ),
            ),

          // ── Danh sách lớp có thể đăng ký ────────────────────────
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? _ErrorView(message: _error!, onRetry: _loadAll)
                    : _filtered.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.search_off_rounded, size: 56, color: Colors.grey.shade300),
                                const SizedBox(height: 12),
                                Text(
                                  _search.isEmpty ? 'Không có lớp học phần nào' : 'Không tìm thấy kết quả',
                                  style: TextStyle(color: Colors.grey.shade500),
                                ),
                              ],
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.all(12),
                            children: [
                              // Danh sách lớp có thể đăng ký
                              ..._filtered.map((item) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _SectionCard(
                                  item: item,
                                  blocked: hasDebt || !inWindow,
                                  onRegister: () => _register(item),
                                ),
                              )),

                              // Bảng đã đăng ký (giống PHP phần dưới)
                              if (_registeredSections.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.green.shade700,
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.check_circle_rounded, color: Colors.white, size: 16),
                                      const SizedBox(width: 8),
                                      Text('Học phần đã đăng ký (${_registeredSections.length} môn)',
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                                      const Spacer(),
                                      Text('$_totalCredits TC',
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                                    ],
                                  ),
                                ),
                                ..._registeredSections.asMap().entries.map((e) => _RegisteredRow(
                                  item: e.value,
                                  isLast: e.key == _registeredSections.length - 1,
                                  regOpen: inWindow && !hasDebt,
                                  onCancel: () async {
                                    final sectionId = int.tryParse('${e.value['course_section_id']}') ?? 0;
                                    if (sectionId == 0) return;
                                    try {
                                      await widget.apiClient.cancelCourseSection(sectionId);
                                      _loadAll();
                                    } on ApiException catch (err) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                          content: Text(err.message),
                                          backgroundColor: Colors.red.shade700,
                                          behavior: SnackBarBehavior.floating,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ));
                                      }
                                    }
                                  },
                                )),
                                // Footer tổng kết
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.green.shade50,
                                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
                                    border: Border.all(color: Colors.green.shade100),
                                  ),
                                  child: Row(
                                    children: [
                                      Text('Tổng: ${_registeredSections.length} môn • $_totalCredits TC',
                                        style: TextStyle(fontSize: 12, color: Colors.green.shade700)),
                                      const Spacer(),
                                      Text('Tạm tính: ${_money(_totalFee)}',
                                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.green.shade800)),
                                    ],
                                  ),
                                ),
                              ],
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
    return labels.join(', ');
  }

  String _fmtDate(String d) {
    if (d.isEmpty) return '--';
    try {
      final dt = DateTime.parse(d);
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) { return d; }
  }
}

// ── Banner trạng thái nghiệp vụ ─────────────────────────────────────────────
class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        border: Border(bottom: BorderSide(color: color.withOpacity(0.2))),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color)),
                Text(subtitle,
                  style: TextStyle(fontSize: 11, color: color.withOpacity(0.8))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Section card ─────────────────────────────────────────────────────────────
class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.item,
    required this.blocked,
    required this.onRegister,
  });
  final Map<String, dynamic> item;
  final bool blocked;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    final current = int.tryParse('${item['current_students'] ?? 0}') ?? 0;
    final max = int.tryParse('${item['max_students'] ?? 0}') ?? 0;
    final isFull = max > 0 && current >= max;
    final pct = max > 0 ? current / max : 0.0;
    final ds = '${item['day_sessions'] ?? ''}';
    final canRegister = !isFull && !blocked;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)],
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isFull
                  ? Colors.red.withOpacity(0.05)
                  : const Color(0xFF1565C0).withOpacity(0.05),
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
                    color: isFull ? Colors.red.withOpacity(0.1) : Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$current/$max',
                    style: TextStyle(
                      color: isFull ? Colors.red.shade700 : Colors.green.shade700,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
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
                _DetailLine(Icons.tag, '${item['section_code'] ?? ''} • ${item['semester_name'] ?? ''}'),
                _DetailLine(Icons.person_outline, '${item['teacher_name'] ?? 'Chưa phân công'}'),
                _DetailLine(Icons.room_outlined, 'Phòng: ${item['room'] ?? '-'}'),
                if (ds.isNotEmpty)
                  _DetailLine(Icons.schedule_outlined, _formatDaySessions(ds)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pct.clamp(0.0, 1.0),
                    backgroundColor: Colors.grey.shade200,
                    color: isFull ? Colors.red : (pct > 0.8 ? Colors.orange : Colors.green),
                    minHeight: 5,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1565C0).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('${item['credits'] ?? ''} TC',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF1565C0),
                          fontWeight: FontWeight.bold,
                        )),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: canRegister ? onRegister : null,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(90, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        backgroundColor: isFull
                            ? Colors.grey
                            : blocked
                                ? Colors.grey
                                : const Color(0xFF1565C0),
                      ),
                      child: Text(
                        isFull ? 'Đã đầy' : (blocked ? 'Bị khóa' : 'Đăng ký'),
                        style: const TextStyle(fontSize: 13),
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
    return labels.join(', ');
  }
}

class _ConfirmRow extends StatelessWidget {
  const _ConfirmRow(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          Icon(icon, size: 15, color: Colors.grey.shade500),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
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

// ── Filter chip ──────────────────────────────────────────────────────────────
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.value,
    required this.current,
    required this.onTap,
    this.color,
  });
  final String label;
  final String value;
  final String current;
  final ValueChanged<String> onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final selected = current == value;
    final activeColor = color ?? const Color(0xFF1565C0);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => onTap(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? activeColor : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? activeColor : Colors.grey.shade300,
            ),
            boxShadow: selected
                ? [BoxShadow(color: activeColor.withOpacity(0.25), blurRadius: 6, offset: const Offset(0, 2))]
                : [],
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
              color: selected ? Colors.white : Colors.grey.shade700,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Registered row ────────────────────────────────────────────────────────────
class _RegisteredRow extends StatelessWidget {
  const _RegisteredRow({
    required this.item,
    required this.isLast,
    required this.regOpen,
    required this.onCancel,
  });
  final Map<String, dynamic> item;
  final bool isLast;
  final bool regOpen;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final subjectName = '${item['subject_name'] ?? ''}';
    final sectionCode = '${item['section_code'] ?? ''}';
    final credits = '${item['credits'] ?? ''}';
    final teacherName = '${item['teacher_name'] ?? 'Chưa phân công'}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: isLast
              ? BorderSide.none
              : BorderSide(color: Colors.grey.shade100),
          left: const BorderSide(color: Color(0xFF2E7D32), width: 3),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(subjectName,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text('$sectionCode • $teacherName',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text('$credits TC',
              style: const TextStyle(fontSize: 11, color: Color(0xFF2E7D32), fontWeight: FontWeight.bold)),
          ),
          if (regOpen) ...[
            const SizedBox(width: 6),
            IconButton(
              icon: const Icon(Icons.cancel_outlined, color: Colors.red, size: 20),
              onPressed: onCancel,
              tooltip: 'Hủy đăng ký',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            ),
          ],
        ],
      ),
    );
  }
}

String _money(dynamic value) {
  final number = double.tryParse('${value ?? 0}') ?? 0;
  if (number == 0) return '0đ';
  final s = number.toStringAsFixed(0);
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return '${buf}đ';
}
