import 'package:flutter/material.dart';

import 'config/app_theme.dart';
import 'screens/login_screen.dart';
import 'screens/splash_screen.dart';
import 'services/api_client.dart';

void main() {
  runApp(const TdmuApp());
}

class TdmuApp extends StatefulWidget {
  const TdmuApp({super.key});

  @override
  State<TdmuApp> createState() => _TdmuAppState();
}

class _TdmuAppState extends State<TdmuApp> {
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
      title: 'TDMU Academic',
      theme: AppTheme.light,
      // SplashScreen kiểm tra token đã lưu → tự động đăng nhập nếu còn hợp lệ
      home: SplashScreen(apiClient: _apiClient),
    );
  }
}
