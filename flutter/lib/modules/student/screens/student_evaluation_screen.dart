import 'package:flutter/material.dart';

import '../../../services/api_client.dart';

class StudentEvaluationScreen extends StatefulWidget {
  const StudentEvaluationScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<StudentEvaluationScreen> createState() => _StudentEvaluationScreenState();
}

class _StudentEvaluationScreenState extends State<StudentEvaluationScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;
  bool _showDone = false; // hiện thông báo gửi thành công

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; _showDone = false; });
    try {
      final data = await widget.apiClient.myStudentEvaluations();
      if (mounted) setState(() { _data = data; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đánh giá giảng viên'),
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
    final periods = (_data?['periods'] as List? ?? []).cast<Map<String, dynamic>>();
    final questions = (_data?['questions'] as List? ?? []).cast<Map<String, dynamic>>();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Banner gửi thành công
        if (_showDone)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.green, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Gửi đánh giá thành công!',
                        style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                      Text('Cảm ơn bạn đã phản hồi. Ý kiến của bạn giúp nâng cao chất lượng giảng dạy.',
                        style: TextStyle(fontSize: 12, color: Colors.green.shade700)),
                    ],
                  ),
                ),
              ],
            ),
          ),

        if (periods.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Column(
                children: [
                  Icon(Icons.rate_review_rounded, size: 64, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  Text('Hiện chưa có đợt đánh giá nào đang mở',
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 15)),
                ],
              ),
            ),
          )
        else
          ...periods.map((p) => _PeriodCard(
            period: p,
            questions: questions,
            apiClient: widget.apiClient,
            onSubmitted: () {
              setState(() => _showDone = true);
              _load();
            },
          )),
      ],
    );
  }
}

