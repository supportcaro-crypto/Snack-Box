import 'package:flutter_test/flutter_test.dart';
import 'package:wassel/main.dart';

void main() {
  testWidgets('Startup reports missing connection settings', (tester) async {
    await tester.pumpWidget(const WasselApp());
    await tester.pumpAndSettle();
    expect(
      find.text('تعذر تشغيل وصّل. تأكد من إعدادات Firebase والخادم.'),
      findsOneWidget,
    );
  });
}
