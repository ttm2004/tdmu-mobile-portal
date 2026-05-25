# Quy trình vận hành chính

Tài liệu này mô tả các quy trình nghiệp vụ đang được áp dụng trong hệ thống sau khi cập nhật logic xếp thời khóa biểu và phòng học.

## 1. Tuyển sinh và lớp hành chính

### Đợt tuyển sinh

1. Đợt tuyển sinh được tách theo chế độ dữ liệu `system` và `test`.
2. Phòng Đào tạo chỉ không được mở lớp hành chính khi:
   - không có đợt tuyển sinh nào phù hợp;
   - đợt được chọn đã ở trạng thái `completed`.
3. Các trạng thái khác như `open`, `supplementary`, `reviewing` vẫn được mở lớp hành chính.

### Mở lớp hành chính

1. Phòng Đào tạo chọn đợt tuyển sinh và ngành.
2. Hệ thống sinh mã lớp theo năm tuyển sinh, mã ngành và số thứ tự, ví dụ `D26CNTT01`.
3. Nếu ngành/khoa đã có lớp trong đợt đó, hệ thống mở tiếp số thứ tự kế tiếp.
4. Lớp hành chính lưu sĩ số dự kiến để làm căn cứ phân lớp và mở lớp học phần.
5. Sau khi tạo, chỉ được sửa tên lớp và sĩ số.
6. Mã lớp, ngành, năm tuyển sinh, niên khóa và chế độ dữ liệu là định danh hệ thống, không được sửa.
7. Chỉ được xóa lớp khi lớp chưa có sinh viên và chưa được dùng trong lớp học phần.

## 2. Tạo và xếp lớp học phần

### Mục đích

Mở lớp học phần đúng học kỳ, đúng chương trình đào tạo, đúng lớp hành chính, có sĩ số phù hợp và có lịch/phòng không trùng.

### Trước khi tạo lớp học phần

1. Phòng Đào tạo cấu hình học kỳ:
   - ngày bắt đầu và kết thúc học kỳ;
   - thời gian Khoa/Viện được gửi đề xuất;
   - thời gian Phòng Đào tạo duyệt đề xuất;
   - thời gian đăng ký học phần.
2. Hệ thống cần có dữ liệu chương trình đào tạo, môn học, tổng số tiết, khóa tuyển sinh/lớp hành chính và danh mục phòng học.
3. Phòng Đào tạo tạo lớp học phần từ CTĐT theo từng lớp hành chính của ngành/khoa.
4. Giảng viên có thể đăng ký nguyện vọng giảng dạy; Bộ môn/Khoa có thể duyệt nguyện vọng để làm căn cứ đề xuất giảng viên.

### Phòng Đào tạo tạo lớp học phần từ CTĐT

1. Chọn học kỳ cần mở.
2. Chọn ngành/khoa áp dụng.
3. Hệ thống lấy các môn trong CTĐT theo năm học và học kỳ tương ứng của khóa.
4. Với mỗi môn, hệ thống tạo một lớp học phần cho từng lớp hành chính của ngành/khoa.
5. Nếu môn/lớp hành chính/học kỳ đã có lớp học phần thì bỏ qua, không tạo trùng.
6. Lớp học phần được tạo trước với sĩ số, trạng thái và chế độ dữ liệu theo học kỳ; lịch/phòng có thể được xếp sau bằng thao tác hàng loạt.

### Phòng Đào tạo xếp lịch/phòng hàng loạt

1. Sau khi tạo lớp từ CTĐT, Phòng Đào tạo dùng nút `Xếp lịch/phòng`.
2. Hệ thống chỉ xử lý các lớp học phần trong học kỳ đang thiếu lịch học hoặc thiếu phòng.
3. Các lớp đã có lịch/phòng hợp lệ được giữ nguyên.
4. Hệ thống tự chọn ca học, khoảng tuần học và phòng học phù hợp.
5. Sau mỗi lớp được xếp, các lớp tiếp theo sẽ kiểm tra trùng với lịch vừa xếp.

### Khoa/Viện đề xuất điều chỉnh/mở lớp

1. Khoa/Viện chọn học kỳ và các môn cần mở theo chương trình đào tạo.
2. Hệ thống chỉ gợi ý/cho chọn môn thuộc đúng CTĐT, đúng học kỳ của khóa tuyển sinh.
3. Khoa/Viện nhập số lớp, sĩ số dự kiến, ghi chú và có thể đề xuất giảng viên.
4. Lịch học/phòng học có thể để trống. Nếu để trống, hệ thống tự tính và phân bổ theo tổng số tiết của môn.
5. Nếu Khoa/Viện chọn lịch/phòng cụ thể, hệ thống vẫn kiểm tra trùng lớp/khoa, trùng phòng và trùng giảng viên.

