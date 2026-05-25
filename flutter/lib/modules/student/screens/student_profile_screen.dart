import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../config/api_config.dart';
import '../../../services/api_client.dart';

class StudentProfileScreen extends StatefulWidget {
  const StudentProfileScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  Map<String, dynamic>? _student;
  bool _loading = true;
  String? _error;

  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _oldPwCtrl = TextEditingController();
  final _newPwCtrl = TextEditingController();
  bool _saving = false;
  bool _obscureOld = true;
  bool _obscureNew = true;

  // Avatar
  XFile? _pickedAvatar;
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _oldPwCtrl.dispose();
    _newPwCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await widget.apiClient.studentMe();
      if (mounted) {
        setState(() {
          _student = s;
          _loading = false;
          _phoneCtrl.text = s['phone'] ?? '';
          _addressCtrl.text = s['address'] ?? '';
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _pickAvatar() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (picked != null && mounted) {
      setState(() => _pickedAvatar = picked);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      // Upload avatar nếu có chọn ảnh mới
      if (_pickedAvatar != null) {
        await widget.apiClient.uploadAvatar(_pickedAvatar!.path);
        setState(() => _pickedAvatar = null);
      }
      await widget.apiClient.updateProfile(
        phone: _phoneCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
      );
      if (_oldPwCtrl.text.isNotEmpty && _newPwCtrl.text.isNotEmpty) {
        await widget.apiClient.changePassword(
          oldPassword: _oldPwCtrl.text.trim(),
          newPassword: _newPwCtrl.text.trim(),
        );
        _oldPwCtrl.clear();
        _newPwCtrl.clear();
      }
      // Reload để lấy avatar URL mới
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(children: [
              Icon(Icons.check_circle, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Text('Cập nhật thành công'),
            ]),
            backgroundColor: Colors.green.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Hồ sơ sinh viên')),
        body: Center(child: Text(_error!)),
      );
    }

    final s = _student ?? {};
    final name = '${s['full_name'] ?? ''}';
    final status = '${s['academic_status'] ?? 'Đang học'}';
    final avatarUrl = '${s['avatar'] ?? ''}';
    final baseUrl = ApiConfig.baseUrl.replaceAll('/backend/api', '');

    return Scaffold(
      appBar: AppBar(title: const Text('Hồ sơ sinh viên')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Avatar header ─────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1565C0), Color(0xFF0D47A1)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                // Avatar với nút chọn ảnh
                Stack(
                  children: [
                    GestureDetector(
                      onTap: _pickAvatar,
                      child: CircleAvatar(
                        radius: 48,
                        backgroundColor: Colors.white.withOpacity(0.25),
                        backgroundImage: _pickedAvatar != null
                            ? FileImage(File(_pickedAvatar!.path)) as ImageProvider
                            : (avatarUrl.isNotEmpty
                                ? NetworkImage('$baseUrl/$avatarUrl')
                                : null),
                        child: (_pickedAvatar == null && avatarUrl.isEmpty)
                            ? Text(
                                name.isNotEmpty ? name.characters.first.toUpperCase() : 'S',
                                style: const TextStyle(fontSize: 32, color: Colors.white, fontWeight: FontWeight.bold),
                              )
                            : null,
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: GestureDetector(
                        onTap: _pickAvatar,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.amber,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Icon(Icons.camera_alt_rounded, size: 14, color: Colors.black87),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_pickedAvatar != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text('Ảnh mới — nhấn Lưu để cập nhật',
                      style: TextStyle(color: Colors.amber, fontSize: 11)),
                  ),
                ],
                const SizedBox(height: 12),
                Text(name,
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center),
                const SizedBox(height: 4),
                Text('${s['student_code'] ?? ''}',
                  style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 14)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.green.shade300),
                  ),
                  child: Text(status,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Thông tin học tập ─────────────────────────────────────────
          _SectionCard(
            title: 'Thông tin học tập',
            icon: Icons.school_rounded,
            children: [
              _InfoRow('Lớp', s['class_name']),
              _InfoRow('Ngành', s['major_name']),
              _InfoRow('Khoa', s['faculty_name']),
              _InfoRow('Khóa học', s['school_year']),
              _InfoRow('Giới tính', _genderLabel(s['gender'])),
              _InfoRow('Ngày sinh', _fmtBirthday(s['birthday'])),
              _InfoRow('Địa chỉ', s['address']),
              _InfoRow('Email', s['email']),
              _InfoRow('Tên đăng nhập', s['username']),
            ],
          ),
          const SizedBox(height: 12),

          // ── Cập nhật thông tin ────────────────────────────────────────
          _SectionCard(
            title: 'Cập nhật thông tin',
            icon: Icons.edit_rounded,
            children: [
              TextField(
                controller: _phoneCtrl,
                decoration: const InputDecoration(
                  labelText: 'Số điện thoại',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _addressCtrl,
                decoration: const InputDecoration(
                  labelText: 'Địa chỉ',
                  prefixIcon: Icon(Icons.home_outlined),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // ── Đổi mật khẩu ─────────────────────────────────────────────
          _SectionCard(
            title: 'Đổi mật khẩu',
            icon: Icons.lock_rounded,
            children: [
              TextField(
                controller: _oldPwCtrl,
                obscureText: _obscureOld,
                decoration: InputDecoration(
                  labelText: 'Mật khẩu cũ',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscureOld = !_obscureOld),
                    icon: Icon(_obscureOld ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _newPwCtrl,
                obscureText: _obscureNew,
                decoration: InputDecoration(
                  labelText: 'Mật khẩu mới (tối thiểu 6 ký tự)',
                  prefixIcon: const Icon(Icons.lock_rounded),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscureNew = !_obscureNew),
                    icon: Icon(_obscureNew ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.save_rounded),
            label: const Text('Lưu thay đổi'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  String _genderLabel(dynamic v) {
    return switch ('$v') {
      'male' || 'Nam' => 'Nam',
      'female' || 'Nữ' => 'Nữ',
      _ => '$v',
    };
  }

  String _fmtBirthday(dynamic v) {
    if (v == null || '$v'.isEmpty) return '';
    try {
      final dt = DateTime.parse('$v');
      return '${dt.day.toString().padLeft(2,'0')}/${dt.month.toString().padLeft(2,'0')}/${dt.year}';
    } catch (_) { return '$v'; }
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.icon, required this.children});
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              Text(title,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label;
  final dynamic value;

  @override
  Widget build(BuildContext context) {
    final text = value?.toString() ?? '';
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
          ),
          Expanded(
            child: Text(text, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
