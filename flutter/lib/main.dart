import 'package:flutter/material.dart';

import 'config/app_theme.dart';
import 'screens/login_screen.dart';
import 'services/api_client.dart';

void main() {
  runApp(const backendApp());
}

class backendApp extends StatefulWidget {
  const backendApp({super.key});

  @override
  State<backendApp> createState() => _backendAppState();
}

class _backendAppState extends State<backendApp> {
  late final ApiClient _apiClient;

  @override
  void initState() {
    super.initState();
    _apiClient = ApiClient();
  }

  @override
  void dispose() {
    _apiClient.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Quản lý đào tạo',
      theme: AppTheme.light,
      home: LoginScreen(apiClient: _apiClient),
    );
  }
}