### Phòng Đào tạo duyệt đề xuất

1. Phòng Đào tạo xem đề xuất ở trang duyệt mở lớp.
2. Hệ thống kiểm tra:
   - học kỳ còn cho phép duyệt;
   - môn đúng CTĐT và đúng khoa phụ trách;
   - sĩ số tối thiểu/tối đa;
   - lớp/khoa tuyển sinh không bị trùng lịch;
   - giảng viên không bị trùng lịch nếu đã có đề xuất;
   - phòng học đủ sức chứa và đúng loại phòng.
3. Hệ thống xếp thời khóa biểu theo quy tắc:
   - 1 buổi học mặc định 5 tiết;
   - số buổi = tổng số tiết / 5;
   - số tuần học được tính theo số buổi và độ dài học kỳ;
   - môn 60 tiết trong học kỳ 12 tuần sẽ học gần/đủ 12 tuần;
   - môn 30 tiết sẽ học 6 tuần;
   - tuần bắt đầu được phân bổ trong toàn học kỳ, không mặc định tất cả từ tuần 1.
4. Hai lớp được dùng cùng phòng/cùng ca nếu khoảng ngày học không chồng nhau.
5. Hai lớp cùng phòng/cùng ca và chồng ngày học sẽ bị chặn.
6. Khi duyệt thành công, lớp học phần chuyển sang trạng thái `open`.

## 3. Phân công giảng viên

1. Giảng viên đăng ký nguyện vọng giảng dạy theo học kỳ.
2. Bộ môn/Khoa duyệt nguyện vọng.
3. Khoa/Viện đề xuất giảng viên cho lớp học phần.
4. Nếu Khoa/Viện không chọn lịch/phòng khi đề xuất giảng viên, hệ thống tự xếp theo logic chung.
5. Phòng Đào tạo duyệt phân công.
6. Sau khi duyệt, giảng viên thấy lớp trong danh sách giảng dạy và thời khóa biểu.

## 4. Đăng ký học phần

### Học kỳ 1 năm nhất

1. Sau tuyển sinh và phân lớp, hệ thống tạo yêu cầu đăng ký tự động HK1.
2. Phòng Đào tạo duyệt yêu cầu đăng ký tự động.
3. Hệ thống lấy các môn `suggested_semester = 1` trong CTĐT.
4. Hệ thống tìm lớp học phần `open` phù hợp với khóa/lớp của sinh viên.
5. Trước khi ghi danh, hệ thống kiểm tra trùng lịch của sinh viên.
6. Nếu không có lớp phù hợp hoặc bị trùng lịch, dòng đăng ký được đưa vào hàng chờ xử lý.
7. Sinh viên HK1 năm nhất không tự đăng ký/hủy như các học kỳ sau.

### Các học kỳ sau

1. Phòng Đào tạo mở thời gian đăng ký học phần.
2. Sinh viên tự chọn lớp học phần đang mở.
3. Hệ thống kiểm tra:
   - còn trong thời gian đăng ký;
   - môn thuộc CTĐT;
   - không trùng môn trong cùng học kỳ;
   - không trùng lịch;
   - còn sĩ số;
   - giới hạn tín chỉ;
   - điều kiện học vụ và công nợ nếu có.
4. Đăng ký thành công thì tăng sĩ số lớp; lớp đầy có thể chuyển sang `full`.

## 5. Sau đăng ký

1. Sinh viên và giảng viên xem thời khóa biểu theo `day_sessions`, `start_date`, `end_date`.
2. Tài chính tính học phí theo danh sách môn đã đăng ký/tự động đăng ký.
3. Phòng Đào tạo lập lịch thi, kiểm tra trùng phòng thi và trùng lịch thi sinh viên.
4. Giảng viên nhập điểm trong thời gian cho phép.
5. Phòng Đào tạo khóa điểm và theo dõi lớp thiếu điểm.
6. Sinh viên xem kết quả học tập, lịch thi và học phí.

## 6. Các điểm nghiệp vụ cần nhớ

- Lớp học phần có thể được tạo trước từ CTĐT, sau đó Phòng Đào tạo xếp lịch/phòng hàng loạt cho các lớp còn thiếu.
- Xếp lịch/phòng cũng diễn ra khi sửa lớp học phần, đề xuất giảng viên hoặc duyệt mở lớp.
- Lịch/phòng Khoa/Viện nhập chỉ là đề xuất. Phòng Đào tạo và hệ thống có thể chốt lại theo ràng buộc thực tế.
- Cùng phòng/cùng ca không mặc nhiên là trùng; chỉ trùng khi khoảng ngày học giao nhau.
- HK1 năm nhất đi theo luồng đăng ký tự động; các học kỳ sau sinh viên tự đăng ký.
