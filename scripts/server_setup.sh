#!/usr/bin/env bash
# Run ON the EC2 instance (deploy.sh does this for you). Safe to run again.
# 1) mounts the data volume on /data   2) installs Docker + Compose + Buildx
# 3) creates .env with random passwords 4) builds and starts the containers
# Usage: scripts/server_setup.sh <s3-bucket>
set -euo pipefail
BUCKET=${1:?usage: scripts/server_setup.sh <s3-bucket>}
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
WEB_PORT=80
S3_BUCKET=$BUCKET
AWS_REGION=us-east-1
EOT
  echo "created .env (read the staff password with: grep STAFF ~/somrs/.env)"
else
  echo ".env already exists, kept"
fi

echo "== Containers"
sudo docker compose -f compose.yaml -f compose.prod.yaml up -d --build
for _ in $(seq 1 60); do
  [ "$(curl -s -m 4 localhost/health.php || true)" = ok ] && { echo "SITE OK"; exit 0; }
  sleep 5
done
echo "ERROR: site did not become healthy"; sudo docker ps -a; exit 1
