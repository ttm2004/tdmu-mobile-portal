# Giải thích ý nghĩa các bảng trong hệ thống quản lý đại học

## 1. Nhóm tài khoản và phân quyền

### users
Lưu tài khoản đăng nhập chính của toàn hệ thống.  
Chứa các thông tin như username, email, password, trạng thái hoạt động.  
Đây là bảng gốc để xác thực người dùng.

### roles
Lưu danh sách vai trò trong hệ thống.  
Ví dụ:
- Admin
- Academic Affairs
- Faculty
- Teacher
- Student
- Finance

### user_roles
Liên kết người dùng với vai trò.  
Một người có thể có nhiều vai trò.  
Ví dụ giảng viên kiêm nhiệm trưởng khoa.

### role_permissions
Lưu quyền chi tiết của từng role.

### personal_access_tokens
Lưu token xác thực API.

---

## 2. Nhóm tổ chức đào tạo

### faculties
Lưu thông tin khoa/viện.

### departments
Lưu bộ môn trực thuộc khoa.

### majors
Lưu ngành đào tạo.

### training_programs
Lưu chương trình đào tạo.

### curriculum
Khung chương trình đào tạo.

### training_cohorts
Lưu khóa tuyển sinh.

### classes
Lớp hành chính của sinh viên.

---

## 3. Nhóm sinh viên và giảng viên

### students
Lưu hồ sơ sinh viên.

### teachers
Lưu thông tin giảng viên.

### student_warnings
Lưu cảnh báo học vụ.

### pending_enrollments
Danh sách sinh viên chờ nhập học.

---

## 4. Nhóm môn học và lớp học phần

### subjects
Lưu danh sách môn học.

### semesters
Lưu học kỳ.

### course_sections
Lớp học phần.

### classrooms
Thông tin phòng học.

### final_exam_schedules
Lịch thi cuối kỳ.

---

## 5. Nhóm đăng ký học phần và học tập

### student_subjects
Quan hệ giữa sinh viên và môn học.

### grades
Lưu điểm sinh viên.

### grade_input_windows
Khoảng thời gian được nhập điểm.

### grade_locks
Khóa điểm.

### graduation_requirements
Điều kiện xét tốt nghiệp.

---

## 6. Nhóm học phí và tài chính

### tuition_periods
Đợt thu học phí.

### tuition_configs
Cấu hình học phí.

### tuition_invoices
Hóa đơn học phí.

### tuition_payments
Lịch sử thanh toán học phí.

---

## 7. Nhóm tuyển sinh

### admission_rounds
Đợt tuyển sinh.

### admission_methods
Phương thức tuyển sinh.

### admission_applications
Hồ sơ xét tuyển.

---

## 8. Nhóm thông báo

### notifications
Thông báo cho người dùng.

### system_notifications
Thông báo hệ thống.

### academic_notifications
Thông báo học vụ.

---

## Tổng kết

Hệ thống này không còn là CRUD đơn giản mà đã có:
- RBAC phân quyền
- Workflow học vụ
- Business rules
- Notification system
- KPI giảng viên
- Tuyển sinh
- Học phí
- Quản lý đào tạo

Kiến trúc database đang theo hướng modular domain-based, gần với hệ thống enterprise thực tế.
