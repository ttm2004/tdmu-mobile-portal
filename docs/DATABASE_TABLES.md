# DATABASE_TABLES — Mô tả các bảng DB liên quan đến App

> Cơ sở dữ liệu: `edu_management` — MySQL/MariaDB 10.4, charset utf8mb4
> Chỉ liệt kê các bảng mà ứng dụng Flutter thực sự đọc/ghi qua API.

---

## NHÓM 1 — NGƯỜI DÙNG & PHÂN QUYỀN

### `users` — Tài khoản đăng nhập
| Cột | Kiểu | Mô tả |
|-----|------|-------|
| id | INT PK | Khóa chính |
| username | VARCHAR(50) | Tên đăng nhập (unique) |
| password | VARCHAR(255) | Mật khẩu đã hash (bcrypt) |
| full_name | VARCHAR(150) | Họ tên đầy đủ |
| email | VARCHAR(150) | Email |
| phone | VARCHAR(20) | Số điện thoại |
| avatar | VARCHAR(255) | Đường dẫn ảnh đại diện |
| role | ENUM | `admin`, `staff`, `student`, `teacher` |
| status | TINYINT | 1=active, 0=disabled |

**Dùng ở:** Đăng nhập, xem hồ sơ, cập nhật thông tin, đổi mật khẩu, upload avatar
**API:** `POST /auth/login`, `GET /auth/me`, `POST /auth/update-profile`

---

### `roles` — Danh sách vai trò RBAC
| Cột | Kiểu | Mô tả |
|-----|------|-------|
| id | INT PK | Khóa chính |
| code | VARCHAR(50) | Mã role: `academic_manager`, `faculty_staff`, `finance_manager`... |
| name | VARCHAR(100) | Tên hiển thị |
| department | VARCHAR(100) | Phòng ban |
| is_active | TINYINT | 1=đang dùng |

### `user_roles` — Gán role cho user
| Cột | Kiểu | Mô tả |
|-----|------|-------|
| user_id | INT FK→users | Người dùng |
| role_id | INT FK→roles | Vai trò được gán |
| expires_at | TIMESTAMP NULL | Hết hạn quyền (NULL = vĩnh viễn) |

### `role_permissions` — Quyền của từng role
| Cột | Kiểu | Mô tả |
|-----|------|-------|
| role_id | INT FK→roles | Vai trò |
| module | VARCHAR(50) | Module: `academic`, `finance`, `admissions`... |
| permission | VARCHAR(100) | Quyền: `view`, `create`, `edit`, `delete`, `approve`... |

---

## NHÓM 2 — CƠ CẤU TỔ CHỨC

### `faculties` — Khoa/Viện
| Cột | Kiểu | Mô tả |
|-----|------|-------|
| id | INT PK | Khóa chính |
| faculty_code | VARCHAR(20) | Mã khoa: `CNTT`, `KT`... |
| faculty_name | VARCHAR(150) | Tên khoa |

**Dùng ở:** Hiển thị tên khoa trong hồ sơ sinh viên, giảng viên

---

### `majors` — Ngành học
| Cột | Kiểu | Mô tả |
|-----|------|-------|
| id | INT PK | Khóa chính |
| faculty_id | INT FK→faculties | Thuộc khoa nào |
| major_code | VARCHAR(30) | Mã ngành |
| major_name | VARCHAR(150) | Tên ngành |
| total_credits | INT | Tổng tín chỉ toàn khóa (mặc định 120) |
| tuition_per_credit | DECIMAL(12,2) | Học phí/tín chỉ (mặc định 450,000đ) |

**Dùng ở:** Tính học phí tự động (`total_credits × tuition_per_credit`), hiển thị ngành trong hồ sơ
**Liên kết:** `majors` → `classes` → `students`

---

### `classes` — Lớp hành chính
| Cột | Kiểu | Mô tả |
|-----|------|-------|
| id | INT PK | Khóa chính |
| major_id | INT FK→majors | Thuộc ngành nào |
| class_code | VARCHAR(30) | Mã lớp |
| class_name | VARCHAR(100) | Tên lớp: `CNTT K25A` |
| school_year | VARCHAR(20) | Năm nhập học: `2025` |

**Dùng ở:** Hiển thị lớp trong hồ sơ sinh viên, lọc lớp HP theo lớp hành chính

---

### `students` — Sinh viên
| Cột | Kiểu | Mô tả |
|-----|------|-------|
| id | INT PK | Khóa chính |
| user_id | INT FK→users | Tài khoản đăng nhập |
| class_id | INT FK→classes | Lớp hành chính |
| student_code | VARCHAR(30) | Mã sinh viên (MSSV) |
| gender | ENUM | Nam/Nữ/Khác |
| birthday | DATE | Ngày sinh |
| academic_status | ENUM | `Đang học`, `Bảo lưu`, `Thôi học`, `Đã tốt nghiệp` |

**Dùng ở:** Hồ sơ SV, dashboard stats, đăng ký HP, kiểm tra khóa học phí
**API:** `GET /students/me`, `GET /students/dashboard-stats`

---

### `teachers` — Giảng viên
| Cột | Kiểu | Mô tả |
|-----|------|-------|
| id | INT PK | Khóa chính |
| user_id | INT FK→users | Tài khoản đăng nhập |
| faculty_id | INT FK→faculties | Thuộc khoa nào |
| teacher_code | VARCHAR(30) | Mã giảng viên |
| degree | VARCHAR(100) | Học vị: ThS, TS, PGS.TS... |
| specialization | VARCHAR(150) | Chuyên ngành |

**Dùng ở:** Hồ sơ GV, hiển thị tên GV trong TKB/lịch thi/đánh giá
**API:** `GET /teachers/me`
