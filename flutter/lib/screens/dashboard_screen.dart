import 'package:flutter/material.dart';

import '../modules/student/student_module.dart';
import '../modules/teacher/teacher_module.dart';
import '../models/app_user.dart';
import '../services/api_client.dart';
import 'login_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.apiClient,
    required this.user,
  });

  final ApiClient apiClient;
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final modules = _modulesForRole(user.role);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Hero AppBar
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [cs.primary, const Color(0xFF0D47A1)],
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 48),
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: Colors.white.withOpacity(0.25),
                              child: Text(
                                user.fullName.isNotEmpty
                                    ? user.fullName.characters.first.toUpperCase()
                                    : 'U',
                                style: const TextStyle(
                                  fontSize: 22,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Xin chào,',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.8),
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    user.fullName.isEmpty ? user.username : user.fullName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Container(
                                    margin: const EdgeInsets.only(top: 4),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      user.roleLabel,
                                      style: const TextStyle(color: Colors.white, fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Đăng xuất',
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Đăng xuất'),
                      content: const Text('Bạn có chắc muốn đăng xuất không?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(80, 40),
                          ),
                          child: const Text('Đăng xuất'),
                        ),
                      ],
                    ),
                  );
                  if (confirm != true || !context.mounted) return;
                  await apiClient.logout();
                  if (!context.mounted) return;
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => LoginScreen(apiClient: apiClient)),
                    (_) => false,
                  );
                },
                icon: const Icon(Icons.logout),
              ),
            ],
          ),

          // Content
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 4),
                Text(
                  'Phân hệ chức năng',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade700,
                      ),
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: modules.length,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 240,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.1,
                  ),
                  itemBuilder: (context, index) {
                    final m = modules[index];
                    return _ModuleCard(
                      module: m,
                      onTap: () => _openModule(context, m.key),
                    );
                  },
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  void _openModule(BuildContext context, String key) {
    final screen = switch (key) {
      'student' => StudentModuleScreen(apiClient: apiClient),
      'teacher' => TeacherModuleScreen(apiClient: apiClient),
      _ => StudentModuleScreen(apiClient: apiClient),
    };
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  List<_ModuleItem> _modulesForRole(String role) {
    return switch (role) {
      'student' => const [
          _ModuleItem('student', Icons.school_rounded, 'Cổng sinh viên',
              'Hồ sơ, đăng ký học phần, điểm, học phí', Color(0xFF1565C0)),
        ],
      'teacher' => const [
          _ModuleItem('teacher', Icons.co_present_rounded, 'Cổng giảng viên',
              'Lớp giảng dạy, thời khóa biểu, nhập điểm', Color(0xFF2E7D32)),
        ],
      _ => const [
          _ModuleItem('student', Icons.school_rounded, 'Cổng sinh viên',
              'Hồ sơ, đăng ký học phần, điểm, học phí', Color(0xFF1565C0)),
          _ModuleItem('teacher', Icons.co_present_rounded, 'Cổng giảng viên',
              'Lớp giảng dạy, thời khóa biểu, nhập điểm', Color(0xFF2E7D32)),
        ],
    };
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({required this.module, required this.onTap});
  final _ModuleItem module;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: module.color.withOpacity(0.12),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: module.color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(module.icon, size: 28, color: module.color),
              ),
              const Spacer(),
              Text(
                module.title,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                module.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    'Truy cập',
                    style: TextStyle(fontSize: 12, color: module.color, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward_rounded, size: 14, color: module.color),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModuleItem {
  const _ModuleItem(this.key, this.icon, this.title, this.description, this.color);
  final String key;
  final IconData icon;
  final String title;
  final String description;
  final Color color;
}
