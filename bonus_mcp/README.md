# SOMRS bonus: AI agent and MCP server

This folder is the **AI Agent & MCP bonus** of the SOMRS project. The core project (AWS, Docker,
web app, database, backups) is described in the [main README](../README.md); this bonus adds an MCP
server, an AI agent and HTTPS on top of it, without changing how the core project works.

- Bonus report: [`SOMRS_MCP_Bonus_Report.pdf`](SOMRS_MCP_Bonus_Report.pdf)
- MCP URL: `https://somrs-aiu.duckdns.org/mcp`

## Files that belong to this bonus

The two services live in this folder. The other files below are part of the bonus too, but they stay
where they are because the core deployment scripts call them or the web container serves them.

| Path | Part of the bonus |
|---|---|
| `bonus_mcp/mcp_server/` | MCP server: four tools, token check, Streamable HTTP |
| `bonus_mcp/agent/` | AI agent: discovers tools from the MCP server, LLM tool loop, limits |
| `caddy/Caddyfile` | HTTPS reverse proxy: `/mcp` to the MCP server, blocks `/api.php` |
| `frontend/public/api.php` | Internal JSON API: token to principal and role, per-record access |
| `frontend/public/assistant.php` | Staff page **AI assistant** |
| `frontend/public/db.php` | `validate_report_fields` and token lookup shared by the form and the API |
| `db/init.sql` | Table `api_tokens` and column `reports.submitted_by` |
| `compose.yaml` | Services `mcp`, `agent` and `caddy` |
| `scripts/token.sh` | Create, list and revoke MCP tokens |
| `scripts/migrate.sh` | Add the bonus schema to a database created before it |
| `scripts/set_llm.sh` | Store the LLM URL, model and key on the server |
| `scripts/dns_update.sh`, `scripts/duckdns.env.example` | Keep the DuckDNS name pointing at the instance |
| `scripts/enable_https.sh` | Open 443 and close 80 on a stack built before the bonus |
| `scripts/demo_check.sh` | 21 read-only checks before a live demo |
| `scripts/acceptance_test.sh` | Checks 36 to 45 test the bonus |
| `docs/acceptance_test_2026-12-18.txt` | Latest run: 45 of 45 |

Three parts:

- **MCP server** (`bonus_mcp/mcp_server/`): four tools over maintenance reports, served with the Streamable HTTP transport at `https://somrs-aiu.duckdns.org/mcp`. Every request needs a bearer token.
- **AI agent** (`bonus_mcp/agent/`): the staff page **AI assistant** (`assistant.php`). It connects to the MCP server, lists the tools at runtime and runs a tool-calling loop. The agent has no built-in list of functions.
- **Portability**: the same URL and token work from Claude (custom connector) and Codex.

## Architecture

```mermaid
flowchart LR
  subgraph Clients
    U[Staff browser]
    C[Claude<br>custom connector]
    X[Codex<br>config.toml]
  end
  subgraph AWS["AWS: VPC, public subnet, security group: 443 + SSH from team IP"]
    subgraph EC2["EC2 t3.small, Docker Compose"]
      CA[Caddy<br>HTTPS :443<br>Let's Encrypt]
      W[web<br>PHP pages + api.php<br>AUTHN + AUTHZ per record]
      M[mcp<br>MCP server<br>401 without valid token]
      A[agent<br>LLM tool loop]
      D[(MySQL<br>not published)]
    end
    S3[(S3 bucket<br>photos, backups)]
  end
  L[LLM provider<br>OpenAI-compatible API]
  U -- HTTPS --> CA
  C -- "HTTPS /mcp, Bearer token" --> CA
  X -- "HTTPS /mcp, Bearer token" --> CA
  CA -- "/" --> W
  CA -- "/mcp" --> M
  W -- "staff session, internal HTTP" --> A
  A -- "MCP over Streamable HTTP, agent token" --> M
  A -- HTTPS --> L
  M -- "caller's token forwarded" --> W
  W --> D
  W --> S3
```

Where authentication happens:

1. **Caddy** terminates TLS. It routes `/mcp` to the MCP server and everything else to the web app, and it returns 404 for `/api.php`, so the internal API is not reachable from the internet.
2. **MCP server** checks the `Authorization: Bearer` token against the application on every request and returns 401 if it is missing, malformed, unknown or revoked. It does this before any MCP message is handled.
3. **The application** (`api.php`) maps the token to a principal and role, and decides per record what that caller may see or change. The MCP server forwards the caller's own token and never connects to the database.
4. **The agent** is reachable only from the web container (it has no published port and no route in Caddy), and the assistant page requires the staff login and a CSRF token.

## Tools

