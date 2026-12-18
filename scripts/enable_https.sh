#!/usr/bin/env bash
# Run on YOUR computer once, for a stack built before the AI/MCP bonus.
# Security group: open 443 to everyone and close 80, so only HTTPS (and SSH from your IP) is reachable.
# Caddy gets its certificate over port 443 (TLS-ALPN challenge), so port 80 is not needed.
# Usage: scripts/enable_https.sh
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/aws_resources.env
export AWS_DEFAULT_REGION=us-east-1
# Prints how many rules open this port to the whole internet (0 or 1).
has() { aws ec2 describe-security-groups --group-ids "$SG" --query "SecurityGroups[0].IpPermissions[?FromPort==\`$1\`].IpRanges[].CidrIp" --output text | tr '\t' '\n' | grep -cx '0.0.0.0/0' || true; }
if [ "$(has 443)" = 0 ]; then
  aws ec2 authorize-security-group-ingress --group-id "$SG" --ip-permissions "IpProtocol=tcp,FromPort=443,ToPort=443,IpRanges=[{CidrIp=0.0.0.0/0,Description=HTTPS}]" >/dev/null
  echo "opened 443"
fi
if [ "$(has 80)" != 0 ]; then
  aws ec2 revoke-security-group-ingress --group-id "$SG" --protocol tcp --port 80 --cidr 0.0.0.0/0 >/dev/null
  echo "closed 80"
fi
aws ec2 describe-security-groups --group-ids "$SG" --query 'SecurityGroups[0].IpPermissions[].[FromPort,IpRanges[0].CidrIp]' --output text
