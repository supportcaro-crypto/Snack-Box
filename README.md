# Wassel (وصّل)

تطبيق طلب وجبات وتوصيل مبني بـ Flutter لـ Android وiOS. شاشاته عربية من اليمين
إلى اليسار، وفيه حسابات للزبون والإدارة والسائق.

- `lib/core/` يحتوي الاتصال بـ Firebase والـ API ومكوّنات الواجهة.
- `lib/features/` يحتوي القائمة والسلة والموقع والطلبات والإدارة وحساب المستخدم والدعم.
- `android/` و`ios/` يحتويان إعدادات التطبيق وأيقونة وصّل.
- `legacy/` يحتفظ بالواجهة القديمة كمرجع تجريبي مع فصل HTML وCSS وJavaScript.
- [Snack-Box-Server](https://github.com/supportcaro-crypto/Snack-Box-Server)
  يحتوي الـ API وقواعد Firebase وتعليمات Render.

## تجربة Android على جهاز

يبدأ البناء بدون إعدادات في وضع التجربة المحلية. التصفح والسلة وإرسال الطلب
التجريبي يعملون ببيانات محلية. لتشغيل هذا الوضع على جهاز Android موصول

```sh
flutter pub get
flutter run
```

## إعداد النسخة المتصلة

1. في مشروع Firebase الحالي `snack-box-2027`، سجّل تطبيق Android وتطبيق iOS
   بالمعرّف `app.supportcaro.wassel`. استخدم مشروعًا اختباريًا مستقلًا أثناء التحقق.
2. فعّل Email/Password في Authentication وفعّل Cloud Firestore وCloud Storage.
   راجع القواعد وطريقة النشر في مستودع السيرفر قبل استبدال قواعد المشروع الفعلي.
3. انشر السيرفر على Render. خذ عنوان HTTPS الأساسي للخدمة من لوحة Render.
4. انسخ `firebase.example.json` إلى `firebase.android.json` أو `firebase.ios.json`.
   عبّئ `WASSEL_API_URL` بعنوان السيرفر و`FIREBASE_API_KEY` و`FIREBASE_APP_ID`
   من تسجيل التطبيق الموافق للمنصة. راجع معرّف المشروع ومعرّف المرسل واسم الـ bucket.
   إعدادات التطبيق العلنية تدخل في تسليم Flutter. بيانات حساب الخدمة الخاصة تدخل
   في إعدادات Render فقط.
5. شغّل المشروع على الجهاز أو ابنِ الحزمة التالية. يحتاج بناء iOS إلى macOS وXcode
   وتوقيع Apple للتثبيت على جهاز.

```sh
flutter run --dart-define-from-file=firebase.android.json
flutter build apk --debug --dart-define-from-file=firebase.android.json
flutter build ios --dart-define-from-file=firebase.ios.json
```

للتوزيع العام على Android اضبط توقيع الإصدار ثم استخدم
`flutter build appbundle --release --dart-define-from-file=firebase.android.json`.
يمكن توزيع نسخ الاختبار على المختبِرين عبر Firebase App Distribution بعد تسجيلها.
يستضيف Render الـ API، ويستضيف Firebase الحسابات والبيانات وملفات الصور.

## التحقق

```sh
flutter analyze
flutter test
```

## APK من GitHub Actions

يبني مسار **Build Wassel Android APK** التطبيق عند تحديث ملفات Android أو Flutter
على فرع التطبيق أو الفرع الرئيسي. بعد نجاح التشغيل، يظهر **Wassel-Android-APK**
في قسم Artifacts. بعد دمج المسار على `main` يمكن تشغيله يدويًا من تبويب Actions.

عند ترك متغيرات GitHub Actions فارغة، ينتج المسار نسخة محلية تجريبية. ابْنِ النسخة
المتصلة بإضافة المفاتيح الستة من `firebase.example.json` كمتغيرات مستودع Android
في **Settings → Secrets and variables → Actions → Variables**. صلاحيات حساب
خدمة Firebase تبقى في Render.
