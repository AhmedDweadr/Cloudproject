# SOMRS – خطة النشر على AWS Learner Lab

> **تحديث 18 ديسمبر 2026 (بعد البونص):** الملف ده بيوصف المشروع الأساسي وقت تسليمه. بعد بونص AI Agent و MCP اتغيّر: الموقع بقى على **HTTPS** على `https://somrs-aiu.duckdns.org` (Caddy وشهادة Let's Encrypt)، و**port 80 اتقفل** والمفتوح بقى **443 و22 بس**، والـ containers بقوا **5** (caddy وweb وdb وmcp وagent)، والاختبارات بقت **45 من 45**. الشرح الأحدث للعرض والمناقشة في `docs/SOMRS_Demo_Guide_AR.pdf`، وتفاصيل البونص في `README.md`.

> الخطوات اليدوية هنا بتاعة المشروع الأساسي. النشر الحالي بالسكريبتات (`aws_provision.sh` ثم `deploy.sh` ثم `enable_https.sh`) بيفتح **HTTPS 443** بدل HTTP 80.

Region: **us-east-1 (N. Virginia)** | المنصة: **AWS Academy Learner Lab**
الهدف: EC2 واحد بيشغّل الـ containers (web + db)، الداتابيس على EBS منفصل، والصور على S3 خاص.

> **قيود الـ Learner Lab اللي لازم نحسبها:**
> - **مفيش إنشاء IAM Role/Policy.** بنستخدم **`LabInstanceProfile`** الجاهز (الـ role وراه `LabRole`).
> - **الـ session بتنتهي** (حوالي 4 ساعات). الـ EC2 بيتقفل لوحده، والـ EBS والـ S3 بيفضلوا.
> - **الـ Public IP بيتغير** بعد كل Stop/Start.
> - **الـ credentials للـ CLI مؤقتة** وبتتغير كل session.
> - الرصيد محدود: تابعه من صفحة الـ Lab. وماتعملوش **NAT Gateway** (بيخلّص الرصيد بسرعة).

---

## 0. قبل ما نبدأ
- [ ] AWS Academy ثم Learner Lab ثم **Start Lab**، واستنى الدايرة الخضرا، وبعدين اضغط **AWS** لفتح الـ Console.
- [ ] الـ region فوق على اليمين = **us-east-1**.
- [ ] جهّز IPs الفريق للـ SSH (ابحث "what is my ip" على كل جهاز).
- [ ] اتفقوا على اسم S3 bucket فريد عالميًا، مثلًا `somrs-<حاجة-عشوائية>`.
- [ ] لو هتستخدم الـ CLI: من الـ Lab اضغط **AWS Details ثم Show**، وانسخ الـ credentials في `~/.aws/credentials` (مش في Git).

## 1. الشبكة (VPC)
1. **VPC** ثم Create VPC ثم *VPC only*: الاسم `somrs-vpc` وCIDR `10.0.0.0/16`.
2. **Subnets**:
   - `somrs-public`: `10.0.1.0/24` في `us-east-1a`، وبعد الإنشاء فعّل *Auto-assign public IPv4*.
   - `somrs-private`: `10.0.2.0/24` في نفس الـ AZ.
3. **Internet Gateway**: Create (`somrs-igw`) ثم Attach to `somrs-vpc`.
4. **Route tables**:
   - `somrs-public-rt`: أضف `0.0.0.0/0` إلى الـ IGW، وSubnet association مع `somrs-public`.
   - `somrs-private-rt`: من غير route للإنترنت، وSubnet association مع `somrs-private`.
5. **S3 Gateway Endpoint** (مجاني): Endpoints ثم Create ثم `com.amazonaws.us-east-1.s3` (النوع *Gateway*)، على `somrs-vpc` وبالـ route tables الاتنين.
6. **Security Group** `somrs-web-sg`:
   - Inbound: **HTTP 80** من `0.0.0.0/0`، و**SSH 22** من IPs الفريق بس (`x.x.x.x/32`).
   - **مفيش 3306 ولا 5432 ولا 8081** أبدًا.

## 2. S3 Bucket
1. S3 ثم Create bucket بالاسم المتفق عليه، Region `us-east-1`.
2. **Block all public access**: ON (الأربع اختيارات).
3. **Bucket Versioning**: Enable.
4. **Default encryption**: SSE-S3.
5. اعمل folders: `reports/` و`backups/`.
6. **Bucket policy** (HTTPS-only)، غيّر `BUCKET`:
```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Sid": "DenyInsecureTransport",
    "Effect": "Deny",
    "Principal": "*",
    "Action": "s3:*",
    "Resource": ["arn:aws:s3:::BUCKET", "arn:aws:s3:::BUCKET/*"],
    "Condition": { "Bool": { "aws:SecureTransport": "false" } }
  }]
}
```
7. مفيش access keys على السيرفر: الوصول عن طريق `LabInstanceProfile` المتوصل بالـ EC2.

## 3. EC2 + EBS
1. EC2 ثم Launch instance:
   - Name: `somrs-server` | AMI: **Amazon Linux 2023** | Type: **t3.small**
   - Key pair: جديد `somrs-key` (.pem)، أو `vockey` الجاهز. وماتحطوش الـ .pem في Git.
   - Network: `somrs-vpc` وsubnet `somrs-public`، وAuto-assign public IP = Enable.
   - Security group: `somrs-web-sg`.
   - Storage: Root **8 GiB gp3** + **Add new volume: 10 GiB gp3** (`/dev/sdf`).
   - Advanced details ثم **IAM instance profile = `LabInstanceProfile`**.
   - Advanced details ثم **Metadata response hop limit = 2**.
2. بعد ما يشتغل خد الـ Public IPv4 (هيتغير بعد أي Stop/Start).

> **ليه hop limit = 2؟** الـ SDK جوه الـ container بيجيب الـ credentials من الـ instance metadata، والـ default (1) بيمنعه. لو نسيتوه: `aws ec2 modify-instance-metadata-options --instance-id <id> --http-put-response-hop-limit 2 --http-endpoint enabled`.

## 4. تجهيز السيرفر (مرة واحدة)
```bash
chmod 400 somrs-key.pem
ssh -i somrs-key.pem ec2-user@<PUBLIC_IP>
```
**أ) الـ EBS على `/data`:**
```bash
lsblk                                  # الديسك الجديد 10G (غالبًا nvme1n1)
sudo mkfs.xfs /dev/nvme1n1             # مرة واحدة بس! بيمسح الديسك
sudo mkdir -p /data
sudo mount /dev/nvme1n1 /data
UUID=$(sudo blkid -s UUID -o value /dev/nvme1n1)
echo "UUID=$UUID /data xfs defaults,nofail 0 2" | sudo tee -a /etc/fstab
sudo mkdir -p /data/mysql
df -h /data
```
**ب) Docker + Compose:**
```bash
sudo dnf install -y docker git
sudo systemctl enable --now docker
sudo usermod -aG docker ec2-user
sudo mkdir -p /usr/local/lib/docker/cli-plugins
sudo curl -SL https://github.com/docker/compose/releases/latest/download/docker-compose-linux-x86_64 \
  -o /usr/local/lib/docker/cli-plugins/docker-compose
sudo chmod +x /usr/local/lib/docker/cli-plugins/docker-compose
exit        # اخرج وادخل تاني عشان الـ group يشتغل
docker compose version
```

