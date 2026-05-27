# TDMU Academic

> Hệ thống quản lý học vụ di động — Đại học Thủ Dầu Một

---

## 1. Giới thiệu dự án

**TDMU Academic** là ứng dụng Android dành cho sinh viên và giảng viên Trường Đại học Thủ Dầu Một, cho phép thực hiện các nghiệp vụ học vụ cốt lõi ngay trên điện thoại — không cần đến trực tiếp Phòng Đào tạo.

Hệ thống gồm 2 thành phần:
- **Backend PHP** — REST API + Web portal cho cán bộ quản lý
- **Flutter App** — Ứng dụng Android cho sinh viên và giảng viên

---

## 2. Vấn đề đặt ra

| Thực trạng | Giải pháp của ứng dụng |
|---|---|
| Hệ thống học vụ hiện chủ yếu thao tác trên website | Phát triển thêm ứng dụng mobile để sinh viên và giảng viên thao tác thuận tiện hơn trên điện thoại |
| Sinh viên phải mở web để tra cứu thông tin học tập | App hỗ trợ tra cứu nhanh lịch học, lịch thi, điểm và học phí mọi lúc mọi nơi |
| Website chưa tối ưu trải nghiệm trên điện thoại | Giao diện mobile được thiết kế tối ưu cho thao tác cảm ứng |
| Lịch học và lịch thi phân tán ở nhiều trang | Gom thời khóa biểu và lịch thi về một giao diện tập trung |
| Đăng ký học phần trên web chưa thuận tiện khi dùng điện thoại | Hỗ trợ đăng ký học phần trực tiếp trên app với giao diện mobile-friendly |
| Khi mất mạng không xem lại được dữ liệu quan trọng | Offline cache cho thời khóa biểu và lịch thi |
| Giảng viên chủ yếu thao tác trên web | App hỗ trợ xem lịch dạy, danh sách lớp và nhập điểm nhanh trên điện thoại |
| Thông báo học vụ dễ bị bỏ sót khi không truy cập web thường xuyên | Gửi thông báo học vụ trực tiếp đến thiết bị di động |
| Sinh viên dễ đăng ký sai hoặc trùng lịch | Hệ thống tự kiểm tra điều kiện đăng ký, trùng lịch và sĩ số trước khi xác nhận |

---

## 3. Công nghệ sử dụng

| Thành phần | Công nghệ | Phiên bản |
|-----------|-----------|-----------|
| Mobile App | Flutter (Dart) | SDK ^3.9.2 |
| Backend API | PHP | 8.1+ |
| Web Server | Apache / XAMPP | — |
| Database | MySQL / MariaDB | 8.0 / 10.4 |
| Xác thực mobile | JWT HS256 | Tự implement |
| Xác thực web | PHP Session + CSRF | — |
| Cache offline | SharedPreferences | ^2.3.2 |
| HTTP client | http (Dart) | ^1.2.2 |
| Xuất Calendar | add_2_calendar | ^3.0.1 |

---

## 4. Kiến trúc hệ thống

```
┌─────────────────────────────────────────────────────┐
│              PRESENTATION LAYER                      │
│  Flutter App (Android)  │  PHP Web Portal (Browser) │
└─────────────────────────────────────────────────────┘
                    │ HTTPS
         JWT Bearer │ Session Cookie
                    ▼
┌─────────────────────────────────────────────────────┐
│              APPLICATION LAYER                       │
│  API Router → JWT Middleware → Business Handlers     │
│  Auth / Students / Teachers / Grades / Tuition...   │
└─────────────────────────────────────────────────────┘
                    │ MySQLi
                    ▼
┌─────────────────────────────────────────────────────┐
│                DATA LAYER                            │
│         MySQL 8.0 — edu_management                   │
└─────────────────────────────────────────────────────┘
```

**Điểm đặc biệt — Dual Authentication:**
- Mobile dùng **JWT Bearer Token** → server decode → populate `$_SESSION`
- Web dùng **Session + CSRF** như cũ
- Cùng 1 backend, không viết lại handler

---

## 5. Chức năng — Cổng Sinh viên (11 màn hình)

| # | Chức năng | Điểm nổi bật |
|---|-----------|-------------|
| 1 | Đăng nhập / Auto login | JWT, tự động đăng nhập lại khi mở app |
| 2 | Dashboard tổng quan | GPA, số môn, học kỳ, thông báo mới nhất |
| 3 | Đăng ký học phần | Gợi ý thông minh, phát hiện trùng lịch, lọc theo CTĐT |
| 4 | Học phần đang học | Danh sách HP, tín chỉ, học phí tạm tính |
| 5 | Thời khóa biểu tuần | Offline cache, xuất ra Calendar điện thoại |
| 6 | Thời khóa biểu học kỳ | Toàn bộ HP trong học kỳ |
| 7 | Lịch thi cuối kỳ | Đếm ngược ngày thi, xuất Calendar, dạng bảng/thẻ |
| 8 | Kết quả học tập | GPA tích lũy, xếp loại, trạng thái thi từng môn |
| 9 | Chương trình đào tạo | Tiến độ tín chỉ, trạng thái từng môn (đạt/đang học/chưa học) |
| 10 | Học phí | Hóa đơn, progress bar, lịch sử thanh toán, cảnh báo nợ |
| 11 | Đánh giá giảng viên | Rating 5 sao, ẩn danh, tracking tiến độ đánh giá |

---

## 6. Chức năng — Cổng Giảng viên (8 màn hình)

