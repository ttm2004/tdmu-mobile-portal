# API Usage Guide — TDMU Academic

> Tài liệu này mô tả cách gọi API trong Flutter app:
> - `ApiClient` được dùng ở đâu
> - Từng method gọi endpoint nào
> - Cách xử lý response và lỗi
> - Các pattern đặc biệt (parallel, cache, retry)

---

## 1. KHỞI TẠO & TRUYỀN XUỐNG

`ApiClient` được tạo **1 lần duy nhất** trong `main.dart` và truyền xuống
qua constructor injection — không dùng singleton toàn cục.

```dart
// main.dart
class _TdmuAppState extends State<TdmuApp> {
  late final ApiClient _apiClient;

  @override
  void initState() {
    super.initState();
    _apiClient = ApiClient();   // tạo 1 lần
  }

  @override
  void dispose() {
    _apiClient.close();         // đóng http.Client khi app tắt
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: SplashScreen(apiClient: _apiClient),  // truyền xuống
    );
  }
}
```

Mỗi screen nhận `ApiClient` qua constructor:
```dart
class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key, required this.apiClient});
  final ApiClient apiClient;
  ...
}
```

---

## 2. CẤU TRÚC BÊN TRONG ApiClient

```
ApiClient
├── _token          : String?   — JWT token hiện tại
├── _cookie         : String?   — fallback session cookie
├── _cachedStudent  : Map?      — cache studentMe() trong session
│
├── _get(path)      → HTTP GET  + header JWT
├── _post(path, body) → HTTP POST + header JWT
├── _delete(path)   → HTTP DELETE + header JWT
├── _decode(response) → parse JSON, throw ApiException nếu lỗi
└── _uri(path)      → Uri.parse(ApiConfig.baseUrl + path)
```

---

## 3. DANH SÁCH ĐẦY ĐỦ CÁC METHOD

### 3.1 Xác thực (Auth)

| Method | HTTP | Endpoint | Dùng ở màn hình |
|--------|------|----------|----------------|
| `login(username, password)` | POST | `/auth/login` | `LoginScreen` |
| `me()` | GET | `/auth/me` | `SplashScreen` (restoreSession) |
| `restoreSession()` | — | — | `SplashScreen.initState` |
| `logout()` | POST | `/auth/logout` | `DashboardScreen` |
| `updateProfile(phone, address)` | POST | `/auth/update-profile` | `StudentProfileScreen`, `TeacherProfileScreen` |
| `changePassword(old, new)` | POST | `/auth/change-password` | Profile screens |
| `uploadAvatar(filePath)` | POST multipart | `/auth/upload-avatar` | Profile screens |

**Chi tiết `login()`:**
```dart
// Gọi:
final user = await apiClient.login(username: 'sv001', password: '123456');

// Bên trong:
// 1. POST /auth/login {username, password}
// 2. Lấy token từ response['data']['token']
// 3. Lưu token vào SharedPreferences (key: 'tdmu_jwt_token')
// 4. Lưu user JSON vào SharedPreferences (key: 'tdmu_user_json')
// 5. Trả về AppUser
```

**Chi tiết `restoreSession()`:**
```dart
// Gọi trong SplashScreen:
final user = await apiClient.restoreSession();
// null → về LoginScreen
// AppUser → về DashboardScreen

// Bên trong:
// 1. Đọc token từ SharedPreferences
// 2. Gán _token = savedToken
// 3. Gọi me() để xác minh token còn hợp lệ
// 4. Nếu ApiException → xóa session, trả null
// 5. Nếu network error → throw (SplashScreen hiện nút Thử lại)
```

---

### 3.2 Sinh viên — Thông tin cá nhân

| Method | HTTP | Endpoint | Dùng ở màn hình |
|--------|------|----------|----------------|
| `studentMe()` | GET | `/students/me` | Nhiều màn hình |
| `studentMeCached()` | GET (cached) | `/students/me` | `registerCourseSection`, `checkRegistrationStatus` |
| `studentDashboardStats()` | GET | `/students/dashboard-stats` | `StudentDashboardScreen` |
| `myCurriculum()` | GET | `/students/my-curriculum` | `StudentCurriculumScreen` |