| Tool | Kind | Input schema | What it does |
|---|---|---|---|
| `search_reports` | read | `status?`: `Pending`, `In Progress` or `Resolved`; `category?`: one of the six categories; `text?`: string of at most 100 characters; `limit`: integer 1-50, default 20 | Newest reports first, with a 200-character excerpt |
| `get_report` | read | `report_id`: integer ≥ 1 | Full report and its status history |
| `create_report` | write | `title`: 1-150 characters; `description`: 1-5000 characters; `location`: 1-150 characters; `category`: one of the six categories | New report, recorded under the caller's identity |
| `update_report_status` | write | `report_id`: integer ≥ 1; `status`: one of the three statuses | Changes the status and records it in the history (staff only) |

Read tools carry `readOnlyHint: true`. The MCP server checks inputs against the schema, and `api.php` checks them again with the same rules the web form uses (`validate_report_fields` in `db.php`).

## Tokens and roles

| Role | Can do |
|---|---|
| `staff` | Read every report, create reports, change status |
| `reporter` | Read and create only its own reports. Other reports answer 404, so a reporter cannot tell whether an ID exists |
| `readonly` | Read every report, change nothing |

Tokens are 64 random hex characters. Only their SHA-256 hash is stored, in `api_tokens`. One principal can hold several tokens. Revoking takes effect on the next request.

```bash
# On EC2 (prefix DOCKER="sudo docker"); locally without the prefix
cd ~/somrs
DOCKER="sudo docker" scripts/token.sh create ahmed staff          # prints the token once
DOCKER="sudo docker" scripts/token.sh create demo-readonly readonly
DOCKER="sudo docker" scripts/token.sh list
DOCKER="sudo docker" scripts/token.sh revoke ahmed                # e.g. if a token leaked
```

`server_setup.sh` creates the agent's own two tokens (`agent-readonly` and `agent-staff`) and the web-to-agent secret, and writes them to the server's `.env`. `deploy.sh --restore` revokes every token after loading the backup, because a dump would otherwise bring back tokens revoked since it was taken: create the Claude and Codex tokens again afterwards. `local_backup.sh` copies the server `.env`, which now also holds the agent tokens and the LLM key, so keep `backups/` private. The assistant uses the read-only one unless **Allow changes** is ticked. In read-only mode the write tools are not offered to the model at all, and the API would refuse them anyway.

## Environment variables

| Variable | Where | Meaning |
|---|---|---|
| `SITE_ADDRESS` | `.env` | The domain on EC2 (HTTPS), or `:80` locally (plain HTTP) |
| `HTTP_PORT`, `HTTPS_PORT` | `.env` | Ports Caddy publishes: 80/443 on EC2, 8080/8443 locally |
| `AGENT_READONLY_TOKEN`, `AGENT_STAFF_TOKEN` | `.env` | The agent's MCP tokens |
| `AGENT_SHARED_SECRET` | `.env` | Secret the web container sends to the agent; nothing else on the Docker network can call it |
| `LLM_BASE_URL`, `LLM_MODEL`, `LLM_API_KEY` | `.env` | Any OpenAI-compatible chat-completions endpoint with tool calling |
| `DUCKDNS_SUBDOMAIN`, `DUCKDNS_TOKEN` | `scripts/duckdns.env` on your computer | Keep the domain pointing at the instance |

`.env` and `scripts/duckdns.env` are ignored by Git. Only `.env.example` and `scripts/duckdns.env.example` are committed.

Agent limits: at most 2000 characters of input, 8 steps, 4 tool calls per step, 800 output tokens per LLM call, about 30,000 tokens per request (the size of the next prompt is estimated before each call), 2 requests at a time (others get "busy"), a 30-second LLM timeout with one retry, and 120 seconds in total. Also set a spending limit in the LLM provider's console. If the LLM or the agent is down, the page shows an error and the rest of SOMRS keeps working.

## Run locally

```bash
cp .env.example .env
docker compose up -d --build
scripts/migrate.sh                                     # only for a database created before the bonus
scripts/token.sh create agent-readonly readonly        # paste into AGENT_READONLY_TOKEN in .env
scripts/token.sh create agent-staff staff              # paste into AGENT_STAFF_TOKEN in .env
openssl rand -hex 32                                   # paste into AGENT_SHARED_SECRET in .env
# fill in LLM_BASE_URL, LLM_MODEL and LLM_API_KEY in .env, then:
docker compose up -d web agent
```

The site is http://localhost:8080, the assistant is under **Staff → AI assistant**, and MCP is at http://localhost:8080/mcp. Claude cannot reach localhost, so test Claude only against EC2.

## Deploy on AWS

Once:

1. Create a free subdomain at https://www.duckdns.org, then copy `scripts/duckdns.env.example` to `scripts/duckdns.env` and fill it in.
2. For a stack built before the bonus, run `scripts/enable_https.sh` (opens 443, closes 80). New stacks from `aws_provision.sh` already open 443 only.
3. Run `scripts/deploy.sh`. It points the domain at the instance, starts Caddy, applies the schema change and creates the agent tokens. Caddy gets the certificate on its first start.
4. Run `scripts/set_llm.sh` to store the LLM URL, model and key on the server.

