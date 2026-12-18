#!/usr/bin/env bash
# Run on YOUR computer about 15 minutes before a live demo, after scripts/lab_start.sh.
# Read-only: it checks that everything the demo needs works, and changes nothing.
# Usage: scripts/demo_check.sh
cd "$(dirname "$0")/.."
source scripts/aws_resources.env
export AWS_DEFAULT_REGION=us-east-1
KEY=${KEY:-$HOME/.ssh/labsuser.pem}
P=0; F=0
ok()   { P=$((P+1)); printf '  OK    %s\n' "$1"; }
bad()  { F=$((F+1)); printf '  FAIL  %s  -> %s\n' "$1" "$2"; }
chk()  { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1" "${4:-expected '$2', got '$3'}"; fi; }

echo "== AWS"
if aws sts get-caller-identity >/dev/null 2>&1; then ok "Lab credentials valid"; else bad "Lab credentials valid" "copy new ones from AWS Details into ~/.aws/credentials"; fi
STATE=$(aws ec2 describe-instances --instance-ids "$INSTANCE" --query 'Reservations[0].Instances[0].[State.Name,PublicIpAddress]' --output text 2>/dev/null)
chk "Instance running" running "${STATE%%[[:space:]]*}" "run scripts/lab_start.sh"
IP=${STATE##*[[:space:]]}
chk "aws_resources.env has the current IP" "$IP" "$PUBLIC_IP" "run scripts/lab_start.sh"
PORTS=$(aws ec2 describe-security-groups --group-ids "$SG" --query 'SecurityGroups[0].IpPermissions[].FromPort' --output text 2>/dev/null | tr '\t' '\n' | sort -n | xargs)
chk "Security group opens only 22 and 443" "22 443" "$PORTS"

echo "== Domain and HTTPS"
[ -f scripts/duckdns.env ] && source scripts/duckdns.env
D=${DUCKDNS_SUBDOMAIN:-missing}.duckdns.org; U=https://$D
chk "DNS $D points at the instance" "$IP" "$(getent hosts "$D" | awk '{print $1; exit}')" "run scripts/lab_start.sh, then wait a minute"
chk "Site healthy over HTTPS" ok "$(curl -s -m 10 "$U/health.php")"
chk "Certificate valid" 0 "$(curl -s -m 10 -o /dev/null -w '%{ssl_verify_result}' "$U/")"
chk "Port 80 closed" closed "$(timeout 5 bash -c "</dev/tcp/$IP/80" 2>/dev/null && echo open || echo closed)"

echo "== MCP"
chk "MCP rejects a request without a token" 401 "$(curl -s -m 10 -o /dev/null -w '%{http_code}' -X POST "$U/mcp")"
for f in ~/somrs-claude-token.txt ~/somrs-codex-token.txt; do
  [ -f "$f" ] || { bad "Token file $(basename "$f")" "missing: create one with scripts/token.sh"; continue; }
  N=$(curl -s -m 15 -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
      -H 'Mcp-Protocol-Version: 2025-06-18' -H "Authorization: $(cat "$f")" \
      -d '{"jsonrpc":"2.0","id":1,"method":"tools/list"}' "$U/mcp" | grep -oE '"name": ?"[a-z_]+"' | wc -l)
  chk "Token in $(basename "$f") works (4 tools)" 4 "$N" "token revoked or wrong: create a new one with scripts/token.sh"
done

echo "== Server"
R=$(ssh -i "$KEY" -o ConnectTimeout=15 -o LogLevel=ERROR "ec2-user@$IP" '
  for c in somrs-caddy somrs-web somrs-db somrs-mcp somrs-agent; do
    s=$(sudo docker inspect -f "{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}" $c 2>/dev/null || echo missing); echo "$c=$s"; done
  for k in LLM_API_KEY LLM_MODEL AGENT_READONLY_TOKEN AGENT_STAFF_TOKEN AGENT_SHARED_SECRET; do grep -q "^$k=." ~/somrs/.env && echo "$k=set" || echo "$k=empty"; done' 2>/dev/null)
[ -n "$R" ] || bad "SSH to the server" "your IP may have changed: run scripts/lab_start.sh"
for c in somrs-caddy:running somrs-web:healthy somrs-db:healthy somrs-mcp:healthy somrs-agent:healthy; do
  n=${c%%:*}; chk "Container $n" "${c##*:}" "$(echo "$R" | grep "^$n=" | cut -d= -f2)"
done
for k in LLM_API_KEY LLM_MODEL AGENT_READONLY_TOKEN AGENT_STAFF_TOKEN AGENT_SHARED_SECRET; do
  chk "Server .env has $k" set "$(echo "$R" | grep "^$k=" | cut -d= -f2)" "run scripts/set_llm.sh or scripts/deploy.sh"
done

echo
echo "RESULT: $P OK, $F FAIL"
[ "$F" = 0 ] && echo "READY: $U   (staff password: ssh ... 'grep ^STAFF_PASSWORD= ~/somrs/.env')"
exit $(( F > 0 ))
