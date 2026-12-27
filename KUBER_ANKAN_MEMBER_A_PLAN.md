# Kuber × Sarvam AI — Ankan (Member A)

**26 December scope update** — Ankan is completing both roles. The [finalization checklist](docs/hackathon/day-2.md) supersedes the dates and ownership below for assistant work. It covers the four-model gateway, 11 locales, local savings and confirmed Personal writes. Release and deployment still require separate approval.
**Owner:** Ankan Chatterjee · **Role:** Backend, AI contracts, local financial tools and security
**Track:** Save More Money · **Sprint:** 25–29 Dec 2026 IST · **Status:** [Day 1 progress](docs/hackathon/day-1.md)

**26 December update** — Start with the [Member A checklist](docs/hackathon/day-2.md) and [Ayush integration guide](docs/hackathon/api-contract.md). Anonymous activation and opt-in local history supersede the Day 1 flow. Ankan completed the glowing Personal Home button, Stitch onboarding, privacy opt-in, automatic activation, secure persistence, renewal and revocation. Ayush may restyle these without changing authentication logic.

## Revised ownership — takes precedence over master plan

Ankan owns 105B, Saaras, shared proxy infrastructure and mobile transport. Ayush owns Bulbul v4 Flash end-to-end (server route, upstream adapter, tests, playback and voice UI). Ankan registers Ayush’s route in server.ts and provides the authenticated, rate-limited fixed-origin request helper in sarvam.ts. Ayush must not edit shared infrastructure; coordinate schema/config changes with Ankan. Agree on POST /api/v1/speak on Day 1: Bearer token, JSON text and language, binary audio/wav response with request ID, standard error envelope. No direct Flutter-to-Sarvam requests or client API keys.

## Your mission
Build the shared secure service, 105B and Saaras integrations, and typed device-side finance core; support Ayush’s independent Bulbul implementation. Keep model output advisory: ledger numbers and writes remain deterministic, validated and local. Deliver a stable contract that Ayush can use from day one.

## Shared working agreement (read before coding)

