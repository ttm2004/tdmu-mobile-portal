from pptx import Presentation
from pptx.util import Inches, Pt, Emu
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN
from pptx.util import Inches, Pt

# ── Màu sắc chủ đạo ──────────────────────────────────────────
BLUE_DARK   = RGBColor(0x0D, 0x47, 0xA1)   # #0D47A1
BLUE_MID    = RGBColor(0x15, 0x65, 0xC0)   # #1565C0
BLUE_LIGHT  = RGBColor(0xE3, 0xF2, 0xFD)   # #E3F2FD
WHITE       = RGBColor(0xFF, 0xFF, 0xFF)
GRAY        = RGBColor(0x55, 0x55, 0x55)
GREEN       = RGBColor(0x2E, 0x7D, 0x32)
ORANGE      = RGBColor(0xE6, 0x51, 0x00)

prs = Presentation()
prs.slide_width  = Inches(13.33)
prs.slide_height = Inches(7.5)

BLANK = prs.slide_layouts[6]  # blank layout

def add_rect(slide, l, t, w, h, fill_color, alpha=None):
    shape = slide.shapes.add_shape(1, Inches(l), Inches(t), Inches(w), Inches(h))
    shape.line.fill.background()
    shape.fill.solid()
    shape.fill.fore_color.rgb = fill_color
    return shape

def add_text(slide, text, l, t, w, h, size=18, bold=False,
             color=WHITE, align=PP_ALIGN.LEFT, wrap=True):
    txBox = slide.shapes.add_textbox(Inches(l), Inches(t), Inches(w), Inches(h))
    tf = txBox.text_frame
    tf.word_wrap = wrap
    p = tf.paragraphs[0]
    p.alignment = align
    run = p.add_run()
    run.text = text
    run.font.size = Pt(size)
    run.font.bold = bold
    run.font.color.rgb = color
    return txBox

def add_bullet_box(slide, items, l, t, w, h, size=14, color=GRAY, title=None):
    txBox = slide.shapes.add_textbox(Inches(l), Inches(t), Inches(w), Inches(h))
    tf = txBox.text_frame
    tf.word_wrap = True
    first = True
    if title:
        p = tf.paragraphs[0] if first else tf.add_paragraph()
        p.alignment = PP_ALIGN.LEFT
        run = p.add_run()
        run.text = title
        run.font.size = Pt(size + 2)
        run.font.bold = True
        run.font.color.rgb = BLUE_MID
        first = False
    for item in items:
        p = tf.paragraphs[0] if first else tf.add_paragraph()
        p.alignment = PP_ALIGN.LEFT
        p.space_before = Pt(4)
        run = p.add_run()
        run.text = f"  {item}"
        run.font.size = Pt(size)
        run.font.color.rgb = color
        first = False
    return txBox

# ════════════════════════════════════════════════════════════
# SLIDE 1 — TRANG BÌA
# ════════════════════════════════════════════════════════════
s1 = prs.slides.add_slide(BLANK)
add_rect(s1, 0, 0, 13.33, 7.5, BLUE_DARK)
add_rect(s1, 0, 4.8, 13.33, 2.7, BLUE_MID)
add_rect(s1, 0.5, 0.3, 0.08, 6.9, ORANGE)

add_text(s1, "TDMU ACADEMIC", 0.8, 0.8, 12, 1.2, size=44, bold=True, color=WHITE, align=PP_ALIGN.LEFT)
add_text(s1, "Ứng dụng quản lý học vụ di động", 0.8, 2.0, 12, 0.8, size=22, color=RGBColor(0xBB,0xDE,0xFB), align=PP_ALIGN.LEFT)
add_text(s1, "Đại học Thủ Dầu Một — TDMU", 0.8, 2.8, 12, 0.6, size=16, color=RGBColor(0x90,0xCA,0xF9), align=PP_ALIGN.LEFT)
add_text(s1, "Flutter  •  PHP REST API  •  MySQL", 0.8, 5.1, 12, 0.6, size=15, color=WHITE, align=PP_ALIGN.LEFT)
add_text(s1, "Năm học 2025 – 2026", 0.8, 5.8, 12, 0.5, size=13, color=RGBColor(0xBB,0xDE,0xFB), align=PP_ALIGN.LEFT)

# ════════════════════════════════════════════════════════════
# SLIDE 2 — VẤN ĐỀ ĐẶT RA
# ════════════════════════════════════════════════════════════
s2 = prs.slides.add_slide(BLANK)
add_rect(s2, 0, 0, 13.33, 1.1, BLUE_DARK)
add_text(s2, "Vấn đề đặt ra", 0.4, 0.15, 12, 0.8, size=28, bold=True, color=WHITE)

