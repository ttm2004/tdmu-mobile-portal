# TDMU Academic — Tổng quan kỹ thuật & Nghiệp vụ

> Tài liệu này mô tả chi tiết các tính năng đặc biệt, ràng buộc nghiệp vụ,
> luồng hoạt động và liên kết giữa các thành phần trong ứng dụng.

---

## 1. KIẾN TRÚC XÁC THỰC KÉP (Dual Authentication)

### Vấn đề
Backend PHP vốn dùng **Session + Cookie** cho web portal. Khi thêm Flutter mobile,
cần xác thực khác (mobile không giữ cookie tốt) nhưng không muốn viết lại toàn bộ handler.

### Giải pháp
```
Mobile Flutter          Web Browser
     │                       │
Authorization: Bearer JWT    Cookie: PHPSESSID
     │                       │
     └──────────┬────────────┘
                ▼
        api/index.php
        jwtAuthFromRequest($conn)
                │
        Decode JWT → populate $_SESSION
                │
        Handler hoạt động bình thường
        (không cần sửa gì)
```

### API liên quan
- `POST /api/auth/login` → trả về `{token, user}`
- `GET /api/auth/me` → xác minh token còn hợp lệ
- `POST /api/auth/logout` → xóa session server

### Ràng buộc
- JWT dùng **HS256**, secret lấy từ `JWT_SECRET` trong `.env`
- Mỗi token có `jti` (unique ID) để chống replay attack
- TTL mặc định: **1 giờ** (cấu hình qua `JWT_EXPIRE`)
- Server cache kết quả xác minh theo `jti` trong `$_SESSION` để tránh query DB mỗi request
- Nếu user bị disable (`status=0`) → token bị từ chối dù chưa hết hạn

---

## 2. ĐĂNG KÝ HỌC PHẦN — Nghiệp vụ phức tạp nhất

### Luồng hoạt động
```
SV nhấn "Đăng ký HP"
        │
        ├── Gọi song song:
        │   ├── GET /api/students/my-sections-for-register
        │   │   (danh sách lớp HP + trùng lịch + CTĐT)
        │   └── GET /api/students/check-registration-status
        │       (học kỳ mở? nợ học phí? cửa sổ thời gian?)
        │
        ├── Client kiểm tra:
        │   ├── has_debt == true → hiện dialog khóa, không cho đăng ký
        │   ├── semester_open == false → cảnh báo "Chưa có HK mở"
        │   └── in_register_window == false → cảnh báo + hiện thời gian
        │
        ├── SV chọn lớp → xác nhận dialog
        │
        └── POST /api/students/{id}/register
            {course_section_id}
            │
            Server kiểm tra lại (double-check):
            ├── Cửa sổ thời gian
            ├── Nợ học phí
            ├── Trùng lịch
            ├── Đã đăng ký môn này chưa
            ├── Lớp còn chỗ không
            └── Môn có trong CTĐT không
```

### API liên quan
| Endpoint | Method | Mô tả |
|----------|--------|-------|
| `/students/my-sections-for-register` | GET | Danh sách lớp HP lọc theo CTĐT, kèm `has_schedule_conflict`, `in_curriculum`, `my_status` |
| `/students/check-registration-status` | GET | Trạng thái: học kỳ, cửa sổ thời gian, nợ học phí |
| `/students/{id}/register` | POST | Đăng ký lớp HP |
| `/students/me/register/{sectionId}` | DELETE | Hủy đăng ký |

### Ràng buộc nghiệp vụ
1. **Cửa sổ thời gian**: chỉ đăng ký trong `register_start` → `register_end` của học kỳ
2. **Nợ học phí**: có hóa đơn `overdue` → khóa toàn bộ, hiện số tiền còn nợ
3. **Trùng lịch**: server tính `has_schedule_conflict` dựa trên `day_sessions` của các lớp đã đăng ký
4. **Trùng môn**: không đăng ký 2 lớp cùng `subject_id` trong 1 học kỳ
5. **Giới hạn tín chỉ**: client cảnh báo khi > 24 TC (không block cứng)
6. **Tiên quyết**: server trả `prerequisite_met: false` nếu chưa học môn tiên quyết

### Gợi ý thông minh (Tab "Gợi ý")
Client tự tính điểm ưu tiên cho từng lớp HP:
```dart
score += 30  // nếu trong CTĐT
score += 10  // nếu tiên quyết đã học
score += 15  // nếu không trùng lịch
score += 5   // nếu còn < 70% chỗ
score -= 20  // nếu chưa học tiên quyết
score -= 30  // nếu trùng lịch
score -= 10  // nếu vượt 24 TC
```
Top 20 lớp điểm cao nhất được hiển thị trong tab Gợi ý.

---

## 3. KHÓA HỌC PHÍ (TuitionLockGuard)

### Vấn đề
Sinh viên nợ học phí quá hạn không được phép sử dụng các chức năng học vụ.
Cần enforce rule này ở **nhiều màn hình** mà không lặp code.

