import 'package:flutter/material.dart';

import '../services/api_client.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;
  int _page = 1;
  bool _hasMore = true;
  bool _loadingMore = false;

  static const _perPage = 20;

  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 200 &&
        !_loadingMore && _hasMore) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; _page = 1; _hasMore = true; });
    try {
      final rows = await widget.apiClient.notifications(page: 1, perPage: _perPage);
      if (mounted) {
        setState(() {
          _items = rows.cast<Map<String, dynamic>>();
          _hasMore = rows.length >= _perPage;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final rows = await widget.apiClient.notifications(page: _page + 1, perPage: _perPage);
      if (mounted) {
        setState(() {
          _page++;
          _items.addAll(rows.cast<Map<String, dynamic>>());
          _hasMore = rows.length >= _perPage;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thông báo'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _ErrorView(message: _error!, onRetry: _load)
              : _items.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.notifications_off_rounded,
                              size: 64, color: Colors.grey.shade300),
                          const SizedBox(height: 16),
                          Text('Chưa có thông báo nào',
                              style: TextStyle(color: Colors.grey.shade500, fontSize: 15)),
                        ],
                      ),
                    )
                  : ListView.separated(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.all(12),
                      itemCount: _items.length + (_loadingMore ? 1 : 0),
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        if (i == _items.length) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          );
                        }
                        return _NotifCard(notif: _items[i]);
                      },
                    ),
    );
  }
}

class _NotifCard extends StatelessWidget {
  const _NotifCard({required this.notif});
  final Map<String, dynamic> notif;

  @override
  Widget build(BuildContext context) {
    final title = '${notif['title'] ?? ''}';
    final content = '${notif['content'] ?? ''}'.replaceAll(RegExp(r'<[^>]*>'), '');
    final type = '${notif['type'] ?? 'info'}';
    final createdAt = notif['created_at']?.toString() ?? '';

    final color = switch (type) {
      'warning' => Colors.orange,
      'danger'  => Colors.red,
      'success' => Colors.green,
      _         => const Color(0xFF1565C0),
    };

    final icon = switch (type) {
      'warning' => Icons.warning_amber_rounded,
      'danger'  => Icons.error_rounded,
      'success' => Icons.check_circle_rounded,
      _         => Icons.notifications_rounded,
    };

    String dateStr = '';
    try {
      final dt = DateTime.parse(createdAt);
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 60) {
        dateStr = '${diff.inMinutes} phút trước';
      } else if (diff.inHours < 24) {
        dateStr = '${diff.inHours} giờ trước';
      } else if (diff.inDays < 7) {
        dateStr = '${diff.inDays} ngày trước';
      } else {
        dateStr = '${dt.day}/${dt.month}/${dt.year}';
      }
    } catch (_) {}

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: color, width: 4)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                  if (content.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(content,
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis),
                  ],
                  if (dateStr.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(dateStr,
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade400)),
                  ],
                ],
              ),
            ),
          ],
        ),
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
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600)),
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
