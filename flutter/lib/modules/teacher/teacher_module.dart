import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import 'screens/teacher_dashboard_screen.dart';

class TeacherModuleScreen extends StatelessWidget {
  const TeacherModuleScreen({super.key, required this.apiClient});

  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    return TeacherDashboardScreen(apiClient: apiClient);
  }
}

