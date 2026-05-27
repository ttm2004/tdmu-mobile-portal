class ApiConfig {
  ApiConfig._();

  // Android emulator dùng 10.0.2.2 để trỏ về localhost của máy tính.
  // Khi chạy web/desktop trên chính máy này, đổi thành:
  // http://localhost/school_manager/university_v2/backend/api
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://ptolomail.shop/backend/api',
    // defaultValue: 'http://192.168.1.8:3000/backend/api',
  );
}
