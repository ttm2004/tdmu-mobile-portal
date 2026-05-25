import 'package:flutter/material.dart';

import '../services/api_client.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.title,
    required this.loader,
  });

  final String title;
  final Future<Map<String, dynamic>> Function() loader;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.loader();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            final message = snapshot.error is ApiException
                ? (snapshot.error as ApiException).message
                : 'Không tải được hồ sơ.';
            return Center(child: Text(message, textAlign: TextAlign.center));
          }
          final data = snapshot.data ?? const {};
          final name = '${data['full_name'] ?? 'Người dùng'}';
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              CircleAvatar(
                radius: 42,
                child: Text(name.isEmpty ? 'U' : name.characters.first.toUpperCase()),
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  name,
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 20),
              _InfoTile(label: 'Mã sinh viên/giảng viên', value: data['student_code'] ?? data['teacher_code']),
              _InfoTile(label: 'Email', value: data['email']),
              _InfoTile(label: 'Số điện thoại', value: data['phone']),
              _InfoTile(label: 'Khoa/Viện', value: data['faculty_name']),
              _InfoTile(label: 'Ngành', value: data['major_name']),
              _InfoTile(label: 'Lớp', value: data['class_name']),
              _InfoTile(label: 'Trình độ', value: data['degree']),
              _InfoTile(label: 'Chuyên môn', value: data['specialization']),
              _InfoTile(label: 'Trạng thái học tập', value: data['academic_status']),
            ],
          );
        },
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.label, required this.value});

  final String label;
  final Object? value;

  @override
  Widget build(BuildContext context) {
    final text = value?.toString() ?? '';
    if (text.isEmpty) return const SizedBox.shrink();
    return Card(
      child: ListTile(
        title: Text(label),
        subtitle: Text(text),
      ),
    );
  }
}
