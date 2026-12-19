# Wassel

تطبيق طلب وجبات وتوصيل مبني بـ Flutter لـ Android وiOS. شاشاته عربية من اليمين
إلى اليسار، وفيه حسابات للزبون والمطعم والمندوب والإدارة.

- `lib/core/` يحتوي الاتصال بـ Firebase والـ API ومكوّنات الواجهة.
- `lib/features/` يحتوي القائمة والسلة والموقع والطلبات والإدارة وحساب المستخدم والدعم.
- `android/` و`ios/` يحتويان إعدادات التطبيق وأيقونة Wassel.
- `legacy/` يحتفظ بالواجهة القديمة كأرشيف للمشروع قبل Flutter مع فصل HTML وCSS وJavaScript.
- [Snack-Box-Server](https://github.com/supportcaro-crypto/Snack-Box-Server)
  يحتوي الـ API وقواعد Firebase وتعليمات Render.

## الواجهة في 2.1.0

- يظهر اختيار نوع الحساب عند التسجيل فقط. عند الدخول تُفتح واجهة الدور المسجل في ملف المستخدم. يبقى الحساب زبونًا حتى تفعيل طلب المطعم أو المندوب، ويمكن متابعة الطلب أو تقديمه من «حسابي».
- يغيّر مفتاح «الوضع الداكن» في «حسابي» مظهر التطبيق ويحفظه على الجهاز. يأتي خط Cairo والأيقونات ضمن الحزمة.
- شحن المحفظة وفواتيره للزبون فقط في الواجهة. تستمر الإدارة بضبط حساب استقبال الدفعات وتسوية مستحقات المطاعم.
- أدخل العنوان أو المبلغ أو معلومات المطعم في الصفحة نفسها. راجع مبلغ الخصم في نافذة التأكيد قبل إتمام الشراء.

## تشغيل السوق

- يختار الزبون «مطعم» أو «مندوب توصيل» لإرسال طلب اعتماد. يراجع أحد المديرين الطلب من «الحسابات» ويحدّد أجرة التوصيل بالليرة السورية.
- يحدّد المطعم موقعه ويضيف الأطباق والأسعار ثم يفعّل استقبال الطلبات. يفعّل المندوب «متاح للتوصيل».
- تعرض «قريبة» المسافات المباشرة من موقع الجهاز. يختار الزبون مطعماً ويضيف الأطباق ويكتب عنوان التسليم ويؤكّد الخصم. يجب حفظ رقم هاتف من «حسابي».
- عند الشراء يختار الخادم مندوباً متاحاً ويحوّل كامل أجرة التوصيل لمحفظته وثمن الوجبات لمحفظة المطعم. يحدّد المطعم جاهزية الطلب ويؤكّد المندوب الاستلام والتسليم.
- للشحن أنشئ فاتورة في «المحفظة»، وانسخ العنوان وحوّل المبلغ المطابق ثم أدخل رقم الحوالة. يجب إعداد مفاتيح شام كاش على الخادم فقط. لا توجد عمليات سحب أو استرجاع آلية.
- الأصناف والطلبات السابقة منفصلة عن السوق الجديد. لا تنتقل ملكية أصناف المتجر القديم إلى أي حساب تلقائياً.

## إعداد النسخة المتصلة

1. في مشروع Firebase، سجّل تطبيق Android وتطبيق iOS
   بالمعرّف `app.supportcaro.wassel`. استخدم مشروعًا اختباريًا مستقلًا أثناء التحقق.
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
flutter run --dart-define-from-file=firebase.android.json
flutter build apk --debug --dart-define-from-file=firebase.android.json
flutter build ios --dart-define-from-file=firebase.ios.json
```

للتوزيع العام على Android اضبط توقيع الإصدار ثم استخدم
`flutter build appbundle --release --dart-define-from-file=firebase.android.json`.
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
   و`keyPassword`، ثم شغّل `flutter build apk --release --dart-define-from-file=firebase.android.json`.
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

ملف `notebooks/build-wassel-android.ipynb` يبني Flutter من نسخة المشروع التي
يجهّزها مستودع [apk-builder](https://github.com/supportcaro-crypto/apk-builder).
بعد نجاح مسار **Build Wassel APK from notebook** يظهر ملف
**Wassel-Android-APK** في قسم Artifacts في GitHub Actions.

اضبط القيم المطلوبة من `firebase.example.json` في مستودع `apk-builder` حتى
يُبنى التطبيق متصلًا بـ Firebase وRender. تبقى بيانات اعتماد السيرفر في Render.