// ── Period Card ───────────────────────────────────────────────────────────────
class _PeriodCard extends StatelessWidget {
  const _PeriodCard({
    required this.period,
    required this.questions,
    required this.apiClient,
    required this.onSubmitted,
  });
  final Map<String, dynamic> period;
  final List<Map<String, dynamic>> questions;
  final ApiClient apiClient;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final sections = (period['sections'] as List? ?? []).cast<Map<String, dynamic>>();
    final doneCount = sections.where((s) => s['evaluated'] == true).length;
    final total = sections.length;
    final pct = total > 0 ? doneCount / total : 0.0;
    final allDone = doneCount == total && total > 0;
    final endDate = '${period['end_date'] ?? ''}';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 12)],
      ),
      child: Column(
        children: [
          // Header gradient
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: allDone
                    ? [Colors.green.shade600, Colors.green.shade800]
                    : [const Color(0xFFAD1457), const Color(0xFF880E4F)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(allDone ? Icons.check_circle_rounded : Icons.assignment_rounded,
                      color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('${period['title'] ?? 'Đợt đánh giá'}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(allDone ? 'Hoàn thành' : 'Đang mở',
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text('${period['semester_name'] ?? ''} ${period['school_year'] ?? ''}',
                  style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12)),
                if (endDate.isNotEmpty)
                  Text('Hạn: ${_fmtDateTime(endDate)}',
                    style: const TextStyle(color: Colors.amberAccent, fontSize: 12)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: pct,
                          backgroundColor: Colors.white.withOpacity(0.25),
                          color: Colors.amberAccent,
                          minHeight: 7,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text('$doneCount/$total',
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),

          // Section list
          if (sections.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Không có lớp học phần nào trong học kỳ này.',
                style: TextStyle(color: Colors.grey.shade500)),
            )
          else
            ...sections.asMap().entries.map((e) {
              final sec = e.value;
              final evaluated = sec['evaluated'] == true;
              final isLast = e.key == sections.length - 1;
              return _SectionRow(
                sec: sec,
                evaluated: evaluated,
                isLast: isLast,
                questions: questions,
                periodId: int.tryParse('${period['id']}') ?? 0,
                apiClient: apiClient,
                onSubmitted: onSubmitted,
              );
            }),

          // Footer
          if (sections.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
                border: Border(top: BorderSide(color: Colors.grey.shade100)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Nhấn vào hàng để bắt đầu đánh giá',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                  Text(
                    allDone
                        ? '✓ Hoàn thành tất cả!'
                        : 'Còn ${total - doneCount} môn chưa đánh giá',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: allDone ? Colors.green.shade700 : Colors.red.shade600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _fmtDateTime(String d) {
    try {
      final dt = DateTime.parse(d);
      return '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
    } catch (_) { return d; }
  }
}

// ── Section Row (click để mở form đánh giá) ──────────────────────────────────
class _SectionRow extends StatelessWidget {
  const _SectionRow({
    required this.sec,
    required this.evaluated,
    required this.isLast,
    required this.questions,
    required this.periodId,
    required this.apiClient,
    required this.onSubmitted,
  });
  final Map<String, dynamic> sec;
  final bool evaluated;
  final bool isLast;
  final List<Map<String, dynamic>> questions;
  final int periodId;
  final ApiClient apiClient;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: evaluated ? null : () => _openForm(context),
      child: Container(
        decoration: BoxDecoration(
          color: evaluated ? Colors.green.shade50 : Colors.white,
          borderRadius: isLast ? const BorderRadius.vertical(bottom: Radius.circular(18)) : null,
          border: Border(top: BorderSide(color: Colors.grey.shade100)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: evaluated ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                evaluated ? Icons.check_circle_rounded : Icons.pending_rounded,
                color: evaluated ? Colors.green : Colors.orange,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${sec['subject_name'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  Text('${sec['section_code'] ?? ''} • GV: ${sec['teacher_name'] ?? ''}',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                  if ('${sec['faculty_name'] ?? ''}'.isNotEmpty)
                    Text('${sec['faculty_name']}',
                      style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
                ],
              ),
            ),
            if (!evaluated)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFAD1457).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('Đánh giá ngay',
                  style: TextStyle(fontSize: 11, color: Color(0xFFAD1457), fontWeight: FontWeight.w600)),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('Đã đánh giá',
                  style: TextStyle(fontSize: 11, color: Colors.green.shade700, fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ),
    );
  }

  void _openForm(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => _EvaluationFormScreen(
        section: sec,
        questions: questions,
        periodId: periodId,
        apiClient: apiClient,
        onSubmitted: onSubmitted,
      ),
    ));
  }
}

// ── Form đánh giá (giống student/evaluation.php) ─────────────────────────────
class _EvaluationFormScreen extends StatefulWidget {
  const _EvaluationFormScreen({
    required this.section,
    required this.questions,
    required this.periodId,
    required this.apiClient,
    required this.onSubmitted,
  });
  final Map<String, dynamic> section;
  final List<Map<String, dynamic>> questions;
  final int periodId;
  final ApiClient apiClient;
  final VoidCallback onSubmitted;

  @override
  State<_EvaluationFormScreen> createState() => _EvaluationFormScreenState();
}

class _EvaluationFormScreenState extends State<_EvaluationFormScreen> {
  final Map<int, int> _ratings = {};       // question_id → rating (1-5)
  final Map<int, TextEditingController> _textCtrls = {};
  final _extraCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    for (final q in widget.questions) {
      if ('${q['question_type']}' == 'text') {
        _textCtrls[int.tryParse('${q['id']}') ?? 0] = TextEditingController();
      }
    }
  }

  @override
  void dispose() {
    for (final c in _textCtrls.values) c.dispose();
    _extraCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // Validate: tất cả câu rating phải được chọn
    final ratingQs = widget.questions.where((q) => q['question_type'] == 'rating').toList();
    for (final q in ratingQs) {
      final qid = int.tryParse('${q['id']}') ?? 0;
      if (!_ratings.containsKey(qid)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Vui lòng đánh giá câu: ${q['question_text']}'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        return;
      }
    }

    setState(() => _submitting = true);
    try {
      final ratings = _ratings.entries
          .map((e) => {'question_id': e.key, 'rating': e.value})
          .toList();
      final comments = _textCtrls.entries
          .where((e) => e.value.text.trim().isNotEmpty)
          .map((e) => {'question_id': e.key, 'comment': e.value.text.trim()})
          .toList();

      await widget.apiClient.submitEvaluation(
        periodId: widget.periodId,
        courseSectionId: int.tryParse('${widget.section['section_id']}') ?? 0,
        teacherId: int.tryParse('${widget.section['teacher_id']}') ?? 0,
        ratings: ratings,
        comments: comments,
        extraComment: _extraCtrl.text.trim(),
      );

      if (mounted) {
        Navigator.of(context).pop();
        widget.onSubmitted();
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
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sec = widget.section;
    final name = '${sec['teacher_name'] ?? ''}';
    final degree = '${sec['degree'] ?? ''}';
    final faculty = '${sec['faculty_name'] ?? ''}';
    final ratingQs = widget.questions.where((q) => q['question_type'] == 'rating').toList();
    final textQs = widget.questions.where((q) => q['question_type'] == 'text').toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Đánh giá giảng viên'),
        backgroundColor: const Color(0xFFAD1457),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Teacher info card (giống PHP teacher-card)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1A3A5C), Color(0xFF2D5A8E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white.withOpacity(0.2),
                  child: Text(
                    name.isNotEmpty ? name.characters.first.toUpperCase() : 'T',
                    style: const TextStyle(fontSize: 20, color: Colors.amber, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Bạn đang đánh giá',
                        style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 11)),
                      Text(name,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                      if (degree.isNotEmpty)
                        Text(degree, style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12)),
                      if (faculty.isNotEmpty)
                        Text(faculty, style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 11)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Môn học', style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 10)),
                    Text('${sec['subject_name'] ?? ''}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                      textAlign: TextAlign.right),
                    Text('${sec['section_code'] ?? ''}',
                      style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 11)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Ẩn danh notice
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade100),
            ),
            child: Row(
              children: [
                const Icon(Icons.shield_rounded, color: Colors.blue, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Đánh giá hoàn toàn ẩn danh. Giảng viên và nhà trường không biết bạn là ai.',
                    style: TextStyle(fontSize: 12, color: Colors.blue.shade700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Rating questions
          if (ratingQs.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.star_rounded, color: Colors.amber, size: 18),
                      SizedBox(width: 6),
                      Text('Đánh giá chất lượng giảng dạy',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    ],
                  ),
                  Text('Bắt buộc chọn tất cả',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                  const SizedBox(height: 14),
                  ...ratingQs.asMap().entries.map((e) {
                    final q = e.value;
                    final qid = int.tryParse('${q['id']}') ?? 0;
                    final selected = _ratings[qid];
                    return _RatingQuestion(
                      index: e.key + 1,
                      question: '${q['question_text']}',
                      selected: selected,
                      onChanged: (v) => setState(() => _ratings[qid] = v),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Text questions
          if (textQs.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.chat_rounded, color: Colors.green, size: 18),
                      SizedBox(width: 6),
                      Text('Góp ý & Nhận xét',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    ],
                  ),
                  Text('Không bắt buộc',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                  const SizedBox(height: 14),
                  ...textQs.map((q) {
                    final qid = int.tryParse('${q['id']}') ?? 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TextField(
                        controller: _textCtrls[qid],
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: '${q['question_text']}',
                          hintText: 'Viết góp ý của bạn...',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Extra comment (góp ý thêm)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.amber.shade200),
              boxShadow: [BoxShadow(color: Colors.amber.withOpacity(0.08), blurRadius: 10)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.chat_bubble_outline_rounded, color: Colors.amber, size: 18),
                    SizedBox(width: 6),
                    Text('Góp ý thêm cho giảng viên',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ],
                ),
                Text('Không bắt buộc • Hoàn toàn ẩn danh',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                const SizedBox(height: 10),
                TextField(
                  controller: _extraCtrl,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: 'Ví dụ: Thầy/Cô giảng dễ hiểu, cần thêm bài tập thực hành...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.amber.shade300),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.amber.shade500, width: 2),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Submit button
          FilledButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.send_rounded),
            label: const Text('Gửi đánh giá'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFAD1457),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Hủy'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ── Rating Question Widget (star rating) ─────────────────────────────────────
class _RatingQuestion extends StatelessWidget {
  const _RatingQuestion({
    required this.index,
    required this.question,
    required this.selected,
    required this.onChanged,
  });
  final int index;
  final String question;
  final int? selected;
  final ValueChanged<int> onChanged;

  static const _labels = ['Rất không hài lòng', 'Không hài lòng', 'Bình thường', 'Hài lòng', 'Rất hài lòng'];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: selected != null ? Colors.green.shade50 : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: selected != null ? Colors.green.shade200 : Colors.grey.shade200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 22, height: 22,
                decoration: BoxDecoration(
                  color: selected != null ? Colors.green : Colors.grey.shade300,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text('$index',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(question,
                  style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
              ),
              if (selected != null)
                const Icon(Icons.check_circle_rounded, color: Colors.green, size: 16),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(5, (i) {
              final val = i + 1;
              final isSelected = selected == val;
              return GestureDetector(
                onTap: () => onChanged(val),
                child: Column(
                  children: [
                    Icon(
                      isSelected ? Icons.star_rounded : Icons.star_border_rounded,
                      color: isSelected ? Colors.amber : Colors.grey.shade400,
                      size: 36,
                    ),
                    Text('$val', style: TextStyle(
                      fontSize: 10,
                      color: isSelected ? Colors.amber.shade700 : Colors.grey.shade500,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    )),
                  ],
                ),
              );
            }),
          ),
          if (selected != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _labels[(selected! - 1).clamp(0, 4)],
                style: TextStyle(fontSize: 11, color: Colors.green.shade700, fontWeight: FontWeight.w500),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}

// ── Shared widgets ────────────────────────────────────────────────────────────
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