### Giải pháp — Navigation-level Guard
```dart
// student_dashboard_screen.dart
void _push(Widget screen, {bool requiresTuitionCheck = false}) {
  Navigator.push(
    builder: (_) => requiresTuitionCheck
        ? TuitionLockGuard(child: screen, ...)
        : screen,
  );
}

// Các màn hình bị khóa:
_push(StudentRegisterSubjectScreen(...), requiresTuitionCheck: true)
_push(StudentTimetableScreen(...),       requiresTuitionCheck: true)
_push(StudentGradesScreen(...),          requiresTuitionCheck: true)
_push(StudentExamScheduleScreen(...),    requiresTuitionCheck: true)
_push(StudentMySubjectsScreen(...),      requiresTuitionCheck: true)
_push(StudentSemesterTimetableScreen(...), requiresTuitionCheck: true)

// Màn hình KHÔNG bị khóa (vào được dù nợ):
_push(StudentProfileScreen(...))    // hồ sơ
_push(StudentTuitionScreen(...))    // học phí (để đi đóng tiền)
_push(StudentCurriculumScreen(...)) // CTĐT
_push(StudentEvaluationScreen(...)) // đánh giá GV
```

### API liên quan
- `GET /api/students/tuition-lock` → `{locked: bool, message: string, period_title: string}`

### Điều kiện khóa (server-side)
```sql
SELECT ti.id FROM tuition_invoices ti
JOIN tuition_periods tp ON ti.period_id = tp.id
WHERE ti.student_id = ?
  AND ti.status IN ('unpaid','partial','overdue')
  AND tp.status IN ('published','closed')
  AND (ti.status = 'overdue' OR tp.due_date < CURDATE())
LIMIT 1
```

### Lý do dùng `bool` thay vì `runtimeType.toString()`
Flutter obfuscation (`--obfuscate`) đổi tên class → `runtimeType.toString()` trả về `A`, `B`...
Dùng boolean parameter tránh hoàn toàn vấn đề này.

---

## 4. OFFLINE CACHE

### Màn hình có cache
| Màn hình | Key | TTL |
|----------|-----|-----|
| TKB tuần (SV) | `timetable` | 6 giờ |
| Lịch thi (SV) | `exam_schedule` | 4 giờ |

### Luồng
```
_load() được gọi
    │
    ├── Gọi API thành công
    │   ├── Lưu vào CacheService (SharedPreferences)
    │   └── Hiển thị dữ liệu mới
    │
    └── Gọi API thất bại (mất mạng)
        │
        ├── Đọc CacheService
        │   ├── Có cache → hiển thị + banner cam "offline"
        │   └── Không có cache → hiển thị lỗi + nút Thử lại
```

### CacheService
```dart
class CacheService {
  // Lưu: jsonEncode(data) + timestamp
  Future<void> set(String key, dynamic data)

  // Đọc: trả về CacheResult với isStale (hết TTL nhưng vẫn có data)
  Future<CacheResult<T>?> get<T>(String key, Duration ttl)
}

class CacheResult<T> {
  final T data;
  final bool isStale;      // true = hết TTL, nên refresh
  final DateTime cachedAt;
  String get cachedAtLabel // "5 phút trước", "2 giờ trước"...
}
```

---

## 5. XUẤT LỊCH RA CALENDAR

### Màn hình hỗ trợ
- **Lịch thi** (`StudentExamScheduleScreen`) — xuất tất cả lịch thi học kỳ đang chọn
- **TKB tuần** (`StudentTimetableScreen`) — xuất tất cả buổi học trong tuần hiện tại

### Cách hoạt động
```dart
// Tính giờ bắt đầu theo ca
final startHour = switch (session) {
  'chieu' => 12,  // Chiều: 12:00
  'toi'   => 17,  // Tối: 17:00
  _       => 7,   // Sáng: 7:00
};

// Tạo Event và gọi add_2_calendar
final event = Event(
  title: subjectName,
  description: 'Môn: $subjectName\nPhòng: $room\nGV: $teacher',
  location: room,
  startDate: start,
  endDate: end,
);
Add2Calendar.addEvent2Cal(event);
```

### Package
- `add_2_calendar: ^3.0.1` — dùng Android Intent, mở system calendar picker
- Tương thích: Google Calendar, Samsung Calendar, bất kỳ app lịch nào trên Android

### Ràng buộc
- Chỉ xuất được lịch có `exam_date` hợp lệ (không null, parse được DateTime)
- Mỗi sự kiện xuất cách nhau 300ms để tránh spam Intent
- Cần app lịch đã cài trên thiết bị

---

## 6. NHẬP ĐIỂM GIẢNG VIÊN — Grade Window

### Vấn đề
Giảng viên chỉ được nhập điểm trong thời hạn Phòng ĐT cho phép.
Ngoài thời hạn → từ chối, kể cả khi gọi API trực tiếp.

### Luồng
```
GV vào màn hình Nhập điểm
        │
        ├── Gọi song song:
        │   ├── GET /api/teachers/my-courses (tất cả lớp)
        │   └── GET /api/teachers/my-grade-windows (lớp đang mở nhập điểm)
        │
        ├── Chỉ hiển thị lớp có trong grade_windows
        │   (lớp chưa mở hoặc đã đóng → không xuất hiện trong dropdown)
        │
        └── GV nhập điểm → POST /api/grades
            Server kiểm tra lại grade_window trước khi lưu
```

