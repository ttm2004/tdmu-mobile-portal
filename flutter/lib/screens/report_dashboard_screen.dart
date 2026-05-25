import 'package:flutter/material.dart';

import '../services/api_client.dart';

class ReportDashboardScreen extends StatefulWidget {
  const ReportDashboardScreen({super.key, required this.apiClient});

  final ApiClient apiClient;

  @override
  State<ReportDashboardScreen> createState() => _ReportDashboardScreenState();
}

class _ReportDashboardScreenState extends State<ReportDashboardScreen> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.apiClient.getJson('/reports/dashboard').then(
          (response) => (response['data'] as Map).cast<String, dynamic>(),
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tổng quan hệ thống')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  snapshot.error is ApiException
                      ? (snapshot.error as ApiException).message
                      : 'Không tải được báo cáo.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final data = snapshot.data ?? const {};
          final cards = [
            _Metric('Sinh viên', data['total_students'], Icons.people),
            _Metric('Giảng viên', data['total_teachers'], Icons.school),
            _Metric('Khoa/Viện', data['total_faculties'], Icons.account_balance),
            _Metric('Ngành học', data['total_majors'], Icons.menu_book),
            _Metric('Lớp đang mở', data['open_sections'], Icons.event_available),
            _Metric('Lượt đăng ký', data['total_enrollments'], Icons.fact_check),
            _Metric('Chưa có GV', data['no_teacher'], Icons.person_off),
            _Metric('Chưa có lịch thi', data['no_exam'], Icons.pending_actions),
          ];
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 220,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.35,
            ),
            itemCount: cards.length,
            itemBuilder: (context, index) {
              final item = cards[index];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(item.icon),
                      const Spacer(),
                      Text(
                        '${item.value ?? 0}',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      Text(item.label),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _Metric {
  const _Metric(this.label, this.value, this.icon);

  final String label;
  final Object? value;
  final IconData icon;
}
