import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:wassel/main.dart';

void main() {
  testWidgets('a demo customer can add a product and place a local order', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.pumpWidget(const WasselApp());
    await tester.pumpAndSettle();
    expect(find.text('وضع التجربة'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('وضع التجربة'))),
      TextDirection.rtl,
    );
    await tester.tap(find.byIcon(Icons.add).hitTestable().first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('السلة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد الطلب'));
    await tester.pumpAndSettle();
    expect(find.text('تم إرسال 1 طلب تجريبي'), findsOneWidget);
  });
}
