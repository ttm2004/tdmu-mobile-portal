import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../models/app_user.dart';

class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  String? _token;   // JWT token
  String? _cookie;  // fallback session cookie (không dùng khi có JWT)

  static const _kTokenKey = 'tdmu_jwt_token';
  static const _kUserKey  = 'tdmu_user_json';

  // ── Token persistence ────────────────────────────────────────────────────

  /// Lưu token + user vào SharedPreferences (gọi sau login thành công)
  Future<void> _persistSession(String token, AppUser user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kTokenKey, token);
    await prefs.setString(_kUserKey, jsonEncode({
      'id': user.id,
      'username': user.username,
      'full_name': user.fullName,
      'role': user.role,
      'email': user.email,
      'phone': user.phone,
      'avatar': user.avatar,
    }));
  }

  /// Xóa token + user khỏi SharedPreferences (gọi khi logout)
  Future<void> _clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kTokenKey);
    await prefs.remove(_kUserKey);
  }

  /// Khôi phục session từ SharedPreferences.
  /// Trả về AppUser nếu token còn hợp lệ, null nếu hết hạn hoặc chưa đăng nhập.
  Future<AppUser?> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString(_kTokenKey);
    if (savedToken == null || savedToken.isEmpty) return null;

    _token = savedToken;
    try {
      // Xác minh token còn hợp lệ với server
      final user = await me();
      return user;
    } catch (_) {
      // Token hết hạn hoặc server lỗi → xóa session
      _token = null;
      await _clearSession();
      return null;
    }
  }

  Future<AppUser> login({
    required String username,
    required String password,
  }) async {
    final response = await _post('/auth/login', {
      'username': username,
      'password': password,
    });

    // Lưu JWT token
    final token = response['data']?['token'];
    if (token is String && token.isNotEmpty) {
      _token = token;
    }

    final userJson = response['data']?['user'];
    if (userJson is! Map<String, dynamic>) {
      throw const ApiException('Máy chủ trả về dữ liệu đăng nhập không hợp lệ.');
    }

    final user = AppUser.fromJson(userJson);
    // Persist session để auto-login lần sau
    if (_token != null) await _persistSession(_token!, user);
    return user;
  }

  Future<AppUser> me() async {
    final response = await _get('/auth/me');
    final userJson = response['data'];
    if (userJson is! Map<String, dynamic>) {
      throw const ApiException('Không đọc được thông tin người dùng.');
    }
    return AppUser.fromJson(userJson);
  }

  Future<Map<String, dynamic>> getJson(String path) => _get(path);

  Future<List<dynamic>> list(String path) async {
    final response = await _get(path);
    final data = response['data'];
    if (data is List) return data;
    if (data is Map<String, dynamic> && data['data'] is List) {
      return data['data'] as List<dynamic>;
    }
    return const [];
  }

  Future<Map<String, dynamic>> studentMe() async {
    final response = await _get('/students/me');
    return (response['data'] as Map).cast<String, dynamic>();
  }

  // Cache student info trong session để tránh gọi API nhiều lần
  Map<String, dynamic>? _cachedStudent;

  Future<Map<String, dynamic>> studentMeCached() async {
    _cachedStudent ??= await studentMe();
    return _cachedStudent!;
  }

  void clearStudentCache() => _cachedStudent = null;

  // ── Dashboard stats ──────────────────────────────────────────────────────
  /// Thống kê dashboard sinh viên: số môn, GPA, thông báo, trạng thái đăng ký
  Future<Map<String, dynamic>> studentDashboardStats() async {
    final response = await _get('/students/dashboard-stats');
    return (response['data'] as Map).cast<String, dynamic>();
  }

  // ── Grades với exam status ───────────────────────────────────────────────
  /// Điểm kèm trạng thái thi (chưa thi / chờ điểm / có kết quả)
  Future<Map<String, dynamic>> myGradesWithExamStatus() async {
    final response = await _get('/students/my-grades');
    final data = response['data'];
    if (data is Map<String, dynamic>) return data.cast<String, dynamic>();
    return {'grades': [], 'gpa': null, 'total_credits': 0, 'pass_credits': 0};
  }

  // ── Đăng ký học phần theo CTĐT ───────────────────────────────────────────
  /// Lấy lớp HP có thể đăng ký, đã lọc theo CTĐT, kèm trùng lịch/trùng môn
  Future<Map<String, dynamic>> mySectionsForRegister() async {
    final response = await _get('/students/my-sections-for-register');
    return (response['data'] as Map).cast<String, dynamic>();
  }

  // ── Lịch thi ─────────────────────────────────────────────────────────────
  /// Lịch thi của sinh viên (qua student_subjects JOIN)
  Future<List<dynamic>> myStudentExamSchedules() async {
    final response = await _get('/exam-schedules/my-student');
    final data = response['data'];
    if (data is List) return data;
    return const [];
  }

  /// Lịch thi của giảng viên (các lớp được phân công)
  Future<List<dynamic>> myTeacherExamSchedules() async {
    final response = await _get('/exam-schedules/my-teacher');
    final data = response['data'];
    if (data is List) return data;
    return const [];
  }

  // ── Grade windows ─────────────────────────────────────────────────────────
  /// Lấy các lớp đang trong hạn nhập điểm (grade window open)
  Future<List<dynamic>> myGradeWindows() async {
    return list('/teachers/my-grade-windows');
  }

  // ── Đánh giá sinh viên ───────────────────────────────────────────────────
  /// Gửi đánh giá giảng viên
  Future<void> submitEvaluation({
    required int periodId,
    required int courseSectionId,
    required int teacherId,
    required List<Map<String, dynamic>> ratings,   // [{question_id, rating}]
    List<Map<String, dynamic>> comments = const [], // [{question_id, comment}]
    String extraComment = '',
  }) async {
    await _post('/students/submit-evaluation', {
      'period_id': periodId,
      'course_section_id': courseSectionId,
      'teacher_id': teacherId,
      'ratings': ratings,
      'comments': comments,
      'extra_comment': extraComment,
    });
  }

  Future<Map<String, dynamic>> teacherMe() async {
    final response = await _get('/teachers/me');
    return (response['data'] as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> studentGradesWithGpa(int studentId) async {
    final response = await _get('/students/$studentId/grades');
    final data = response['data'];
    if (data is Map<String, dynamic>) return data.cast<String, dynamic>();
    return {'grades': [], 'gpa': null, 'total_credits': 0};
  }

  Future<List<dynamic>> studentGrades(int studentId) {
    return _get('/students/$studentId/grades').then((response) {
      final data = response['data'];
      if (data is Map<String, dynamic> && data['grades'] is List) {
        return data['grades'] as List<dynamic>;
      }
      return const <dynamic>[];
    });
  }

  Future<List<dynamic>> teacherCourses(int teacherId) {
    return list('/teachers/$teacherId/courses');
  }

  Future<List<dynamic>> mySubjects() => list('/students/my-subjects');

  Future<Map<String, dynamic>> myTuition() async {
    final response = await _get('/students/my-tuition');
    return (response['data'] as Map).cast<String, dynamic>();
  }

  /// Kiểm tra trạng thái khóa học phí — giống getTuitionLockStatus() trên web
  Future<Map<String, dynamic>> tuitionLockStatus() async {
    try {
      final response = await _get('/students/tuition-lock');
      return (response['data'] as Map).cast<String, dynamic>();
    } catch (_) {
      return {'locked': false, 'message': '', 'period_title': ''};
    }
  }

  Future<Map<String, dynamic>> myCurriculum() async {
    final response = await _get('/students/my-curriculum');
    return (response['data'] as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> myStudentEvaluations() async {
    final response = await _get('/students/my-evaluations');
    return (response['data'] as Map).cast<String, dynamic>();
  }

  Future<List<dynamic>> myTeacherCourses({int? semesterId}) {
    final path = semesterId != null
        ? '/teachers/my-courses?semester_id=$semesterId'
        : '/teachers/my-courses';
    return list(path);
  }

  Future<Map<String, dynamic>> myTeacherEvaluations({int? periodId}) async {
    final path = periodId != null
        ? '/teachers/my-evaluations?period_id=$periodId'
        : '/teachers/my-evaluations';
    final response = await _get(path);
    return (response['data'] as Map).cast<String, dynamic>();
  }

  /// Chi tiết đánh giá theo từng câu hỏi cho một lớp cụ thể
  Future<Map<String, dynamic>> myTeacherEvaluationDetail({
    required int sectionId,
    required int periodId,
  }) async {
    final response = await _get(
      '/teachers/my-evaluation-detail?section_id=$sectionId&period_id=$periodId',
    );
    return (response['data'] as Map).cast<String, dynamic>();
  }

  Future<List<dynamic>> mySectionStudents(int sectionId) {
    return list('/teachers/my-section-students?section_id=$sectionId');
  }

  /// Xuất danh sách sinh viên lớp HP — trả về {section, students, count}
  Future<Map<String, dynamic>> exportSectionStudents(int sectionId) async {
    final response = await _get('/teachers/export-section-students?section_id=$sectionId');
    return (response['data'] as Map).cast<String, dynamic>();
  }

  Future<List<dynamic>> sectionGrades(int sectionId) {
    return list('/grades?section_id=$sectionId');
  }

  Future<Map<String, dynamic>> saveGrade({
    required int studentSubjectId,
    double? processScore,
    double? midtermScore,
    double? finalScore,
    String note = '',
  }) async {
    final response = await _post('/grades', {
      'student_subject_id': studentSubjectId,
      if (processScore != null) 'process_score': processScore,
      if (midtermScore != null) 'midterm_score': midtermScore,
      if (finalScore != null) 'final_score': finalScore,
      'note': note,
    });
    return (response['data'] as Map? ?? {}).cast<String, dynamic>();
  }

  Future<void> registerCourseSection(int sectionId) async {
    // Dùng cache để tránh round-trip thừa — studentMe() đã được gọi trước đó
    final student = await studentMeCached();
    final studentId = int.tryParse('${student['id']}') ?? 0;
    if (studentId == 0) {
      throw const ApiException('Không xác định được sinh viên hiện tại.');
    }
    await _post('/students/$studentId/register', {
      'course_section_id': sectionId,
    });
  }

  Future<void> cancelCourseSection(int sectionId) async {
    await _delete('/students/me/register/$sectionId');
    clearStudentCache();
  }

  /// Kiểm tra trạng thái đăng ký: học kỳ mở, nợ học phí
  Future<Map<String, dynamic>> checkRegistrationStatus() async {
    // Gọi song song: thông tin SV + học phí + học kỳ đang mở
    final results = await Future.wait([
      studentMeCached(),
      myTuition().catchError((_) => <String, dynamic>{}),
      getJson('/semesters/active').catchError((_) => <String, dynamic>{}),
    ]);

    final student = results[0] as Map<String, dynamic>;
    final tuition = results[1] as Map<String, dynamic>;
    final semesterResp = results[2] as Map<String, dynamic>;

    final summary = (tuition['summary'] as Map? ?? {}).cast<String, dynamic>();
    final debtCount = int.tryParse('${summary['debt_count'] ?? 0}') ?? 0;
    final overdueCount = int.tryParse('${summary['overdue_count'] ?? 0}') ?? 0;
    final totalRemaining = double.tryParse('${summary['total_remaining'] ?? 0}') ?? 0;

    final semester = semesterResp['data'] as Map<String, dynamic>?;
    final semesterOpen = semester != null;
    final registerStart = semester?['register_start']?.toString();
    final registerEnd = semester?['register_end']?.toString();

    bool inRegisterWindow = false;
    if (registerStart != null && registerEnd != null) {
      final now = DateTime.now();
      final start = DateTime.tryParse(registerStart);
      final end = DateTime.tryParse(registerEnd);
      if (start != null && end != null) {
        inRegisterWindow = now.isAfter(start) && now.isBefore(end);
      }
    }

    // Chỉ khóa đăng ký khi: có hóa đơn QUÁ HẠN hoặc academic_status bị treo/nợ
    final academicStatus = '${student['academic_status'] ?? ''}';
    final blockedByStatus = academicStatus == 'suspended' || academicStatus == 'debt';
    final hasDebt = overdueCount > 0 || blockedByStatus;

    return {
      'student': student,
      'has_debt': hasDebt,
      'debt_count': debtCount,
      'overdue_count': overdueCount,
      'total_remaining': totalRemaining,
      'semester_open': semesterOpen,
      'in_register_window': inRegisterWindow,
      'semester': semester,
      'register_start': registerStart,
      'register_end': registerEnd,
      'academic_status': academicStatus,
    };
  }

  /// Batch save điểm cho nhiều sinh viên cùng lúc
  Future<Map<String, dynamic>> saveGradeBatch(List<Map<String, dynamic>> grades) async {
    final response = await _post('/grades/batch', {'grades': grades});
    return (response['data'] as Map? ?? {}).cast<String, dynamic>();
  }

  Future<void> updateProfile({
    required String phone,
    required String address,
  }) async {
    await _post('/auth/update-profile', {
      'phone': phone,
      'address': address,
    });
  }

  /// Upload ảnh đại diện — gửi multipart/form-data
  Future<void> uploadAvatar(String filePath) async {
    final uri = _uri('/auth/upload-avatar');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll({
      'Accept': 'application/json',
      if (_token != null) 'Authorization': 'Bearer $_token'
      else if (_cookie != null) 'Cookie': _cookie!,
    });
    request.files.add(await http.MultipartFile.fromPath('avatar', filePath));
    final streamed = await _client.send(request);
    final response = await http.Response.fromStream(streamed);
    _saveCookie(response);
    _decode(response);
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await _post('/auth/change-password', {
      'old_password': oldPassword,
      'new_password': newPassword,
    });
  }

  Future<List<dynamic>> myExamSchedules() async {
    final student = await studentMe();
    final studentId = int.tryParse('${student['id']}') ?? 0;
    // Lấy lịch thi qua các môn đã đăng ký của sinh viên
    final response = await _get('/exam-schedules?student_id=$studentId&per_page=100');
    final data = response['data'];
    if (data is Map && data['data'] is List) return data['data'] as List;
    if (data is List) return data;
    return const [];
  }

  Future<List<dynamic>> teacherExamSchedules() async {
    final teacher = await teacherMe();
    final teacherId = int.tryParse('${teacher['id']}') ?? 0;
    final response = await _get('/exam-schedules?teacher_id=$teacherId&per_page=100');
    final data = response['data'];
    if (data is Map && data['data'] is List) return data['data'] as List;
    if (data is List) return data;
    return const [];
  }

  Future<List<dynamic>> notifications({int page = 1, int perPage = 20}) {
    return list('/notifications?page=$page&per_page=$perPage');
  }

  Future<void> logout() async {
    try {
      await _post('/auth/logout', {});
    } catch (_) {
      // Bỏ qua lỗi server khi logout — vẫn xóa session local
    }
    _token = null;
    _cookie = null;
    clearStudentCache();
    await _clearSession();
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final response = await _client.get(
      _uri(path),
      headers: _headers(),
    );
    return _decode(response);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await _client.post(
      _uri(path),
      headers: _headers(),
      body: jsonEncode(body),
    );
    _saveCookie(response);
    return _decode(response);
  }

  Future<Map<String, dynamic>> _delete(String path) async {
    final response = await _client.delete(
      _uri(path),
      headers: _headers(),
    );
    return _decode(response);
  }

  Uri _uri(String path) => Uri.parse('${ApiConfig.baseUrl}$path');

  Map<String, String> _headers() {
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=utf-8',
      if (_token != null) 'Authorization': 'Bearer $_token'
      else if (_cookie != null) 'Cookie': _cookie!,
    };
  }

  void _saveCookie(http.Response response) {
    // Chỉ lưu cookie khi chưa có JWT token (fallback cho web session)
    if (_token != null) return;
    final rawCookie = response.headers['set-cookie'];
    if (rawCookie == null || rawCookie.isEmpty) return;
    _cookie = rawCookie.split(';').first;
  }

  Map<String, dynamic> _decode(http.Response response) {
    final text = utf8.decode(response.bodyBytes);
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const ApiException('Máy chủ trả về phản hồi không hợp lệ.');
    }

    final ok = decoded['success'] == true;
    if (!ok || response.statusCode >= 400) {
      throw ApiException('${decoded['message'] ?? 'Yêu cầu không thành công.'}');
    }
    return decoded;
  }

  void close() => _client.close();
}
