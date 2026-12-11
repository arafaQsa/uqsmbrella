# uqsmbrella (Flutter Android/iOS App)

رفيقك الشخصي الذكي وصندوق أسرارك المتزن بتصميم هادئ ومحادثة صوتية فورية حقيقية.

## طريقة التشغيل واستخراج ملف APK

### الطريقة الأولى: عبر جهازك (Android Studio / VS Code)
1. فك الضغط عن مجلد `uqsmbrella_app`.
2. افتح الطرفية (Terminal) داخل المجلد ونفّذ:
   ```bash
   flutter create . --org com.arafa.uqsmbrella --project-name uqsmbrella
   flutter pub get
   ```
3. لبناء ملف APK جاهز للتثبيت على هاتفك الأندرويد:
   ```bash
   flutter build apk --release
   ```
   ستجد الملف في المسار:
   `build/app/outputs/flutter-apk/app-release.apk`

### الطريقة الثانية: بناء APK سحابيًا مجانًا عبر GitHub (بدون Android Studio)
1. ارفع محتويات هذا المجلد إلى مستودع جديد على حسابك في **GitHub**.
2. مرفق مع المشروع ملف `.github/workflows/build_apk.yml` جاهز.
3. ادخل إلى تبويب **Actions** في المستودع، وسيقوم GitHub ببناء ملف `uqsmbrella-release-apk` تلقائيًا لتنزيله مباشرة على هاتفك.

## طريقة الاستخدام داخل التطبيق
1. بعد تثبيت التطبيق وفتحه، اضغط على أيقونة المفتاح أعلى اليسار وأدخل مفتاح **Gemini API Key** الخاص بك (يُحفظ محليًا على هاتفك فقط).
2. اضغط على الكرة الخضراء في المنتصف، وامنح إذن الميكروفون، وابدأ الحديث مع **uqsmbrella** مباشرة.
