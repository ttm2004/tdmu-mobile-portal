import 'package:flutter/material.dart';

import '../../../services/api_client.dart';

class TeacherEvaluationScreen extends StatefulWidget {
  const TeacherEvaluationScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<TeacherEvaluationScreen> createState() => _TeacherEvaluationScreenState();
}

class _TeacherEvaluationScreenState extends State<TeacherEvaluationScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;
  int? _selectedPeriodId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({int? periodId}) async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await widget.apiClient.myTeacherEvaluations(periodId: periodId);
      if (mounted) {
        setState(() {
          _data = data;
          _selectedPeriodId = int.tryParse('${data['active_period_id'] ?? 0}');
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
        title: const Text('Kết quả đánh giá'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: () => _load())],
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
    final results = (_data?['results'] as List? ?? []).cast<Map<String, dynamic>>();

    double? overallAvg;
    if (results.isNotEmpty) {
      final avgs = results
          .map((r) => double.tryParse('${r['avg_rating'] ?? ''}'))
          .whereType<double>()
          .toList();
      if (avgs.isNotEmpty) overallAvg = avgs.reduce((a, b) => a + b) / avgs.length;
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Chọn đợt đánh giá
        if (periods.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)],
            ),
            child: DropdownButtonFormField<int>(
              value: _selectedPeriodId,
              decoration: InputDecoration(
                labelText: 'Đợt đánh giá',
                prefixIcon: const Icon(Icons.assignment_rounded),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              hint: const Text('-- Chọn đợt đánh giá --'),
              isExpanded: true,
              items: periods.map((p) {
                final id = int.tryParse('${p['id']}') ?? 0;
                return DropdownMenuItem(
                  value: id,
                  child: Text(
                    '${p['title'] ?? ''} (${p['semester_name'] ?? ''} ${p['school_year'] ?? ''})',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                );
              }).toList(),
              onChanged: (v) { if (v != null) _load(periodId: v); },
            ),
          ),
        const SizedBox(height: 16),

        if (results.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.bar_chart_rounded, size: 64, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  Text('Chưa có sinh viên nào đánh giá trong đợt này',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 15)),
                ],
              ),
            ),
          )
        else ...[
          // Tổng quan
          if (overallAvg != null)
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [_avgColor(overallAvg), _avgColor(overallAvg).withOpacity(0.7)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Điểm trung bình tổng',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                      Text(overallAvg.toStringAsFixed(2),
                        style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
                      Text('/ 5.0 • ${results.length} lớp',
                        style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    ],
                  ),
                  const Spacer(),
                  Column(
                    children: List.generate(5, (i) => Icon(
                      i < overallAvg!.round() ? Icons.star_rounded : Icons.star_border_rounded,
                      color: Colors.amber, size: 22,
                    )),
                  ),
                ],
              ),
            ),

          Text('Chi tiết theo lớp',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          ...results.asMap().entries.map((e) => _ResultCard(
            index: e.key + 1,
            result: e.value,
            periodId: _selectedPeriodId ?? 0,
            apiClient: widget.apiClient,
          )),
        ],
      ],
    );
  }

  Color _avgColor(double v) {
    if (v >= 4.5) return const Color(0xFF1B5E20);
    if (v >= 4.0) return const Color(0xFF2E7D32);
    if (v >= 3.0) return Colors.orange.shade700;
    return Colors.red.shade700;
  }
}

// ── Card tổng hợp mỗi lớp — nhấn để xem chi tiết ────────────────────────────
class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.index,
    required this.result,
    required this.periodId,
    required this.apiClient,
  });
  final int index;
  final Map<String, dynamic> result;
  final int periodId;
  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    final avg = double.tryParse('${result['avg_rating'] ?? ''}');
    final responseCount = int.tryParse('${result['response_count'] ?? 0}') ?? 0;
    final pct = avg != null ? (avg / 5.0).clamp(0.0, 1.0) : 0.0;
    final color = avg == null ? Colors.grey
        : avg >= 4.0 ? Colors.green
        : avg >= 3.0 ? Colors.orange
        : Colors.red;

    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => _EvaluationDetailScreen(
          sectionId: int.tryParse('${result['section_id']}') ?? 0,
          periodId: periodId,
          sectionCode: '${result['section_code'] ?? ''}',
          subjectName: '${result['subject_name'] ?? ''}',
          apiClient: apiClient,
        ),
      )),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)],
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: color.withOpacity(0.1),
              child: Text('$index',
                style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${result['subject_name'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  Text('${result['section_code'] ?? ''} • ${result['semester_name'] ?? ''} ${result['school_year'] ?? ''}',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: pct,
                            backgroundColor: Colors.grey.shade200,
                            color: color,
                            minHeight: 5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(Icons.people_rounded, size: 12, color: Colors.grey.shade500),
                      const SizedBox(width: 3),
                      Text('$responseCount SV',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (avg != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(avg.toStringAsFixed(2),
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)),
                  Text('/ 5.0', style: TextStyle(fontSize: 11, color: color.withOpacity(0.7))),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(5, (i) => Icon(
                      i < avg.round() ? Icons.star_rounded : Icons.star_border_rounded,
                      size: 13, color: Colors.amber,
                    )),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Chi tiết', style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
                      Icon(Icons.chevron_right_rounded, size: 14, color: color),
                    ],
                  ),
                ],
              )
            else
              Text('--', style: TextStyle(color: Colors.grey.shade400, fontSize: 20)),
          ],
        ),
      ),
    );
  }
}

