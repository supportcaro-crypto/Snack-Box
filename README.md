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

1. في مشروع Firebase، سجّل تطبيق Android وتطبيق iOS
   بالمعرّف `app.supportcaro.wassel`. استخدم مشروعًا اختباريًا مستقلًا أثناء التحقق.
2. فعّل Email/Password في Authentication وفعّل Cloud Firestore. تكفي خطة Spark للحسابات والبيانات.
   راجع القواعد وطريقة النشر في مستودع السيرفر قبل استبدال قواعد المشروع الفعلي.
3. انشر السيرفر على Render. خذ عنوان HTTPS الأساسي للخدمة من لوحة Render.
4. انسخ `firebase.example.json` إلى `firebase.android.json` أو `firebase.ios.json`.
   عبّئ `WASSEL_API_URL` بعنوان السيرفر و`FIREBASE_API_KEY` و`FIREBASE_APP_ID`
   من تسجيل التطبيق الموافق للمنصة. راجع معرّف المشروع ومعرّف المرسل.
   اترك `FIREBASE_STORAGE_BUCKET` فارغًا على Spark. يمكنك إدخال روابط HTTPS للصور.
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
يستضيف Render الـ API ويستضيف Firebase الحسابات والبيانات. رفع ملفات الصور اختياري ويتطلب Cloud Storage على Blaze.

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

عند ضبط معرّف Google في `apk-builder`، ينتج النوت بوك
`Wassel-Android-unsigned.apk` لتوقيعه محليًا بالشهادة المسجّلة.

دخول Google الجديد ينشئ حساب زبون بعد إكمال الملف الشخصي. حسابات اسم
المستخدم وكلمة المرور الحالية تستمر بخيارها المعتاد.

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

اترك متغيرات البناء فارغة لتجربة التطبيق محليًا، أو أضف القيم المطلوبة من
`firebase.example.json` كمتغيرات في مستودع `apk-builder` لتوصيله بـ Firebase
وRender. يبقى سر حساب خدمة Firebase في Render.
