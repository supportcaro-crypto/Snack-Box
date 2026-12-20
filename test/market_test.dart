import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wassel/core/appearance.dart';
import 'package:wassel/core/app_role.dart';
import 'package:wassel/core/wassel_data.dart';
import 'package:wassel/features/market.dart';
import 'package:wassel/features/market_forms.dart';
import 'package:wassel/features/sign_in.dart';

class DemoApi extends Fake implements WasselData {
  @override
  bool get supportsAndroidPush => false;
  final posted = <String, Json?>{};
  @override
  Future<Json> call(String method, String path, [Json? body]) async {
    if (method == 'POST') posted[path] = body;
    if (path != 'market') return {};
    return {
      'balance': 75000,
      'commissionBalance': 14500,
      'fee': 2000,
      'restaurantFee': 1000,
      'commissionBps': 350,
      'categories': [
        {'id': 'food', 'name': 'مطاعم وأطعمة'},
        {'id': 'groceries', 'name': 'بقالة وسوبرماركت'},
        {'id': 'electrical', 'name': 'قطع ومستلزمات كهربائية'},
      ],
      'shops': [
        {
          'id': 'one',
          'name': 'بيت الشام',
          'description': 'مشاوي ووجبات عائلية',
          'open': true,
          'lat': 33.5,
          'lng': 36.2,
          'menu': [
            {'name': 'شيش طاووق', 'id': 'a', 'price': 15000},
            {'name': 'فتّوش', 'id': 'b', 'price': 5000},
          ],
        },
        {
          'id': 'two',
          'name': 'بقالة الحارة',
          'description': 'مواد غذائية',
          'category': 'groceries',
          'open': true,
          'menu': [],
        },
        {
          'id': 'three',
          'name': 'سناك بوكس',
          'description': 'برغر وبطاطا',
          'open': false,
          'menu': [],
        },
      ],
      'pending': [
        {
          'id': 'test',
          'amount': 5000,
          'expiresAt': '2026-12-20T10:00:00Z',
          'identifier': 'test-account',
        },
      ],
    };
  }
}

Widget app(Widget home, {bool dark = false}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: snackTheme(dark ? Brightness.dark : Brightness.light),
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: home,
);
Widget market(
  DemoApi api,
  String role, {
  String? request,
  bool verified = true,
}) => Market(
  api,
  Entry('test', {
    'role': role,
    'name': 'سارة أحمد',
    'phone': '0999999999',
    'request': request,
    'identityStatus': verified ? 'approved' : 'pending',
  }),
  key: ValueKey(role),
);

void size(WidgetTester tester, [double width = 390]) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

void main() {
  for (final role in ['admin', 'driver', 'restaurant', 'customer']) {
    testWidgets(
      '$role enters directly and sees only applicable wallet actions',
      (tester) async {
        size(tester, 340);
        final api = DemoApi();
        await tester.pumpWidget(
          app(market(api, role), dark: role != 'customer'),
        );
        await tester.pumpAndSettle();
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.text('نوع الحساب'), findsNothing);
        await tester.tap(find.text('المحفظة'));
        await tester.pumpAndSettle();
        expect(
          find.text('شحن عبر شام كاش'),
          role == 'customer' ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('إنشاء فاتورة'),
          role == 'customer' ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('بيانات استلام المستحقات'),
          ['restaurant', 'driver'].contains(role)
              ? findsOneWidget
              : findsNothing,
        );
        if (role == 'customer') {
          await tester.enterText(find.byType(TextFormField).first, '١٥٠٠٠');
          await tester.tap(find.text('إنشاء فاتورة'));
          await tester.pumpAndSettle();
          expect(api.posted['market/invoice'], {'amount': 15000});
        }
        await tester.tap(find.text('حسابي'));
        await tester.pumpAndSettle();
        expect(find.text('الوضع الداكن'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets('Registration uses the selected build role', (tester) async {
    size(tester, 320);
    await tester.pumpWidget(app(SignInPage(DemoApi())));
    await tester.pumpAndSettle();
    expect(find.text('نوع الحساب'), findsNothing);
    await tester.tap(find.text('إنشاء حساب جديد'));
    await tester.pumpAndSettle();
    expect(find.text('الاسم الكامل'), findsOneWidget);
    expect(find.text('متجر'), appRole == null ? findsOneWidget : findsNothing);
    expect(
      find.text('مندوب توصيل'),
      appRole == null ? findsOneWidget : findsNothing,
    );
  });

  testWidgets('Pickup requires confirmation and has no delivery fee', (
    tester,
  ) async {
    size(tester);
    final api = DemoApi();
    await tester.pumpWidget(app(market(api, 'customer')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بيت الشام'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('إضافة فتّوش'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('استلام من المتجر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('استلام من المتجر'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    await tester.ensureVisible(find.text('الدفع من المحفظة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الدفع من المحفظة'));
    await tester.pumpAndSettle();
    expect(api.posted, isEmpty);
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();
    expect(api.posted['market/buy']?['type'], 'pickup');
    expect(api.posted['market/buy']?['fee'], 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Unverified customers can browse and see locked dishes', (
    tester,
  ) async {
    size(tester);
    final api = DemoApi();
    await tester.pumpWidget(app(market(api, 'customer', verified: false)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بيت الشام'));
    await tester.pumpAndSettle();
    expect(find.text('شيش طاووق'), findsOneWidget);
    expect(find.byTooltip('إضافة شيش طاووق'), findsNothing);
    expect(find.text('حسابي • توثيق الهوية'), findsOneWidget);
    await tester.tap(find.text('حسابي • توثيق الهوية'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('توثيق الهوية'));
    expect(find.text('توثيق الهوية'), findsOneWidget);
  });

  testWidgets('Customers can browse groceries independently of restaurants', (
    tester,
  ) async {
    size(tester);
    await tester.pumpWidget(app(market(DemoApi(), 'customer')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بقالة وسوبرماركت'));
    await tester.pumpAndSettle();
    expect(find.text('بقالة الحارة'), findsOneWidget);
    expect(find.text('بيت الشام'), findsNothing);
    await tester.tap(find.text('كل الخدمات'));
    await tester.pumpAndSettle();
    expect(find.text('بيت الشام'), findsOneWidget);
  });

  test('Percent field supports Arabic and refuses invalid values', () {
    const f = Field('bps', 'نسبة', 'trend', kind: InputKind.percent);
    expect(f.parse('٣٫٢٥'), 325);
    expect(f.validate('100.01'), isNotNull);
    expect(f.validate('3.004'), isNotNull);
    expect(f.validate('0'), isNull);
  });
}
