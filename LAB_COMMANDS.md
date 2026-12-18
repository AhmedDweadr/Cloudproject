# SOMRS: تشغيل اللاب وقفله

> **تحديث 18 ديسمبر 2026 (بعد البونص):** الملف ده بيوصف المشروع الأساسي وقت تسليمه. بعد بونص AI Agent و MCP اتغيّر: الموقع بقى على **HTTPS** على `https://somrs-aiu.duckdns.org` (Caddy وشهادة Let's Encrypt)، و**port 80 اتقفل** والمفتوح بقى **443 و22 بس**، والـ containers بقوا **5** (caddy وweb وdb وmcp وagent)، والاختبارات بقت **45 من 45**. الشرح الأحدث للعرض والمناقشة في `docs/SOMRS_Demo_Guide_AR.pdf`، وتفاصيل البونص في `README.md`.

> قبل أي عرض شغّل `scripts/demo_check.sh` بعد `scripts/lab_start.sh`: بيعمل 21 فحص من غير ما يغيّر حاجة.

شرح المشروع وأسئلة المناقشة في `PROJECT_EXPLAINED.md`.

## الملخص

1. **Start Lab** واستنى النقطة الخضرا.
2. حط الـ credentials الجديدة في `~/.aws/credentials`.
3. شغّل `scripts/lab_start.sh`.
4. افتح اللينك اللي يطلع بعد `READY`.

> ⚠️ **متدوسش Reset في اللاب، ده بيمسح كل حاجة.** End Lab عادي.

---

## 1) قبل ما تقفل اللاب

خد نسخة على جهازك (اختياري)، وبعدها دوس **End Lab** من الصفحة:

```bash
cd ~/Cloudproject
scripts/local_backup.sh
```

النسخة بتتحفظ في `backups/`. الفولدر ده فيه الباسوردات، فمتبعتوش لحد ومترفعوش على Git.

### إيه اللي بيحصل لما تقفل

| الحاجة | هيحصلها إيه |
|---|---|
| السيرفر (EC2) | بيقف، ومبيتمسحش |
| الموقع | مش هيفتح عند حد |
| الـ containers | بتقف مع السيرفر |
| البلاغات (MySQL) | محفوظة على ديسك الـ EBS |
| الصور والـ backups | محفوظة في S3 |
| الشبكة والـ inbound rules | زي ما هي |
| الـ IP العام | بيروح، وهتاخد غيره |
| الـ IPs الداخلية (10.0.1.252 و172.20.0.x) | زي ما هي |
| الـ credentials | بتبطل |
| باسورد الـ staff والـ SSH key | زي ما هما |

نفس الكلام لو وقت الـ session (4 ساعات) خلص لوحده.

---

## 2) لما ترجع تفتحه

**أ) دوس Start Lab** واستنى النقطة الخضرا، وبعدها **AWS Details ← Show** وانسخ الـ credentials كلها من أول `[default]`.

**ب) حطها في الملف.** امسح القديم وافتحه:

```bash
: > ~/.aws/credentials
nano ~/.aws/credentials
```

الصق بـ `Ctrl+Shift+V`، واحفظ بـ `Ctrl+O` ثم `Enter`، واخرج بـ `Ctrl+X`.

**ج) اتأكد إنها شغالة.** لازم يطلع رقم الحساب `488304734345`:

```bash
aws sts get-caller-identity
```

**د) شغّل المشروع،** واستنى `READY: http://...` وافتح اللينك:

```bash
cd ~/Cloudproject
scripts/lab_start.sh
```

السكريبت بيشغّل السيرفر لو واقف، ويجيب الـ IP الجديد، ويسمح بالـ SSH من جهازك بس (لو حد من التيم كان مسموح له، هيتقفل عنده)، ويستنى الموقع لحد 5 دقايق تقريبًا.

---

## 3) تدخل على السيرفر

```bash
cd ~/Cloudproject
source scripts/aws_resources.env
ssh -i ~/.ssh/labsuser.pem ec2-user@$PUBLIC_IP
```

### الأوامر دي وانت جوه السيرفر

الـ containers شغالة؟ لازم الاتنين `healthy`:

```bash
docker ps
```

الموقع والداتابيز سليمين؟ لازم يطلع `ok`:

```bash
curl -s --resolve somrs-aiu.duckdns.org:443:127.0.0.1 https://somrs-aiu.duckdns.org/health.php
```

تشوف البلاغات:

```bash
docker exec somrs-db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" somrs -t -e "SELECT id,title,category,status FROM reports"'
```

لو الـ containers مش شغالة:

```bash
cd ~/somrs
docker compose -f compose.yaml -f compose.prod.yaml up -d
```

تشوف الأخطاء:

```bash
docker logs --tail 30 somrs-web
docker logs --tail 30 somrs-db
```

تخرج:

```bash
exit
```

---

## 4) من جهازك

تشوف الصور اللي على S3:

```bash
aws s3 ls s3://somrs-488304734345-reports --recursive
```

حالة السيرفر والـ IP:

```bash
aws ec2 describe-instances --region us-east-1 --instance-ids i-078a652a149c36fe8 --query 'Reservations[0].Instances[0].[State.Name,PublicIpAddress]' --output text
```

---

## 5) لو ظهرت مشكلة

| الرسالة | الحل |
|---|---|
| `credentials missing or expired` | انسخ الـ credentials تاني (خطوة 2) |
| `site did not answer` | استنى دقيقة وشغّل `lab_start.sh` تاني |
| `instance is missing` أو `terminated` | السيرفر اتمسح ولازم يتبني من جديد |
| المتصفح مش بيفتح | افتح `https://somrs-aiu.duckdns.org`، لأن `http://IP` اتقفل بعد البونص. وشغّل `scripts/demo_check.sh` |

---

## 6) يوم العرض

1. افتح اللاب قبلها بربع ساعة وشغّل `lab_start.sh`.
2. افتح اللينك وابعت بلاغ تجريبي.
3. عدّل الـ IP في شريحة العناوين.
4. متدوسش **End Lab** لحد ما تخلصوا.