Every lab session: `scripts/lab_start.sh`. It updates DNS for the new IP and waits until `https://somrs-aiu.duckdns.org/health.php` answers. The certificate is kept in the `caddy_data` volume, so it is not requested again.

MCP URL: `https://somrs-aiu.duckdns.org/mcp`

## Connect Claude

1. Check that `https://somrs-aiu.duckdns.org/mcp` answers: `curl -i https://somrs-aiu.duckdns.org/mcp` should return 401.
2. In Claude, open **Settings → Connectors** and add a custom connector.
3. Name: `SOMRS`. URL: `https://somrs-aiu.duckdns.org/mcp`, with the path.
4. In the authentication settings, add the request header `Authorization` with the value `Bearer <token>` (a fixed credential, not OAuth). Use a token made only for Claude: `scripts/token.sh create claude-demo readonly`, or `staff` only while you demonstrate writes, then revoke it. Tokens do not expire on their own.
5. Enable the connector in a chat and ask, for example: "Using SOMRS, list the pending reports in Building B and show me the oldest one."

Free Claude accounts allow one custom connector. To change the URL or token, remove the connector and add it again. Menu names can change, so follow https://support.claude.com/en/articles/11175166-get-started-with-custom-connectors-using-remote-mcp.

## Connect Codex

```bash
export SOMRS_MCP_TOKEN="<token>"      # e.g. from: scripts/token.sh create codex-demo readonly
```

`~/.codex/config.toml`:

```toml
[mcp_servers.somrs]
url = "https://somrs-aiu.duckdns.org/mcp"
bearer_token_env_var = "SOMRS_MCP_TOKEN"
```

Start Codex, run `/mcp` to see the server and its four tools, then ask it to use one. The token is kept only in the environment variable, never in `config.toml`.

## Demo video checklist

1. **App agent**: in Staff → AI assistant, tick **Allow changes** and ask "Find the pending plumbing reports in Building B and mark the oldest one In Progress". The page lists each MCP tool call: `search_reports`, then `get_report`, then `update_report_status`.
2. **Claude** using the connector, with the tool calls expanded.
3. **Codex**: `/mcp`, then one tool call.
4. **Rejected request**: `curl -i -X POST https://somrs-aiu.duckdns.org/mcp` returns `401` and `WWW-Authenticate: Bearer`. You can also show a revoked token returning 401.

Before recording, use separate demo tokens and revoke them afterwards, and keep `.env` and terminal history off screen.

## Security notes

- Logs: the MCP server writes one JSON line per tool call (`tool`, `principal`, `result`, `ms`), and `api.php` one per API call, without tokens or report text. Apache's access log in `somrs-web` does include the API query string, so search words appear there. Read them with `docker logs somrs-mcp` and `docker logs somrs-web`.
- Header handling: a request with more than one `Authorization` header is rejected, and the tools forward exactly the token that was checked. If the application is down, `/mcp` answers 503, not 401, so clients do not discard a good token.
- Prompt injection: report text is written by the public. The agent wraps tool results in `<tool_result>` tags and neutralises that tag inside report text, its instructions say they are data, read-only mode offers no write tools, and the API enforces the role whatever the model asks for. This limits the damage but does not prevent injection. With **Allow changes** ticked, a crafted report could lead the model to change any report's status (undo it from the dashboard) or create reports (there is no delete). Untick it unless you need a change.
- Remaining risks: no rate limiting on `/mcp` (each request with a well-formed wrong token costs one database lookup). The assistant page uses the one shared staff login, so its actions are logged as `agent-staff`, not as a person, and that password now also controls LLM spending. Tokens have no expiry date. Report text and questions are sent to the LLM provider. Locally, Caddy publishes 8080 and 8443 on every interface. The MCP server's DNS-rebinding protection is off, which is acceptable because every request needs a token.

## Troubleshooting

| Problem | What to do |
|---|---|
| Claude cannot connect | The URL must be `https://…/mcp` on port 443 with a valid certificate, and the instance must be running. Check with `curl -i https://somrs-aiu.duckdns.org/mcp` (expect 401) |
| Certificate error after a new deploy | DNS must point at the current IP before Caddy can get a certificate: run `scripts/lab_start.sh`, then `docker logs somrs-caddy` on EC2 |
| 401 with a token | The token was mistyped or revoked: `scripts/token.sh list` on EC2, then create a new one |
| Assistant says it is not configured | Run `scripts/set_llm.sh`. Check that `AGENT_*_TOKEN` are set in the server `.env` |
| Assistant says the LLM is unavailable | Wrong key or model, or a provider rate limit: `docker logs somrs-agent` |
| Codex does not list the server | `SOMRS_MCP_TOKEN` must be exported in the shell that starts Codex |

## AI assistance

Claude Code (Anthropic) was used for the bonus code, scripts, tests and documentation. The declaration is in the appendix of [`SOMRS_MCP_Bonus_Report.pdf`](SOMRS_MCP_Bonus_Report.pdf).