| # | Chức năng | Điểm nổi bật |
|---|-----------|-------------|
| 1 | Dashboard | Lịch học tuần này, tổng quan lớp |
| 2 | Hồ sơ cá nhân | Xem & cập nhật thông tin |
| 3 | Lớp giảng dạy | Danh sách lớp HP được phân công |
| 4 | Thời khóa biểu | TKB theo tuần, số SV mỗi lớp, trạng thái lớp |
| 5 | Danh sách sinh viên | Xem + xuất danh sách lớp HP |
| 6 | Nhập điểm | Từng SV hoặc hàng loạt (batch), tính điểm tự động |
| 7 | Lịch thi | **2 tab**: Lịch coi thi + Lịch thi lớp phụ trách |
| 8 | Kết quả đánh giá | Xem đánh giá ẩn danh từ sinh viên theo đợt |

---

## 7. Tính năng đặc biệt

### 7.1 Gợi ý đăng ký học phần thông minh
Client tự tính điểm ưu tiên cho từng lớp HP:
- **+30** nếu môn trong CTĐT
- **+15** nếu không trùng lịch
- **+10** nếu tiên quyết đã học
- **+5** nếu còn < 70% chỗ
- **-30** nếu trùng lịch
- **-20** nếu chưa học tiên quyết

Top 20 lớp điểm cao nhất hiển thị trong tab **"Gợi ý"**.

### 7.2 Offline Cache
Khi mất mạng, TKB tuần và lịch thi vẫn xem được:
- TKB tuần: TTL **6 giờ**
- Lịch thi: TTL **4 giờ**
- Hiện banner cam: *"Đang xem dữ liệu offline (cập nhật X phút trước)"*

### 7.3 Xuất lịch ra Calendar điện thoại
- Xuất **lịch thi** + **lịch học tuần** vào app Lịch Android
- Tự tính giờ theo ca: Sáng 7:00 / Chiều 12:00 / Tối 17:00
- Tương thích Google Calendar, Samsung Calendar...

### 7.4 Khóa học phí (TuitionLockGuard)
Sinh viên nợ học phí quá hạn bị khóa **6 màn hình**:
TKB, Lịch thi, Điểm, Đăng ký HP, Môn đang học, TKB học kỳ.

Vẫn vào được: Hồ sơ, Học phí, CTĐT, Đánh giá GV.

### 7.5 Lịch thi giảng viên — 2 tab
- **Tab 1 — Lịch coi thi**: các buổi thi được phân công coi
- **Tab 2 — Lớp phụ trách**: lịch thi của các lớp mình đang dạy

---

## 8. Cơ sở dữ liệu

**18 bảng** liên quan đến app, chia 5 nhóm:

| Nhóm | Bảng chính |
|------|-----------|
| Người dùng & Phân quyền | `users`, `students`, `teachers`, `roles`, `user_roles` |
| Cơ cấu tổ chức | `faculties`, `majors`, `classes` |
| Học vụ | `semesters`, `subjects`, `course_sections`, `student_subjects`, `grades` |
| Lịch thi & Học phí | `final_exam_schedules`, `tuition_periods`, `tuition_invoices`, `tuition_payments` |
| Đánh giá & Thông báo | `evaluation_periods`, `evaluation_questions`, `student_evaluations`, `notifications` |

---

## 9. Bảo mật

| Cơ chế | Chi tiết |
|--------|---------|
| JWT HS256 | `hash_hmac`, `hash_equals` chống timing attack, `jti` chống replay |
| CSRF Protection | `bin2hex(random_bytes(32))`, verify mọi POST trên web |
| Rate Limiting | 5 lần đăng nhập sai / 5 phút theo IP |
| Prepared Statement | Toàn bộ query dùng `bind_param`, không raw query |
| Session Timeout | 2 giờ không hoạt động → tự logout |
| CORS | Chỉ exact match whitelist, không wildcard |

---

## 10. Kết quả đạt được

| Tiêu chí | Kết quả |
|---------|---------|
| Số màn hình | 23 màn hình |
| Số module | 5 module |
| Actor | 2 (Sinh viên, Giảng viên) |
| API endpoints | 30+ endpoints |
| Bảng DB liên quan | 18 bảng |
| Offline cache | TKB tuần + Lịch thi |
| Xuất Calendar | Lịch thi + Lịch học tuần |
| Bảo mật | JWT + CSRF + Rate Limiting + Prepared Statement |

---

## 11. Hạn chế & Hướng phát triển

**Hạn chế hiện tại:**
- Chỉ Android, chưa có iOS
- Chưa có push notification
- Chưa có thanh toán online
- Offline cache chỉ TKB và lịch thi
- Chưa có unit test

**Hướng phát triển:**
- Build iOS khi có Mac + Apple Developer account
- Tích hợp Firebase Cloud Messaging (push notification)
- Thanh toán VNPay / MoMo cho học phí
- Biometric authentication (vân tay / Face ID)
- Module tài liệu học tập (upload/download bài giảng)
- Chatbot hỗ trợ sinh viên tra cứu thông tin

---

## 12. Điểm khác biệt so với đề tài thông thường

> Hầu hết đề tài Flutter chỉ làm **mobile mirror** — admin quản lý trên web, app chỉ hiển thị lại dữ liệu. Dự án này khác ở chỗ sinh viên và giảng viên **thực sự thực hiện nghiệp vụ** trên app.

- **Không chỉ CRUD** — có business logic thực sự: đăng ký HP với 6 ràng buộc, khóa học phí, gợi ý thông minh
- **Offline-first** — xem được khi mất mạng, không phụ thuộc hoàn toàn vào server
- **Dual Auth** — cùng 1 backend phục vụ cả web portal và mobile, không viết lại handler
- **Xuất Calendar** — tính năng thực tế, demo trực quan trước hội đồng
- **TuitionLockGuard** — business rule được enforce đúng ở tầng navigation, không lặp code

---

*TDMU Academic — Đại học Thủ Dầu Một — 2025*
