import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wassel/features/photos.dart';

import 'market_test.dart' as demo;

class PhotoGallery extends ImagePickerPlatform {
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    expect(source, ImageSource.gallery);
    return XFile.fromData(
      (await rootBundle.load('assets/brand/menu.webp')).buffer.asUint8List(),
      name: 'menu.webp',
    );
  }
}

void main() {
  late ImagePickerPlatform previous;
  setUp(() {
    previous = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = PhotoGallery();
  });
  tearDown(() => ImagePickerPlatform.instance = previous);
  for (final role in ['customer', 'driver', 'restaurant']) {
    testWidgets('$role can select a personal picture', (tester) async {
      demo.size(tester, 340);
      final api = demo.DemoApi();
      await tester.pumpWidget(demo.app(demo.market(api, role)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حسابي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إضافة صورة شخصية'));
      await tester.pumpAndSettle();
      expect(api.posted['uploads/profile']?['image'], isNotEmpty);
      await tester.pumpWidget(const SizedBox());
    });
  }
  testWidgets('Restaurant previews and submits dish photo only on save', (
    tester,
  ) async {
    demo.size(tester, 340);
    final api = demo.DemoApi();
    await tester.pumpWidget(demo.app(demo.market(api, 'restaurant')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة صورة المنتج أو الخدمة'));
    await tester.pumpAndSettle();
    expect(api.posted, isEmpty);
    expect(tester.widget<Photo>(find.byType(Photo).first).bytes, isNotEmpty);
    await tester.tap(find.text('إزالة الصورة'));
    await tester.pumpAndSettle();
    expect(find.text('إضافة صورة المنتج أو الخدمة'), findsOneWidget);
    await tester.tap(find.text('إضافة صورة المنتج أو الخدمة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'برغر');
    await tester.enterText(find.byType(TextFormField).last, '5000');
    await tester.drag(find.byType(ListView).first, const Offset(0, -350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة منتج أو خدمة'));
    await tester.pumpAndSettle();
    expect(
      base64Decode(api.posted['market/dish']!['photoData']),
      (await rootBundle.load('assets/brand/menu.webp')).buffer.asUint8List(),
    );
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Shop picture is independent of profile picture', (tester) async {
    demo.size(tester);
    final api = demo.DemoApi();
    await tester.pumpWidget(demo.app(demo.market(api, 'restaurant')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بيانات المتجر وصورته وموقعه'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة صورة المتجر'));
    await tester.pumpAndSettle();
    final username = find.widgetWithText(
      TextFormField,
      'اسم مستخدم المتجر بالإنجليزية',
    );
    await tester.ensureVisible(username);
    await tester.enterText(username, 'beit_alsham');
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ بيانات المتجر'));
    await tester.pumpAndSettle();
    expect(api.posted['market/shop']?['photoData'], isNotEmpty);
    expect(api.posted['market/shop']?['username'], 'beit_alsham');
    expect(api.posted.containsKey('uploads/profile'), isFalse);
    await tester.pumpWidget(const SizedBox());
  });
}
