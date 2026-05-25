class AppUser {
  const AppUser({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    this.email,
    this.phone,
    this.avatar,
  });

  final int id;
  final String username;
  final String fullName;
  final String role;
  final String? email;
  final String? phone;
  final String? avatar;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: int.tryParse('${json['id'] ?? 0}') ?? 0,
      username: '${json['username'] ?? ''}',
      fullName: '${json['full_name'] ?? json['fullName'] ?? ''}',
      role: '${json['role'] ?? ''}',
      email: json['email']?.toString(),
      phone: json['phone']?.toString(),
      avatar: json['avatar']?.toString(),
    );
  }

  String get roleLabel {
    return switch (role) {
      'admin' => 'Quản trị viên',
      'student' => 'Sinh viên',
      'teacher' => 'Giảng viên',
      'staff' => 'Nhân sự',
      _ => role.isEmpty ? 'Chưa xác định' : role,
    };
  }
}
