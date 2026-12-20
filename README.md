# Wassel

تطبيق لطلب المنتجات والخدمات والتوصيل مبني بـ Flutter لـ Android وiOS. شاشاته عربية من اليمين
إلى اليسار، وفيه حسابات للزبون والمطعم والمندوب والإدارة.

- `lib/core/` يحتوي الاتصال بـ Firebase والـ API ومكوّنات الواجهة.
- `lib/features/` يحتوي القائمة والسلة والموقع والطلبات والإدارة وحساب المستخدم والدعم.
- `android/` و`ios/` يحتويان إعدادات التطبيق وأيقونة Wassel.
- `legacy/` يحتفظ بالواجهة القديمة كأرشيف للمشروع قبل Flutter مع فصل HTML وCSS وJavaScript.
- [Snack-Box-Server](https://github.com/supportcaro-crypto/Snack-Box-Server)
  يحتوي الـ API وقواعد Firebase وتعليمات Render.

## تشغيل السوق 2.2

- يتصفح الزبون المتاجر والأقسام مثل المطاعم والبقالة والقطع الكهربائية. لتفعيل الشراء يفتح «حسابي ← توثيق الهوية» ويرفع الوجه الأمامي للهوية وصورة لوجهه وهو يحملها. تراجع الإدارة الصور داخل التطبيق.
- يسجّل المتجر أو المندوب من نسخته. يرفع المتقدم صور الهوية وصورة المتجر أو الدراجة. يختار المتجر اسم مستخدم يستطيع الزبائن البحث عنه ويوافق على العمولة. بعد الاعتماد، يحدّد المتجر موقعه وقسمه ويضيف المنتجات أو الخدمات ويفتح استقبال الطلبات. تضيف الإدارة أقسامًا جديدة من «الحسابات ← أقسام الخدمات».
- يحدد المشرف سعر الكيلومتر. يستطيع الزبون الاستلام من المتجر أو تحديد عنوانه على الخريطة. يحسب الخادم المسافة الفعلية عبر الطرق ويبحث عن مندوب متاح ضمن 10 كم من موقع التسليم.
- عند استلام المندوب للطلب تظهر خريطة التتبّع للزبون. يشارك تطبيق المندوب موقعه أثناء طلب Android النشط عبر خدمة موقع بإشعار ظاهر. يستمر التتبّع ما دامت الخدمة قيد التشغيل والجهاز متصلًا. في iOS يتحدّث الموقع عندما يكون التطبيق مفتوحًا.
- يضبط المتجر والمندوب رقم حساب شام كاش وصورة الباركود في «المحفظة». بعد تنفيذ الحوالة، يسجّل المشرف المبلغ والمرجع ليخصم النظام المستحقات من محفظة صاحب الحساب.

## إعداد النسخة المتصلة

1. في مشروع Firebase، سجّل كل نسخة Android في مشروع Firebase نفسه انطلاقًا من الجدول أدناه. سجّل iOS بالمعرّف
   `app.supportcaro.wassel`. استخدم مشروعًا اختباريًا مستقلًا أثناء التحقق.
2. فعّل Email/Password في Authentication وفعّل Cloud Firestore. تكفي خطة Spark للحسابات والبيانات.
   راجع القواعد وطريقة النشر في مستودع السيرفر قبل استبدال قواعد المشروع الفعلي.
3. انشر السيرفر على Render. خذ عنوان HTTPS الأساسي للخدمة من لوحة Render.
4. انسخ `firebase.example.json` إلى `firebase.android.json` أو `firebase.ios.json`.
   عبّئ `WASSEL_API_URL` بعنوان السيرفر و`FIREBASE_API_KEY` و`FIREBASE_APP_ID`
   من تسجيل التطبيق الموافق للمنصة. راجع معرّف المشروع ومعرّف المرسل.
   اترك `FIREBASE_STORAGE_BUCKET` فارغًا مع ImgBB على Spark.
   إعدادات التطبيق العلنية تدخل في تسليم Flutter. بيانات حساب الخدمة الخاصة تدخل
   في إعدادات Render فقط.
5. شغّل المشروع على الجهاز أو ابنِ الحزمة التالية. يحتاج بناء iOS إلى macOS وXcode
   وتوقيع Apple للتثبيت على جهاز.

```sh
flutter run --flavor customer --dart-define-from-file=firebase.android.json
flutter build apk --debug --flavor customer --dart-define-from-file=firebase.android.json
flutter build ios --dart-define-from-file=firebase.ios.json
```

للتوزيع العام على Android اضبط توقيع الإصدار ثم استخدم
`flutter build appbundle --release --flavor customer --dart-define-from-file=firebase.android.json`.
يمكن توزيع نسخ الاختبار على المختبِرين عبر Firebase App Distribution بعد تسجيلها.
يستضيف Render الـ API ويستضيف Firebase الحسابات والبيانات. يستقبل السيرفر ملفات الصور ويحفظها في ImgBB عند إعداد `IMAGE_STORAGE`.

## تسجيل الدخول باستخدام Google على Android

1. في إعدادات تطبيق Android `app.supportcaro.wassel` على Firebase، أضف
   بصمتَي SHA-1 وSHA-256 لشهادة توقيع الـ APK الذي ستثبّته.
2. فعّل **Google** ضمن **Authentication → Sign-in method** واختر بريد دعم
   للمشروع، ثم نزّل نسخة محدّثة من `google-services.json`.
3. انسخ `client_id` الخاص بعميل OAuth من النوع `client_type: 3` إلى
   `FIREBASE_GOOGLE_WEB_CLIENT_ID` في إعدادات بناء Flutter أو متغيّرات
   `apk-builder`. هذا معرّف عميل ويب، وتُمرّره الحزمة إلى Google Sign-In.
4. وقّع الـ APK بالشهادة المسجّلة. لبناء نسخة محلية موقّعة، استخدم
   `android/key.properties` بالقيم `storeFile` و`storePassword` و`keyAlias`
   و`keyPassword`، ثم شغّل `flutter build apk --release --flavor customer --dart-define-from-file=firebase.android.json`.
   احتفظ بملف المفتاح وكلمات المرور خارج GitHub.

يدعم إصدار Android الأجهزة بمعمارية `arm64-v8a` من Android 8.0 (API 26).
ينتج `apk-builder` حزمة Release للتوقيع بالشهادة المسجّلة والنشر باسم `Wassel.apk`.

يتحقق السيرفر من حساب Google عند الدخول ويعرض لوحة الإدارة للحسابات
المخوّلة. باقي حسابات Google تكمل الملف الشخصي للزبون. يفتح زر الجرس سجل
إشعارات الطلبات والدعم وفيه خيار تفعيل تنبيهات Android.

## التحقق

```sh
flutter analyze
flutter test
```

## APK عبر apk-builder

يشغّل [apk-builder](https://github.com/supportcaro-crypto/apk-builder) دفتر المشروع لكل نسخة. يستخدم كل ملف APK معرف حزمة مستقلًا ويجب تزويده بمعرّف تسجيل Android الصحيح من Firebase.

| النسخة | Android application ID | متغير Firebase في apk-builder |
| --- | --- | --- |
| الزبون `customer` | `app.supportcaro.wassel` | `FIREBASE_APP_ID` |
| المتجر `restaurant` | `app.supportcaro.wassel.restaurant` | `FIREBASE_RESTAURANT_APP_ID` |
| المندوب `driver` | `app.supportcaro.wassel.driver` | `FIREBASE_DRIVER_APP_ID` |
| الإدارة `admin` | `app.supportcaro.wassel.admin` | `FIREBASE_ADMIN_APP_ID` |

اضبط بصمات توقيع Android في Firebase لكل نسخة تستخدم Google، بما فيها تطبيق الإدارة. بعد نجاح البناء تظهر ملفات APK ضمن Artifacts في GitHub Actions. وقّع كل حزمة توزيع بالشهادة المناسبة قبل التثبيت أو النشر.

تستخدم الخرائط بيانات OpenStreetMap. يمكن تغيير مزوّد صور الخريطة بإعداد `WASSEL_TILE_URL` و`WASSEL_TILE_ATTRIBUTION` في البناء مع إبقاء الإسناد لمصدر البيانات. عند الإطلاق العام، اختر مزوّد بلاطات ومسارات يناسب حجم الاستخدام وسياسات التحميل.
