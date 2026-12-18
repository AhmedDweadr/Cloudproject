# SOMRS: Smart Organization Maintenance Reporting System

**CSE363 Cloud Computing · Final project report · Alamein International University · December 2026**

Team: Youssef Barakat · Ahmed Elhagary · Mohamed Alaa · Ahmed Dwedar · Mahmoud Hossam · Mohamed Ahmed

This report covers the core project (requirements R1 to R8). The AI Agent and MCP bonus has its own
report in `bonus_mcp/SOMRS_MCP_Bonus_Report.pdf`.

## 1. Problem and users

On a university campus, faults such as a leaking pipe, a broken air conditioner or a damaged desk
are usually reported by word of mouth. Reports get lost, nobody knows who is handling what, and the
person who reported the fault never hears back.

SOMRS gives each fault a record and a tracking number:

- **Reporters** (students and employees) submit a report with a title, description, location,
  category and an optional photo. They receive an ID and can check the status and its history at
  any time, without an account.
- **Staff** sign in with a password, see every report with filters by status and category, open
  the photo, and move a report from *Pending* to *In Progress* to *Resolved*. Every change is kept
  in a history table.

All data used in development and testing is test data.

![The report form](../docs/images/01-submit-form.png)

## 2. Architecture

![SOMRS architecture on AWS](architecture.svg)

The system runs on **one EC2 instance** in the public subnet of a custom VPC. Docker Compose runs a
PHP web container and a MySQL container on a private Docker network. MySQL has no published port and
writes its files to a **separate EBS volume**. Photos and database dumps go to a **private S3
bucket** through an S3 gateway endpoint. The instance gets temporary credentials from
**LabInstanceProfile**, so no access key exists anywhere.

| Requirement | Implementation | Evidence |
|---|---|---|
| R1 Compute | EC2 `t3.small`, Amazon Linux 2023, public subnet | Figure 1, site reachable from the Internet |
| R2 Network | VPC with public and private subnets, IGW, two route tables, S3 endpoint, security group | Figures 2 and 3, one allowed path and two blocked paths |
| R3 IAM | LabRole through the instance profile, IMDSv2, no keys | One allowed and one refused action |
| R4 Block storage | 10 GB EBS data volume on `/data`, snapshot, restore | Figures 4 and 5, restored data matched |
| R5 Object storage | Private S3, versioning, encryption, TLS-only, pre-signed URLs | Figure 6, version restore identical |
| R6 Containers | Two containers, health checks, restart policy, multi-stage build | 35/35 tests, failure drills |
| R7 Automation | AWS CLI and eight shell scripts | Full rebuild from scripts |
| R8 Operations and cost | CloudWatch, logs, two failure drills, three backup methods, cost table | Sections 8 and 11 |

## 3. Compute (R1)

| Item | Value | Reason |
|---|---|---|
| Instance type | `t3.small` (2 vCPU, 2 GB) | The two containers used about 385 MB; burstable and cheap |
| AMI | Amazon Linux 2023 (latest, looked up from SSM) | Maintained by AWS, no licence cost |
| Placement | `us-east-1a`, public subnet | A region the Learner Lab allows |
| Disks | 8 GB root (gp3) + 10 GB data (gp3) | System and Docker on one, database on the other |

`scripts/aws_provision.sh` creates the instance with the lab key pair, the instance profile and the
metadata options `HttpTokens=required` (IMDSv2) and `HttpPutResponseHopLimit=2`. The hop limit of 2
is needed because the PHP code runs inside a container, one network hop further from the instance
metadata service than the host.

`scripts/server_setup.sh` prepares the instance: it formats and mounts the data volume on `/data`
(only if the disk is blank) and adds it to `/etc/fstab` by UUID, installs Docker, Compose and Buildx,
writes `.env` with random passwords, and starts the containers.

![Figure 1: the instance running with both status checks passed](../docs/images/07-aws-ec2-running.png)