// ── Màn hình chi tiết đánh giá một lớp (3 tab) ───────────────────────────────
class _EvaluationDetailScreen extends StatefulWidget {
  const _EvaluationDetailScreen({
    required this.sectionId,
    required this.periodId,
    required this.sectionCode,
    required this.subjectName,
    required this.apiClient,
  });
  final int sectionId;
  final int periodId;
  final String sectionCode;
  final String subjectName;
  final ApiClient apiClient;

  @override
  State<_EvaluationDetailScreen> createState() => _EvaluationDetailScreenState();
}

class _EvaluationDetailScreenState extends State<_EvaluationDetailScreen>
    with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _detail;
  bool _loading = true;
  String? _error;
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await widget.apiClient.myTeacherEvaluationDetail(
        sectionId: widget.sectionId,
        periodId: widget.periodId,
      );
      if (mounted) setState(() { _detail = data; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.sectionCode, style: const TextStyle(fontSize: 15)),
            Text(widget.subjectName,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal)),
          ],
        ),
        bottom: TabBar(
          controller: _tabCtrl,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(icon: Icon(Icons.bar_chart_rounded, size: 18), text: 'Thống kê câu hỏi'),
            Tab(icon: Icon(Icons.chat_bubble_outline_rounded, size: 18), text: 'Góp ý thêm'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _ErrorView(message: _error!, onRetry: _load)
              : TabBarView(
                  controller: _tabCtrl,
                  children: [
                    _QuestionsTab(detail: _detail!),
                    _ExtraCommentsTab(detail: _detail!),
                  ],
                ),
    );
  }
}

// ── Tab 1: Thống kê từng câu hỏi ─────────────────────────────────────────────
class _QuestionsTab extends StatelessWidget {
  const _QuestionsTab({required this.detail});
  final Map<String, dynamic> detail;

  @override
  Widget build(BuildContext context) {
    final questions = (detail['questions'] as List? ?? []).cast<Map<String, dynamic>>();
    final responseCount = int.tryParse('${detail['response_count'] ?? 0}') ?? 0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Ẩn danh notice
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 16),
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
                  'Kết quả ẩn danh hoàn toàn. Bạn chỉ thấy thống kê tổng hợp. '
                  'Tổng số phản hồi: $responseCount sinh viên.',
                  style: TextStyle(fontSize: 12, color: Colors.blue.shade700),
                ),
              ),
            ],
          ),
        ),

        if (questions.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Column(
                children: [
                  Icon(Icons.inbox_rounded, size: 56, color: Colors.grey.shade300),
                  const SizedBox(height: 12),
                  Text('Chưa có phản hồi nào',
                    style: TextStyle(color: Colors.grey.shade500)),
                ],
              ),
            ),
          )
        else
          ...questions.map((q) => _QuestionCard(question: q)),
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.question});
  final Map<String, dynamic> question;

  @override
  Widget build(BuildContext context) {
    final isRating = '${question['question_type']}' == 'rating';
    final avg = double.tryParse('${question['avg_rating'] ?? ''}');
    final answerCount = int.tryParse('${question['answer_count'] ?? 0}') ?? 0;
    final borderColor = isRating ? const Color(0xFF1565C0) : Colors.green;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: borderColor, width: 4)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header câu hỏi
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: borderColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(isRating ? Icons.star_rounded : Icons.chat_rounded,
                        size: 12, color: borderColor),
                      const SizedBox(width: 4),
                      Text(isRating ? 'Đánh giá sao' : 'Nhận xét',
                        style: TextStyle(fontSize: 10, color: borderColor, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('${question['question_text'] ?? ''}',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 12),

            if (isRating) ...[
              if (avg != null && answerCount > 0) ...[
                // Điểm trung bình + sao
                Row(
                  children: [
                    Container(
                      width: 72, height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: _ratingColor(avg), width: 3),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(avg.toStringAsFixed(1),
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold,
                              color: _ratingColor(avg))),
                          Text('/ 5', style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(child: _RatingBars(question: question, total: answerCount)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: List.generate(5, (i) => Icon(
                    i < avg.round() ? Icons.star_rounded : Icons.star_border_rounded,
                    color: Colors.amber, size: 20,
                  )),
                ),
                Text('$answerCount phản hồi',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
              ] else
                Text('Chưa có phản hồi',
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 12)),
            ] else ...[
              // Text comments
              _TextComments(question: question),
            ],
          ],
        ),
      ),
    );
  }

  Color _ratingColor(double v) {
    if (v >= 4.0) return Colors.green.shade700;
    if (v >= 3.0) return Colors.orange.shade700;
    return Colors.red.shade700;
  }
}

