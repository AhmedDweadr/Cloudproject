# SOMRS: شرح المشروع وأسئلة المناقشة

> **تحديث 18 ديسمبر 2026 (بعد البونص):** الملف ده بيوصف المشروع الأساسي وقت تسليمه. بعد بونص AI Agent و MCP اتغيّر: الموقع بقى على **HTTPS** على `https://somrs-aiu.duckdns.org` (Caddy وشهادة Let's Encrypt)، و**port 80 اتقفل** والمفتوح بقى **443 و22 بس**، والـ containers بقوا **5** (caddy وweb وdb وmcp وagent)، والاختبارات بقت **45 من 45**. الشرح الأحدث للعرض والمناقشة في `docs/SOMRS_Demo_Guide_AR.pdf`، وتفاصيل البونص في `README.md`.

أوامر فتح اللاب وقفله في `LAB_COMMANDS.md`.

---

# 1) المشروع في دقيقة

**المشكلة:** في أي جامعة أو شركة، أعطال الصيانة بتتبلّغ بالكلام أو على واتساب، فبتضيع ومحدش يعرف اتصلحت ولا لأ.

**الحل:** موقع فيه حاجتين:
1. **المستخدم** يبعت بلاغ (عنوان، وصف، مكان، نوع، وصورة لو حب) وياخد **رقم بلاغ** يتابع بيه.
2. **الـ staff** يدخل بباسورد، يشوف البلاغات والصور، ويغيّر الحالة: `Pending` ثم `In Progress` ثم `Resolved`.

**اتعمل بإيه:** PHP + MySQL في 2 Docker containers، على سيرفر EC2 واحد في AWS، والداتابيز على EBS، والصور في S3.

**جملة تقولها للدكتور:**
> SOMRS is a maintenance reporting system. It runs as two Docker containers on one EC2 instance inside our own VPC. The database is stored on a separate EBS volume, and photos are stored in a private S3 bucket.

---

# 2) الطلب بيمشي إزاي

```
المتصفح
   │  http://IP-السيرفر  (port 80)
   ▼
Internet Gateway ──► Route table ──► Security Group (80 بس للناس)
   ▼
EC2 (10.0.1.252) في الـ public subnet
   ▼
somrs-web (172.20.0.10)   PHP + Apache
   ├──► somrs-db (172.20.0.11:3306)   MySQL ──► /data على EBS
   └──► S3 bucket                      الصور
```

1. المستخدم بيفتح الـ IP، والطلب بيدخل من الـ **Internet Gateway**.
2. الـ **Security Group** بيسمح بـ port 80.
3. الطلب بيوصل لـ container الـ **web**.
4. الـ web بيتأكد من البيانات، ويرفع الصورة على **S3**، ويحفظ البلاغ في **MySQL** عن طريق شبكة Docker الداخلية.
5. لما الـ staff يفتح صورة، الـ web بيعمل لينك مؤقت **5 دقايق** بس.

---

# 3) احنا عملنا إيه (حسب المطلوب)

| المطلوب | عملنا إيه | الدليل |
|---|---|---|
| **R1** EC2 | سيرفر `t3.small` بـ Amazon Linux 2023 | شريحة *The server is running on AWS* |
| **R2** الشبكة | VPC `10.0.0.0/16`، وpublic وprivate subnet، وIGW، وroute tables، وsecurity group | شريحتين *Route tables* و*AWS console* |
| **R3** IAM | `LabInstanceProfile`، ومفيش مفاتيح على السيرفر، وجرّبنا حاجة مسموحة وحاجة مرفوضة | شريحة *No AWS keys* |
| **R4** EBS | ديسك 10 GiB على `/data`، وsnapshot، ورجّعناه على ديسك جديد | شريحة *EBS* |
| **R5** S3 | bucket خاص، وversioning، ولينكات مؤقتة | شريحة *S3* |
| **R6** Docker | 2 images من Dockerfiles، وCompose، وhealth checks، وmulti-stage | شريحة *Two containers* |
| **R7** CLI | 8 سكريبتات في `scripts/` | شريحة *Tests* (T7) |
| **R8** التشغيل | جرّبنا نوقّع container ونرجّعه، وجدول تكلفة، وخطوات مسح | شريحتين *Recovery* و*Cost* |

**أرقام تحفظها:**

| الرقم | معناه |
|---|---|
| **35 / 35** | الاختبارات اللي نجحت |
| **1.6 ثانية** | الموقع رجع لوحده بعد ما وقّعناه |
| **1.4 ثانية** | الداتابيز رجعت بعد `docker start` |
| **574 بدل 659 MB** | الصورة صغرت 13% بالـ multi-stage |
| **1 ثانية بدل 30.6** | وقت الـ rebuild بالـ cache |
| **5 دقايق** | عمر لينك الصورة |
| **20.62$** | تكلفة الشهر **التقديرية** لو شغال 24/7 |

---

# 4) مين يتكلم في إيه

| العضو | الجزء | أسئلته في |
|---|---|---|
| Youssef Barakat | المشكلة والـ architecture والقرارات | قسم أ |
| Ahmed Elhagary | EC2 والشبكة | قسم ب |
| Mohamed Alaa | IAM وEBS وS3 | قسم ج |
| Ahmed Dwedar | Docker | قسم د |
| Mahmoud Hossam | CLI والتكلفة | قسم هـ |
| Mohamed Ahmed | الاختبارات والتوثيق | قسم و |

الدكتور ممكن يسأل أي حد في أي جزء، فكل واحد يقرا الملف كله مرة.

---

# 5) أسئلة ممكن تتسأل

## أ) الفكرة والـ architecture

**ليه اخترتوا المشروع ده؟**
مشكلة حقيقية، وفيها اتنين workflows (تبليغ وإدارة)، وفيها داتا لازم تتحفظ وصور تبرر استخدام S3.

**ليه سيرفر واحد مش اتنين؟**
عشان التكلفة والبساطة، والمطلوب نفسه قايل سيرفر واحد. العيب: لو وقع، الموقع كله بيقع.

**ليه containers مش تسطيب عادي؟**
نفس البيئة بتشتغل على أي جهاز، وكل جزء معزول، ونقدر نمسح الـ container ونعمله تاني من غير ما الداتا تضيع.

**ليه MySQL في container ومش RDS؟**
أرخص، لأنه على سيرفر موجود أصلًا، والمشروع طالب 2 containers. RDS أحسن لو مشروع حقيقي، لأنه بيعمل backup وتحديثات لوحده.

**ليه PHP وMySQL والـ proposal كان فيه Flask وPostgreSQL؟**
الموقع صفحات وforms بسيطة، وPHP مناسب ليها من غير framework. والتغيير مكتوب في الريبورت.

**يعني إيه shared responsibility؟**
AWS مسؤولة عن الأجهزة والـ data center. واحنا مسؤولين عن نظام التشغيل والـ containers وقواعد الشبكة والداتا.

**لو المستخدمين زادوا؟**
دلوقتي نكبّر السيرفر (vertical). عشان نزوّد سيرفرات (horizontal) هنحتاج load balancer، وننقل الداتابيز لـ RDS.

## ب) EC2 والشبكة

**إيه الفرق بين الـ public والـ private subnet؟**
الـ public ليه route `0.0.0.0/0` للـ Internet Gateway. الـ private ملوش، فمحدش يوصله من النت.

**الـ private subnet فاضي، فايدته إيه؟**
محجوز لأي خدمة داخلية زي داتابيز منفصلة. ومحطناش فيه السيرفر لأنه من غير إنترنت مش هيعرف ينزّل الـ images. المطلوب قايل كده.

**يبقى الداتابيز محمية إزاي وهي في الـ public subnet؟**
بطبقتين: Docker مش ناشر port 3306، والـ Security Group مفيهوش قاعدة ليه. وجرّبنا من بره ومفتحش.

**ليه مفيش NAT Gateway؟**
بفلوس، والـ private subnet فاضي، والمطلوب قال مش لازم.

**الـ Security Group فيه إيه؟**
80 لكل الناس، و22 (SSH) من IP واحد بس. الخروج كله مسموح.

**الفرق بين Security Group وNACL؟**
الـ SG على السيرفر و**stateful** (الرد بيرجع لوحده). الـ NACL على الـ subnet و**stateless**. سايبين الـ NACL على الافتراضي.

**إيه الـ S3 endpoint؟**
طريق مجاني من الـ VPC لـ S3 جوه شبكة AWS، من غير ما يعدّي على النت.

**يعني إيه `/16` و`/24`؟**
حجم الشبكة. `/16` حوالي 65 ألف عنوان، و`/24` فيها 256. AWS بتحجز 5 في كل subnet.

**ليه `t3.small`؟**
الـ containers بتاخد حوالي 400 MiB، والسيرفر 2 GiB، فكفاية ورخيص.

**ليه الـ IP بيتغير؟**
الـ public IP مؤقت. عشان يثبت محتاجين Elastic IP، وده ممكن يكون بفلوس ومحتاج موافقة.

## ج) IAM وEBS وS3

**السيرفر بيوصل لـ S3 إزاي من غير access keys؟**
متوصل بيه **LabRole** عن طريق `LabInstanceProfile`. AWS بتديله credentials مؤقتة بتتجدد لوحدها.

**ليه الـ role أحسن من الـ keys؟**
مفيش حاجة متخزنة تتسرق أو تترفع على Git بالغلط، والـ credentials بتنتهي لوحدها.

**طبقتوا least privilege؟**
مش بالكامل، لأن اللاب مانع إنشاء roles، وLabRole صلاحياته أوسع من اللي محتاجينه. في حساب عادي كنا هنعمل role للـ bucket بتاعنا بس.

**اختبرتوا المنع؟**
آه، `aws iam create-user` من السيرفر طلع **AccessDenied**.

**يعني إيه IMDSv2 وhop limit 2؟**
دي الخدمة اللي السيرفر بياخد منها الـ credentials. IMDSv2 محتاج token فأأمن. وخلينا الـ hop limit 2 لأن الـ container بعيد خطوة زيادة، ولو 1 مش هيوصل.

**الفرق بين EBS وS3؟**
EBS ديسك متوصل بسيرفر واحد، مناسب للداتابيز. S3 تخزين ملفات بيتوصله عن طريق HTTPS، مناسب للصور والـ backups.

**الفرق بين container storage وDocker volume وEBS؟**
- الـ container: بيتمسح معاه.
- الـ Docker volume: بيفضل بعد الـ container، بس على ديسك السيرفر.
- الـ EBS: ديسك منفصل، بيفضل حتى لو السيرفر وقف، وبيتعمل له snapshot.

**عملتوا backup إزاي؟**
3 طرق، وجرّبنا نرجّع منهم كلهم: EBS snapshot، وmysqldump على S3، وS3 versioning.

**الـ snapshot إيه؟ واتأكدتوا إزاي؟**
نسخة من الديسك في لحظة معينة. عملنا منه ديسك جديد، وشغّلنا عليه MySQL مؤقت، ولقينا نفس البيانات.

**إيه الـ pre-signed URL؟**
لينك موقّع ومؤقت للصورة، بينتهي بعد 5 دقايق. من غيره الصورة بترجّع **403**.

## د) Docker

**اشرح الـ Dockerfile.**
مرحلتين: الأولى فيها Composer بتنزّل AWS SDK. التانية `php:8.3-apache` وبناخد الملفات الجاهزة بس. فالصورة النهائية أصغر ومن غير أدوات زيادة.

**الفرق بين image وcontainer؟**
الـ image القالب، والـ container النسخة الشغالة منه.

**الـ containers بيكلموا بعض إزاي؟**
شبكة Docker داخلية `172.20.0.0/24`. الـ web بيتصل بـ `172.20.0.11`.

**ليه IP ثابت ومش اسم الـ service؟**
اخترناه عشان يبقى واضح في الشرح. اسم الـ service (`db`) كان هينفع وأكثر مرونة.

**الـ health check بيعمل إيه؟**
الـ web بيفتح `health.php` اللي بيعمل query على MySQL، فلو `ok` يبقى الاتنين شغالين. والـ db بـ `mysqladmin ping`.

**الـ `depends_on` ليه؟**
الـ web مش بيبدأ غير لما الـ db تبقى healthy.

**الـ restart policy؟**
`unless-stopped`: بيرجع لوحده لو وقع أو السيرفر عمل restart، إلا لو احنا وقّفناه بإيدينا.

**الباسوردات فين؟**
في `.env` على السيرفر، ومتجاهلينه في Git. اللي في Git ملف `.env.example` بقيم وهمية.

**لو عملت `docker compose down` الداتا تضيع؟**
لأ، لأنها على `/data/mysql` في الـ EBS. وجرّبناها.

**Apache شغال root؟**
العملية الأساسية root عشان تفتح port 80، واللي بيخدم الطلبات `www-data`.

## هـ) CLI والتكلفة

**استخدمتوا الـ CLI في إيه؟**
في بناء الشبكة والسيرفر والـ bucket كلهم، وفي الـ backup، وفي الفحص. الأوامر اللي تعرضها في قسم 7.

**ميزة وعيب الـ CLI؟**
الميزة: بيتكرر بسكريبت. العيب: مفيش صورة عامة، ولو وقف في النص بتنضّف بإيدك.

**يعني إيه `set -euo pipefail`؟**
السكريبت يقف عند أول غلطة بدل ما يكمّل.

**التكلفة كام؟**
حوالي **20.62$ في الشهر تقديريًا** لو شغال على طول، وأكترها السيرفر (15.18$). وبنوفّر لما بنقفله.

**إيه التكاليف المخفية؟**
الديسك والـ snapshots بيتحسبوا حتى والسيرفر واقف، والنسخ القديمة في S3، والـ Elastic IP والـ NAT لو عملناهم (معملناش).

**هتمسحوا إزاي؟**
الخطوات في `README.md`. جرّبنا مسح ديسك وVPC، بس المسح الكامل لسه عشان الموقع محتاجينه للعرض.

## و) الاختبارات والأمان

**اختبرتوا إيه؟**
سكريبت فيه 35 اختبار: الـ workflows، ومدخلات غلط، والصلاحيات، والشبكة، وS3، والـ persistence. كلهم نجحوا.

**SQL injection؟**
كل الـ queries بـ prepared statements، وجرّبناها ومنجحتش.

**XSS؟**
كل نص بيتعرض بعد `htmlspecialchars`. البلاغ رقم 7 اسمه `<script>alert(1)</script>` ده اختبار مقصود، وظاهر كنص عادي.

**لو حد رفع ملف مش صورة؟**
بنفحص نوع الملف الحقيقي مش الامتداد، والحد 5 MB، والاسم عشوائي.

**لو الداتابيز وقعت؟**
الصفحات بتعلّق. بنشوف `docker ps -a`، ونعمل `docker start somrs-db`. وده عيب عرفناه من الاختبار، وحله timeout قصير.

**لو السيرفر اتمسح خالص؟**
`aws_provision.sh` ثم `deploy.sh --restore` من النسخة. لازم تقول إن دي **متجربتش من الصفر لسه**، لكن استرجاع الداتابيز نفسه اتجرب.

**استخدمتوا AI؟**
**قولوا الحقيقة:** آه، Claude Code كتب معظم الكود والسكريبتات وساعد في AWS، وده مكتوب في Appendix B. واحنا اخترنا الفكرة والأدوات، وفاهمين كل جزء ونقدر نشرحه.

---

# 6) العيوب (قولها قبل ما يسألك)

| العيب | الحل في المستقبل |
|---|---|
| مفيش HTTPS (**اتحل بعد البونص**) | اتعمل: Caddy وشهادة TLS |
| سيرفر واحد | Load balancer وأكتر من سيرفر |
| الـ backup بالإيد | cron أو AWS Backup |
| رقم البلاغ متسلسل وممكن يتخمّن | رقم عشوائي |
| باسورد واحد للـ staff ومفيش حد للمحاولات | حسابات منفصلة وحد للمحاولات |
| مفيش CSRF token في الـ forms | token في كل form |
| الـ IP بيتغير | Elastic IP أو دومين |

---

# 7) تعرض إيه يوم المناقشة

**1. الموقع شغال:** ابعت بلاغ بصورة ← خد الرقم ← ادخل staff ← غيّر الحالة ← شوفها من صفحة المتابعة.

**2. من جهازك (CLI):**
```bash
export AWS_DEFAULT_REGION=us-east-1
aws ec2 describe-instances --instance-ids i-078a652a149c36fe8 --query 'Reservations[0].Instances[0].[State.Name,InstanceType,PublicIpAddress]' --output table
aws ec2 describe-volumes --query 'Volumes[].[VolumeId,Size,State]' --output table
aws ec2 describe-snapshots --owner-ids self --query 'Snapshots[].[SnapshotId,State,VolumeSize]' --output table
aws s3 ls s3://somrs-488304734345-reports/reports/
```

**3. على السيرفر:**
```bash
docker ps
curl -s --resolve somrs-aiu.duckdns.org:443:127.0.0.1 https://somrs-aiu.duckdns.org/health.php
```

**4. لو طلب توقّع حاجة وترجّعها:**
```bash
docker stop somrs-db
docker ps -a
docker start somrs-db
curl -s --resolve somrs-aiu.duckdns.org:443:127.0.0.1 https://somrs-aiu.duckdns.org/health.php
```
الأول هيبان `Exited`، وبعد `start` استنى ثواني لحد ما يطلع `ok`.

**5. لو طلب يشوف المنع:**
```bash
aws iam create-user --user-name test-denied
```
من السيرفر، ولازم يطلع `AccessDenied`.

> متشغّلش `acceptance_test.sh` قدامه، لأنه بيضيف بلاغات وبيعمل restart.