add_rect(s2, 0.4, 1.3, 5.8, 5.5, BLUE_LIGHT)
add_bullet_box(s2, [
    "Sinh viên phải đến trực tiếp Phòng ĐT",
    "Lịch học, lịch thi phân tán, khó theo dõi",
    "Đăng ký HP qua web, không có app mobile",
    "Không xem được thông tin khi mất mạng",
    "Giảng viên nhập điểm qua web, bất tiện",
], 0.6, 1.5, 5.4, 5.0, size=15, color=GRAY, title="Thực trạng hiện tại")

add_rect(s2, 7.0, 1.3, 5.8, 5.5, RGBColor(0xE8,0xF5,0xE9))
add_bullet_box(s2, [
    "App mobile cho sinh viên & giảng viên",
    "Xem TKB, lịch thi mọi lúc mọi nơi",
    "Đăng ký HP ngay trên điện thoại",
    "Nhập điểm nhanh chóng cho GV",
    "Hoạt động offline khi mất mạng",
], 7.2, 1.5, 5.4, 5.0, size=15, color=GRAY, title="Giải pháp đề xuất")

# ════════════════════════════════════════════════════════════
# SLIDE 3 — CÔNG NGHỆ SỬ DỤNG
# ════════════════════════════════════════════════════════════
s3 = prs.slides.add_slide(BLANK)
add_rect(s3, 0, 0, 13.33, 1.1, BLUE_DARK)
add_text(s3, "Công nghệ sử dụng", 0.4, 0.15, 12, 0.8, size=28, bold=True, color=WHITE)

techs = [
    ("Flutter (Dart)", "Ứng dụng Android\nMaterial Design 3", BLUE_MID),
    ("PHP 8.1", "REST API Backend\nApache / XAMPP", GREEN),
    ("MySQL 8.0", "Cơ sở dữ liệu\nedu_management", ORANGE),
    ("JWT HS256", "Xác thực mobile\nSharedPreferences", RGBColor(0x6A,0x1B,0x9A)),
]
for i, (title, desc, color) in enumerate(techs):
    x = 0.4 + i * 3.15
    add_rect(s3, x, 1.4, 2.9, 2.5, color)
    add_text(s3, title, x+0.15, 1.6, 2.6, 0.7, size=18, bold=True, color=WHITE)
    add_text(s3, desc,  x+0.15, 2.3, 2.6, 1.4, size=13, color=WHITE)

add_rect(s3, 0.4, 4.2, 12.5, 2.6, BLUE_LIGHT)
add_text(s3, "Kiến trúc hệ thống", 0.7, 4.3, 12, 0.5, size=16, bold=True, color=BLUE_DARK)
add_text(s3,
    "[Android App]  ←→  [PHP REST API]  ←→  [MySQL]\n"
    "   Flutter              Apache/XAMPP         edu_management\n"
    "   JWT Token            Dual Auth\n"
    "   Cache Local          Session (Web)",
    0.7, 4.85, 12, 1.8, size=13, color=GRAY)

# ════════════════════════════════════════════════════════════
# SLIDE 4 — CHỨC NĂNG SINH VIÊN
# ════════════════════════════════════════════════════════════
s4 = prs.slides.add_slide(BLANK)
add_rect(s4, 0, 0, 13.33, 1.1, BLUE_DARK)
add_text(s4, "Chức năng — Cổng Sinh viên", 0.4, 0.15, 12, 0.8, size=28, bold=True, color=WHITE)

sv_funcs = [
    ("Đăng nhập / Auto login", "JWT, tự động đăng nhập lại"),
    ("Dashboard tổng quan", "GPA, số môn, học kỳ, thông báo"),
    ("Đăng ký học phần", "Gợi ý thông minh, phát hiện trùng lịch"),
    ("Thời khóa biểu tuần", "Offline cache, xuất ra Calendar"),
    ("Lịch thi cuối kỳ", "Đếm ngược ngày thi, xuất Calendar"),
    ("Kết quả học tập", "GPA tích lũy, xếp loại, trạng thái thi"),
    ("Chương trình đào tạo", "Tiến độ tín chỉ, trạng thái từng môn"),
    ("Học phí", "Hóa đơn, lịch sử thanh toán, cảnh báo nợ"),
    ("Đánh giá giảng viên", "Rating 5 sao, ẩn danh"),
    ("Thông báo", "Thông báo từ nhà trường"),
]
for i, (name, desc) in enumerate(sv_funcs):
    col = i % 2
    row = i // 2
    x = 0.4 + col * 6.4
    y = 1.3 + row * 1.1
    add_rect(s4, x, y, 6.0, 0.95, BLUE_LIGHT)
    add_text(s4, f"  {name}", x+0.1, y+0.05, 5.8, 0.45, size=14, bold=True, color=BLUE_DARK)
    add_text(s4, f"  {desc}", x+0.1, y+0.48, 5.8, 0.4, size=12, color=GRAY)

