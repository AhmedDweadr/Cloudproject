#!/usr/bin/env bash
# Run on YOUR computer before ending a lab session.
# Saves the database and the photos to backups/<date>/ on this computer, plus an EBS-independent copy of the server's .env.
# Never commit backups/ (it is in .gitignore): it contains passwords.
# Usage: scripts/local_backup.sh
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
source scripts/aws_resources.env
export AWS_DEFAULT_REGION=us-east-1
KEY=${KEY:-$HOME/.ssh/labsuser.pem}
FINAL=backups/$(date +%F-%H%M%S)
mkdir -p backups; D=$(mktemp -d backups/.partial-XXXXXX); trap 'rm -rf "$D"' EXIT   # a failed run leaves nothing behind
S=(ssh -i "$KEY" -o ConnectTimeout=15 -o LogLevel=ERROR "ec2-user@$PUBLIC_IP")
"${S[@]}" true 2>/dev/null || { echo "ERROR: cannot SSH to $PUBLIC_IP. Your own IP probably changed or the server is stopped: run scripts/lab_start.sh first."; exit 1; }
"${S[@]}" "docker exec somrs-db sh -c 'mysqldump -uroot -p\"\$MYSQL_ROOT_PASSWORD\" --single-transaction --routines somrs' 2>/dev/null" > "$D/somrs.sql"
tail -1 "$D/somrs.sql" | grep -q 'Dump completed' || { echo "ERROR: database dump is incomplete"; exit 1; }
"${S[@]}" 'cat ~/somrs/.env' > "$D/server.env"
aws s3 sync "s3://$BUCKET/reports" "$D/reports" --only-show-errors
mv "$D" "$FINAL"; D=$FINAL; trap - EXIT
echo "Saved to $D ($(grep -c '^INSERT' "$D/somrs.sql" || true) tables with data, $(find "$D/reports" -name '*.png' -o -name '*.jpg' | wc -l) photos)"
