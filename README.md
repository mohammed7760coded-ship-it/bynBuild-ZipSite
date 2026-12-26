# ZipSite (زيب سايت)

تطبيق Flutter لنشر مشاريع المواقع بصيغة ZIP إلى GitHub Pages مباشرة من الهاتف.

## الإعداد قبل البناء
- للدخول عبر **GitHub Device Flow**: ضع `Client ID` الخاص بتطبيق GitHub OAuth في الملف `lib/config.dart`.
- أو استخدم خيار **الدخول برمز GitHub الشخصي (Personal Access Token)** مباشرة بدون أي إعداد إضافي.

## البناء التلقائي
المشروع جاهز للبناء عبر GitHub Actions (`.github/workflows/build.yml`).
