import 'package:flutter/material.dart';

import '../screens/async_list_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/report_dashboard_screen.dart';
import '../services/api_client.dart';
import 'module_feature.dart';

class ModuleFeatureScreen extends StatelessWidget {
  const ModuleFeatureScreen({
    super.key,
    required this.apiClient,
    required this.feature,
  });

  final ApiClient apiClient;
  final ModuleFeature feature;

  @override
  Widget build(BuildContext context) {
    if (feature.kind == ModuleFeatureKind.report) {
      return ReportDashboardScreen(apiClient: apiClient);
    }

    if (feature.kind == ModuleFeatureKind.profile && feature.endpoint != null) {
      return ProfileScreen(
        title: feature.title,
        loader: () async {
          final response = await apiClient.getJson(feature.endpoint!);
          return (response['data'] as Map).cast<String, dynamic>();
        },
      );
    }

    if (feature.kind == ModuleFeatureKind.list && feature.endpoint != null) {
      return AsyncListScreen(
        title: feature.title,
        loader: () => apiClient.list(feature.endpoint!),
        itemTitle: _titleFor(feature.title),
        itemSubtitle: _subtitleFor(feature.title),
        itemTrailing: _trailingFor(feature.title),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(feature.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Icon(feature.icon, size: 48),
          const SizedBox(height: 16),
          Text(
            feature.title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(feature.subtitle),
          const SizedBox(height: 24),
          Card(
            child: ListTile(
              leading: const Icon(Icons.code),
              title: const Text('File web gốc'),
              subtitle: Text(feature.sourcePath),
            ),
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.api),
              title: Text('Trạng thái chuyển đổi'),
              subtitle: Text(
                'Màn này đã được đặt trong đúng module Flutter. Bước tiếp theo là tách nghiệp vụ PHP thành API JSON rồi nối form/bảng tương ứng.',
              ),
            ),
          ),
        ],
      ),
    );
  }

  ItemTitle _titleFor(String title) {
    return (item) {
      if (item['subject_name'] != null) return '${item['subject_name']}';
      if (item['full_name'] != null) return '${item['full_name']}';
      if (item['semester_name'] != null) return '${item['semester_name']}';
      if (item['title'] != null) return '${item['title']}';
      if (item['section_code'] != null) return '${item['section_code']}';
      return title;
    };
  }

  ItemSubtitle _subtitleFor(String title) {
    return (item) {
      final parts = <String>[
        if (item['section_code'] != null) '${item['section_code']}',
        if (item['student_code'] != null) '${item['student_code']}',
        if (item['teacher_code'] != null) '${item['teacher_code']}',
        if (item['class_name'] != null) '${item['class_name']}',
        if (item['faculty_name'] != null) '${item['faculty_name']}',
        if (item['semester_name'] != null) '${item['semester_name']}',
        if (item['content'] != null) '${item['content']}',
      ];
      return parts.isEmpty ? 'Dữ liệu từ API ${feature.endpoint}' : parts.join(' • ');
    };
  }

  ItemTrailing? _trailingFor(String title) {
    return (item) {
      if (item['status'] != null) return '${item['status']}';
      if (item['academic_status'] != null) return '${item['academic_status']}';
      if (item['current_students'] != null && item['max_students'] != null) {
        return '${item['current_students']}/${item['max_students']}';
      }
      return null;
    };
  }
}