# ════════════════════════════════════════════════════════════
# SLIDE 5 — CHỨC NĂNG GIẢNG VIÊN
# ════════════════════════════════════════════════════════════
s5 = prs.slides.add_slide(BLANK)
add_rect(s5, 0, 0, 13.33, 1.1, GREEN)
add_text(s5, "Chức năng — Cổng Giảng viên", 0.4, 0.15, 12, 0.8, size=28, bold=True, color=WHITE)

gv_funcs = [
    ("Dashboard", "Lịch học tuần này, tổng quan lớp"),
    ("Lớp giảng dạy", "Danh sách lớp HP được phân công"),
    ("Thời khóa biểu", "TKB theo tuần, số SV mỗi lớp"),
    ("Danh sách sinh viên", "Xem + xuất danh sách lớp HP"),
    ("Nhập điểm", "Từng SV hoặc hàng loạt (batch)"),
    ("Lịch thi", "Coi thi + lịch thi lớp phụ trách (2 tab)"),
    ("Kết quả đánh giá", "Xem đánh giá ẩn danh từ sinh viên"),
]
for i, (name, desc) in enumerate(gv_funcs):
    col = i % 2
    row = i // 2
    x = 0.4 + col * 6.4
    y = 1.3 + row * 1.35
    add_rect(s5, x, y, 6.0, 1.2, RGBColor(0xE8,0xF5,0xE9))
    add_text(s5, f"  {name}", x+0.1, y+0.05, 5.8, 0.5, size=15, bold=True, color=GREEN)
    add_text(s5, f"  {desc}", x+0.1, y+0.55, 5.8, 0.55, size=13, color=GRAY)

# ════════════════════════════════════════════════════════════
# SLIDE 6 — TÍNH NĂNG ĐẶC BIỆT
# ════════════════════════════════════════════════════════════
s6 = prs.slides.add_slide(BLANK)
add_rect(s6, 0, 0, 13.33, 1.1, BLUE_DARK)
add_text(s6, "Tính năng đặc biệt", 0.4, 0.15, 12, 0.8, size=28, bold=True, color=WHITE)

specials = [
    (BLUE_MID,  "Gợi ý đăng ký thông minh",
     "Tự tính điểm ưu tiên cho từng lớp HP\n"
     "• Trong CTĐT (+30đ)  • Không trùng lịch (+15đ)\n"
     "• Còn chỗ (+5đ)  • Tiên quyết đã học (+10đ)"),
    (ORANGE,    "Offline Cache",
     "TKB tuần & lịch thi xem được khi mất mạng\n"
     "• TTL: TKB 6h, Lịch thi 4h\n"
     "• Banner cam: 'Đang xem dữ liệu offline'"),
    (GREEN,     "Xuất lịch ra Calendar",
     "Xuất lịch thi + lịch học vào app Lịch điện thoại\n"
     "• Tương thích Google Calendar, Samsung...\n"
     "• Tự tính giờ theo ca Sáng/Chiều/Tối"),
    (RGBColor(0xAD,0x14,0x57), "Khóa học phí (TuitionLockGuard)",
     "Tự động khóa 6 màn hình khi SV nợ học phí\n"
     "• Hiển thị số tiền còn nợ\n"
     "• Hồ sơ, Học phí, CTĐT vẫn vào được"),
]
for i, (color, title, desc) in enumerate(specials):
    col = i % 2
    row = i // 2
    x = 0.4 + col * 6.4
    y = 1.3 + row * 2.8
    add_rect(s6, x, y, 6.0, 2.6, color)
    add_text(s6, title, x+0.2, y+0.15, 5.6, 0.6, size=16, bold=True, color=WHITE)
    add_text(s6, desc,  x+0.2, y+0.8,  5.6, 1.7, size=12, color=WHITE)

# ════════════════════════════════════════════════════════════
# SLIDE 7 — KIẾN TRÚC HỆ THỐNG
# ════════════════════════════════════════════════════════════
s7 = prs.slides.add_slide(BLANK)
add_rect(s7, 0, 0, 13.33, 1.1, BLUE_DARK)
add_text(s7, "Kiến trúc hệ thống", 0.4, 0.15, 12, 0.8, size=28, bold=True, color=WHITE)