Monitoring: both EC2 status checks pass. CloudWatch showed a CPU peak of 65% while the images were
built and an average below 7% afterwards.

## 4. Network and security (R2)

| Resource | Value |
|---|---|
| VPC | 10.0.0.0/16, DNS hostnames enabled |
| Public subnet | 10.0.1.0/24, auto-assign public IP, route `0.0.0.0/0 → IGW` |
| Private subnet | 10.0.2.0/24, its own route table with **no** Internet route |
| S3 gateway endpoint | On both route tables, so S3 traffic stays on the AWS network at no cost |
| Security group | HTTP from anywhere, SSH from the team's IP (/32) only, nothing else |

A subnet is public or private only because of its route table. The private subnet is empty on
purpose: the instance needs the Internet to install packages, and a NAT gateway would cost money for
no current workload. It is the place for an internal tier later, such as a managed database.

The database is protected twice: the security group has no rule for 3306, and the MySQL container
publishes no port. The security group is stateful, so replies do not need outbound rules. The
network ACLs keep their default settings.

Paths tested from outside the VPC:

| Path | Expected | Result |
|---|---|---|
| Browser to the site | Allowed | Page loads, report saved |
| TCP 3306 to the instance | Blocked | Connection fails |
| SSH from an IP other than the team's | Blocked | Connection times out |

![Figure 2: public route table](../docs/images/08-aws-route-table.png)

![Figure 3: security group inbound rules (after the HTTPS change, 443 replaced 80)](../docs/images/09-aws-inbound-rules.png)

## 5. Identity and access (R3)

The Learner Lab does not allow creating IAM roles or policies, so the instance uses the provided
**LabInstanceProfile** (role `LabRole`). The AWS SDK in the web container asks the instance metadata
service for temporary credentials, which AWS rotates automatically. There is no access key in the
code, in `.env`, in the image or in Git.

| Principal | Needs | Source |
|---|---|---|
| Team | Build and manage resources | Lab session credentials, renewed every session |
| EC2 instance (web container) | Put and get objects in the bucket | LabRole through the instance profile |
| Staff browser | See one photo for 5 minutes | Pre-signed URL generated by the server |
| Reporter browser | Nothing in AWS | Not needed |

Tested: listing the bucket from the instance **succeeded**; creating an IAM user from the instance
was **denied**. LabRole allows more than SOMRS needs. With full IAM access we would create a role
whose policy allows `s3:PutObject` and `s3:GetObject` on this bucket's `reports/` and `backups/`
prefixes only.

## 6. Storage (R4 and R5)

**EBS.** MySQL writes to `/data/mysql` on the 10 GB gp3 volume, formatted XFS and mounted from
`/etc/fstab` with `nofail`. We compared three places for the data:

| Location | Container deleted | Instance stopped | Separate backup |
|---|---|---|---|
| Container filesystem | Lost | Kept | No |
| Docker named volume | Kept | Kept | No, it is on the root disk |
| **Separate EBS volume** | **Kept** | **Kept** | **Yes, snapshots** |

Tested: after deleting and recreating both containers all 7 reports were still present, and after
stopping and starting the instance all 3 reports present at that time were still there. A snapshot
of the volume was turned into a new volume, attached to the instance, and read by a temporary MySQL
container: the data matched.

![Figure 4: root and data volumes](../docs/images/10-aws-ebs-volumes.png)

![Figure 5: snapshot of the data volume](../docs/images/11-aws-ebs-snapshot.png)

**S3.** The bucket blocks all public access (4 of 4 settings), has versioning and default AES-256
encryption, and a bucket policy that denies any request without TLS. Photos get random 32-character
names and live under `reports/`; database dumps live under `backups/`. MySQL stores only the photo
name.

Staff see a photo through a **pre-signed URL valid for 300 seconds**. Without a signature, S3 answers
403. Versioning was tested by uploading a corrupt file over a photo with the same key and restoring
the previous version: the restored file was byte-identical to the original.

