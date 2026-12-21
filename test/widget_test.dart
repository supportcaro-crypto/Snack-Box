import 'package:material_ui/material_ui.dart';
import 'package:wassel/features/welcome.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wassel/main.dart';

void main() {
  testWidgets('Startup reports missing connection settings', (tester) async {
    await tester.pumpWidget(const WasselApp());
    await tester.pumpAndSettle();
    expect(
      find.text('تعذر تشغيل Wassel. تأكد من إعدادات Firebase والخادم.'),
      findsOneWidget,
    );
  });

  testWidgets('Welcome advances before completing and can be skipped', (
    tester,
  ) async {
    var completions = 0;
    Widget app(Key key) => MaterialApp(
      home: WelcomePage(
        key: key,
        finish: () async {
          completions++;
        },
      ),
    );
    await tester.pumpWidget(app(const ValueKey('walkthrough')));
    expect(find.text('شو عبالك اليوم؟'), findsOneWidget);
    await tester.tap(find.text('هيا بنا'));
    await tester.pumpAndSettle();
    expect(find.text('من المتجر لبابك'), findsOneWidget);
    expect(completions, 0);
    await tester.tap(find.text('هيا بنا'));
    await tester.pumpAndSettle();
    expect(completions, 1);

    await tester.pumpWidget(app(const ValueKey('skip')));
    await tester.tap(find.text('تخطي'));
    await tester.pumpAndSettle();
    expect(completions, 2);
  });
}
