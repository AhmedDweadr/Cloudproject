#!/usr/bin/env bash
# Run on the EC2: restore the newest S3 dump into a FRESH temporary db container and count rows.
# Usage: scripts/restore_test.sh [s3-key]   (default: newest under backups/)
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a
R=${AWS_REGION:-us-east-1}
KEY=${1:-$(aws s3 ls "s3://$S3_BUCKET/backups/" --region $R | awk 'NF>3{print $4}' | grep '\.sql$' | sort | tail -1)}
echo "restoring: $KEY"
aws s3 cp "s3://$S3_BUCKET/backups/${KEY#backups/}" /tmp/restore.sql --region $R
docker rm -f somrs-db-restore >/dev/null 2>&1 || true
docker run -d --name somrs-db-restore -e MYSQL_ROOT_PASSWORD=restoretest -e MYSQL_DATABASE=somrs somrs-db >/dev/null
for i in $(seq 1 60); do docker exec somrs-db-restore mysqladmin ping -h 127.0.0.1 -uroot -prestoretest --silent 2>/dev/null && break; sleep 3; done
sleep 3
docker exec -i somrs-db-restore mysql -uroot -prestoretest somrs < /tmp/restore.sql
docker exec somrs-db-restore mysql -uroot -prestoretest somrs -e "SELECT COUNT(*) AS reports_restored FROM reports; SELECT COUNT(*) AS history_restored FROM status_history;"
docker rm -f somrs-db-restore >/dev/null; rm -f /tmp/restore.sql
echo "restore test OK (temporary container removed)"
