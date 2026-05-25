import 'package:flutter_test/flutter_test.dart';
import 'package:backend_app/main.dart';

void main() {
  testWidgets('Hiển thị màn hình đăng nhập tiếng Việt', (tester) async {
    await tester.pumpWidget(const backendApp());

    expect(find.text('Hệ thống quản lý đào tạo'), findsOneWidget);
    expect(find.text('Tên đăng nhập'), findsOneWidget);
    expect(find.text('Mật khẩu'), findsOneWidget);
    expect(find.text('Đăng nhập'), findsOneWidget);
  });
}
