import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import 'screens/student_dashboard_screen.dart';

class StudentModuleScreen extends StatelessWidget {
  const StudentModuleScreen({super.key, required this.apiClient});

  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    return StudentDashboardScreen(apiClient: apiClient);
  }
}