### Công thức tính điểm
```
total_score = process_score × 0.2 + midterm_score × 0.3 + final_score × 0.5
```

### Xếp loại chữ
| Điểm | Chữ |
|------|-----|
| ≥ 8.5 | A |
| ≥ 8.0 | B+ |
| ≥ 7.0 | B |
| ≥ 6.0 | C+ |
| ≥ 5.0 | C |
| ≥ 4.0 | D+ |
| ≥ 3.5 | D |
| < 3.5 | F |

### Nhập hàng loạt (Batch)
```dart
// Chỉ gửi những SV có thay đổi (so sánh với giá trị ban đầu)
final batch = grades
    .where((g) => process != null || midterm != null || final != null)
    .map((g) => {'student_subject_id': ssId, 'final_score': ...})
    .toList();

POST /api/grades/batch
{grades: [...]}
```

---

## 7. LỊCH THI GIẢNG VIÊN — 2 Tab

### Vấn đề
Giảng viên cần xem 2 loại lịch thi khác nhau:
1. **Lịch coi thi** — các buổi thi mình được phân công coi
2. **Lịch thi lớp phụ trách** — lịch thi của các lớp mình đang dạy (để biết SV thi khi nào)

### API liên quan
| Endpoint | Mô tả |
|----------|-------|
| `GET /api/exam-schedules/my-teacher` | Lịch coi thi (phân công coi thi) |
| `GET /api/exam-schedules?teacher_id={id}` | Lịch thi theo teacher_id (lớp mình dạy) |

### Gọi song song
```dart
final results = await Future.wait([
  apiClient.myTeacherExamSchedules(),  // coi thi
  apiClient.teacherExamSchedules(),    // lớp phụ trách
]);
```

---

## 8. LIÊN KẾT NGHIỆP VỤ GIỮA CÁC MODULE

```
Phòng ĐT tạo Học kỳ
        │
        ├── Mở cửa sổ đăng ký (register_start, register_end)
        │           │
        │   SV đăng ký HP trên app
        │           │
        │   Phòng TC tính học phí tự động
        │   (total_credits × tuition_per_credit)
        │           │
        │   SV xem hóa đơn trên app
        │           │
        │   Nếu nợ quá hạn → TuitionLockGuard khóa 6 màn hình
        │
        ├── Phòng ĐT xếp TKB (day_sessions, room)
        │           │
        │   SV xem TKB tuần trên app (có offline cache)
        │   GV xem TKB giảng dạy trên app
        │
        ├── Phòng ĐT lập lịch thi
        │           │
        │   SV xem lịch thi + xuất Calendar
        │   GV xem lịch coi thi + lịch thi lớp phụ trách
        │
        └── Phòng ĐT mở cửa sổ nhập điểm (grade_windows)
                    │
            GV nhập điểm trên app (chỉ trong hạn)
                    │
            SV xem kết quả học tập + GPA
                    │
            Phòng ĐT/Khoa mở đợt đánh giá
                    │
            SV đánh giá GV (ẩn danh)
                    │
            GV xem kết quả đánh giá
```

---

## 9. RESPONSE FORMAT CHUẨN

Mọi API endpoint đều trả về cùng format:

```json
// Thành công
{
  "success": true,
  "message": "OK",
  "data": { ... }
}

// Lỗi
{
  "success": false,
  "message": "Mô tả lỗi bằng tiếng Việt",
  "errors": null
}
```

### HTTP Status Codes
| Code | Ý nghĩa |
|------|---------|
| 200 | Thành công |
| 400 | Lỗi nghiệp vụ (sai dữ liệu, vi phạm ràng buộc) |
| 401 | Chưa đăng nhập / token hết hạn |
| 403 | Không có quyền |
| 404 | Không tìm thấy module/endpoint |

### Xử lý trong Flutter
```dart
Map<String, dynamic> _decode(http.Response response) {
  final decoded = jsonDecode(utf8.decode(response.bodyBytes));
  if (decoded['success'] != true || response.statusCode >= 400) {
    throw ApiException(decoded['message'] ?? 'Lỗi không xác định');
  }
  return decoded;
}
```

---

## 10. BẢO MẬT

| Cơ chế | Áp dụng | Chi tiết |
|--------|---------|---------|
| JWT HS256 | Mobile | `hash_hmac('sha256', ...)`, `hash_equals` chống timing attack |
| CSRF Token | Web | `bin2hex(random_bytes(32))`, verify mọi POST |
| Rate Limiting | Login | 5 lần / 5 phút theo IP (lưu trong `$_SESSION`) |
| Prepared Statement | DB | Toàn bộ query dùng `$stmt->bind_param(...)` |
| Session Timeout | Web | 2 giờ không hoạt động → tự logout |
| CORS | API | Chỉ exact match whitelist, không dùng wildcard |
| Input Validation | API | Validate type + range trước khi query DB |