**`studentMeCached()` — tránh gọi API trùng lặp:**
```dart
Map<String, dynamic>? _cachedStudent;

Future<Map<String, dynamic>> studentMeCached() async {
  _cachedStudent ??= await studentMe();  // chỉ gọi API lần đầu
  return _cachedStudent!;
}

void clearStudentCache() => _cachedStudent = null;
// Gọi clearStudentCache() sau cancelCourseSection()
```

---

### 3.3 Sinh viên — Học phần & Đăng ký

| Method | HTTP | Endpoint | Dùng ở màn hình |
|--------|------|----------|----------------|
| `mySubjects()` | GET | `/students/my-subjects` | `StudentMySubjectsScreen`, `StudentTimetableScreen`, `StudentSemesterTimetableScreen` |
| `mySectionsForRegister()` | GET | `/students/my-sections-for-register` | `StudentRegisterSubjectScreen` |
| `checkRegistrationStatus()` | GET (parallel) | 3 endpoints | `StudentRegisterSubjectScreen` |
| `registerCourseSection(sectionId)` | POST | `/students/{id}/register` | `StudentRegisterSubjectScreen` |
| `cancelCourseSection(sectionId)` | DELETE | `/students/me/register/{id}` | `StudentRegisterSubjectScreen` |

**`checkRegistrationStatus()` — gọi 3 API song song:**
```dart
final results = await Future.wait([
  studentMeCached(),                                    // thông tin SV
  myTuition().catchError((_) => <String, dynamic>{}),  // học phí
  getJson('/semesters/active').catchError((_) => {}),  // học kỳ active
]);
// Tổng hợp → trả về {has_debt, in_register_window, semester_open, ...}
```

---

### 3.4 Sinh viên — Điểm & Lịch thi

| Method | HTTP | Endpoint | Dùng ở màn hình |
|--------|------|----------|----------------|
| `myGradesWithExamStatus()` | GET | `/students/my-grades` | `StudentGradesScreen` |
| `studentGradesWithGpa(id)` | GET | `/students/{id}/grades` | (dùng nội bộ) |
| `myStudentExamSchedules()` | GET | `/exam-schedules/my-student` | `StudentExamScheduleScreen` |

---

### 3.5 Sinh viên — Học phí & Khóa

| Method | HTTP | Endpoint | Dùng ở màn hình |
|--------|------|----------|----------------|
| `myTuition()` | GET | `/students/my-tuition` | `StudentTuitionScreen`, `checkRegistrationStatus` |
| `tuitionLockStatus()` | GET | `/students/tuition-lock` | `TuitionLockGuard` |

**`tuitionLockStatus()` — không throw khi lỗi:**
```dart
Future<Map<String, dynamic>> tuitionLockStatus() async {
  try {
    final response = await _get('/students/tuition-lock');
    return (response['data'] as Map).cast<String, dynamic>();
  } catch (_) {
    // Nếu API lỗi → mặc định không khóa (tránh block SV oan)
    return {'locked': false, 'message': '', 'period_title': ''};
  }
}
```

---

### 3.6 Sinh viên — Đánh giá

| Method | HTTP | Endpoint | Dùng ở màn hình |
|--------|------|----------|----------------|
| `myStudentEvaluations()` | GET | `/students/my-evaluations` | `StudentEvaluationScreen` |
| `submitEvaluation(...)` | POST | `/students/submit-evaluation` | `StudentEvaluationScreen` |

**`submitEvaluation()` — body phức tạp:**
```dart
await apiClient.submitEvaluation(
  periodId: 1,
  courseSectionId: 5,
  teacherId: 3,
  ratings: [
    {'question_id': 1, 'rating': 5},
    {'question_id': 2, 'rating': 4},
  ],
  comments: [
    {'question_id': 3, 'comment': 'Giảng dễ hiểu'},
  ],
  extraComment: 'Cần thêm bài tập thực hành',
);
```

---

### 3.7 Giảng viên

