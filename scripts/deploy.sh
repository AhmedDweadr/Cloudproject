#!/usr/bin/env bash
# Run on YOUR computer: copy the project to the EC2 instance and start it.
# Usage:
#   scripts/deploy.sh                        deploy or update the code
#   scripts/deploy.sh --restore backups/X    also load that backup (REPLACES the database)
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/aws_resources.env
export AWS_DEFAULT_REGION=us-east-1
KEY=${KEY:-$HOME/.ssh/labsuser.pem}
BK=""
if [ "${1:-}" = --restore ]; then
  BK=${2:?usage: scripts/deploy.sh --restore backups/<date>}
  [ -f "$BK/somrs.sql" ] || { echo "ERROR: $BK/somrs.sql not found"; exit 1; }
fi
O=(-i "$KEY" -o ConnectTimeout=15 -o StrictHostKeyChecking=accept-new -o LogLevel=ERROR)
H=ec2-user@$PUBLIC_IP

# A new instance needs a minute before SSH answers.
for i in $(seq 1 20); do ssh "${O[@]}" "$H" true 2>/dev/null && break; [ "$i" = 20 ] && { echo "ERROR: cannot SSH to $PUBLIC_IP"; exit 1; }; sleep 6; done
ssh "${O[@]}" "$H" 'command -v rsync >/dev/null || sudo dnf install -y -q rsync'
rsync -az --exclude .env --exclude .git --exclude backups/ --exclude data/ --exclude docs/ --exclude '*.pem' -e "ssh ${O[*]}" ./ "$H:somrs/"
ssh "${O[@]}" "$H" "rm -f ~/somrs/docker-compose.yml ~/somrs/docker-compose.prod.yml; ~/somrs/scripts/server_setup.sh '$BUCKET'"

if [ -n "$BK" ]; then
  echo "== Restoring $BK"
  ssh "${O[@]}" "$H" "sudo docker exec -i somrs-db sh -c 'mysql -uroot -p\"\$MYSQL_ROOT_PASSWORD\" somrs' 2>/dev/null" < "$BK/somrs.sql"
  aws s3 sync "$BK/reports" "s3://$BUCKET/reports" --only-show-errors
fi
echo "READY: http://$PUBLIC_IP"
