#!/usr/bin/env bash
# Run ON the EC2 instance (deploy.sh does this for you). Safe to run again.
# 1) mounts the data volume on /data   2) installs Docker + Compose + Buildx
# 3) creates .env with random passwords 4) builds and starts the containers
# 5) applies schema changes and creates the AI agent's API tokens
# Usage: scripts/server_setup.sh <s3-bucket> [domain]
#   domain: e.g. somrs-aiu.duckdns.org. Caddy then serves HTTPS on 443 with a Let's Encrypt
#   certificate. Without it the site is plain HTTP on port 80.
set -euo pipefail
BUCKET=${1:?usage: scripts/server_setup.sh <s3-bucket> [domain]}
DOMAIN=${2:-}
[[ -z "$DOMAIN" || "$DOMAIN" =~ ^[a-z0-9.-]+$ ]] || { echo "ERROR: bad domain '$DOMAIN'"; exit 1; }
cd "$(dirname "$0")/.."
COMPOSE_V=v5.8.1
BUILDX_V=v0.39.1

echo "== Data volume on /data"
if ! mountpoint -q /data; then
  ROOT=$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" | head -1)
  mapfile -t DISKS < <(lsblk -dnpo NAME,TYPE | awk '$2=="disk"{print $1}' | grep -vx "/dev/$ROOT" || true)
  [ "${#DISKS[@]}" -eq 1 ] || { echo "ERROR: expected exactly one data disk, found ${#DISKS[@]}: ${DISKS[*]:-none}"; exit 1; }
  D=${DISKS[0]}
  # Format only a blank disk: no filesystem signature and no partitions.
  if [ -z "$(sudo wipefs -n "$D")" ] && [ "$(lsblk -no NAME "$D" | wc -l)" -eq 1 ]; then sudo mkfs.xfs "$D"; fi
  UUID=$(sudo blkid -s UUID -o value "$D")
  sudo mkdir -p /data
  grep -q "$UUID" /etc/fstab || echo "UUID=$UUID /data xfs defaults,nofail 0 2" | sudo tee -a /etc/fstab >/dev/null
  sudo mount /data
fi
mountpoint -q /data || { echo "ERROR: /data is not mounted"; exit 1; }
sudo mkdir -p /data/mysql

echo "== Docker"
command -v docker >/dev/null || sudo dnf install -y -q docker
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"
P=/usr/local/lib/docker/cli-plugins; sudo mkdir -p $P
[ -x $P/docker-compose ] || { sudo curl -fsSL "https://github.com/docker/compose/releases/download/$COMPOSE_V/docker-compose-linux-x86_64" -o $P/docker-compose; sudo chmod +x $P/docker-compose; }
[ -x $P/docker-buildx ] || { sudo curl -fsSL "https://github.com/docker/buildx/releases/download/$BUILDX_V/buildx-$BUILDX_V.linux-amd64" -o $P/docker-buildx; sudo chmod +x $P/docker-buildx; }

echo "== Settings"
if [ ! -f .env ]; then
  umask 077
  cat > .env <<EOT
MYSQL_ROOT_PASSWORD=$(openssl rand -hex 16)
MYSQL_DATABASE=somrs
MYSQL_USER=somrs_user
MYSQL_PASSWORD=$(openssl rand -hex 16)
STAFF_PASSWORD=$(openssl rand -hex 6)
S3_BUCKET=$BUCKET
AWS_REGION=us-east-1
EOT
  echo "created .env (read the staff password with: grep STAFF ~/somrs/.env)"
else
  echo ".env already exists, kept"
fi
# Settings added for the AI agent and MCP bonus. Existing values are kept.
setenv() { grep -q "^$1=" .env || echo "$1=$2" >> .env; }
setenv HTTP_PORT 80
setenv HTTPS_PORT 443
setenv SITE_ADDRESS :80
setenv LLM_BASE_URL ""
setenv LLM_MODEL ""
setenv LLM_API_KEY ""
if [ -n "$DOMAIN" ]; then sed -i "s|^SITE_ADDRESS=.*|SITE_ADDRESS=$DOMAIN|" .env; fi

echo "== Containers"
C="sudo docker compose -f compose.yaml -f compose.prod.yaml"
$C up -d --build
healthy() { [ "$(sudo docker inspect -f '{{.State.Health.Status}}' "$1" 2>/dev/null)" = healthy ]; }
for _ in $(seq 1 60); do healthy somrs-web && break; sleep 5; done
healthy somrs-web || { echo "ERROR: site did not become healthy"; sudo docker ps -a; exit 1; }
echo "SITE OK"

echo "== Schema and agent tokens"
DOCKER="sudo docker" scripts/migrate.sh
# The in-app agent gets two tokens: read-only by default, staff only when "allow changes" is ticked.
# A new token first revokes any older one of the same principal (e.g. brought back by a restore).
NEW=0
agent_token() {   # <ENV_NAME> <principal> <role>
  grep -q "^$1=[a-f0-9]\{64\}$" .env && return 0
  DOCKER="sudo docker" scripts/token.sh revoke "$2" >/dev/null
  local t; t=$(DOCKER="sudo docker" scripts/token.sh create "$2" "$3" | tail -1)
  [[ "$t" =~ ^[a-f0-9]{64}$ ]] || { echo "ERROR: could not create the $2 token"; exit 1; }
  sed -i "/^$1=/d" .env; echo "$1=$t" >> .env; NEW=1
}
agent_token AGENT_READONLY_TOKEN agent-readonly readonly
agent_token AGENT_STAFF_TOKEN agent-staff staff
# Secret the web container sends to the agent, so nothing else on the Docker network can use it.
grep -q '^AGENT_SHARED_SECRET=.' .env || { sed -i '/^AGENT_SHARED_SECRET=/d' .env; echo "AGENT_SHARED_SECRET=$(openssl rand -hex 32)" >> .env; NEW=1; }
if [ "$NEW" = 1 ]; then $C up -d web agent >/dev/null; fi
for _ in $(seq 1 30); do healthy somrs-mcp && healthy somrs-agent && break; sleep 4; done
healthy somrs-mcp && healthy somrs-agent || { echo "ERROR: mcp or agent not healthy"; sudo docker ps -a; exit 1; }
# The public entry point: Caddy must serve the site over HTTPS with a real certificate.
SITE=$(grep '^SITE_ADDRESS=' .env | cut -d= -f2)
if [ "$SITE" != ":80" ]; then
  for _ in $(seq 1 36); do
    [ "$(curl -s -m 5 --resolve "$SITE:443:127.0.0.1" "https://$SITE/health.php" || true)" = ok ] && break; sleep 5
  done
  [ "$(curl -s -m 5 --resolve "$SITE:443:127.0.0.1" "https://$SITE/health.php" || true)" = ok ] || {
    echo "ERROR: https://$SITE does not answer with a valid certificate. DNS must point at this server and 443 must be open."
    sudo docker logs --tail 15 somrs-caddy; exit 1; }
  echo "HTTPS OK: https://$SITE"
fi
grep -q '^LLM_API_KEY=.' .env || echo "NOTE: no LLM key yet. From your computer run scripts/set_llm.sh"
echo "ALL OK"