// ── Rating bars (1→5) ────────────────────────────────────────────────────────
class _RatingBars extends StatelessWidget {
  const _RatingBars({required this.question, required this.total});
  final Map<String, dynamic> question;
  final int total;

  @override
  Widget build(BuildContext context) {
    final bars = [
      ('5 - Rất hài lòng',      int.tryParse('${question['cnt5'] ?? 0}') ?? 0, Colors.green.shade600),
      ('4 - Hài lòng',          int.tryParse('${question['cnt4'] ?? 0}') ?? 0, Colors.teal.shade500),
      ('3 - Bình thường',       int.tryParse('${question['cnt3'] ?? 0}') ?? 0, Colors.amber.shade600),
      ('2 - Không hài lòng',    int.tryParse('${question['cnt2'] ?? 0}') ?? 0, Colors.orange.shade700),
      ('1 - Rất không hài lòng',int.tryParse('${question['cnt1'] ?? 0}') ?? 0, Colors.red.shade600),
    ];
    return Column(
      children: bars.map((b) {
        final pct = total > 0 ? b.$2 / total : 0.0;
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              SizedBox(
                width: 110,
                child: Text(b.$1, style: const TextStyle(fontSize: 10, color: Colors.grey)),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pct,
                    backgroundColor: Colors.grey.shade200,
                    color: b.$3,
                    minHeight: 10,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 20,
                child: Text('${b.$2}',
                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                  textAlign: TextAlign.right),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

// ── Text comments ─────────────────────────────────────────────────────────────
class _TextComments extends StatelessWidget {
  const _TextComments({required this.question});
  final Map<String, dynamic> question;

  @override
  Widget build(BuildContext context) {
    final raw = '${question['comments'] ?? ''}';
    final comments = raw.isEmpty
        ? <String>[]
        : raw.split('|||').map((c) => c.trim()).where((c) => c.isNotEmpty).toList();

    if (comments.isEmpty) {
      return Text('Không có nhận xét',
        style: TextStyle(color: Colors.grey.shade400, fontSize: 12));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${comments.length} nhận xét:',
          style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
        const SizedBox(height: 6),
        ...comments.map((c) => Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border(left: BorderSide(color: Colors.green.shade300, width: 3)),
          ),
          child: Text(c, style: const TextStyle(fontSize: 12)),
        )),
      ],
    );
  }
}

// ── Tab 2: Góp ý thêm ────────────────────────────────────────────────────────
class _ExtraCommentsTab extends StatelessWidget {
  const _ExtraCommentsTab({required this.detail});
  final Map<String, dynamic> detail;

  @override
  Widget build(BuildContext context) {
    final extras = (detail['extra_comments'] as List? ?? []).cast<Map<String, dynamic>>();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.amber.shade200),
          ),
          child: Row(
            children: [
              Icon(Icons.shield_rounded, color: Colors.amber.shade700, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Góp ý thêm hoàn toàn ẩn danh. Đây là ý kiến tự do sinh viên gửi thêm ngoài các câu hỏi đánh giá.',
                  style: TextStyle(fontSize: 12, color: Colors.amber.shade800),
                ),
              ),
            ],
          ),
        ),

        if (extras.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Column(
                children: [
                  Icon(Icons.chat_bubble_outline_rounded, size: 56, color: Colors.grey.shade300),
                  const SizedBox(height: 12),
                  Text('Chưa có góp ý thêm nào',
                    style: TextStyle(color: Colors.grey.shade500)),
                ],
              ),
            ),
          )
        else ...[
          Text('${extras.length} góp ý',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
          const SizedBox(height: 10),
          ...extras.asMap().entries.map((e) {
            final item = e.value;
            final dt = DateTime.tryParse('${item['created_at'] ?? ''}');
            final dateStr = dt != null
                ? '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}'
                : '';
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border(left: BorderSide(color: Colors.amber.shade400, width: 4)),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.format_quote_rounded, color: Colors.amber.shade600, size: 18),
                      const Spacer(),
                      if (dateStr.isNotEmpty)
                        Text(dateStr,
                          style: TextStyle(fontSize: 10, color: Colors.grey.shade400)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('${item['comment'] ?? ''}',
                    style: const TextStyle(fontSize: 13)),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}

// ── Shared error view ─────────────────────────────────────────────────────────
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
            Text(message, textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600)),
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
