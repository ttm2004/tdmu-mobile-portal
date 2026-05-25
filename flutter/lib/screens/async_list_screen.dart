import 'package:flutter/material.dart';

import '../services/api_client.dart';

typedef ItemTitle = String Function(Map<String, dynamic> item);
typedef ItemSubtitle = String Function(Map<String, dynamic> item);
typedef ItemTrailing = String? Function(Map<String, dynamic> item);

class AsyncListScreen extends StatefulWidget {
  const AsyncListScreen({
    super.key,
    required this.title,
    required this.loader,
    required this.itemTitle,
    required this.itemSubtitle,
    this.itemTrailing,
    this.emptyMessage = 'Chưa có dữ liệu.',
  });

  final String title;
  final Future<List<dynamic>> Function() loader;
  final ItemTitle itemTitle;
  final ItemSubtitle itemSubtitle;
  final ItemTrailing? itemTrailing;
  final String emptyMessage;

  @override
  State<AsyncListScreen> createState() => _AsyncListScreenState();
}

class _AsyncListScreenState extends State<AsyncListScreen> {
  late Future<List<dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.loader();
  }

  void _reload() {
    setState(() => _future = widget.loader());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ErrorState(
              message: snapshot.error is ApiException
                  ? (snapshot.error as ApiException).message
                  : 'Không tải được dữ liệu.',
              onRetry: _reload,
            );
          }

          final rows = snapshot.data ?? const [];
          if (rows.isEmpty) {
            return Center(child: Text(widget.emptyMessage));
          }

          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = (rows[index] as Map).cast<String, dynamic>();
              final trailing = widget.itemTrailing?.call(item);
              return Card(
                child: ListTile(
                  title: Text(widget.itemTitle(item)),
                  subtitle: Text(widget.itemSubtitle(item)),
                  trailing: trailing == null
                      ? null
                      : Text(
                          trailing,
                          textAlign: TextAlign.right,
                          style: Theme.of(context).textTheme.labelLarge,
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

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 44),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}
