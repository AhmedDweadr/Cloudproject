#!/usr/bin/env bash
# SOMRS acceptance tests against the live EC2 site. Run from a team laptop with AWS CLI + SSH key.
# Adds a few test reports and restarts the containers once.
cd "$(dirname "$0")/.."; source scripts/aws_resources.env
export AWS_DEFAULT_REGION=us-east-1
K=${KEY_FILE:-$HOME/.ssh/labsuser.pem}
[ -f scripts/duckdns.env ] || { echo "ERROR: scripts/duckdns.env missing: the site is served only over HTTPS on its domain"; exit 1; }
source scripts/duckdns.env; D=$DUCKDNS_SUBDOMAIN.duckdns.org; U=https://$D; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
P=0; F=0
ck(){ if [ "$2" = "$3" ]; then P=$((P+1)); echo "PASS | $1 | $3"; else F=$((F+1)); echo "FAIL | $1 | expected=$2 got=$3"; fi; }
code(){ curl -s -m 20 -o /dev/null -w '%{http_code}' "$@"; }
rem(){ ssh -i "$K" -o ConnectTimeout=15 ec2-user@"$PUBLIC_IP" "$@" 2>/dev/null; }
python3 -I - "$T/ok.png" <<'PY'
import zlib,struct,sys
w,h=640,400
def ch(t,d): return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d))
raw=b''.join(b'\0'+b''.join(bytes((40+x*80//w,60+y*120//h,120)) for x in range(w)) for y in range(h))
open(sys.argv[1],'wb').write(b'\x89PNG\r\n\x1a\n'+ch(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+ch(b'IDAT',zlib.compress(raw))+ch(b'IEND',b''))
PY
echo "not an image" > $T/fake.png; head -c 5500000 /dev/zero > $T/big.png; head -c 9000000 /dev/zero > $T/huge.png
sub(){ curl -s -m 30 "$@" $U/index.php; }
has(){ grep -qF "$1" && echo yes || echo no; }
rid(){ sed 's/<[^>]*>//g' | grep -oE 'Report ID is #[0-9]+' | grep -oE '[0-9]+'; }
cnt(){ rem 'cd ~/somrs; . ./.env; docker exec -e MYSQL_PWD=$MYSQL_ROOT_PASSWORD somrs-db mysql -uroot somrs -Ne "select count(*) from reports"'; }

ck "Home page" 200 "$(code $U/)"
ck "Health check (web to db)" ok "$(curl -s $U/health.php)"
A=$(sub -F title="Air conditioner not cooling" -F description="Blows warm air since Monday." -F location="Building A, room 204" -F category="Air Conditioning" | rid)
ck "Submit without photo returns an ID" yes "$([ -n "$A" ] && echo yes || echo no)"
B=$(sub -F title="Leaking pipe under sink" -F description="Water on the floor near the entrance." -F location="Building B, ground floor" -F category=Plumbing -F photo=@$T/ok.png | rid)
ck "Submit with PNG photo returns an ID" yes "$([ -n "$B" ] && echo yes || echo no)"
N0=$(cnt)
G=(-F description=d -F location=l)
ck "Empty title rejected" yes "$(sub -F title= "${G[@]}" -F category=Other | has 'Title is required')"
ck "Unknown category rejected" yes "$(sub -F title=t "${G[@]}" -F category=Hack | has 'Invalid category')"
ck "Non-image named .png rejected" yes "$(sub -F title=t "${G[@]}" -F category=Other -F photo=@$T/fake.png | has 'must be JPEG or PNG')"
ck "5.5 MB photo rejected" yes "$(sub -F title=t "${G[@]}" -F category=Other -F photo=@$T/big.png | has 'class="card err"')"
ck "9 MB photo rejected" yes "$(sub -F title=t "${G[@]}" -F category=Other -F photo=@$T/huge.png | has 'class="card err"')"
ck "Rejected reports not saved" "$N0" "$(cnt)"
X=$(sub --form-string title='<script>alert(1)</script>' -F description="XSS test" -F location=l -F category=Other | rid)
ck "Script tag stored and shown escaped" yes,no "$(curl -s "$U/status.php?id=$X" | has '&lt;script&gt;alert'),$(curl -s "$U/status.php?id=$X" | has '<script>alert')"
ck "SQL injection in report ID finds nothing" yes "$(curl -s "$U/status.php?id=99999%20OR%201=1" | has 'No report')"
ck "Staff page without login shows login form" yes "$(curl -s $U/staff.php | has 'Staff login')"
ck "Wrong staff password rejected" yes "$(curl -s -d password=wrong $U/staff.php | has 'Wrong password')"
ck "Status change without login ignored" yes "$(curl -s -o /dev/null -d "report_id=$B" --data-urlencode 'status=Resolved' $U/staff.php; curl -s "$U/status.php?id=$B" | has 'sPending')"
SP=$(rem 'grep ^STAFF_PASSWORD= ~/somrs/.env | cut -d= -f2')
curl -s -c $T/c -o /dev/null --data-urlencode "password=$SP" $U/staff.php
ck "Correct staff password opens dashboard" yes "$(curl -s -b $T/c $U/staff.php | has 'Staff dashboard')"
curl -s -b $T/c -o /dev/null -d report_id=$B --data-urlencode 'status=In Progress' $U/staff.php
ck "Status change visible to reporter" yes "$(curl -s "$U/status.php?id=$B" | has 'sInProgress')"
ck "History records both states" 2 "$(curl -s "$U/status.php?id=$B" | grep -oE '<li>' | wc -l)"
DASH=$(curl -s -b $T/c "$U/staff.php?fs=In+Progress&fc=Plumbing")
ck "Filter shows match, hides others" yes,no "$(echo "$DASH" | has 'Leaking pipe'),$(echo "$DASH" | has 'Air conditioner')"
ck "Photo without login" 403 "$(code "$U/photo.php?id=$B")"
PU=$(curl -s -b $T/c -o /dev/null -w '%{redirect_url}' "$U/photo.php?id=$B")
ck "Pre-signed photo URL" 200 "$(code "$PU")"
ck "Pre-signed URL lifetime (s)" 300 "$(echo "$PU" | grep -oE 'X-Amz-Expires=[0-9]+' | cut -d= -f2)"
ck "Same photo unsigned" 403 "$(code "${PU%%\?*}")"
ck "Port 3306 closed" closed "$(timeout 5 bash -c "</dev/tcp/$PUBLIC_IP/3306" 2>/dev/null && echo open || echo closed)"
ck "Open inbound ports in SG" "22 443" "$(aws ec2 describe-security-groups --group-ids $SG --query 'SecurityGroups[0].IpPermissions[].FromPort' --output text | tr '\t' '\n' | sort -n | xargs)"
ck "Port 22 not open to everyone" 0 "$(aws ec2 describe-security-groups --group-ids $SG --query 'length(SecurityGroups[0].IpPermissions[?FromPort==`22`].IpRanges[]|[?CidrIp==`0.0.0.0/0`])' --output text)"
ck "S3 versioning" Enabled "$(aws s3api get-bucket-versioning --bucket $BUCKET --query Status --output text)"
ck "S3 encryption" AES256 "$(aws s3api get-bucket-encryption --bucket $BUCKET --query 'ServerSideEncryptionConfiguration.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm' --output text)"
ck "S3 public access blocked (4 of 4)" 4 "$(aws s3api get-public-access-block --bucket $BUCKET --output text --query 'PublicAccessBlockConfiguration' | grep -o True | wc -l)"
ck "S3 over plain HTTP denied" 403 "$(code "${PU/https:/http:}")"
# --- AI agent and MCP bonus ---
ck "Valid TLS certificate for $D" 0 "$(curl -s -o /dev/null -w '%{ssl_verify_result}' $U/)"
ck "Port 80 closed" closed "$(timeout 5 bash -c "</dev/tcp/$PUBLIC_IP/80" 2>/dev/null && echo open || echo closed)"
MI='{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"acceptance","version":"1"}}}'
mcp(){ curl -s -m 20 -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' -H 'Mcp-Protocol-Version: 2025-06-18' "$@" $U/mcp; }
ck "MCP without token" 401 "$(mcp -o /dev/null -w '%{http_code}' -d "$MI")"
ck "MCP with wrong token" 401 "$(mcp -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $(printf %064d 7)" -d "$MI")"
ck "Internal API not public" 404 "$(code $U/api.php?action=whoami)"
TT=$(rem 'cd ~/somrs && DOCKER="sudo docker" scripts/token.sh create acceptance-test readonly | tail -1')
[[ "$TT" =~ ^[a-f0-9]{64}$ ]] || TT=$(printf %064d 9)   # creation failed: the token checks below then fail visibly
ck "MCP initialize with token" 200 "$(mcp -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $TT" -d "$MI")"
ck "MCP lists the 4 tools" "create_report get_report search_reports update_report_status" "$(mcp -H "Authorization: Bearer $TT" -d '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' | grep -oE '"name": ?"[a-z_]+"' | cut -d'"' -f4 | sort | xargs)"
ck "Read-only token cannot change status" true "$(mcp -H "Authorization: Bearer $TT" -d "{\"jsonrpc\":\"2.0\",\"id\":3,\"method\":\"tools/call\",\"params\":{\"name\":\"update_report_status\",\"arguments\":{\"report_id\":$B,\"status\":\"Resolved\"}}}" | grep -oE '"isError": ?true' | grep -oE 'true')"
rem 'cd ~/somrs && DOCKER="sudo docker" scripts/token.sh revoke acceptance-test' >/dev/null
ck "Revoked token rejected" 401 "$(mcp -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $TT" -d "$MI")"
ck "No LLM key in web container" 0 "$(rem 'docker exec somrs-web printenv | grep -c "^LLM_API_KEY="')"
ck "Private subnet has no internet route" 0 "$(aws ec2 describe-route-tables --route-table-ids $PRIVRT --query 'length(RouteTables[0].Routes[?DestinationCidrBlock==`0.0.0.0/0`])' --output text)"
ck "MySQL data is on the EBS volume" /data "$(rem 'df --output=target "$(docker inspect -f "{{range .Mounts}}{{if eq .Destination \"/var/lib/mysql\"}}{{.Source}}{{end}}{{end}}" somrs-db)" | tail -1')"
ck "No AWS keys in web container" 0 "$(rem 'docker exec somrs-web printenv | grep -cE "^AWS_(ACCESS_KEY_ID|SECRET_ACCESS_KEY)=.+"')"
N1=$(cnt)
rem 'cd ~/somrs && C="docker compose -f compose.yaml -f compose.prod.yaml"; $C down && $C up -d' >/dev/null
for i in $(seq 1 40); do [ "$(curl -s -m 5 $U/health.php)" = ok ] && break; sleep 3; done
ck "Site healthy after down/up" ok "$(curl -s $U/health.php)"
ck "Reports kept after down/up" "$N1" "$(cnt)"
echo "RESULT: $P passed, $F failed (reports now: $N1)"