layers = [
    (BLUE_MID,  "PRESENTATION LAYER",
     "Flutter Mobile App (Android)  |  PHP Web Portal (Browser)"),
    (GREEN,     "APPLICATION LAYER",
     "REST API Router  →  JWT Middleware  →  Business Logic Handlers"),
    (ORANGE,    "DATA LAYER",
     "MySQL 8.0  —  edu_management  —  18+ bảng"),
]
for i, (color, title, desc) in enumerate(layers):
    y = 1.3 + i * 1.7
    add_rect(s7, 0.4, y, 12.5, 1.5, color)
    add_text(s7, title, 0.6, y+0.1, 12, 0.55, size=16, bold=True, color=WHITE)
    add_text(s7, desc,  0.6, y+0.7, 12, 0.65, size=13, color=WHITE)
    if i < 2:
        add_text(s7, "↓", 6.3, y+1.5, 1, 0.3, size=18, bold=True, color=BLUE_DARK, align=PP_ALIGN.CENTER)

add_rect(s7, 0.4, 6.5, 12.5, 0.7, BLUE_LIGHT)
add_text(s7,
    "Dual Auth: JWT Bearer Token (mobile)  |  Session + CSRF (web)  —  Cùng 1 backend, không viết lại handler",
    0.6, 6.55, 12, 0.55, size=13, bold=True, color=BLUE_DARK)

# ════════════════════════════════════════════════════════════
# SLIDE 8 — CƠ SỞ DỮ LIỆU
# ════════════════════════════════════════════════════════════
s8 = prs.slides.add_slide(BLANK)
add_rect(s8, 0, 0, 13.33, 1.1, BLUE_DARK)
add_text(s8, "Cơ sở dữ liệu", 0.4, 0.15, 12, 0.8, size=28, bold=True, color=WHITE)

db_groups = [
    ("Người dùng & Phân quyền", ["users", "students", "teachers", "roles", "user_roles"], BLUE_MID),
    ("Cơ cấu tổ chức", ["faculties", "majors", "classes"], GREEN),
    ("Học vụ", ["semesters", "subjects", "course_sections", "student_subjects", "grades"], ORANGE),
    ("Lịch thi & Học phí", ["final_exam_schedules", "tuition_periods", "tuition_invoices", "tuition_payments"], RGBColor(0xAD,0x14,0x57)),
    ("Đánh giá & Thông báo", ["evaluation_periods", "evaluation_questions", "student_evaluations", "notifications"], RGBColor(0x6A,0x1B,0x9A)),
]
for i, (group, tables, color) in enumerate(db_groups):
    col = i % 3
    row = i // 3
    x = 0.3 + col * 4.35
    y = 1.3 + row * 2.8
    add_rect(s8, x, y, 4.1, 2.5, color)
    add_text(s8, group, x+0.1, y+0.1, 3.9, 0.55, size=13, bold=True, color=WHITE)
    add_text(s8, "\n".join([f"  • {t}" for t in tables]),
             x+0.1, y+0.7, 3.9, 1.7, size=11, color=WHITE)

# ════════════════════════════════════════════════════════════
# SLIDE 9 — KẾT QUẢ ĐẠT ĐƯỢC
# ════════════════════════════════════════════════════════════
s9 = prs.slides.add_slide(BLANK)
add_rect(s9, 0, 0, 13.33, 1.1, BLUE_DARK)
add_text(s9, "Kết quả đạt được", 0.4, 0.15, 12, 0.8, size=28, bold=True, color=WHITE)

stats = [
    ("23", "Màn hình", BLUE_MID),
    ("5",  "Module",   GREEN),
    ("2",  "Actor",    ORANGE),
    ("30+","API Endpoints", RGBColor(0x6A,0x1B,0x9A)),
    ("18", "Bảng DB",  RGBColor(0xAD,0x14,0x57)),
    ("2",  "Offline Cache", RGBColor(0x00,0x69,0x5C)),
]
for i, (val, label, color) in enumerate(stats):
    x = 0.4 + i * 2.1
    add_rect(s9, x, 1.3, 1.9, 2.0, color)
    add_text(s9, val,   x+0.1, 1.4, 1.7, 1.0, size=36, bold=True, color=WHITE, align=PP_ALIGN.CENTER)
    add_text(s9, label, x+0.1, 2.4, 1.7, 0.7, size=12, color=WHITE, align=PP_ALIGN.CENTER)

