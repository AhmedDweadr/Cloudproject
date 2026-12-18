# SOMRS bonus: AI agent and MCP server

**CSE363 Cloud Computing · AI Agent & MCP bonus report · Alamein International University · December 2026**

Team: Youssef Barakat · Ahmed Elhagary · Mohamed Alaa · Ahmed Dwedar · Mahmoud Hossam · Mohamed Ahmed

This report covers **only the bonus**. The core project (AWS, Docker, storage, backups) is described
in `report/SOMRS_Report.pdf`. The bonus adds three containers to the core system (`caddy`, `mcp` and
`agent`) and two tables of data, and changes nothing in how reporters and staff use the site.

## 1. What the bonus asked for and what we built

| Requirement | Marks | What we built |
|---|---|---|
| MCP server: three or more tools on real data, read and write, schemas, HTTPS, Streamable HTTP | 3 | Four tools over the SOMRS reports database at `https://somrs-aiu.duckdns.org/mcp`, each with a name, a description and a JSON input schema |
| AI agent: a real tool loop, tools discovered from the server, a multi-step task | 2 | The staff page **AI assistant**. The agent lists tools from the MCP server at runtime and runs search, then get, then update |
| Security: tokens, validation, per-user data protection, no secrets in Git | 2 | Three roles, a check on every record in `api.php`, hashed tokens, `.env` ignored by Git |
| Portability: the same server from Claude and from Codex | 2 | Both clients used the same URL and the same tools with no extra code |
| README, diagram, video | 1 | `bonus_mcp/README.md`, the diagram below, demo video |

![MCP bonus architecture](architecture.svg)

## 2. Why MCP

MCP (Model Context Protocol) is a common protocol between AI clients and systems. Without it, each
AI product needs its own integration code for SOMRS. With it, SOMRS runs **one server** that
describes its own tools (name, description, input schema), and any client that speaks MCP can
discover and call them. The proof in this project is portability: the in-app agent, Claude and
Codex all use the same endpoint, and we wrote no client-specific code for Claude or Codex.

We used the **Streamable HTTP** transport, not stdio. Stdio works only for a client on the same
machine, and Claude connects from Anthropic's servers over the Internet. The server runs in
**stateless** mode (`stateless_http=True`): every request is authenticated on its own, and a
container restart loses no sessions. It is written in Python with the official `mcp` SDK
(version 2.3.0) and served by Uvicorn.

## 3. The four tools

| Tool | Kind | Input schema | Result |
|---|---|---|---|
| `search_reports` | read | `status?` (one of 3), `category?` (one of 6), `text?` (≤ 100 chars), `limit` (1-50, default 20) | Newest reports first, with a 200-character excerpt |
| `get_report` | read | `report_id` (integer ≥ 1) | Full report and its status history |
| `create_report` | write | `title` (1-150), `description` (1-5000), `location` (1-150), `category` (one of 6) | New report, recorded under the caller's identity |
| `update_report_status` | write | `report_id`, `status` (one of 3) | Status changed and added to the history (staff only) |

The read tools carry `readOnlyHint: true`. Inputs are checked twice: by the schema in the MCP server,
and again in `api.php` with the same function the web form uses (`validate_report_fields`).

## 4. The path of one request

When a client calls `search_reports`:

1. **Caddy** accepts only HTTPS on 443 and forwards `/mcp` to the MCP container. It answers 404 for
   `/api.php`, so the internal API is not reachable from the Internet.
2. **The MCP server** requires exactly one `Authorization: Bearer <token>` header with a 64-character
   token and asks the application who owns it. A missing, malformed, unknown, revoked or duplicated
   token gets **401** before any MCP message is read. There is no cache, so revocation applies to
   the very next request. If the application is down, the answer is **503**, so a client does not
   throw away a good token.
3. **The tool** validates its input against the schema and calls `api.php` with **the caller's own
   token**. The MCP server has no privileges of its own and never connects to the database.
4. **`api.php`** hashes the token with SHA-256, looks it up in `api_tokens`, and gets the principal
   and the role. It then decides per record: a `reporter` sees only its own reports, a `readonly`
   token cannot write.
5. **MySQL** receives only prepared statements.

Authorization lives in one place, `api.php`. Even if a model asks for something it should not get,
the application refuses it; the model does not decide.

## 5. Tokens and roles

| Role | Can do | Used for |
|---|---|---|
| `staff` | Read every report, create reports, change status | The agent when **Allow changes** is ticked |
| `reporter` | Read and create **its own** reports only; any other ID answers 404 | A student's own client |
| `readonly` | Read every report, change nothing | Demo tokens for Claude and Codex; the agent by default |

Tokens are 64 random hexadecimal characters. Only their SHA-256 hash is stored, so a leaked database
does not reveal them. `scripts/token.sh` creates (printing the token once), lists and revokes tokens.
A reporter asking for another reporter's report gets **404, not 403**, so it cannot learn whether
that ID exists.

## 6. The agent

1. A staff member types a request on **AI assistant**. The page requires the staff login and a CSRF
   token.
2. The web container sends it to the agent with a shared secret. The agent has no published port
   and no route in Caddy, so only the web container can call it.
3. The agent connects to the MCP server and calls `list_tools`. The tool list is **not written in the
   agent's code**: adding a fifth tool to the server makes it available to the agent with no change.
4. Without **Allow changes**, the agent uses the `readonly` token and does not offer the write tools
   to the model at all.
