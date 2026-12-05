# NotesLab

A local Swift (Vapor + SQLite) AppSec laboratory for practicing **IDOR/BOLA**, server-side authorization, structured security logging, rule-based threat detection, and HMAC-signed alerting to **Hermes Agent + Telegram**.

> **Disclaimer:** Built strictly for local educational and AppSec lab testing (`localhost`). Do not deploy this lab publicly.

---

## Architecture

```text
[Client / Attacker (curl)]
       │  GET /notes/3, /notes/4 (as Alice)
       ▼
[Local Swift Vapor API (localhost:8080)]
  ├── AuthN: Bearer token check (TokenStore)
  ├── AuthZ: note.userId == currentUserId -> 403 Forbidden
  ├── SecurityLogger -> appends JSONL to security_events.jsonl
  ├── DetectionEngine -> 3+ denials in 60s (+ 60s cooldown) -> SecurityAlert
  └── HermesWebhookClient -> signs JSON with HMAC-SHA256 + Timestamp
       │
       │  HTTP POST (X-Webhook-Timestamp + X-Webhook-Signature-V2)
       ▼
[Hermes Agent on VPS (:8644/webhooks/security-alerts)]
  ├── Verifies HMAC-SHA256 signature & ±5m timestamp window
  ├── Returns 202 Accepted (or 404 obfuscation if invalid)
  └── Sends {__raw__} alert JSON to DeepSeek (deepseek-v4-flash)
       │
       ▼
[Telegram Bot] -> Delivers 4-bullet security analysis
```

---

## What's Implemented

* **API & Database (`Models/`, `Migrations/`, `routes.swift`):**
  * SQLite via Fluent ORM with `User` and `Note` models + auto-seeded sample users (`alice`, `bob`) and private notes.
  * `POST /login` using DTOs (`LoginRequest` / `LoginResponse`) so passwords are never exposed in responses, backed by a thread-safe `actor TokenStore`.
  * `GET /notes` (returns only the logged-in user's notes) and `GET /notes/:noteId` (enforces server-side ownership validation with `403 Forbidden`).
* **Security Monitoring (`Security/`):**
  * `SecurityLogger.swift`: Typed `SecurityEventType` enum + structured JSONL audit logging to `security_events.jsonl` (explicitly excluding passwords, tokens, and note content).
  * `DetectionEngine.swift`: Rule-based detection (`IDOR_PROBING_DETECTED`, `HIGH`) using a 60-second sliding window, `3+` unauthorized attempts threshold, and a 60-second per-user cooldown to prevent alert fatigue.
  * `HermesWebhookClient.swift`: Signs alerts with `HMAC-SHA256(secret, "<timestamp>.<raw_json>")` using Swift `Crypto` (`X-Webhook-Timestamp` + `X-Webhook-Signature-V2`).

---

## Getting Started

### 1. Configure Environment Variables (Optional for Hermes Alerts)
Copy `.env.example` to `.env` and fill in your Hermes webhook URL and route secret:
```bash
cp .env.example .env
```
```env
HERMES_WEBHOOK_URL=http://<YOUR_VPS_IP>:8644/webhooks/security-alerts
HERMES_WEBHOOK_SECRET=<YOUR_HERMES_ROUTE_SECRET>
```
*(If `.env` is omitted, the API, JSONL logging, and local console alerts still work without sending webhooks.)*

### 2. Build & Run
```bash
swift build
set -a && source .env && set +a && swift run
```
The server starts on `http://127.0.0.1:8080` and automatically runs SQLite migrations and seed data.

---

## Testing the Lab

### 1. Log in as Alice
```bash
curl -s -X POST http://127.0.0.1:8080/login \
  -H "Content-Type: application/json" \
  -d '{"username":"alice","password":"alice101"}'
```
Copy the returned `token` for the commands below.

### 2. Normal Access (200 OK, No Alert)
```bash
curl -i http://127.0.0.1:8080/notes/1 \
  -H "Authorization: Bearer <ALICE_TOKEN>"
```

### 3. Simulate IDOR Probing (Triggers Detection Engine → Hermes → Telegram)
Run 3+ unauthorized requests to Bob's notes (`/notes/3` or `/notes/4`) within 60 seconds:
```bash
curl -i http://127.0.0.1:8080/notes/3 -H "Authorization: Bearer <ALICE_TOKEN>"
curl -i http://127.0.0.1:8080/notes/4 -H "Authorization: Bearer <ALICE_TOKEN>"
curl -i http://127.0.0.1:8080/notes/3 -H "Authorization: Bearer <ALICE_TOKEN>"
```
* Each request returns `403 Forbidden` and appends an audit event to `security_events.jsonl`.
* On attempt #3, `DetectionEngine` triggers `IDOR_PROBING_DETECTED` and sends an HMAC-signed alert to Hermes → Telegram.
* Additional attempts within 60 seconds are suppressed by cooldown deduplication.

---

## Intentional Lab Simplifications
* Passwords are currently stored in plaintext and sessions live in an in-memory `TokenStore` so Round 1 stays focused on IDOR/BOLA and detection pipelines.
* Bcrypt password hashing and rate limiting are planned in the next phase.
