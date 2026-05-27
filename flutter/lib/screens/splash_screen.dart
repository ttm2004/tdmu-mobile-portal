import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/api_client.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';

/// Màn hình khởi động — kiểm tra token đã lưu.
/// Nếu còn hợp lệ → vào thẳng Dashboard (không cần đăng nhập lại).
/// Nếu hết hạn hoặc chưa đăng nhập → vào LoginScreen.
/// Nếu lỗi mạng → hiện thông báo và cho phép thử lại.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _networkError = false;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    if (mounted) setState(() => _networkError = false);

    // Chờ một chút để splash hiển thị
    await Future.delayed(const Duration(milliseconds: 800));

    AppUser? user;
    bool isNetworkError = false;

    try {
      user = await widget.apiClient.restoreSession();
    } on ApiException catch (e) {
      // Lỗi từ server (401, 403...) → token hết hạn, về login bình thường
      debugPrint('Session restore: ${e.message}');
      user = null;
    } catch (e) {
      // Lỗi kết nối (SocketException, TimeoutException...) → không xóa session,
      // cho user biết để thử lại thay vì bị đăng xuất oan.
      debugPrint('Session restore network error: $e');
      isNetworkError = true;
    }

    if (!mounted) return;

    if (isNetworkError) {
      setState(() => _networkError = true);
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => user != null
            ? DashboardScreen(apiClient: widget.apiClient, user: user!)
            : LoginScreen(apiClient: widget.apiClient),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [cs.primary, const Color(0xFF0D47A1)],
          ),
        ),
        child: Center(
          child: _networkError ? _buildNetworkError(context) : _buildLoading(),
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.account_balance, size: 72, color: Colors.white),
        SizedBox(height: 20),
        Text(
          'TDMU Academic',
          style: TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
        SizedBox(height: 8),
        Text(
          'Đại học Thủ Dầu Một',
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),
        SizedBox(height: 48),
        CircularProgressIndicator(
          color: Colors.white,
          strokeWidth: 2.5,
        ),
      ],
    );
  }

  Widget _buildNetworkError(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 64, color: Colors.white70),
          const SizedBox(height: 20),
          const Text(
            'Không thể kết nối máy chủ',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Kiểm tra kết nối mạng và thử lại.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 32),
          FilledButton.icon(
            onPressed: _checkSession,
            icon: const Icon(Icons.refresh),
            label: const Text('Thử lại'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF1565C0),
              minimumSize: const Size(160, 48),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => LoginScreen(apiClient: widget.apiClient),
              ),
            ),
            child: const Text(
              'Đăng nhập lại',
              style: TextStyle(color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }
}