- Master source: [KUBER_SARVAM_IMPLEMENTATION_PLAN](https://chatgpt.com/space/page_461b25566ba48191bfbef6c631522fe9). This is a role-specific execution brief, not a replacement for the master technical design.
- Independent repository baseline `5dd03d0`, migrated Day 1 commit `0d7ba0a`. Kuber Flutter Android `0.4.2+12`. Confirm actual HEAD, AGENTS.md and working tree before changes. Report drift; preserve existing changes.
- Work only in the independent repository `CodeWithAnkan/Kuber-Hackathon`. Do not push to, change or publish the original Kuber repository. Proposed sprint 25–29 December 2026 IST; 30 December submission buffer.
- Confirm organizer acceptance of the existing-project approach, branch scanning, product scoring and deadline; verify API credentials, allowed budget, retention terms and language/persona support before claiming readiness. Report blockers instead of inventing answers. Paid calls only with team approval; live tests use synthetic data.
- Use the root injected Personal Ledger, existing Carbon & Ice theme, schema v8, integer paise and existing atomic save path. No new finance DB, Family reads/shares, automatic ledger writes, model-generated SQL, unrelated redesigns, backup changes or signing/release changes.
- Ankan works on `feature/sarvam-ai-integration-ankan`. Confirm Ayush's branch and the integration target with the team. Use small PRs and review each other's changes. Coordinate shared contract changes before implementation.
- Day 1 handoff: Ankan publishes the agreed DTOs, transport/tool interface and synthetic examples, including fake-compatible method signatures. Ayush consumes these without re-defining DTOs or endpoint contracts; he implements the agreed speak endpoint. If real proxy is not ready, Ayush uses a fake implementation in tests/dev only, clearly marked. Never present mocks as live AI.
- Ankan owns shared mobile network transport (including session/revoke and the speak client method), local tool dispatch, finance adapter, draft persistence, shared proxy infrastructure, Sarvam 105B and Saaras v4. Ayush owns the Bulbul v4 Flash upstream integration and TTS endpoint/tests. Ayush owns controller tool orchestration, financial disclosure UI, preferences, voice interactions and remaining Stitch screens. Ankan owns activation and credential storage. This clarifies the overlapping “tool loop” item in the master timeline: Ankan supplies the validated primitives and bounds; Ayush calls them and controls state. Any changes in signatures or file ownership require joint agreement.
- Ankan owns final edits to README.md/SECURITY.md; Ayush supplies UX/voice/test evidence. Ayush requests changes to contract rather than editing Ankan's files; Ankan requests changes to controller or dependency configuration rather than editing Ayush's files.
- Daily sync: share PR/commit, changed contract, commands/results, next dependency and blockers. Both must record actual evidence, not fabricated test successes or artificial commit streaks.

## Product requirements (both members)

**Kuber AI — Save more, in your own language.** A personal spending coach that explains actual expenses, recommends transparent savings adjustments and records voice expenses without requiring the user to navigate complex forms.

| Priority | User story | Sarvam |
| - | - | - |
| P0 | Ask what I spent this month, where money went and how much budget is left | 105B + local financial tools |
| P0 | Set a desired monthly savings amount; see realistic category cuts and shortfall | 105B + deterministic calculator |
| P0 | Speak a purchase in English, Hindi, Bengali or Hinglish; review editable draft | Saaras v4 + 105B |
| P0 | Listen to the answer or confirmed transaction receipt | Bulbul v4 Flash |
| P1 | Compare previous comparable periods; identify recurring commitments | 105B + local summaries |
| P1 | Open assistant from analytics/budgets; optional native-script UI labels | all |

First demo languages en-IN, hi-IN, bn-IN plus Hinglish transcription. STT supports more languages than TTS; do not market all STT languages as spoken-output languages. Text mode remains universal where supported by the model.

**Demo metric:** actual amount/category totals match Kuber's existing Analytics; proposed savings are computed from user-approved reductions and never confused with actual savings. Show factual records and projected results separately. Never assume income or advise skipping essential needs or loan obligations. For debt/investment/tax questions, limit to recorded information and general budgeting education, not individualized regulated advice.

## Shared data flow

```mermaid
flowchart LR
  U[User: typed or push-to-talk] --> A[Assistant route / controller]
  A --> C[Consent + outbound payload review]
  C --> P[Authenticated stateless HTTPS proxy]
  P --> S[Saaras v4]
  P --> L[Sarvam 105B]
  P --> B[Bulbul v4 Flash]
  S --> P
  L --> P
  B --> P
  P --> A
  A --> T[Local tool dispatcher and validators]
  T --> D[(Existing Drift Ledger)]
  T --> V[Editable draft / computed savings cards]
  V -->|Explicit save| W[Existing ledger write methods]
  W --> D
  W --> R[LedgerScreen refresh]
```

- Device owns ledger, calculations, dates, consent, draft validation, execution and UI. Proxy only authenticates, validates, limits and forwards three named operations; no database or ledger access.

- Chat orchestration remains on device. Server injects fixed system prompt + canonical tools; client submits bounded conversation and sanitized tool results. Server never executes tool calls, uses SQL or receives database files.

- User types or records <=25 seconds (app limit, below upstream REST cap). Show transcript editable before Send. Audio is uploaded only after disclosure/explicit Record action; send corrected transcript to model only on Send.

- For financial queries, request user approval for a bounded aggregate snapshot (e.g., monthly category totals, budget, outstanding aggregate). Model requests more scope only after a new consent review. All totals remain computed locally. Display locally rendered numeric cards independent of LLM text.

- Voice expense drafts are in-memory, reviewed and saved to Personal only. TTS sends only text selected for read aloud. A locally composed success receipt reflects actual successful writes; never speak "saved" from an unconfirmed proposal.

- No automatic uploads on startup/refresh, local history only after disclosure and opt-in, no Family authentication requirement, no background recording, no data-driven model training by Kuber.

## 7. Kuber proxy v1 contract (internal proposal)

All content endpoints require Bearer token minted by proxy, `Cache-Control: no-store`, JSON error envelope, TLS. API key server secret only. Token is not the Sarvam key. Never use a shared hard-coded APK PIN.

| Route | Input | Successful output |
| - | - | - |
| GET /healthz | none | 200 {status:"ok"}; no model key/proxy environment disclosure |
| POST /api/v1/session | {deviceSecret} | {accessToken, expiresIn:900} for a consenting installation |
| POST /api/v1/transcribe | multipart file, language | {requestId, transcript, languageCode, languageProbability?} |
| POST /api/v1/chat | {turnId, language, messages:[...]} | {requestId, assistantMessage:{role,content,tool_calls?}, finishReason, usage?} |
| POST /api/v1/speak | {text, language} | binary audio/wav, request ID header |
| POST /api/v1/revoke | authenticated token | 204; invalidate token/session, clear client credential |

Validate allowed roles and tool-call pairing; server prepends system prompt and exact tool schemas. Reject caller-supplied system/developer messages, arbitrary tools, model, URL, token caps, or raw SQL. Set server model constants to three exact documented IDs. Restrict message history to 16 messages, 16 KiB request text, maximum result rows/categories, no attachments. Preserve tool-call IDs and serialized JSON arguments; never accept arbitrary execution requests. Rebuild bounded history when starting new turn and drop old tool-data beyond necessary scope.

Error envelope example (proxy-defined):

```json
{"error":{"code":"RATE_LIMITED","message":"Try again in a moment.","requestId":"opaque-id","retryable":true}}
```

400 VALIDATION, 401 AUTH_REQUIRED, 403 FORBIDDEN, 413 TOO_LARGE, 429 RATE_LIMITED (honor Retry-After), 502 UPSTREAM_BAD_RESPONSE, 503 UNAVAILABLE, 504 TIMEOUT, 402 QUOTA_EXHAUSTED. Do not relay upstream bodies containing input or credentials. No raw logs. App handles offline separately from quota or auth. Deadline per operation: STT 20s, chat 30s, TTS 20s (tune by live smoke test). Hard total chat turn deadline 75s. No automatic retries for chargeable requests after uncertain timeout; explicit retry button, respect quotas and cancellation. Local writes are independent of network and never retried automatically with a new operation ID.

## Shared local interfaces and invariants

```dart
// Proposed app-internal contract, not baseline code.
abstract interface class AssistantTransport {
  Future<Transcript> transcribe(VoiceClip clip, String language);
  Future<AssistantReply> chat(ChatTurn request);
  Future<SpeechAudio> speak(String text, String language);
}
```

Use typed immutable DraftBatch with locally generated draft ID, frozen date/vendor/items, stable `newOperationId()` per item, confirmation state and validation error. Use `parsePaise` for user-entered rupee strings; tool amountPaise is already a strict int. Ensure selected tags normalized, notes <=50 graphemes via checkedNote, nonempty labels, no future date, same purchase date/vendor for a batch (separate reviews when differing). No silent interpretation of ambiguous amount/day/vendor. User edits before confirming, sees total and Personal-only scope.

After confirm, call existing `ledger.spendItems(items, date, vendor: vendor)` with records of verified shape `(description: ..., paise: ..., tags: ..., note: ..., operationId: ...)`. Transaction atomic and idempotent; debounce and lock confirm. After success mark committed, show actual receipt, no duplicate replay; after uncertain error keep stable operation IDs and recheck existing rows before retrying. No automatic bill payments, modifications, family shares or deletions. P1 bill drafting only via existing `Ledger.add(...)` with explicit due date/optional fields and separate confirmation, not required for completion. Refresh only after route settles; use existing refresh() to invalidate overview/home widget/reminder updates. Family sync may continue its existing unrelated normal behavior but AI never calls it directly.

- Day 1 agree exact additional signatures for session redemption/revoke, request cancellation, tool argument/result types, scope approvals, draft save result and deterministic cards. Keep single definition in Ankan's files; update fake and parity tests together.
- Controller sequence: opt-in/auth -> user submit -> transport -> validate tool request -> compute local result -> preview outbound aggregate and approve once -> append original assistant tool-call and paired tool result -> transport again, max 3 rounds/5 calls, 75s total -> render text and trusted numeric cards. Denial uses generic status, never financial payload. Duplicate/malformed tool calls fail safely. Draft creation never invokes persistence; user-confirmed save is a separate local action, independent of network.
- Model IDs must be pinned by server: `sarvam-105b`, `saaras:v4`, `bulbul:v4-flash`. Mobile never calls Sarvam directly. Text/audio/aggregate disclosures are separate. No model reasoning content exposed.


## Your exclusive file ownership

| Path | Deliverable |
| --- | --- |
| `mobile/lib/assistant/assistant_config.dart` | Non-secret feature flag + HTTPS proxy URL checks |
| `mobile/lib/assistant/assistant_models.dart` | Typed messages, tool calls/results, consent snapshots, draft/receipt, typed errors, audio DTOs |
| `mobile/lib/assistant/assistant_transport.dart` | HTTP interface/implementation, session/revoke, multipart WAV, binary playback, timeouts, cancellation, normalized errors |
| `mobile/lib/assistant/assistant_tools.dart` | Static allowlist, strict argument validation, scope-aware local dispatch and round/call limits |
| `mobile/lib/assistant/assistant_ledger.dart` | Read-only bounded snapshots from injected Personal Ledger; validated confirmation-only atomic save adapter |
| `mobile/lib/assistant/savings_calculator.dart` | Pure integer-paise projections and feasible/shortfall outputs |
| `mobile/test/assistant/assistant_ledger_test.dart`, `savings_calculator_test.dart`, `assistant_tools_test.dart`, `assistant_transport_test.dart`, `assistant_privacy_test.dart` | Unit and payload boundary tests; coordinate shared privacy tests with Ayush |
| `.gitignore` | Narrow exceptions for sanitized hackathon docs, proxy README and .env.example; no secrets |
| `README.md`, `SECURITY.md` | Final integration/security docs with Ayush's evidence |

```text
proxy/
  package.json
  package-lock.json
  tsconfig.json
  .env.example
  README.md
  Dockerfile
  src/
    server.ts                   # Express app, TLS behind hosting platform
    config.ts                   # required env validation, no secrets in responses
    auth.ts                     # anonymous installation sessions + token validation
    limits.ts                   # per-principal/IP/global budget and throttling
    schemas.ts                  # zod validated requests + response normalization
    tools.ts                    # canonical JSON tool definitions
    prompt.ts                   # fixed trusted system prompt
    sarvam.ts                   # fixed-origin upstream fetch with deadlines
    routes/chat.ts
    routes/transcribe.ts
    routes/speak.ts             # Ayush-owned; Ankan registers route
    services/bulbul.ts          # Ayush-owned
    routes/session.ts
  test/
    auth.test.ts
    chat.test.ts
    transcribe.test.ts
    speak.test.ts               # Ayush-owned
    security.test.ts
docs/hackathon/
  eligibility.md
  api-contract.md
  privacy.md
  demo-script.md
  baseline-and-changelog.md
```

Use Express + zod + jose + a memory-bounded multipart parser (e.g. multer); native fetch/FormData; node\:test or Vitest + Supertest; use lockfile and SCA. Deployment as one small HTTPS service, platform secret manager, no persistent content or cloud ledger. Use accessible deployment provider agreed by team, not a hard-coded host. Do not deploy public unprotected billing endpoints.

You own the proxy except the three Ayush-owned Bulbul files above, and all listed docs; Ayush contributes demo-script and UI details. Do not edit Ayush's controller, screens, voice/preferences/credentials, main.dart, settings.dart, pubspec/lockfile or manifest except with explicit agreement.

## Implementation details — server

## 6. Verified Sarvam API contracts

Use HTTPS origin `https://api.sarvam.ai`, server-side header `api-subscription-key: <SARVAM_API_KEY>` (never mobile). Every request pins model ID; no fallback to other model IDs. REST only for the sprint.

### 6.1 Sarvam 105B

POST `/v2/chat/completions`, JSON:

```json
{
  "model": "sarvam-105b",
  "messages": [
    {"role":"system","content":"<server controlled financial assistant prompt>"},
    {"role":"user","content":"What did I spend this month?"}
  ],
  "tools": [
    {"type":"function","function":{
      "name":"get_month_summary",
      "description":"Read approved personal-ledger aggregate for a calendar month",
      "parameters":{"type":"object","properties":{"month":{"type":"string"}},"required":["month"],"additionalProperties":false}
    }}
  ],
  "tool_choice": "auto",
  "parallel_tool_calls": false,
  "temperature": 0.2,
  "reasoning_effort": "none",
  "max_tokens": 700,
  "stream": false
}
```

Parse `choices[0].message.content` (nullable), `finish_reason`, `message.tool_calls[]`, each with id/type/function.name/function.arguments (JSON-encoded string), optional usage and provider ID. Treat malformed response, empty choices and truncation as errors. Don't show reasoning_content. Prefer explicit bounded non-streaming request and validate every arguments field locally. On tool result send original assistant tool-call message plus corresponding tool message:

```json
{"role":"tool","tool_call_id":"call_123","content":"{\"ok\":true,\"month\":\"2026-12\",\"spentPaise\":3240000}"}
```

The second request includes history and tools, MAX 3 tool rounds per user turn, MAX 5 calls total, duplicate signature detection; final no-tool request if needed. No retry loop after tool exhaustion. The [Day 1 record](docs/hackathon/day-1.md) covers the verified V2 savings exchange with `reasoning_effort` set to `"none"`. API reference: [https://docs.sarvam.ai/api-reference/chat/chat-completions-v2](https://docs.sarvam.ai/api-reference/chat/chat-completions-v2) ; guide: [https://docs.sarvam.ai/api/token-factory/chat-completions](https://docs.sarvam.ai/api/token-factory/chat-completions) .

### 6.2 Saaras v4

POST `/speech-to-text`, multipart/form-data. Fields: file (audio/wav or documented m4a), model=saaras\:v4, mode=transcribe, language_code=unknown (auto) or chosen en-IN/hi-IN/bn-IN. App records mono 16 kHz PCM WAV if supported; prefer standard header, not raw PCM. Let multipart library set boundary. Optional keyterms JSON field only if useful and no personal data. 30-second upstream cap, 25-second client cap, proxy validates real WAV header/duration and limits to 2 MiB. Accept WAV only for MVP to avoid complex decoding and compressed-media abuse.

```json
{"request_id":"example","transcript":"আজ বাজারে ৮৫০ টাকা খরচ করেছি","language_code":"bn-IN","language_probability":0.97}
```

Language code may be null; probability may be absent. This is language confidence, NOT confidence of transcription or monetary accuracy. Always show editable transcript; never auto-send or save based on it. Reference: [https://docs.sarvam.ai/api-reference/speech-to-text/transcribe](https://docs.sarvam.ai/api-reference/speech-to-text/transcribe) ; [https://docs.sarvam.ai/api/api-guides-tutorials/models/saaras](https://docs.sarvam.ai/api/api-guides-tutorials/models/saaras) .

### 6.3 Bulbul v4 Flash — Ayush owns implementation; reference only for Ankan

POST `/text-to-speech`, JSON:

```json
{"model":"bulbul:v4-flash","text":"You spent 850 rupees on groceries.","language_code":"en-IN","speaker":"simran_en_customer","output_audio_codec":"wav","speech_sample_rate":22050,"pace":1.0}
```

REST uses **text**, **language_code**, not target_language_code (which appears in some third-party integrations). Response JSON `{"request_id":"...","audios":["<base64 WAV>"]}`. Validate size and WAV header; return binary audio/wav from proxy. 2500 characters upstream, app cap 1000 characters; split at sentence boundary only if required (prefer concise read-aloud). Choose approved persona IDs in official voice catalog and pin server-side mapping; documented examples `simran_en_customer` (English) and `ritu_hi_customer` (Hindi); Bengali persona ID must be selected and smoke-tested in catalog before completion. Do not invent voice IDs or use old v3 names. For unverified language, offer text and explicit English/Hindi playback instead of silent substitution. Audio playback optional; no auto-play in public. Reference: [https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/rest-api](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/rest-api) ; [https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/best-practices](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/best-practices) .

## 13. Configuration and reproducible development

```dotenv
# proxy/.env.example — placeholders only; .env remains ignored
SARVAM_API_KEY=
DAILY_DEVICE_LIMIT=100
DAILY_GLOBAL_LIMIT=0
UPSTASH_REDIS_REST_URL=
UPSTASH_REDIS_REST_TOKEN=
PORT=8080
DAILY_CHAT_LIMIT=200
DAILY_STT_LIMIT=100
DAILY_TTS_LIMIT=100
```

Validate server-only credentials and daily caps at boot. Use a per-boot signing key. Do not use example blank values as working credentials. Choose capped API budget together; verify current account credits, rate limits, billing and models on Sarvam dashboard. No paid calls without team authorization. Document quota/credential setup without secrets.

## 9. Security and privacy controls

- Feature flag defaults off; non-secret `AI_PROXY_URL` build define only. Require HTTPS except isolated local debug with explicit debug-only config. No hardcoded bearer/API keys in Dart defines, APK, repo, logs, screenshots, examples, CI or Git history. Use server env secret and rotate on exposure.

- After consent use `AssistantDevice` for anonymous activation, secure local history and single-flight renewal. Disable clears history and session, attempts revocation and retains only the random installation identity. Keep the offline ledger independent.

- Rate limits apply to sessions (5/10 min per peer) and each installation (10 chat/min, 6 STT/min, 6 TTS/min, 2 concurrent). Keep short windows in memory and reserve UTC daily attempts atomically in Upstash on Render. Store counters only. A quota outage blocks paid requests. Keep the provider key and Redis token server-side.

- No content logs, analytics, crash reports containing text, audio or finance payloads. Only redacted request-id, model, status, elapsed time and token/byte counts. Disable hosting body logging; inspect config. Never store provider responses server-side. Enforce mp/time/character/token limits before calling vendor; allowlist MIME + WAV signature, request parser budgets; close connections on abort, cleanup.

- Explicit feature disclosure: Sarvam cloud receives audio for STT, text and consented summaries for LLM, and selected response text for TTS; data transmitted to vendor may be retained by it. Do not promise zero retention, zero training or legal compliance; model API data retention/training terms were not confirmed in retrieved docs. Ask Sarvam support for current terms and document them before public rollout. Use synthetic financial data in hackathon demos and live API tests.

- Redact obvious Aadhaar/PAN/account/UPI/phone/email patterns from typed transcript preview; warn regex imperfect. No ledger labels, receipts, notes, attachments, backup exports, raw transactions or loan counterparty names transmitted. Audio voice may contain identifiers, explicitly warn before upload; no claim of automatic audio anonymization.

- Treat transcript, tool output, user text and model response as untrusted. Prompt injection defenses are enforced at tool/scope and network layers, not just prompt. No remote tool config or arbitrary URLs. UI displays plain selectable text, never executes HTML/links/commands. Strip control chars, reject unknown fields. No LLM access to secrets, filesystem, FamilyService or DB connection.

- Threat tests: stolen demo token/expired token, unauthenticated requests, forged model payload, prompt injection, data exfiltration request, malformed model args, oversized audio, retries, duplicate confirms, background/resume, feature off, Family record never passed.

## Implementation details — device finance core

- Reuse the existing injected Ledger: `ledger.overview(month)`, `expensesBetween(start,end)` (exclusive end), `bills()`, `schedules()`, existing `spendItems`. Never use overviewProvider for AI reads (it generates scheduled bills); never open a second DB.
- Reuse `Expense.category` (first tag, or uncategorized), `rankedCategories`, `money`, `parsePaise`, and existing operation-ID mechanism; paid bills and managed loan projections already appear in expenses. No double counting. Avoid schema changes.
- Provide separate computation and outbound serialization; require approval on exact bounded snapshot before attaching to chat. Never transmit original ledger row or raw names/vendor notes. Local reviewed labels are only for UI.
- A draft remains immutable once confirm starts. Stable per-item operation IDs, atomic transaction, recheck uncertain result without new IDs. Controller invokes only after explicit user confirmation.

## 8. Tool calling, deterministic data contracts and savings logic

Tool names exposed in proxy/src/tools.ts and mirrored in client validators (contract parity test). All functions registered in a static switch; JSON schema additionalProperties=false, validate independently via typed DTOs; unknown/invalid tool result is safe error, not execution. Limits: 5 tool calls/turn, month YYYY-MM within current month or prior 12 months, current local date from device, amounts positive int paise <= 999999999999 (matches max 10 rupee digits accepted by parsePaise); strict date validity by round trip, no timezone conversion of calendar date, no future expenses, max 10 draft items. Tool result never sends row IDs, notes, names, account details, raw tags or invoice content. Only normalized approved categories; unknown custom tags become other unless user explicitly approves them. Never summarize Family cache.

| Tool | Validated args | Local behavior |
| - | - | - |
| get_month_summary | {month} | ledger.overview(month) => spentPaise, budgetPaise nullable, remainingPaise nullable, outstandingPaise (all unpaid bills, not month-only), period/asOf. No generation of bills in tool. |
| get_category_breakdown | {month} | group same Expense.category primary tag to avoid double count; permitted category sums, other aggregate; reconcile with spent. |
| get_budget_status | {month} | overview limits => aggregate spent/limit/remaining per approved category; no inferred budget when unset. |
| get_outstanding_summary | {} | ledger.bills(); unpaid total, count, overdue count and due-within-7-days total; missing due tracked separately; no vendor names. |
| get_recurring_summary | {} | ledger.schedules(); active monthly/yearly counts and normalized commitments; annual amounts label annual; never project unpaid bill plus future schedule as actual spend. |
| compare_months | {currentMonth, previousMonth} | same elapsed days for current partial month vs prior month; clamp dates to month length; label period explicitly. Return no percent when baseline zero. |
| propose_expenses | {date,items:[{description,amountPaise,category}],vendor?} | validate and create pending drafts locally; tool returns status draft_ready, NEVER writes; avoid replaying original description/vendor in tool result. |
| propose_savings | {month,targetPaise,cuts:[{category,proposedReductionPaise}]} | calculate from exact allowed categories and latest approved aggregate; reject duplicate categories/negative or excess reductions; local feasibility summary. |

Tool result example:

```json
{"ok":true,"period":{"start":"2026-12-01","endExclusive":"2027-01-01","asOf":"2026-12-23"},"spentPaise":3240000,"budgetPaise":3500000,"remainingPaise":260000,"outstandingPaise":450000,"scope":"personal","currency":"INR"}
```

For each tool invocation check consent for outgoing aggregate before attaching tool result. If denied, send generic denied status only. Data preview shows exact approved amounts and category scope; text and audio have separate consent. Snapshot caching only for current turn; invalidate on ledger write/restore/dispose. For read tools with multiple queries use overview transaction for consistent snapshot and avoid holding any DB transaction open during network/consent waits.

### Financial calculations

- Use integer paise (never floating currency); existing money() formatting. Existing `LedgerMonth.spent` is authoritative for actuals. `outstanding` is all unpaid bills, independent of selected month. Existing loan projections mean some lending principal may count as spending; do not recommend cutting contractual loan payments or classify lending as discretionary.

- Default baseline last completed month; current partial-month data displayed as actual-to-date, no extrapolation unless clearly labeled and explicitly requested. If not enough data, say so and allow manual hypothetical adjustments. Baseline target is *spending reductions*, not income savings. Actual saving from income cannot be computed without income, taxes, obligations and reserve considerations.

- Allow cuts initially only for dining, entertainment, shopping, subscription, with user ability to exclude each; never automatically target groceries, housing, education, healthcare, utilities, lending or other obligations. Local rule: 0 <= cut <= baseline actual; no duplicates. projectedSpend=baselineSpend-sum(cuts); potentialReduction=sum(cuts); shortfall=max(0,target-potentialReduction). No annual promise: optionally show if repeated for 12 months, labeled hypothetical. Validate target positive; return feasible=false if shortfall >0; do not invent missing categories.

- Show exact local results in cards and compose spoken numerical recap from local values. Model explanations can be wrong: label suggestions, prohibit unexplained figures and never let generated prose override numeric cards. If model supplies inconsistent numbers, show deterministic card and generic explanation instead.

- Example synthetic baseline: dining ₹6,500 -> cut ₹3,000; shopping ₹8,000 -> cut ₹3,500; subscription ₹2,500 -> cut ₹1,500; entertainment ₹4,000 -> cut ₹2,000. Sum achievable target ₹10,000, not already saved; repeat-12-month illustration ₹1,20,000. Baseline total ₹32,400 -> ₹22,400.

## Daily implementation checklist

| Date | Your work | Handoff / done condition |
| --- | --- | --- |
| Fri 25 Dec | Confirm eligibility/baseline and budget; scaffold proxy + auth; define DTOs and canonical tool schemas; smoke 105B and Saaras; provide shared helper and register Ayush’s speak route when ready; seed ledger/calculator unit tests | Share typed contracts, example messages/errors, fake fixtures and safe dev endpoint. Ayush can build against fake; authenticated synthetic three-model smoke jointly. |
| Sat 26 Dec | Build ledger read tools, validation, aggregate scope DTOs, transport history bounds; test parity and totals | Typed chat tool call roundtrip reconciles with Analytics; consent data and error shapes fixed. |
| Sun 27 Dec | Finish savings projections, proposal parsing, atomic/idempotent save adapter and proxy request limits | Ayush completes voice -> draft -> confirmation -> save -> Bulbul; repeat confirm cannot duplicate. |
| Mon 28 Dec | Security/contract/regression tests; quota/timeouts/revoke, privacy payload inspection and malicious tool tests | Inspect redacted logs, capture actual test outputs; reject unauthorized data or operations. |
| Tue 29 Dec | Proxy release candidate with approved HTTPS host, sanitized docs and eligibility/baseline/new contribution evidence; scanner check | Freeze P0 contract; provide reproducible setup, verified model evidence and demo numbers. |
| Wed 30 Dec (buffer) | Confirm official instructions/cutoff, verify final repo/diff and shared submission | Submit only with approved repo visibility, evidence and both names. |

P1 only after P0 gates: compare_months, expanded recurrence summaries or other optional features. Drop these before reducing auth, consent, financial correctness or the 3 real AI models.

## Tests you own

Own shared auth, limits, transport and cross-route security tests; Ayush owns upstream Bulbul and speak route unit tests. Jointly smoke-test all three models.

- Source baseline: from mobile directory run `flutter pub get`, `flutter analyze`, `flutter test`; record existing failures rather than fixing unrelated work. Use same SDK as current project. From proxy run `npm ci`, `npm run typecheck`, `npm test`, `npm audit` and dependency review. Format changed Dart and TS. No live credentials in tests.

- Ledger adapter tests (NativeDatabase.memory): unpaid vs paid bill, paid bill exactly once, recurring bill not generated by a read tool, first tag only, uncategorized/custom tag and projected lending, interest expenses, expense period boundaries/December rollover, empty data, missing budget, overspend negative remaining, exact local totals.

- Calculator: synthetic target above, zero/no target, insufficient categories, duplicate cuts, integer limits, percent baseline zero, partial-month comparison, cut above actual, protected category, no annual guarantees.

- Tool validation: malformed/unknown name, non-string arguments, overflow/fractional amount, invalid date, future expense, too many items, missing scope, denied consent, duplicate calls, round limit, nullable content, finish_reason length, invalid tool_call_id, interrupted network after tool response. No model may execute writes.

- Persistence: concurrent confirm taps; identical stable operation IDs and repeat attempt after uncertain result; transaction rollback on bad item; cancel -> no write; successful write refreshes dashboard/budgets. Test distinct same-price expenses not deduplicated accidentally.

- Transport: mock 200/400/401/402/403/413/429/500/503/timeout, malformed JSON, oversized body/invalid WAV, null language, absent optional fields, bounded message history, correct model IDs and upstream path/auth, no unknown client tools/system prompt allowed.

- Privacy: mock transport captures payload and proves no Family records/IDs/notes/vendor/loan names/documents, startup with AI disabled makes zero AI network calls, delete/revoke clears session, app-private audio cleanup, no token or finance log.

Cover invalid, expired and revoked tokens, concurrent anonymous sessions, rate limits, persistent caps, fixed models and origin, invalid roles or tools, malformed upstream JSON, WAV validation, the 2 MiB limit, log privacy, timeouts and cancellation. Use synthetic providers without live credentials.

```sh
# In the separate hackathon repo; add these scripts in proxy/package.json
cd proxy
npm ci
npm run build
npm test
cd ../mobile
flutter pub get
flutter analyze
flutter test test/assistant/assistant_ledger_test.dart test/assistant/savings_calculator_test.dart test/assistant/assistant_tools_test.dart test/assistant/assistant_transport_test.dart test/assistant/assistant_privacy_test.dart
flutter test
```

## Definition of done (your side)

- [ ] Legitimate consented calls to the three exact model IDs; redacted synthetic evidence.
- [ ] Session/revoke, expiry, quotas, request/response validation, deadlines, bounded model tool loop contract and no keys on device.
- [x] Synthetic Personal totals match Analytics with paid bills and primary categories. Reads do not generate scheduled bills or access Family data.
- [ ] Deterministic ₹10,000 reduction example / ₹0 shortfall; higher target returns shortfall; no ledger writes for savings.
- [ ] Strict draft validation and confirmation-only atomic/idempotent write; failed/cancelled draft creates no transaction.
- [ ] Tests, analysis, security inspection and known limitations recorded truthfully.
- [ ] Documentation and approved release candidate, no publish to original repo.

## Codex kickoff prompt — Ankan
```text
Read this role plan, the master plan, local AGENTS.md and actual git status/HEAD. Work only on the agreed separate hackathon repository and feature/sarvam-ai-integration-ankan branch. First report source drift, eligibility/credential blockers, proposed DTO signatures and proxy contract. Implement only Day 1's bounded proxy/session/auth and shared typed contract slice, with in-memory synthetic tests. Do not change Ayush-owned Bulbul route/service/tests, UI, dependencies or controller; no schema changes, Family access, secrets or direct mobile-to-Sarvam calls. Use actual tests and list changed files, commands/results, unresolved checks and handoff for Ayush. Do not push, deploy or publish without approval.
```

## Sources (accessed 23 Dec 2026)

- Kuber public repository and snapshot: [https://github.com/CodeWithAnkan/Kuber](https://github.com/CodeWithAnkan/Kuber) ; [https://api.github.com/repos/CodeWithAnkan/Kuber/git/trees/0b52ab2229bc2ddf6dbb0712a08fb7c3c7f279bb?recursive=1](https://api.github.com/repos/CodeWithAnkan/Kuber/git/trees/0b52ab2229bc2ddf6dbb0712a08fb7c3c7f279bb?recursive=1) (snapshot/commit sourced via main branch).

- Hackathon rules: [https://www.sarvam.ai/year-end-hackathon](https://www.sarvam.ai/year-end-hackathon) ; registration [https://luma.com/b6qvpfh5](https://luma.com/b6qvpfh5)

- Chat reference: [https://docs.sarvam.ai/api-reference/chat/chat-completions-v2](https://docs.sarvam.ai/api-reference/chat/chat-completions-v2) ; guide [https://docs.sarvam.ai/api/token-factory/chat-completions](https://docs.sarvam.ai/api/token-factory/chat-completions)

- Saaras: [https://docs.sarvam.ai/api/api-guides-tutorials/models/saaras](https://docs.sarvam.ai/api/api-guides-tutorials/models/saaras) ; [https://docs.sarvam.ai/api-reference/speech-to-text/transcribe](https://docs.sarvam.ai/api-reference/speech-to-text/transcribe) ; [https://docs.sarvam.ai/api/api-guides-tutorials/speech-to-text/rest-api](https://docs.sarvam.ai/api/api-guides-tutorials/speech-to-text/rest-api)

- Bulbul: [https://docs.sarvam.ai/api/api-guides-tutorials/models/bulbul](https://docs.sarvam.ai/api/api-guides-tutorials/models/bulbul) ; [https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/rest-api](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/rest-api) ; [https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/best-practices](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/best-practices)

- Support/clarification: [https://docs.sarvam.ai/api/getting-started/help](https://docs.sarvam.ai/api/getting-started/help)