![Figure 6: objects in the bucket](../docs/images/12-aws-s3-objects.png)

## 7. Containers (R6)

| | somrs-web | somrs-db |
|---|---|---|
| Image | PHP 8.3 + Apache, multi-stage | MySQL 8.0 |
| Address | 172.20.0.10 | 172.20.0.11 |
| Published port | 80 (443 through Caddy after the bonus) | None |
| Health check | `health.php` queries the database | `mysqladmin ping` |
| Restart policy | `unless-stopped` | `unless-stopped` |

The web container starts only when the database is **healthy** (`depends_on: condition:
service_healthy`), and its own health check fails if it cannot reach MySQL, so "healthy" means both
work together.

The web image uses a **two-stage build**: a Composer stage installs the AWS SDK, and the final stage
copies only `vendor/`. Measured size: 659 MB single-stage, **574 MB** two-stage (13% smaller), with no
Composer or Git in the final image. Copying the dependency files before the source code keeps the
dependency layer cached: rebuilding after a page change took 1 second instead of 30.6.

The web application validates every field on the server (title and location up to 150 characters,
one of six categories, JPEG or PNG up to 5 MB checked by content, not by extension), uses prepared
statements for every query, escapes all output, and saves a report and its first history row in one
transaction. The staff password is read from `.env`.

## 8. Automation, operations and recovery (R7 and R8)

| Script | Purpose |
|---|---|
| `aws_provision.sh` | Build the VPC, subnets, IGW, route tables, S3 endpoint, security group, bucket and instance |
| `deploy.sh` | Copy the project to the instance and run `server_setup.sh`; optional restore of a backup |
| `server_setup.sh` | Mount `/data`, install Docker, write `.env`, start the containers |
| `lab_start.sh` | Start the instance in a new lab session, update the SSH rule to the current IP |
| `local_backup.sh` | Copy the database dump and photos to the laptop |
| `backup.sh` | `mysqldump` to `s3://<bucket>/backups/` |
| `restore_test.sh` | Restore the newest dump into a temporary container and check it |
| `acceptance_test.sh` | Run every check against the live site |

The scripts use `set -euo pipefail`, stop on the first error, and contain no credentials.

**Failure drills.**

1. We killed the web process. Docker restarted the container by itself; the site was back in
   **1.6 seconds**.
2. We stopped the database container with `docker stop`. The site hung, `docker ps` showed the
   stopped container, and `docker start somrs-db` brought it back in **1.4 seconds**. It did not
   restart by itself because `unless-stopped` respects a deliberate stop.

**Backups.** Three methods, each restored at least once:

| Method | Protects against | Restore test |
|---|---|---|
| EBS snapshot | Loss of the volume | New volume from the snapshot, same data |
| `mysqldump` in S3 | Deleted or corrupted rows | Restored into a temporary MySQL container |
| S3 versioning | Overwritten or deleted photos | Previous version restored, identical |

## 9. Design decisions

| Decision | Options compared | Choice and evidence |
|---|---|---|
| Where to store photos | S3 / instance disk / database BLOB | **S3**: private, versioned, pre-signed URLs; the database stays small |
| Database | MySQL container / Amazon RDS | **Container**: no hourly charge and the course requires containers. RDS is the right choice for production |
| Web image build | Single stage / two stages | **Two stages**: 574 MB instead of 659 MB, no build tools in the final image |

## 10. Testing

`scripts/acceptance_test.sh` runs against the live site and prints one PASS or FAIL line per check.
The core project has **35 checks**: 35 passed on 11 December 2026. After the MCP bonus the script has
45 checks, and the latest run on 18 December 2026 passed 45 of 45, including all 35 core checks
(`docs/acceptance_test_2026-12-18.txt`).

