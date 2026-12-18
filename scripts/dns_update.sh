#!/usr/bin/env bash
# Run on YOUR computer: point the DuckDNS subdomain at the instance's current public IP.
# The IP changes after every lab stop/start, so lab_start.sh and deploy.sh call this.
# Needs scripts/duckdns.env (copy from scripts/duckdns.env.example).
# Usage: scripts/dns_update.sh <ip>     prints the domain on success
set -euo pipefail
cd "$(dirname "$0")/.."
IP=${1:?usage: scripts/dns_update.sh <ip>}
[ -f scripts/duckdns.env ] || { echo "ERROR: scripts/duckdns.env missing (copy scripts/duckdns.env.example)" >&2; exit 1; }
source scripts/duckdns.env
[[ "${DUCKDNS_SUBDOMAIN:-}" =~ ^[a-z0-9-]+$ ]] || { echo "ERROR: DUCKDNS_SUBDOMAIN must be the bare name, e.g. somrs-aiu" >&2; exit 1; }
[ -n "${DUCKDNS_TOKEN:-}" ] || { echo "ERROR: DUCKDNS_TOKEN is empty" >&2; exit 1; }
# The token goes in a file passed to curl, not on the command line, so it does not show in ps.
R=$(curl -fsS -m 20 -K - <<<"url = \"https://www.duckdns.org/update?domains=$DUCKDNS_SUBDOMAIN&token=$DUCKDNS_TOKEN&ip=$IP\"" || true)
[ "$R" = OK ] || { echo "ERROR: DuckDNS update failed (answer: ${R:-none}). Check the subdomain and token." >&2; exit 1; }
echo "$DUCKDNS_SUBDOMAIN.duckdns.org"
