# SOMRS: Smart Organization Maintenance Reporting System

CSE363 Cloud Computing project, Alamein International University.

People report a maintenance problem with an optional photo and follow it by ID. Staff sign in, review reports and change their status, alone or with an AI assistant. The system runs as Docker containers on one AWS EC2 instance.

```
Browser, Claude, Codex -> Internet Gateway -> EC2 (public subnet, only 443 and SSH open)
                                 |-- somrs-caddy  HTTPS reverse proxy     172.20.0.14 (ports 80, 443)
                                 |-- somrs-web    PHP 8.3 + Apache        172.20.0.10
                                 |-- somrs-mcp    MCP server (bonus)      172.20.0.12
                                 |-- somrs-agent  AI agent (bonus)        172.20.0.13
                                 |-- somrs-db     MySQL 8.0               172.20.0.11 (not published)
                                 |     `-- /data/mysql on a separate EBS volume
                                 `-- photos and backups -> private S3 bucket (through LabRole)
```

The AI agent and MCP server are a separate bonus, documented in [`bonus_mcp/README.md`](bonus_mcp/README.md) with its own report. Azure is a separate project and is not part of this repository.

## Team

| Member | Lead area |
|---|---|
| Youssef Barakat | Solution architecture and research |
| Ahmed Elhagary | AWS compute and networking |
| Mohamed Alaa | IAM and storage |
| Ahmed Dwedar | Docker and deployment |
| Mahmoud Hossam | AWS CLI, automation and cost |
| Mohamed Ahmed | Testing and documentation |

## Contents

| Path | What it is |
|---|---|
| `compose.yaml` | The services, their network, health checks and restart policy |
| `compose.prod.yaml` | EC2 changes: MySQL data on the EBS volume |
| `frontend/`, `db/` | Dockerfiles, PHP pages, the internal JSON API, database schema |
| `bonus_mcp/` | **MCP bonus**: MCP server, AI agent, bonus guide and bonus report |
| `caddy/` | HTTPS reverse proxy (added with the MCP bonus) |
| `report/` | Project report (PDF and its Markdown source) |
| `scripts/` | AWS, deployment, backup and test scripts |
| `docs/` | Screenshots, test results and sample logs |
| `.env.example` | Settings to copy to `.env`, with notes for the EC2 server at the end |

## Prerequisites

- **Local:** Docker Engine with Compose v2 or newer.
- **AWS:** an AWS Academy Learner Lab session, AWS CLI v2 with the lab credentials in `~/.aws/credentials`, the lab key saved as `~/.ssh/labsuser.pem` (mode 400), plus `ssh`, `rsync` and `curl`.

## Run locally

```bash
cp .env.example .env
docker compose up -d --build
docker compose ps        # both services should be healthy
```

Open http://localhost:8080. The MCP endpoint is http://localhost:8080/mcp. The staff password is `STAFF_PASSWORD` in `.env`. Without `S3_BUCKET`, photos stay on the local disk.

Stop with `docker compose down`. Add `-v` to also delete the local data.

## Deploy on AWS

```bash
# 1. Build the VPC, security group, bucket and EC2 instance (about 2 minutes)
SSH_CIDR=$(curl -s https://checkip.amazonaws.com)/32 scripts/aws_provision.sh

# 2. Copy the project, prepare the server and start the containers
scripts/deploy.sh
```

Step 1 creates new resources and writes their IDs to `scripts/aws_resources.env`. Run it only when they do not exist yet. Step 2 can be repeated after every code change. It prints `READY: http://<public-ip>`.

`server_setup.sh` creates the server's `.env` with random passwords. Read the staff password with `grep STAFF ~/somrs/.env` on the server.

### Every new lab session

Ending a session stops the instance but keeps its data. The public IP changes.

```bash
scripts/lab_start.sh       # start the instance, allow SSH from you, print the new address
scripts/local_backup.sh    # before ending: save the database and photos to backups/
```

## Scripts