| Group | Checks | Examples |
|---|---|---|
| Normal use | 8 | Submit with and without a photo, staff sign-in, status visible to the reporter, history, filters |
| Invalid input | 6 | Empty title, unknown category, non-image named `.png`, 5.5 MB and 9 MB photos rejected and not saved |
| Attacks and access | 6 | `<script>` in a title shown escaped, SQL injection in the ID finds nothing, staff page and status change require login |
| Photos and S3 | 7 | Pre-signed URL 200 and lifetime 300 s, unsigned 403, versioning, encryption, 4/4 public blocks, HTTP denied |
| Network | 4 | 3306 closed, only two inbound ports, SSH not open to all, private subnet without an Internet route |
| Data and keys | 4 | MySQL data on `/data`, no AWS keys in the container, healthy and all reports kept after `down`/`up` |

The eight required tests T1 to T8 (reachability, container cooperation, persistence, storage
protection, recovery, security, automation and failure) are all covered by the checks above, the
failure drills and the backup restores.

## 11. Cost

Monthly estimate if everything ran 24 hours a day, at AWS on-demand prices for us-east-1:

| Item | Basis | Monthly |
|---|---|---|
| EC2 `t3.small` | $0.0208 per hour × 730 | $15.18 |
| Public IPv4 address | $0.005 per hour × 730 | $3.65 |
| EBS gp3 (8 + 10 GB) and snapshots | $0.08 per GB-month, snapshots of used blocks | $1.69 |
| S3 (photos and dumps, under 1 GB) | Storage and requests | $0.10 |
| **Total** | | **$20.62** |

In practice the Learner Lab stops the instance at the end of each session, so compute is charged
only for the hours used. EBS volumes, snapshots and old S3 versions are charged even while the
instance is stopped. We avoided the two largest optional costs: a NAT gateway and an Elastic IP.

## 12. Limitations

| Limitation | Effect | Improvement |
|---|---|---|
| One instance | It is a single point of failure | Two instances in two AZs behind a load balancer, database on RDS Multi-AZ |
| Sequential report IDs | Anyone can read another report's text and status (not its photo) | Random public IDs |
| One shared staff password | No record of which person changed what | One account per staff member |
| No sign-in rate limit | Password guessing is possible | Lock out after repeated failures |
| Manual backups | A forgotten backup means no recent copy | Scheduled `backup.sh` and AWS Backup for snapshots |
| LabRole is broader than needed | More access than the app requires | A bucket-scoped role (not allowed in the lab) |
| No HTTPS in the core project | Passwords crossed the network in clear text | Fixed by the bonus: Caddy with a Let's Encrypt certificate, port 80 closed |

## 13. References

- AWS documentation: Amazon VPC user guide, EC2 instance metadata service (IMDSv2), EBS volumes and snapshots, S3 versioning, S3 Block Public Access, S3 pre-signed URLs.
- Docker documentation: Compose file reference (health checks, `depends_on`, restart policies), multi-stage builds.
- MySQL 8.0 reference manual: `mysqldump`, InnoDB transactions.
- PHP manual: PDO prepared statements, `htmlspecialchars`, `finfo`.
- AWS Pricing for EC2, EBS, S3 and public IPv4 (us-east-1).

## Appendix A: team contributions

| Member | Lead area |
|---|---|
| Youssef Barakat | Solution architecture and research |
| Ahmed Elhagary | AWS compute and networking |
| Mohamed Alaa | IAM and storage |
| Ahmed Dwedar | Docker and deployment |
| Mahmoud Hossam | AWS CLI, automation and cost |
| Mohamed Ahmed | Testing and documentation |

## Appendix B: AI-use declaration

We used **Claude Code (Anthropic)** throughout the project. It wrote most of the application code,
the Dockerfiles and Compose files, and the shell scripts; it helped with the AWS setup commands and
the acceptance tests; and it drafted documentation, including this report.

The team chose the problem, the architecture and the services, ran every command against our AWS
account, checked the results, and took the screenshots and measurements quoted here. Every number in
this report comes from a test or a measurement we ran. Each member can explain and reproduce the part
listed against their name in Appendix A.