add_rect(s9, 0.4, 3.6, 12.5, 3.5, BLUE_LIGHT)
add_text(s9, "Điểm khác biệt so với đề tài thông thường", 0.6, 3.7, 12, 0.55, size=16, bold=True, color=BLUE_DARK)
diffs = [
    "Không chỉ CRUD — có business logic thực sự (đăng ký HP, khóa học phí, gợi ý thông minh)",
    "Offline-first — TKB và lịch thi xem được khi mất mạng",
    "Dual Auth — cùng 1 backend phục vụ cả web portal và mobile app",
    "Xuất lịch ra Calendar — tính năng thực tế, demo trực quan trước hội đồng",
    "TuitionLockGuard — business rule được enforce đúng ở tầng navigation",
]
for i, d in enumerate(diffs):
    add_text(s9, f"✓  {d}", 0.6, 4.3 + i*0.55, 12, 0.5, size=13, color=GRAY)

# ════════════════════════════════════════════════════════════
# SLIDE 10 — HẠN CHẾ & HƯỚNG PHÁT TRIỂN
# ════════════════════════════════════════════════════════════
s10 = prs.slides.add_slide(BLANK)
add_rect(s10, 0, 0, 13.33, 1.1, BLUE_DARK)
add_text(s10, "Hạn chế & Hướng phát triển", 0.4, 0.15, 12, 0.8, size=28, bold=True, color=WHITE)

add_rect(s10, 0.4, 1.3, 5.8, 5.8, RGBColor(0xFF,0xEB,0xEE))
add_text(s10, "Hạn chế hiện tại", 0.6, 1.4, 5.4, 0.55, size=16, bold=True, color=RGBColor(0xC6,0x28,0x28))
limits = [
    "Chỉ Android, chưa có iOS",
    "Chưa có push notification",
    "Chưa có thanh toán online",
    "Chưa có unit test",
    "Không có state management",
    "Offline cache chỉ TKB & lịch thi",
]
for i, l in enumerate(limits):
    add_text(s10, f"✗  {l}", 0.6, 2.05 + i*0.75, 5.4, 0.65, size=13, color=GRAY)

add_rect(s10, 7.0, 1.3, 5.8, 5.8, RGBColor(0xE8,0xF5,0xE9))
add_text(s10, "Hướng phát triển", 7.2, 1.4, 5.4, 0.55, size=16, bold=True, color=GREEN)
futures = [
    "Build iOS (khi có Mac)",
    "Firebase Cloud Messaging",
    "Thanh toán VNPay / MoMo",
    "Biometric authentication",
    "Module tài liệu học tập",
    "Chatbot hỗ trợ sinh viên",
]
for i, f in enumerate(futures):
    add_text(s10, f"→  {f}", 7.2, 2.05 + i*0.75, 5.4, 0.65, size=13, color=GRAY)

# ════════════════════════════════════════════════════════════
# SLIDE 11 — KẾT LUẬN
# ════════════════════════════════════════════════════════════
s11 = prs.slides.add_slide(BLANK)
add_rect(s11, 0, 0, 13.33, 7.5, BLUE_DARK)
add_rect(s11, 0, 5.5, 13.33, 2.0, BLUE_MID)
add_rect(s11, 0.5, 0.3, 0.08, 6.9, ORANGE)

add_text(s11, "Kết luận", 0.8, 0.5, 12, 0.9, size=36, bold=True, color=WHITE)
add_text(s11,
    "Dự án đã xây dựng thành công ứng dụng di động Android\n"
    "phục vụ sinh viên và giảng viên Trường Đại học Thủ Dầu Một\n"
    "với đầy đủ các nghiệp vụ học vụ cốt lõi.",
    0.8, 1.5, 11.5, 1.5, size=18, color=RGBColor(0xBB,0xDE,0xFB))

highlights = [
    "23 màn hình  •  5 module  •  30+ API endpoints",
    "Offline cache  •  Xuất Calendar  •  Gợi ý thông minh",
    "Dual Auth JWT + Session  •  TuitionLockGuard",
]
for i, h in enumerate(highlights):
    add_text(s11, f"★  {h}", 0.8, 3.2 + i*0.7, 11.5, 0.6, size=15, color=WHITE)

add_text(s11, "Cảm ơn thầy/cô và các bạn đã lắng nghe!", 0.8, 5.7, 11.5, 0.7,
         size=20, bold=True, color=WHITE, align=PP_ALIGN.CENTER)
add_text(s11, "TDMU Academic  —  2025", 0.8, 6.4, 11.5, 0.6,
         size=14, color=RGBColor(0x90,0xCA,0xF9), align=PP_ALIGN.CENTER)

# ════════════════════════════════════════════════════════════
# LƯU FILE
# ════════════════════════════════════════════════════════════
output = r"c:\xampp\htdocs\university_v2\docs\TDMU_Academic_Presentation.pptx"
prs.save(output)
print(f"✅ Đã tạo: {output}")