| Method | HTTP | Endpoint | Dùng ở màn hình |
|--------|------|----------|----------------|
| `teacherMe()` | GET | `/teachers/me` | `TeacherProfileScreen`, `teacherExamSchedules` |
| `myTeacherCourses({semesterId})` | GET | `/teachers/my-courses` | `TeacherMyCoursesScreen`, `TeacherTimetableScreen`, `TeacherGradesScreen` |
| `myGradeWindows()` | GET | `/teachers/my-grade-windows` | `TeacherGradesScreen` |
| `mySectionStudents(sectionId)` | GET | `/teachers/my-section-students?section_id=` | `TeacherMyCoursesScreen` |
| `exportSectionStudents(sectionId)` | GET | `/teachers/export-section-students?section_id=` | `TeacherExportStudentsScreen` |
| `myTeacherExamSchedules()` | GET | `/exam-schedules/my-teacher` | `TeacherExamScheduleScreen` (tab Coi thi) |
| `teacherExamSchedules()` | GET | `/exam-schedules?teacher_id=` | `TeacherExamScheduleScreen` (tab Lớp phụ trách) |
| `myTeacherEvaluations({periodId})` | GET | `/teachers/my-evaluations` | `TeacherEvaluationScreen` |
| `myTeacherEvaluationDetail(sectionId, periodId)` | GET | `/teachers/my-evaluation-detail` | `TeacherEvaluationScreen` |

---

### 3.8 Điểm số (Giảng viên)

| Method | HTTP | Endpoint | Dùng ở màn hình |
|--------|------|----------|----------------|
| `sectionGrades(sectionId)` | GET | `/grades?section_id=` | `TeacherGradesScreen` |
| `saveGrade(...)` | POST | `/grades` | `TeacherGradesScreen` (nhập từng SV) |
| `saveGradeBatch(grades)` | POST | `/grades/batch` | `TeacherGradesScreen` (nhập hàng loạt) |

**`saveGradeBatch()` — chỉ gửi SV có thay đổi:**
```dart
final batch = <Map<String, dynamic>>[];
for (final g in _grades) {
  final process = double.tryParse(_quickProcessCtrl[ssId]?.text ?? '');
  final midterm = double.tryParse(_quickMidtermCtrl[ssId]?.text ?? '');
  final final_  = double.tryParse(_quickFinalCtrl[ssId]?.text ?? '');
  if (process == null && midterm == null && final_ == null) continue; // bỏ qua
  batch.add({'student_subject_id': ssId, ...});
}
await apiClient.saveGradeBatch(batch);
```

---

### 3.9 Thông báo

| Method | HTTP | Endpoint | Dùng ở màn hình |
|--------|------|----------|----------------|
| `notifications({page, perPage})` | GET | `/notifications?page=&per_page=` | `NotificationsScreen` |

---

## 4. PATTERN GỌI API TRONG SCREEN

### Pattern chuẩn — load trong initState
```dart
class _MyScreenState extends State<MyScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await widget.apiClient.someMethod();
      if (mounted) setState(() { _data = data; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return _ErrorView(message: _error!, onRetry: _load);
    return _buildBody();
  }
}
```

### Pattern song song — Future.wait
```dart
// StudentDashboardScreen — gọi 2 API cùng lúc
final results = await Future.wait([
  widget.apiClient.studentMe(),
  widget.apiClient.studentDashboardStats().catchError((_) => <String, dynamic>{}),
]);
_student = results[0] as Map<String, dynamic>;
_stats   = results[1] as Map<String, dynamic>;
```

### Pattern với offline cache
```dart
// StudentTimetableScreen
Future<void> _load() async {
  try {
    final rows = await widget.apiClient.mySubjects();
    await CacheService.instance.set(CacheService.keyTimetable, rows);
    _applySubjects(rows, fromCache: false);
  } catch (e) {
    final cached = await CacheService.instance.get<List<dynamic>>(
        CacheService.keyTimetable, CacheService.ttlTimetable);
    if (cached != null) {
      _applySubjects(cached.data.cast(), fromCache: true, cacheLabel: cached.cachedAtLabel);
    } else {
      setState(() { _error = e.toString(); _loading = false; });
    }
  }
}
```

