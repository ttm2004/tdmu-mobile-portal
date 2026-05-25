import 'package:flutter/material.dart';

import '../../../services/api_client.dart';

class StudentTuitionScreen extends StatefulWidget {
  const StudentTuitionScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<StudentTuitionScreen> createState() => _StudentTuitionScreenState();
}

class _StudentTuitionScreenState extends State<StudentTuitionScreen> {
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
      final data = await widget.apiClient.myTuition();
      if (mounted) setState(() { _data = data; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Học phí'),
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
    final summary = (_data?['summary'] as Map? ?? {}).cast<String, dynamic>();
    final invoices = (_data?['invoices'] as List? ?? []).cast<Map<String, dynamic>>();
    final debtCount = int.tryParse('${summary['debt_count'] ?? 0}') ?? 0;
    final totalNet = double.tryParse('${summary['total_net'] ?? 0}') ?? 0;
    final totalPaid = double.tryParse('${summary['total_paid'] ?? 0}') ?? 0;
    final totalRemaining = double.tryParse('${summary['total_remaining'] ?? 0}') ?? 0;
    final paidPct = totalNet > 0 ? (totalPaid / totalNet).clamp(0.0, 1.0) : 0.0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Summary card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1565C0), Color(0xFF0D47A1)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Tổng quan học phí',
                style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 4),
              Text(_money(totalNet),
                style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              // Progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: paidPct,
                  backgroundColor: Colors.white.withOpacity(0.2),
                  color: Colors.greenAccent,
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Đã đóng: ${_money(totalPaid)}',
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
                  Text('${(paidPct * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _SummaryItem(
                    label: 'Đã đóng', value: _money(totalPaid), color: Colors.greenAccent)),
                  Expanded(child: _SummaryItem(
                    label: 'Còn nợ', value: _money(totalRemaining),
                    color: totalRemaining > 0 ? Colors.redAccent : Colors.greenAccent)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Debt warning
        if (debtCount > 0)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.shade100,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.lock_rounded, color: Colors.red, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Cảnh báo nợ học phí',
                        style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 13)),
                      Text('Còn $debtCount hóa đơn chưa hoàn tất. Đăng ký học phần có thể bị khóa.',
                        style: TextStyle(color: Colors.red.shade700, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),

        // Invoice list
        if (invoices.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Column(
                children: [
                  Icon(Icons.receipt_long_rounded, size: 56, color: Colors.grey.shade300),
                  const SizedBox(height: 12),
                  Text('Chưa có hóa đơn học phí',
                    style: TextStyle(color: Colors.grey.shade500)),
                ],
              ),
            ),
          )
        else ...[
          Row(
            children: [
              const Icon(Icons.receipt_long_rounded, size: 18, color: Color(0xFF1565C0)),
              const SizedBox(width: 8),
              Text('Danh sách hóa đơn (${invoices.length})',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 10),
          ...invoices.map((inv) => _InvoiceCard(invoice: inv)),
        ],
      ],
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 11)),
        Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 14)),
      ],
    );
  }
}

class _InvoiceCard extends StatelessWidget {
  const _InvoiceCard({required this.invoice});
  final Map<String, dynamic> invoice;

  @override
  Widget build(BuildContext context) {
    final status = '${invoice['status'] ?? ''}';
    final (statusLabel, statusColor) = switch (status) {
      'paid' => ('Đã đóng', Colors.green),
      'partial' => ('Đóng một phần', Colors.blue),
      'overdue' => ('Quá hạn', Colors.red),
      'waived' => ('Miễn giảm', Colors.grey),
      _ => ('Chưa đóng', Colors.orange),
    };

    final payments = (invoice['payments'] as List? ?? []).cast<Map<String, dynamic>>();
    final remaining = double.tryParse('${invoice['remaining_amount'] ?? 0}') ?? 0;
    final net = double.tryParse('${invoice['net_amount'] ?? 0}') ?? 0;
    final paid = double.tryParse('${invoice['paid_amount'] ?? 0}') ?? 0;
    final paidPct = net > 0 ? (paid / net).clamp(0.0, 1.0) : 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          title: Text('${invoice['period_title'] ?? 'Hóa đơn'}',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${invoice['semester_name'] ?? ''} • Hạn: ${_fmtDate(invoice['due_date']?.toString() ?? '')}',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: paidPct,
                  backgroundColor: Colors.grey.shade200,
                  color: statusColor,
                  minHeight: 4,
                ),
              ),
            ],
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(statusLabel,
                  style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
              if (remaining > 0) ...[
                const SizedBox(height: 2),
                Text(_money(remaining),
                  style: const TextStyle(color: Colors.red, fontSize: 11, fontWeight: FontWeight.bold)),
              ],
            ],
          ),
          children: [
            const Divider(height: 1),
            const SizedBox(height: 12),
            // Thông tin chi tiết hóa đơn — đầy đủ như PHP
            if ((invoice['unit_price'] != null &&
                double.tryParse('${invoice['unit_price']}') != null &&
                (double.tryParse('${invoice['unit_price']}') ?? 0) > 0))
              _DetailRow('Đơn giá / TC', _money(invoice['unit_price'])),
            if ((invoice['total_credits'] != null &&
                int.tryParse('${invoice['total_credits']}') != null &&
                (int.tryParse('${invoice['total_credits']}') ?? 0) > 0))
              _DetailRow('Số tín chỉ', '${invoice['total_credits']} TC'),
            if ('${invoice['open_date'] ?? ''}'.isNotEmpty)
              _DetailRow('Ngày công bố', _fmtDate('${invoice['open_date']}')),
            _DetailRow('Học phí gốc', _money(invoice['gross_amount'])),
            _DetailRow('Miễn giảm', _money(invoice['discount'])),
            _DetailRow('Phải đóng', _money(invoice['net_amount']), bold: true),
            _DetailRow('Đã đóng', _money(invoice['paid_amount']),
              valueColor: Colors.green.shade700),
            _DetailRow('Còn lại', _money(invoice['remaining_amount']),
              valueColor: remaining > 0 ? Colors.red.shade700 : Colors.green.shade700,
              bold: true),
            if (payments.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.history_rounded, size: 14, color: Colors.grey),
                  const SizedBox(width: 6),
                  Text('Lịch sử thanh toán',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey.shade700)),
                ],
              ),
              const SizedBox(height: 6),
              ...payments.map((p) => Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, color: Colors.green, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_money(p['amount']),
                            style: const TextStyle(fontWeight: FontWeight.bold,
                              fontSize: 13, color: Colors.green)),
                          Text(
                            '${_methodLabel(p['method'])} ${p['reference'] != null && '${p['reference']}'.isNotEmpty ? '• ${p['reference']}' : ''}',
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                          if ('${p['note'] ?? ''}'.isNotEmpty)
                            Text('${p['note']}',
                              style: TextStyle(fontSize: 10, color: Colors.grey.shade500,
                                fontStyle: FontStyle.italic)),
                        ],
                      ),
                    ),
                    Text(_fmtDate('${p['paid_at'] ?? ''}'),
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                  ],
                ),
              )),
            ],
          ],
        ),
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
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value, {this.bold = false, this.valueColor});
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600))),
          Text(value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: bold ? FontWeight.bold : FontWeight.w500,
              color: valueColor,
            )),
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

String _methodLabel(dynamic method) {
  return switch ('$method') {
    'cash'          => 'Tiền mặt',
    'bank_transfer' => 'Chuyển khoản',
    'online'        => 'Online',
    'other'         => 'Khác',
    _               => '$method',
  };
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