| Script | Runs on | Input | Result |
|---|---|---|---|
| `aws_provision.sh` | Your computer | `SSH_CIDR` | AWS resources created |
| `deploy.sh` | Your computer | Optional `--restore backups/<date>` | Site running; `--restore` **replaces the database** |
| `server_setup.sh` | EC2 | Bucket name | `/data`, Docker, `.env` and containers ready |
| `lab_start.sh` | Your computer | None | Instance started, new address printed |
| `local_backup.sh` | Your computer | None | `backups/<date>/` |
| `backup.sh` | EC2 | None | Database dump in S3 under `backups/` |
| `restore_test.sh` | EC2 | Optional S3 key | Newest dump restored into a temporary container |
| `acceptance_test.sh` | Your computer | `scripts/duckdns.env` | 45 PASS/FAIL checks |
| `dns_update.sh` (MCP bonus) | Your computer | IP | DuckDNS subdomain points at the instance (called by `deploy.sh` and `lab_start.sh`) |
| `enable_https.sh` (MCP bonus) | Your computer | None | Security group: 443 open, 80 closed (once, for a stack built before the bonus) |
| `demo_check.sh` (MCP bonus) | Your computer | None | 21 read-only checks before a live demo: lab, DNS, HTTPS, port 80 closed, MCP 401, demo tokens, containers, server settings |
| `set_llm.sh` (MCP bonus) | Your computer | Asks for URL, model, key | LLM settings stored in the server's `.env`, agent restarted |
| `migrate.sh` (MCP bonus) | Where `somrs-db` runs | None | Bonus schema changes applied to an existing database |
| `token.sh` (MCP bonus) | Where `somrs-db` runs | `create`, `revoke`, `list` | MCP tokens created, revoked or listed |

No script contains credentials.

## Test

```bash
scripts/acceptance_test.sh
```

It runs 45 checks on the live site: both workflows, bad input, access control, network rules, S3 protection, persistence, and for the bonus: the TLS certificate, port 80 closed, MCP token rejection, the tool list, read-only enforcement and token revocation. It adds three test reports, creates and revokes one read-only token, and restarts the containers once, so do not run it during a demonstration. Latest live result: 45 passed, 0 failed on 2026-12-18 ([details](docs/acceptance_test_2026-12-18.txt)).

## Troubleshooting

| Problem | What to do |
|---|---|
| The site does not open | Use `https://somrs-aiu.duckdns.org`. The IP changes after every stop/start: run `scripts/lab_start.sh`, which also updates DNS |
| `credentials missing or expired` | Copy new ones from AWS Details in the lab |
| SSH times out | Your own IP changed: `scripts/lab_start.sh` updates the rule |
| A container is not healthy | On EC2: `docker ps -a`, then `docker logs --tail 30 somrs-web` or `somrs-db` |
| The database was stopped by hand | On EC2: `docker start somrs-db`. Pages hang until it is back |
| `Could not save the photo` | Check that LabInstanceProfile is attached, the metadata hop limit is 2 and `S3_BUCKET` is correct |

## Teardown

Run this only after grading: it deletes all data. The full sequence has not been run yet, because the site is needed for the demonstration.

```bash
export AWS_DEFAULT_REGION=us-east-1
source scripts/aws_resources.env
aws ec2 terminate-instances --instance-ids $INSTANCE
aws ec2 wait instance-terminated --instance-ids $INSTANCE
aws ec2 describe-volumes --query 'Volumes[].VolumeId'                           # delete any that remain
aws ec2 describe-snapshots --owner-ids self --query 'Snapshots[].SnapshotId'    # delete each one
aws ec2 delete-vpc-endpoints --vpc-endpoint-ids $VPCE
aws ec2 delete-security-group --group-id $SG
aws ec2 delete-subnet --subnet-id $PUB
aws ec2 delete-subnet --subnet-id $PRIV
aws ec2 delete-route-table --route-table-id $PUBRT
aws ec2 delete-route-table --route-table-id $PRIVRT
aws ec2 detach-internet-gateway --internet-gateway-id $IGW --vpc-id $VPC
aws ec2 delete-internet-gateway --internet-gateway-id $IGW
aws ec2 delete-vpc --vpc-id $VPC
```

Then open the bucket in the S3 console, choose **Empty** (this includes old versions) and **Delete**.

## Known limitations

- One instance: if it stops, the site is down.
- Report IDs are sequential, so anyone can read another report's text and status. Photos stay private.
- One shared staff password.
- Backups are started by hand.

## Report and AI assistance

The project report is [`report/SOMRS_Report.pdf`](report/SOMRS_Report.pdf).

Claude Code (Anthropic) was used extensively for the code, scripts, AWS setup, tests and documentation. The full declaration is in Appendix B of the report.