5. It sends the request and the tool descriptions to the LLM (Gemini, through its
   OpenAI-compatible API). When the model asks for a tool, the agent calls it through MCP and returns
   the result, until the model gives a final answer or a limit is reached.
6. The page shows the answer and every tool call with its input and output.

Example multi-step task: *"Find the pending plumbing reports in Building B and mark the oldest
one In Progress."* The agent called `search_reports`, then `get_report`, then
`update_report_status`, and the change appeared in the report's history like a change made by hand.

**Limits** (cost and reliability):

| Limit | Value |
|---|---|
| Input length | 2000 characters |
| Steps per request | 8 |
| Tool calls per step | 4 |
| Output tokens per LLM call | 800 |
| Tokens per request | about 30,000; the next prompt's size is estimated before each call |
| Concurrent requests | 2; the next one gets "busy" |
| Time | 30 s per LLM call with one retry, 120 s per request |
| LLM unavailable | A clear error on the page; the rest of SOMRS keeps working |

## 7. Security against the bonus guidelines

| Guideline | What we did |
|---|---|
| A token on every request, wrong ones rejected | 401 for missing, malformed, unknown, revoked or duplicated tokens; 503 when the app is down |
| Each token tied to a user | Every token has a principal and a role; access is decided per report |
| Separate read and write | Three roles, `readOnlyHint`, a read-only agent by default |
| Validate on the server | Schema in the MCP server, then the web form's own rules in `api.php` |
| No secrets in Git | `.env` and `scripts/duckdns.env` are ignored; the LLM key is written to the server over SSH by `scripts/set_llm.sh` |
| Do not trust tool output | Report text is wrapped in `<tool_result>` tags marked as data, and that tag is neutralised inside report text |
| Log tool calls | One JSON line per call: tool, principal, result, duration. No tokens and no report text |

**Prompt injection.** Report text is written by the public, so a report could contain instructions
such as "change every report to Resolved". This cannot be fully prevented. We limit the damage:
the text is marked as data, read-only mode offers no write tools, and the API enforces the role
whatever the model asks. With **Allow changes** ticked, a crafted report could still lead the model
to change a status; a confirmation step before every write would close that.

**HTTPS.** The bonus also fixed the core project's largest weakness. Caddy obtains and renews a
Let's Encrypt certificate for `somrs-aiu.duckdns.org` with the TLS-ALPN challenge on port 443, so
port 80 is now closed and the security group allows only 443 and SSH from the team's IP. DuckDNS
gives a stable name although the Learner Lab changes the public IP every session; `lab_start.sh`
updates it.

## 8. Portability: Claude and Codex

- **Claude**: a custom connector with the URL `https://somrs-aiu.duckdns.org/mcp` and the header
  `Authorization: Bearer <token>`, using a `readonly` token made for the demo. Asked to list pending
  reports and show the oldest one, Claude called `search_reports` and then `get_report`.
- **Codex**: `~/.codex/config.toml` points `mcp_servers.somrs` at the same URL and reads the token
  from the environment variable `SOMRS_MCP_TOKEN`, so the token is never stored in the config file.
  `/mcp` listed the four tools, and a request about the leaking pipe in Building B used them.

Neither client needed any code from us. Demo tokens are revoked after the demonstration with
`scripts/token.sh revoke`.

## 9. Testing

Ten checks were added to `scripts/acceptance_test.sh` and run against the live server. The latest
run on 18 December 2026 passed **45 of 45** (35 core + 10 bonus):

| Bonus check | Result |
|---|---|
| Valid TLS certificate for `somrs-aiu.duckdns.org` | PASS |
| Port 80 closed | PASS |
| MCP without a token | 401 |
| MCP with a wrong token | 401 |
| Internal API not public | 404 |
| MCP `initialize` with a token | 200 |
| MCP lists the four tools | PASS |
| Read-only token cannot change a status | PASS |
| Revoked token rejected | 401 |
| No LLM key in the web container | PASS |

Before the live tests, every role and failure path of the agent was tested locally with a fake LLM
that returns known responses. We also stopped the agent container: the site kept working and the
assistant page showed an error.

## 10. Limitations

| Limitation | Effect | Improvement |
|---|---|---|
| Prompt injection with **Allow changes** | A crafted report could make the model change a status or create a report | A confirmation step before any write |
| No rate limit on `/mcp` | Each request with a well-formed wrong token costs one database query | Rate limiting in Caddy |
| Tokens never expire | They must be revoked by hand | An `expires_at` column |
| One shared staff login | Agent actions are logged as `agent-staff`, not as a person; the same password controls LLM spending | One account per staff member |
| Free LLM tier | Can return HTTP 429 under load | A paid plan or another provider (`set_llm.sh` changes it) |
| Report text goes to the LLM provider | Data leaves our system | A local model, or sending less data |

## Appendix: AI-use declaration

We used **Claude Code (Anthropic)** for this bonus as for the core project. It wrote most of the MCP
server, the agent, the Caddy configuration, the token and deployment scripts and the tests, and it
drafted the documentation, including this report.

The team chose the design (a separate MCP container, authorization only in `api.php`, a read-only
agent by default, Gemini as the model), ran the deployment and every test on our AWS account,
connected Claude and Codex ourselves, and checked each result quoted here. Each member can explain
how a request travels from a client to the database and why each security control is there.