---

## 5. XỬ LÝ LỖI

### ApiException — lỗi nghiệp vụ từ server
```dart
try {
  await widget.apiClient.registerCourseSection(sectionId);
} on ApiException catch (e) {
  // e.message = "Bạn đang nợ học phí..." / "Lớp đã đầy..." / ...
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(e.message), backgroundColor: Colors.red),
  );
} catch (e) {
  // Lỗi mạng, timeout, parse error...
  debugPrint('ERROR: $e');
}
```

### Phân biệt lỗi trong SplashScreen
```dart
try {
  user = await widget.apiClient.restoreSession();
} on ApiException catch (e) {
  // 401/403 → token hết hạn → về login bình thường
  user = null;
} catch (e) {
  // Network error → hiện nút Thử lại, KHÔNG xóa session
  isNetworkError = true;
}
```

---

## 6. HEADERS GỬI LÊN SERVER

```dart
Map<String, String> _headers() {
  return {
    'Accept': 'application/json',
    'Content-Type': 'application/json; charset=utf-8',
    // Ưu tiên JWT, fallback cookie (cho web session)
    if (_token != null) 'Authorization': 'Bearer $_token'
    else if (_cookie != null) 'Cookie': _cookie!,
  };
}
```

---

## 7. BASE URL CẤU HÌNH

```dart
// flutter/lib/config/api_config.dart
static const String baseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://192.168.1.10:3000/backend/api',
);
```

Đổi URL khi build:
```bash
# Thiết bị thật (cùng WiFi)
flutter run --dart-define=API_BASE_URL=http://192.168.x.x/university_v2/backend/api

# Emulator Android
flutter run --dart-define=API_BASE_URL=http://10.0.2.2/university_v2/backend/api

# Production
flutter build apk --dart-define=API_BASE_URL=https://yourdomain.com/backend/api

# Dùng file (khuyên dùng)
flutter run --dart-define-from-file=dart_defines/local.env
```

---

## 8. SƠ ĐỒ LUỒNG GỌI API THEO MÀN HÌNH

```
SplashScreen
  └── restoreSession()
        ├── SharedPreferences.get('tdmu_jwt_token')
        └── GET /auth/me

LoginScreen
  └── login(username, password)
        └── POST /auth/login

StudentDashboardScreen
  └── Future.wait([
        GET /students/me,
        GET /students/dashboard-stats
      ])

StudentRegisterSubjectScreen
  └── Future.wait([
        GET /students/my-sections-for-register,
        Future.wait([
          GET /students/me (cached),
          GET /students/my-tuition,
          GET /semesters/active
        ])  ← checkRegistrationStatus()
      ])
  └── POST /students/{id}/register
  └── DELETE /students/me/register/{id}

StudentTimetableScreen
  └── GET /students/my-subjects
        ├── Thành công → lưu CacheService
        └── Thất bại → đọc CacheService

StudentExamScheduleScreen
  └── GET /exam-schedules/my-student
        ├── Thành công → lưu CacheService
        └── Thất bại → đọc CacheService

StudentGradesScreen
  └── GET /students/my-grades

StudentTuitionScreen
  └── GET /students/my-tuition

StudentCurriculumScreen
  └── GET /students/my-curriculum

StudentEvaluationScreen
  └── GET /students/my-evaluations
  └── POST /students/submit-evaluation

TuitionLockGuard
  └── GET /students/tuition-lock

TeacherGradesScreen
  └── Future.wait([
        GET /teachers/my-courses,
        GET /teachers/my-grade-windows
      ])
  └── GET /grades?section_id=
  └── POST /grades
  └── POST /grades/batch

TeacherExamScheduleScreen
  └── Future.wait([
        GET /exam-schedules/my-teacher,   ← tab Coi thi
        GET /exam-schedules?teacher_id=   ← tab Lớp phụ trách
      ])

TeacherTimetableScreen
  └── GET /teachers/my-courses

NotificationsScreen
  └── GET /notifications?page=1&per_page=20
```