## 5. رفع المشروع
**من جهازك** (مش من السيرفر):
```bash
rsync -avz --exclude .env --exclude data/ --exclude .git \
  -e "ssh -i somrs-key.pem" \
  /home/ahmeddwedar/Cloudproject/ ec2-user@<PUBLIC_IP>:~/somrs/
```
أو بـ Git: `git clone <URL> ~/somrs` على السيرفر.

## 6. التشغيل
```bash
cd ~/somrs
cp .env.example .env && nano .env   # then apply the "On the EC2 server" notes at the end
#   غيّر: MYSQL_ROOT_PASSWORD, MYSQL_PASSWORD, STAFF_PASSWORD, S3_BUCKET
docker compose -f compose.yaml -f compose.prod.yaml up -d --build
docker compose ps                      # الاتنين healthy (استنى دقيقة أول مرة)
```
اختبارات القبول:
- [ ] `http://<PUBLIC_IP>` بيفتح.
- [ ] تقديم بلاغ بصورة، والصورة تظهر في S3 تحت `reports/` باسم عشوائي.
- [ ] `/staff.php` يعرض الصورة (pre-signed URL).
- [ ] من جهاز تاني: `nc -zv <IP> 3306` لازم يفشل. والـ SSH من IP مش بتاعكم لازم يفشل.
- [ ] `docker compose down` ثم `up`: الداتا لسه موجودة (`/data/mysql`).

## 7. النسخ الاحتياطي واختبار الاسترجاع
1. **EBS snapshot**: EC2 ثم Volumes ثم الـ 10GiB ثم Create snapshot. للاسترجاع: Create volume from snapshot ثم Attach ثم Mount.
2. **mysqldump إلى S3**:
```bash
docker exec somrs-db sh -c 'mysqldump -uroot -p"$MYSQL_ROOT_PASSWORD" somrs' > /tmp/somrs.sql
aws s3 cp /tmp/somrs.sql s3://BUCKET/backups/somrs-$(date +%F).sql
```
   للاسترجاع: نزّل الملف وشغّله في db container جديد.
3. **S3 versioning**: ارفع نفس الملف مرتين، ثم `aws s3api list-object-versions --bucket BUCKET`، واسترجع النسخة القديمة.

## 8. الرصيد والتنظيف
- **Stop** للـ instance لما مفيش شغل. الـ EBS والـ snapshots بيستهلكوا رصيد صغير.
- لما الـ session تخلص: ابدأ Lab تاني، وشغّل الـ instance، وخد الـ IP الجديد، وشوف `docker compose ps` (الـ restart policy بترجّع الـ containers غالبًا).
- امسح الـ snapshots القديمة.
- بعد التسليم: Terminate للـ EC2، وامسح الـ Volumes والـ Snapshots، وأفرغ الـ bucket (بالـ versions) وامسحه.

## 9. المشاكل المتوقعة
| المشكلة | الحل |
|---|---|
| `Could not save the photo` | الـ hop limit مش 2، أو `LabInstanceProfile` مش متوصل، أو اسم الـ bucket غلط. شوف `docker compose logs web` (هتلاقي `AccessDenied` أو `photo store failed`) |
| الموقع مش بيفتح | الـ Security Group مفيهوش 80، أو الـ subnet من غير route للـ IGW، أو الـ IP اتغيّر |
| الموقع وقع فجأة | الـ session خلصت: Start Lab ثم شغّل الـ instance واستخدم الـ IP الجديد |
| MySQL مش بيقوم | `/data/mysql` لازم يكون فاضي أول مرة: `sudo rm -rf /data/mysql/*` لو فيه بقايا محاولة فاشلة |
| `permission denied` على docker | اخرج وادخل SSH تاني بعد `usermod` |
| مش قادر أدخل SSH | الـ IP بتاعك اتغيّر: حدّث الـ Security Group |
| الرصيد بيخلص بسرعة | instance منسي شغّال، أو NAT Gateway (ماتعملوهوش) |
