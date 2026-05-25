# TDMU Academic — University Management System

Hệ thống quản lý học vụ Đại học Thủ Dầu Một, gồm:
- **backend/** — PHP backend + REST API
- **flutter/** — Flutter mobile app (Android/iOS)

---

## Yêu cầu

| Công cụ | Phiên bản |
|---------|-----------|
| PHP | >= 8.1 |
| MySQL | >= 8.0 |
| Flutter | >= 3.x |
| XAMPP / Apache | bất kỳ |

---

## Cài đặt Backend

### 1. Clone repo
```bash
git clone https://github.com/ttm2004/tdmu-mobile-portal.git
cd tdmu-mobile-portal
```

### 2. Cấu hình môi trường
```bash
cd backend
cp .env.example .env
```

Mở file `backend/.env` và điền thông tin:
```env
DB_HOST=localhost
DB_NAME=edu_management   # tên database của bạn
DB_USER=root
DB_PASS=                 # mật khẩu MySQL
APP_KEY=random_32_chars  # tạo bằng: openssl rand -hex 16
JWT_SECRET=random_64_chars  # tạo bằng: openssl rand -hex 32
```

### 3. Import database
```bash
# Import schema + dữ liệu mẫu
mysql -u root -p edu_management < backend/database/dumps/latest.sql
```

### 4. Cấu hình Apache (XAMPP)
Đặt thư mục dự án vào `C:/xampp/htdocs/university_v2/`  
Truy cập: `http://localhost/university_v2/backend/`

---

## Cài đặt Flutter App

### 1. Cấu hình API URL
```bash
cd flutter
cp dart_defines/local.env.example dart_defines/local.env
```

Mở `flutter/dart_defines/local.env` và điền URL:
```env
# Android emulator
API_BASE_URL=http://10.0.2.2/university_v2/backend/api

# Thiết bị thật (cùng WiFi với máy chạy XAMPP)
API_BASE_URL=http://192.168.x.x/university_v2/backend/api

# Server production
API_BASE_URL=https://yourdomain.com/backend/api
```

### 2. Cài dependencies
```bash
cd flutter
flutter pub get
```

### 3. Chạy app (debug)
```bash
flutter run --dart-define-from-file=dart_defines/local.env
```

### 4. Build APK (release)
```bash
flutter build apk --dart-define-from-file=dart_defines/local.env
```
File APK xuất ra: `flutter/build/app/outputs/flutter-apk/app-release.apk`

---

## Cấu trúc thư mục

```
university_v2/
├── backend/
│   ├── api/handlers/     # REST API endpoints
│   ├── config/           # Database, app config
│   ├── includes/         # Auth, JWT, helpers
│   ├── .env              # ⚠️ KHÔNG commit — tạo từ .env.example
│   └── .env.example      # Mẫu cấu hình
└── flutter/
    ├── lib/
    │   ├── config/       # API config
    │   ├── modules/      # Student, Teacher modules
    │   ├── services/     # API client
    │   └── shared/       # Shared widgets
    ├── dart_defines/
    │   ├── local.env     # ⚠️ KHÔNG commit — tạo từ .example
    │   └── local.env.example  # Mẫu cấu hình URL
    └── android/
```

---

## Tài khoản demo

| Role | Username | Password |
|------|----------|----------|
| Admin | admin | admin123 |
| Sinh viên | sv001 | 123456 |
| Giảng viên | gv001 | 123456 |

> ⚠️ Đổi mật khẩu sau khi deploy lên production.

---

## Lưu ý bảo mật

- File `backend/.env` và `flutter/dart_defines/local.env` **không được commit** lên git
- Đổi `APP_KEY` và `JWT_SECRET` thành chuỗi ngẫu nhiên trước khi deploy
- Tắt `APP_DEBUG=false` trên production
