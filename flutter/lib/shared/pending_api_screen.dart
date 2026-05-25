import 'package:flutter/material.dart';

class PendingApiScreen extends StatelessWidget {
  const PendingApiScreen({
    super.key,
    required this.title,
    required this.sourcePath,
    required this.description,
  });

  final String title;
  final String sourcePath;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Icon(Icons.integration_instructions, size: 48, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(description),
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              leading: const Icon(Icons.web),
              title: const Text('Màn web gốc'),
              subtitle: Text(sourcePath),
            ),
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.api),
              title: Text('Cần tách API'),
              subtitle: Text(
                'File PHP này vẫn đang trộn giao diện HTML và xử lý nghiệp vụ. Flutter đã có màn riêng; bước tiếp theo là chuyển phần truy vấn/xử lý trong PHP thành API JSON.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

