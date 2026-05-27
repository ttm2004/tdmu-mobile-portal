# KỊCH BẢN DEMO — TDMU ACADEMIC

> Thời gian demo: 10–15 phút
> Thiết bị: Điện thoại Android đã cài APK + máy tính chiếu màn hình
> Chuẩn bị: Backend đang chạy, có kết nối mạng WiFi

---

## KỊCH BẢN 1 — LUỒNG SINH VIÊN (7 phút)

### Bước 1: Đăng nhập
- Mở app → hiện SplashScreen (loading 0.8s)
- Nhập: username `sv001` / password `123456`
- Nhấn **Đăng nhập**
- **Kết quả mong đợi:** Vào Dashboard, hiện tên sinh viên, mã SV, lớp

**Điểm nhấn:** App tự động đăng nhập lại lần sau (JWT lưu local)

---

### Bước 2: Dashboard sinh viên
- Quan sát: stat cards (số môn đang học, GPA, tín chỉ)
- Quan sát: banner học kỳ (đang mở / chưa mở đăng ký)
- Quan sát: feature grid 10 chức năng
- **Kết quả mong đợi:** Hiển thị đầy đủ thông tin tổng quan

---

### Bước 3: Thời khóa biểu tuần
- Nhấn **TKB tuần** từ feature grid
- Quan sát: lịch học theo ngày, phân ca Sáng/Chiều/Tối
- Nhấn nút **📅** (góc trên phải) → xuất lịch ra Calendar
- Xác nhận dialog → mở app Lịch điện thoại
- **Kết quả mong đợi:** Sự kiện được thêm vào Calendar với tên môn, phòng, giờ

**Điểm nhấn:** Tính năng xuất Calendar — demo trực quan nhất

---

### Bước 4: Demo Offline Cache
- Quay lại TKB tuần (đã load xong)
- **Tắt WiFi + Data** trên điện thoại
- Thoát màn hình → vào lại TKB tuần
- **Kết quả mong đợi:** TKB vẫn hiển thị + banner cam "Đang xem dữ liệu offline (cập nhật X phút trước)"
- Bật mạng lại → nhấn **Làm mới** → banner biến mất

**Điểm nhấn:** Offline-first — xem được khi mất mạng

---

### Bước 5: Lịch thi
- Nhấn **Lịch thi** từ feature grid
- Quan sát: 4 stat cards (Hôm nay / Sắp thi / Đã thi / Đủ ĐK thi)
- Quan sát: badge đếm ngược "Còn X ngày"
- Toggle nút bảng/thẻ để xem 2 chế độ
- Nhấn **📅** → xuất tất cả lịch thi ra Calendar
- **Kết quả mong đợi:** Lịch thi được thêm vào Calendar

---

### Bước 6: Đăng ký học phần
- Nhấn **Đăng ký HP** từ feature grid
- Quan sát: banner trạng thái (đang mở / chưa mở / bị khóa)
- Chuyển sang tab **Gợi ý** → xem danh sách gợi ý thông minh
- Quan sát: tags "📚 Theo CTĐT", "✅ Còn chỗ", "🔴 Trùng lịch"
- Nhấn đăng ký 1 môn → xác nhận dialog
- **Kết quả mong đợi:** Đăng ký thành công, môn xuất hiện trong "Đã đăng ký"

**Điểm nhấn:** Gợi ý thông minh — tự tính điểm ưu tiên

---

### Bước 7: Kết quả học tập
- Nhấn **Điểm** từ feature grid
- Quan sát: GPA card với xếp loại (Xuất sắc/Giỏi/Khá...)
- Quan sát: điểm theo từng học kỳ, badge trạng thái thi
- **Kết quả mong đợi:** Hiển thị đầy đủ điểm thành phần QT/GK/CK

---

## KỊCH BẢN 2 — LUỒNG GIẢNG VIÊN (3 phút)

### Bước 1: Đăng nhập GV
- Đăng xuất tài khoản SV
- Đăng nhập: username `gv001` / password `123456`
- **Kết quả mong đợi:** Dashboard hiện "Cổng giảng viên"

---

### Bước 2: Nhập điểm
- Vào **Cổng giảng viên** → **Nhập điểm**
- Chọn lớp học phần từ dropdown (chỉ hiện lớp đang trong hạn nhập điểm)
- Quan sát: bảng danh sách sinh viên với cột QT/GK/CK/Tổng
- Nhấn icon ✏️ một sinh viên → nhập điểm → xem tổng kết tự động
- Nhấn **Nhập nhanh** → bottom sheet nhập hàng loạt
- **Kết quả mong đợi:** Điểm được lưu, cột Tổng cập nhật ngay

**Điểm nhấn:** Tính điểm tự động (QT×20% + GK×30% + CK×50%)

---

### Bước 3: Xem đánh giá từ sinh viên
- Vào **Kết quả đánh giá**
- Quan sát: điểm trung bình từng câu hỏi, biểu đồ rating
- **Kết quả mong đợi:** Hiển thị kết quả ẩn danh từ sinh viên

---

## KỊCH BẢN 3 — DEMO KHÓA HỌC PHÍ (2 phút)

> Chuẩn bị: Tạo hóa đơn quá hạn cho sv001 trong DB trước khi demo

### Bước 1: Đăng nhập SV có nợ học phí
- Đăng nhập `sv001`
- Nhấn **Đăng ký HP**
- **Kết quả mong đợi:** Hiện màn hình khóa đỏ "Bị khóa do nợ học phí" + số tiền còn nợ

### Bước 2: Kiểm tra các màn hình khác
- Nhấn **Điểm** → bị khóa
- Nhấn **TKB tuần** → bị khóa
- Nhấn **Hồ sơ** → vào được bình thường
- Nhấn **Học phí** → vào được, thấy hóa đơn quá hạn

**Điểm nhấn:** Business rule được enforce đúng — 6 màn hình bị khóa, 4 màn hình vẫn vào được

---

## CHECKLIST CHUẨN BỊ TRƯỚC DEMO

- [ ] Backend đang chạy trên XAMPP
- [ ] Database có dữ liệu mẫu (sv001, gv001)
- [ ] Có ít nhất 1 học kỳ đang mở đăng ký
- [ ] Có lớp HP trong grade window (để demo nhập điểm GV)
- [ ] Có lịch thi với ngày thi trong tương lai
- [ ] Điện thoại đã cài APK, kết nối cùng WiFi với máy chạy XAMPP
- [ ] Google Calendar đã cài trên điện thoại (để demo xuất lịch)
- [ ] Đã load TKB 1 lần trước (để demo offline cache)

---

## XỬ LÝ SỰ CỐ

| Sự cố | Xử lý |
|-------|-------|
| App không kết nối được | Kiểm tra IP trong `api_config.dart`, đảm bảo cùng WiFi |
| Đăng nhập lỗi | Kiểm tra XAMPP đang chạy, database đúng tên |
| Không xuất được Calendar | Cài Google Calendar APK trên điện thoại |
| Không có lớp để nhập điểm | Tạo grade_window trong DB cho lớp của gv001 |
| Demo offline không có banner | Phải load TKB 1 lần khi có mạng trước |
