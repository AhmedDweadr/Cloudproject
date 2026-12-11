#!/usr/bin/env bash
# Run on the EC2: mysqldump of the somrs DB -> s3://$S3_BUCKET/backups/
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a
F=/tmp/somrs-$(date +%F-%H%M%S).sql
docker exec somrs-db sh -c 'mysqldump -uroot -p"$MYSQL_ROOT_PASSWORD" --single-transaction --routines somrs' > "$F"
aws s3 cp "$F" "s3://$S3_BUCKET/backups/$(basename "$F")" --region "${AWS_REGION:-us-east-1}"
rm -f "$F"
