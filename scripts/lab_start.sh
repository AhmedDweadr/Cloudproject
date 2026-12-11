#!/usr/bin/env bash
# Run on YOUR computer at the start of every Learner Lab session.
# Needs: fresh credentials in ~/.aws/credentials (Start Lab > AWS Details > Show).
# It starts the existing EC2 instance, allows SSH from your current IP,
# waits for the site, and prints the new address.
# Usage: scripts/lab_start.sh
set -euo pipefail
cd "$(dirname "$0")/.."
ENVF=scripts/aws_resources.env
source "$ENVF"
export AWS_DEFAULT_REGION=us-east-1

aws sts get-caller-identity >/dev/null 2>&1 || { echo "ERROR: credentials missing or expired. Copy new ones from AWS Details."; exit 1; }
STATE=$(aws ec2 describe-instances --instance-ids "$INSTANCE" --query 'Reservations[0].Instances[0].State.Name' --output text 2>/dev/null || echo missing)
case "$STATE" in
  running) ;;
  stopping) aws ec2 wait instance-stopped --instance-ids "$INSTANCE"; aws ec2 start-instances --instance-ids "$INSTANCE" >/dev/null ;;
  stopped|pending) aws ec2 start-instances --instance-ids "$INSTANCE" >/dev/null ;;
  *) echo "ERROR: instance $INSTANCE is $STATE. The lab was reset: the server must be rebuilt from scripts/aws_provision.sh and backups/."; exit 1 ;;
esac
aws ec2 wait instance-running --instance-ids "$INSTANCE"
IP=$(aws ec2 describe-instances --instance-ids "$INSTANCE" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
sed -i "s/^PUBLIC_IP=.*/PUBLIC_IP=$IP/" "$ENVF"

# Allow SSH from this computer only (your home IP can change between sessions).
ME=$(curl -fsS -m 10 https://checkip.amazonaws.com)/32
OLD=$(aws ec2 describe-security-groups --group-ids "$SG" --query 'SecurityGroups[0].IpPermissions[?FromPort==`22`].IpRanges[].CidrIp' --output text)
if [ "$OLD" != "$ME" ]; then
  for c in $OLD; do aws ec2 revoke-security-group-ingress --group-id "$SG" --protocol tcp --port 22 --cidr "$c" >/dev/null; done
  aws ec2 authorize-security-group-ingress --group-id "$SG" --protocol tcp --port 22 --cidr "$ME" >/dev/null
  echo "SSH rule updated for your current IP"
fi

echo "Waiting for the site (containers start by themselves)..."
for _ in $(seq 1 60); do
  [ "$(curl -s -m 4 "http://$IP/health.php" || true)" = ok ] && { echo "READY: http://$IP"; exit 0; }
  sleep 5
done
echo "ERROR: instance is up at $IP but the site did not answer. Check: ssh -i ~/.ssh/labsuser.pem ec2-user@$IP 'docker ps -a'"
exit 1
