# SAKINA — سكينة | إصدار Android V1

تطبيق سبحة وأذكار عربي بتصميم سينمائي داكن، يعمل محليًا دون حساب أو اتصال دائم بالإنترنت.

## محتويات الإصدار
- الرئيسية والسبحة ومكتبة الأذكار والإحصائيات والإعدادات.
- عداد تسبيح مع أهداف اختيارية 33 / 100 / 1000.
- حفظ محلي للعدد والإجمالي اليومي والإجمالي العام والذكر المختار.
- اهتزاز اختياري.
- واجهة عربية RTL وخلفية نجوم متحركة.
- لا إعلانات ولا تتبع.

## بناء APK تلقائيًا من الهاتف باستخدام GitHub
هذا المشروع يحتوي على GitHub Actions workflow جاهز في:
`.github/workflows/android-apk.yml`

1. افتح github.com وسجّل الدخول أو أنشئ حسابًا.
2. أنشئ Repository جديدًا باسم `sakina-android` واجعله Public أو Private.
3. من صفحة المستودع اختر **Add file → Upload files**.
4. فك ضغط `SAKINA_V1_Source.zip` أولًا، ثم ارفع محتويات مجلد `SAKINA_V1` نفسها (لا ترفع ملف ZIP فقط). يجب أن يظهر `pubspec.yaml` في جذر المستودع، ومجلد `.github/workflows`.
5. اضغط **Commit changes** وانتظر تشغيل Actions.
6. افتح تبويب **Actions** ثم مهمة **Build SAKINA Android APK**.
7. بعد نجاح البناء افتح تفاصيل التشغيل ونزّل artifact باسم `sakina-release-apk`.
8. فك ضغط artifact على الهاتف وثبّت `app-release.apk`. قد يطلب Android السماح بالتثبيت من هذا المصدر.

## البناء محليًا
يتطلب Flutter stable وAndroid SDK:
```bash
flutter create --platforms=android --org com.sakina --project-name sakina .
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
المخرج: `build/app/outputs/flutter-apk/app-release.apk`

## ملاحظات مهمة
- هذه حزمة مصدر V1 وليست APK مبنيًا.
- لم يُنفّذ بناء Android فعلي في بيئة إعداد الملفات الحالية؛ لذلك لا تعتبر الحزمة مختبرة على جهاز حتى ينجح GitHub Actions ويُجرّب APK على الهاتف.
- الأذكار المعروضة مبدئية. قبل النشر العام يجب تدقيق كل نص شرعي ومصدره، وعدم نسبة فضل أو عدد مخصوص دون توثيق.
- أهداف العدّ اختيارية للتنظيم الشخصي، وليست شرطًا لصحة الذكر أو مقياسًا لقبول العبادة.
