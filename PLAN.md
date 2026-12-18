# SOMRS: خطة المشروع وحالتها

مشروع CSE363: Smart Organization Maintenance Reporting System. آخر تحديث: 11 ديسمبر 2026.

> **تحديث 18 ديسمبر 2026 (بعد البونص):** الملف ده بيوصف المشروع الأساسي وقت تسليمه. بعد بونص AI Agent و MCP اتغيّر: الموقع بقى على **HTTPS** على `https://somrs-aiu.duckdns.org` (Caddy وشهادة Let's Encrypt)، و**port 80 اتقفل** والمفتوح بقى **443 و22 بس**، والـ containers بقوا **5** (caddy وweb وdb وmcp وagent)، والاختبارات بقت **45 من 45**. الشرح الأحدث للعرض والمناقشة في `docs/SOMRS_Demo_Guide_AR.pdf`، وتفاصيل البونص في `README.md`.

## الهدف
كونتينرين على EC2 واحد بـ Docker Compose:
- **web**: PHP 8.3 + Apache، وده الوحيد المفتوح على الإنترنت (port 80).
- **db**: MySQL 8.0، من غير published port، وداتاه على EBS volume مركّب على `/data`.
- الصور في S3 خاص، عن طريق `LabInstanceProfile`. مفيش access keys في أي مكان.

## المراحل

| المرحلة | الحالة |
|---|---|
| 0. هيكل المشروع و`.gitignore` و`.env.example` | ✅ |
| 1. Dockerfile للـ web (multi-stage) وللـ db | ✅ |
| 2. `compose.yaml`: شبكة بعناوين ثابتة، health checks، restart policy | ✅ |
| 3. صفحات الموقع: تقديم بلاغ، متابعة، لوحة الـ staff | ✅ |
| 4. تشغيل وتجربة محلي | ✅ |
| 5. VPC وEC2 وEBS وS3 على AWS | ✅ |
| 6. النشر على EC2 | ✅ |
| 7. backup واسترجاع (snapshot، وmysqldump، وS3 versioning) | ✅ |
| 8. الاختبارات: 35 من 35 | ✅ |
| 9. الريبورت والبريزنتيشن والـ README | ✅ |
| 10. جدول مساهمات الفريق ومراجعة إقرار الـ AI | ⏳ الفريق |
| 11. مراجعة الأسعار في Pricing Calculator | ⏳ الفريق |
| 12. مسح الموارد بعد التسليم (خطواته في `README.md`) | ⏳ بعد العرض |

## قرارات التصميم
| قرار | السبب |
|---|---|
| PHP وMySQL بدل Flask وPostgreSQL اللي في الـ proposal | صفحات بسيطة من السيرفر، واختيار الفريق |
| الصور في S3، واسم الصورة بس في MySQL | الداتابيز تفضل صغيرة، وversioning بيدينا recovery |
| الداتا على EBS منفصل | الكونتينر لو اتمسح الداتا متضيعش، والـ snapshots سهلة |
| Instance profile بدل access keys | credentials مؤقتة |
| الـ db من غير published port | متتعرضش للإنترنت |
| multi-stage build | الصورة أصغر 13%، ومن غير Git وComposer |
