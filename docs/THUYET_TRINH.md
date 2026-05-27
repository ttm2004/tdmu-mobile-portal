# THUYẾT TRÌNH — TDMU ACADEMIC
## Hệ thống quản lý học vụ Đại học Thủ Dầu Một

---

## SLIDE 1 — TRANG BÌA

**TDMU Academic**
Ứng dụng quản lý học vụ di động
Đại học Thủ Dầu Một

> Sinh viên thực hiện: [Tên sinh viên]
> MSSV: [MSSV]
> Giảng viên hướng dẫn: [Tên GVHD]
> Năm học: 2025 – 2026

---

## SLIDE 2 — VẤN ĐỀ ĐẶT RA

**Thực trạng hiện tại:**
- Sinh viên phải đến trực tiếp Phòng Đào tạo để tra cứu thông tin
- Lịch học, lịch thi phân tán — khó theo dõi
- Đăng ký học phần qua web, không có app mobile
- Không xem được thông tin khi mất mạng

**Câu hỏi đặt ra:**
> Làm thế nào để sinh viên và giảng viên có thể thực hiện các nghiệp vụ học vụ mọi lúc, mọi nơi, ngay trên điện thoại?

---

## SLIDE 3 — GIẢI PHÁP

**TDMU Academic** — Ứng dụng Android cho sinh viên và giảng viên

| Thành phần | Công nghệ |
|-----------|-----------|
| Mobile App | Flutter (Dart) |
| Backend API | PHP 8.1 (REST API) |
| Database | MySQL 8.0 |
| Xác thực | JWT (HS256) |
| Cache offline | SharedPreferences |

---

## SLIDE 4 — KIẾN TRÚC HỆ THỐNG

```
[Android App]  ←→  [PHP REST API]  ←→  [MySQL]
   Flutter           Apache/XAMPP      edu_management
   JWT Token         Dual Auth
   Cache Local       Session (Web)
```

**Điểm đặc biệt:**
- Dual Auth: JWT cho mobile, Session cho web — cùng 1 backend
- Offline cache: TKB và lịch thi xem được khi mất mạng
- TuitionLockGuard: khóa 6 màn hình khi SV nợ học phí

---

## SLIDE 5 — CHỨC NĂNG SINH VIÊN

| # | Chức năng | Điểm nổi bật |
|---|-----------|-------------|
| 1 | Đăng nhập / Auto login | JWT, tự động đăng nhập lại |
| 2 | Dashboard tổng quan | GPA, số môn, học kỳ, thông báo |
| 3 | Đăng ký học phần | Gợi ý thông minh, phát hiện trùng lịch |
| 4 | Thời khóa biểu tuần | Offline cache, xuất ra Calendar |
| 5 | Lịch thi | Đếm ngược ngày thi, xuất Calendar |
| 6 | Kết quả học tập | GPA tích lũy, xếp loại, trạng thái thi |
| 7 | Chương trình đào tạo | Tiến độ tín chỉ, trạng thái từng môn |
| 8 | Học phí | Hóa đơn, lịch sử thanh toán, cảnh báo nợ |
| 9 | Đánh giá giảng viên | Rating 5 sao, ẩn danh |
| 10 | Thông báo | Thông báo từ nhà trường |

---

## SLIDE 6 — CHỨC NĂNG GIẢNG VIÊN

| # | Chức năng | Điểm nổi bật |
|---|-----------|-------------|
| 1 | Dashboard | Lịch học tuần này |
| 2 | Lớp giảng dạy | Danh sách lớp HP được phân công |
| 3 | Thời khóa biểu | TKB theo tuần, số SV mỗi lớp |
| 4 | Danh sách sinh viên | Xem + xuất danh sách |
| 5 | Nhập điểm | Từng SV hoặc hàng loạt (batch) |
| 6 | Lịch thi coi thi | Lịch được phân công |
| 7 | Kết quả đánh giá | Xem đánh giá từ sinh viên |

---

## SLIDE 7 — TÍNH NĂNG ĐẶC BIỆT

### 1. Gợi ý đăng ký thông minh
- Tự tính điểm ưu tiên cho từng lớp HP
- Ưu tiên: trong CTĐT → không trùng lịch → còn chỗ → không quá 24 TC
- Cảnh báo môn chưa học tiên quyết

### 2. Offline Cache
- TKB tuần và lịch thi lưu local (TTL 6h / 4h)
- Banner cam khi xem offline: "Cập nhật X phút trước"

### 3. Xuất lịch ra Calendar
- Xuất lịch thi + lịch học vào app Lịch điện thoại
- Tương thích Google Calendar, Samsung Calendar

### 4. Khóa học phí (TuitionLockGuard)
- Tự động khóa 6 màn hình khi SV nợ học phí quá hạn
- Hiển thị số tiền còn nợ, nút "Xem học phí"

---

## SLIDE 8 — DEMO TRỰC TIẾP

**Kịch bản demo (5 phút):**

1. Đăng nhập → vào Dashboard sinh viên
2. Xem TKB tuần → xuất ra Calendar
3. Vào Đăng ký HP → xem tab Gợi ý thông minh
4. Tắt mạng → vào lại TKB → thấy banner offline
5. Vào Lịch thi → xuất tất cả ra Calendar
6. Đăng nhập GV → Nhập điểm hàng loạt

---

## SLIDE 9 — KẾT QUẢ ĐẠT ĐƯỢC

| Tiêu chí | Kết quả |
|---------|---------|
| Số màn hình | 23 màn hình |
| Số module | 5 module |
| Actor | 2 (Sinh viên, Giảng viên) |
| API endpoints | 30+ endpoints |
| Bảng DB liên quan | 18 bảng |
| Hỗ trợ offline | TKB + Lịch thi |
| Bảo mật | JWT + CSRF + Rate Limiting |

---

## SLIDE 10 — HẠN CHẾ & HƯỚNG PHÁT TRIỂN

**Hạn chế:**
- Chỉ Android, chưa có iOS
- Chưa có push notification
- Chưa có thanh toán online
- Chưa có unit test

**Hướng phát triển:**
- Tích hợp Firebase Cloud Messaging
- Thanh toán VNPay / MoMo
- Build iOS khi có Mac
- Thêm module tài liệu học tập

---

## SLIDE 11 — KẾT LUẬN

> Dự án đã xây dựng thành công ứng dụng di động Android phục vụ sinh viên và giảng viên Trường Đại học Thủ Dầu Một với đầy đủ các nghiệp vụ học vụ cốt lõi.

**Điểm khác biệt so với đề tài thông thường:**
- Không chỉ CRUD — có business logic thực sự (đăng ký HP, khóa học phí, gợi ý thông minh)
- Offline-first — xem được khi mất mạng
- Dual Auth — cùng backend phục vụ cả web và mobile
- Xuất lịch ra Calendar — tính năng thực tế, demo trực quan

---

*Cảm ơn thầy/cô và các bạn đã lắng nghe!*
