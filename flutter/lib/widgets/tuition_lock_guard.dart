import 'package:flutter/material.dart';

import '../services/api_client.dart';

/// Wrap màn hình cần kiểm tra khóa học phí.
/// Nếu bị khóa → hiện banner cảnh báo + nút xem học phí.
/// Nếu không bị khóa → hiện [child] bình thường.
class TuitionLockGuard extends StatefulWidget {
  const TuitionLockGuard({
    super.key,
    required this.apiClient,
    required this.child,
    this.onViewTuition,
  });

  final ApiClient apiClient;
  final Widget child;
  final VoidCallback? onViewTuition;

  @override
  State<TuitionLockGuard> createState() => _TuitionLockGuardState();
}

class _TuitionLockGuardState extends State<TuitionLockGuard> {
  bool _checking = true;
  bool _locked = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    try {
      final status = await widget.apiClient.tuitionLockStatus();
      if (mounted) {
        setState(() {
          _locked = status['locked'] == true;
          _message = status['message']?.toString() ?? '';
          _checking = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_locked) {
      return Scaffold(
        appBar: AppBar(title: const Text('Bị khóa')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.lock_rounded, size: 48, color: Colors.red.shade700),
                ),
                const SizedBox(height: 20),
                Text(
                  'Bị khóa do nợ học phí',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.red.shade700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _message.isNotEmpty
                      ? _message
                      : 'Bạn đang nợ học phí quá hạn. Vui lòng đóng học phí để tiếp tục sử dụng.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: widget.onViewTuition ?? () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.payments_rounded),
                  label: const Text('Xem học phí'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    minimumSize: const Size(200, 48),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Quay lại'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return widget.child;
  }
}

/// Mixin tiện lợi — dùng trong StatefulWidget để check lock trước khi build
mixin TuitionLockMixin<T extends StatefulWidget> on State<T> {
  bool tuitionLocked = false;
  String tuitionLockMessage = '';
  bool tuitionLockChecked = false;

  Future<void> checkTuitionLock(ApiClient apiClient) async {
    try {
      final status = await apiClient.tuitionLockStatus();
      if (mounted) {
        setState(() {
          tuitionLocked = status['locked'] == true;
          tuitionLockMessage = status['message']?.toString() ?? '';
          tuitionLockChecked = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => tuitionLockChecked = true);
    }
  }

  /// Hiện banner cảnh báo ở đầu màn hình nếu bị khóa
  Widget? buildTuitionLockBanner() {
    if (!tuitionLocked) return null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: Colors.red.shade50,
      child: Row(
        children: [
          Icon(Icons.lock_rounded, color: Colors.red.shade700, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              tuitionLockMessage.isNotEmpty
                  ? tuitionLockMessage
                  : 'Tài khoản bị khóa do nợ học phí quá hạn.',
              style: TextStyle(fontSize: 12, color: Colors.red.shade800),
            ),
          ),
        ],
      ),
    );
  }
}
