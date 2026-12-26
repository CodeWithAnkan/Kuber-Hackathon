# Kuber × Sarvam AI — Implementation plan for Codex

**Current milestone** — Ankan owns both tracks after the Day 2 integration. [Current contracts](docs/hackathon/api-contract.md) and [acceptance evidence](docs/hackathon/day-2.md) supersede older scope. Personal only, four Sarvam models, ten Indian languages plus English, local projections and explicit expense confirmation. No new release or deployment is authorized.

**26 December update** — Start with the [Member A checklist](docs/hackathon/day-2.md) and [Ayush integration guide](docs/hackathon/api-contract.md). Anonymous activation and opt-in local history supersede the Day 1 flow. Ankan completed the glowing Personal Home button, Stitch onboarding, privacy opt-in, automatic activation, secure persistence, renewal and revocation. Ayush may restyle these without changing authentication logic.

**Track:** Save More Money | **Team:** Ankan Chatterjee + teammate | **Prepared:** 23 December 2026 (IST)\
**Target:** five development days, 25–29 December; submission buffer on 30 December\
**Status:** [Day 1 local work complete, rollout and release pending](docs/hackathon/day-1.md#closeout-and-26-december-restart)\
**Repository:** [CodeWithAnkan/Kuber-Hackathon](https://github.com/CodeWithAnkan/Kuber-Hackathon)\
**Original Kuber audit reference:** `0b52ab2229bc2ddf6dbb0712a08fb7c3c7f279bb` (public GitHub API snapshot)\
**Baseline:** Android Flutter app, `kuberai_mobile`, version `0.4.2+12`, Apache-2.0.

## 0. Instructions to Codex

This document is the implementation brief, not authorization to restructure or publish the repository. Work on an agreed feature branch; inspect local AGENTS.md, git status, actual HEAD and existing uncommitted changes first. Use `CodeWithAnkan/Kuber-Hackathon` with initial commit `5dd03d0` and migrated Day 1 commit `0d7ba0a` for local comparisons. Do not overwrite existing user changes. If a newer implementation conflicts with this plan, preserve it and adapt the integration; report the difference. Do not push or publish releases without Ankan's approval.

Implement incrementally, with tests alongside each feature. Start with the eligibility and credentials gates below. Keep the app's personal finance workflows usable with the AI feature entirely disabled, no network, no sign-in and no AI proxy configured. No migration to MongoDB or cloud financial storage; retain existing Family functionality unchanged. No model-generated SQL. No autonomous writes or financial transfers. Avoid unrelated redesigns, dependency upgrades, version bumps or signing changes.

## 1. Eligibility and scoring gates

Official event [site](https://www.sarvam.ai/year-end-hackathon) and [registration listing](https://luma.com/b6qvpfh5) describe an online sprint from Dec 25 to Dec 30 with submission closure Dec 30, solo/team up to four, one main track per submission. Both members fit the team-size rule. A project must integrate at least one Sarvam product; the public leaderboard uses public source repositories and commit days to verify actual use. The event page weights the leaderboard at 10% and judging at 90%. Final instructions will arrive via Discord; the progress form is not the final submission.

**Critical unresolved eligibility:** the original Kuber repository was created Dec 15, before kickoff. The publicly retrieved event rules do not explicitly permit or prohibit extensions to an existing app. The FAQ's interactive answers and numerical scoring configuration were not exposed in retrieved text. Consequently, 30 product points (10 per product, max three, as stated by Ankan) is a target, not independently guaranteed; confirm all three distinct model integrations, existing-code eligibility, expected branch, team registration mapping and scoring caps with organizers before coding or submitting. Do not pretend Kuber was created during the sprint.

Suggested Discord question:

> We are a two-person student team entering Save More Money. Kuber is our existing open-source local-first Flutter expense tracker (public since Dec 15). May we submit a new opt-in savings assistant built during Dec 25–30 on top of that clearly identified baseline? Will sarvam-105b, saaras\:v4 and bulbul\:v4-flash count as three separate verified products when called by a secure proxy in the same public repo? Which branch does the scanner inspect and what is the exact submission cutoff/time zone?

Record the response in `docs/hackathon/eligibility.md`. If reuse is prohibited, ask whether a standalone new companion with synthetic fixtures and documented interfaces is acceptable; do not misrepresent eligibility. Before kickoff, limit work to planning/registration unless organizers allow development. Preserve baseline commit in submission notes. Register both members as instructed; agree a team name and canonical submission email. Store API credits and keys in secure deployment environment only.

## 2. Product vision and scope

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

## 3. Source-code audit

Fetched the recursive tree and relevant source directly from the public repository at the audited snapshot. Reviewed the files below and relevant method bodies; this is an architectural integration audit, not a line-by-line vulnerability audit. No code was checked in, executed, built or tested. Existing tests listed below are test assets, not passing-test claims.

Root structure: `mobile/` (Flutter Android), `family_web/`, `supabase/migrations/`, `supabase/tests/`. No existing AI proxy directory in the tree. Current app already has **optional online Family sharing via Supabase**, not an entirely cloud-free product. AI must be a separate service and must not read, transmit or share Family data.

| Existing path (relative to repository) | Verified observations / integration relevance |
| - | - |
| `mobile/pubspec.yaml` | Dart >=3.13.0 <4.0.0; http, Riverpod 3, Drift, path_provider, crypto, ML Kit, material_ui, liquid_glass_renderer, Supabase, Google sign-in, app_links already present. Add only required capture/player/preference dependencies. |
| `mobile/lib/local_database.dart` | `openLedger()` constructs Ledger via LazyDatabase and NativeDatabase.createInBackground at application documents/ledger.sqlite. Reuse injected instance; never open a second DB for assistant. |
| `mobile/lib/ledger.dart` | Ledger extends GeneratedDatabase, manual SQL schema v8, FK enabled, busy_timeout=350. `overview(DateTime)` uses transaction; `expensesBetween(start,end)` exclusive end; `bills()`, `schedules()`; `spendItems(List<ExpenseItem>, DateTime, {String? vendor})` transaction; `add(vendor, paise, due, ...)`. Existing operation-ID uniqueness and positive amount checks. |
| `mobile/lib/ledger.dart:495–533` | `_readExpenses` joins paid bills with expenses and projects loan-interest and outstanding lent-principal (if count-as-spending) into spending. Do not sum bills + expenses again or implement independent loan arithmetic. |
| `mobile/lib/ledger.dart:869–975` | Bill.paidOn/due, Expense.category first tag or uncategorized, Expense.managedByLoan, LedgerMonth.spent/outstanding, normalizeTags, parsePaise, day, monthKey, money. Amounts in integer paise. |
| `mobile/lib/main.dart` | `main()`, ProviderScope, LedgerScreen, overviewProvider (generates scheduled bills then syncs reminders), \_LedgerScreenState.refresh(), perform(), chooseEntry(), openEditor(), settings(), AppBar actions. Reuse root ledger, screen navigation and refresh. Do not invoke provider from AI read tools, because it can generate bills. |
| `mobile/lib/capture.dart:37–71,126–275` | BillEditor accepts Suggestions, spentOn, original data, family/shareTarget and startBulk; no general list of prefilled voice items. Local save uses spendItems/add, then returns date. Family save path is separate. Dedicated assistant review avoids changing scanner/editor forms in MVP. |
| `mobile/lib/carbon.dart` | Existing Glass, RupeeField, FormActions, confirmChange, Segments, editorRoute, carbonTheme, withPress usage; primary tag categories (groceries, dining, transport, utilities, shopping, housing, entertainment, subscription, health, education); byCategory/sumOf/rankedCategories. Reuse theme; multi-tag expense counted only once. |
| `mobile/lib/dashboard.dart` | Dashboard + DashboardTotals; personal totals UI has animation. Use parent refresh rather than replacing cards. |
| `mobile/lib/planning.dart` | Budgets and category limits, calendar and askLimit; no new budgeting store. |
| `mobile/lib/analytics.dart` | AnalyticsState fetches expensesBetween and uses rankedCategories. Verify assistant tests against same figures. |
| `mobile/lib/quick_add.dart` | QuickAction enum camera/gallery/pdf/expense/bill/loans; QuickAddRoute. Optional P1 voice entry, not necessary for P0. |
| `mobile/lib/settings.dart` | SettingsScreen sections BACKUP & RESTORE, APP & UPDATES, conditional ACCOUNT; add optional AI section without altering existing update/backup. |
| `mobile/lib/family.dart` | FamilyService, Supabase/Google sign-in, separate family_local cache; exclude family and sync APIs from AI tools. |
| `mobile/lib/backup.dart`, `mobile/lib/recurring.dart`, `mobile/lib/app_update.dart`, `mobile/lib/home_widgets.dart` | Keep behavior unchanged; assistant preferences/session data outside finance backup, no schema migration. |
| `mobile/android/app/src/main/AndroidManifest.xml` | INTERNET already present; RECORD_AUDIO absent. Existing backup disabled. Add recording permission only; preserve providers, deep links, updater and notification receivers. |
| `mobile/android/app/build.gradle.kts` | Existing release signing and Family dart-define processing. Do not change namespace/signing/minSdk unless a dependency makes it mandatory and owner approves. |
| `mobile/test/spending_test.dart`, `mobile/test/home_totals_test.dart`, `mobile/test/loan_and_entry_test.dart` | Tests use in-memory Drift Ledger and Flutter test widgets; good models for finance regression tests. |
| `mobile/test/family_sync_test.dart`, `mobile/test/family_ui_test.dart`, `supabase/tests/family_permissions.sql` | Existing Family behaviors and database permission tests; no change required from AI. |
| `README.md`, `SECURITY.md`, `.gitignore` | Existing release/security policy. Root ignore includes .env.\*, node_modules, \*.md, SQLite and signing artifacts. Add focused exceptions for sanitized documentation and example env, never force-add keys. |

Permanent source URLs use [https://github.com/CodeWithAnkan/Kuber/blob/0b52ab2229bc2ddf6dbb0712a08fb7c3c7f279bb/](https://github.com/CodeWithAnkan/Kuber/blob/0b52ab2229bc2ddf6dbb0712a08fb7c3c7f279bb/) followed by the path above.

## 4. Proposed architecture and data flow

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

## 5. Exact proposed file map

All paths here are relative to root. Only the baseline paths in Section 3 exist today; the following are planned changes.

### Edit existing

| File | Change | Owner |
| - | - | - |
| `mobile/pubspec.yaml`, `mobile/pubspec.lock` | Add compatible `record`, `just_audio`, `shared_preferences`, `flutter_secure_storage` after checking resolutions; retain current http/Riverpod; if package incompatible prefer a maintained alternative approved by team. Commit lockfile. | B |
| `mobile/android/app/src/main/AndroidManifest.xml` | Add uses-permission RECORD_AUDIO, optional microphone feature if required=false; no new exported component/service, no cleartext traffic. | B |
| `mobile/lib/main.dart` | Inject AI dependencies into LedgerScreen with optional defaults to keep existing widget tests. Add Personal Home AppBar entry near settings/search (overflow on tight widths); use editorRoute and await route.completed; refresh via existing perform/refresh after confirmed writes. Add settings callbacks. No new tab index. | B |
| `mobile/lib/settings.dart` | Optional AI settings entry and disclosure screen; keep app update and backup section intact. | B |
| `mobile/lib/quick_add.dart` | P1 only: QuickAction.voice + row; coordinate chooseEntry exhaustive switch and tests; omit for P0. | B |
| `.gitignore` | Add narrow negations for docs/hackathon/\*.md, proxy/README.md, proxy/.env.example, and plan if approved. Existing *.md and .env.* patterns otherwise swallow new docs/config. Never commit real .env or local credentials. | A |
| `README.md`, `SECURITY.md` | Describe opt-in cloud inference, Personal-only scope, auth setup, limitations, reporting; add hackathon feature/demo evidence only after implementation. | A+B |

Do NOT change `ledger.dart`, `local_database.dart`, schema v8, backup format, Family schema or app signing for MVP. If existing API proves insufficient, request review first and add focused regression tests.

### Create Flutter files

```text
mobile/lib/assistant/
  assistant_config.dart          # non-secret AI_PROXY_URL, optional feature flag
  assistant_models.dart          # typed DTOs, consent, draft, typed errors
  assistant_transport.dart       # interface + HTTP implementation, cancellation
  assistant_tools.dart           # strictly validated local allowlist/dispatch
  assistant_ledger.dart          # read-only bounded snapshots and local save adapter
  savings_calculator.dart        # integer-paise projection and checks
  assistant_controller.dart      # Riverpod/controller lifecycle, state machine
  assistant_preferences.dart     # disabled by default, consent version, language
  assistant_credentials.dart     # origin-bound consent and token in secure storage
  assistant_voice.dart           # recorder/player abstractions and temp cleanup
  assistant_screen.dart          # chat, status, chips, hold/record UI
  assistant_review.dart          # outbound scope + transaction-review UI
  assistant_cards.dart           # actuals, category cuts, shortfall, pending draft
  assistant_settings.dart        # toggle, language, clear/revoke session
mobile/test/assistant/
  assistant_ledger_test.dart
  savings_calculator_test.dart
  assistant_tools_test.dart
  assistant_transport_test.dart
  assistant_controller_test.dart
  assistant_voice_test.dart
  assistant_screen_test.dart
  assistant_review_test.dart
  assistant_privacy_test.dart
```

A owns transport, tools, ledger adapter, calculator, models and corresponding tests; B owns preferences/credentials, voice, UI/controller and corresponding widget/voice tests. Agree models/transport early; B starts on fake transport while A builds proxy. Both review shared contract changes.

### Create proxy (proposed Node.js LTS + TypeScript, not existing code)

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
    routes/speak.ts
    routes/session.ts
  test/
    auth.test.ts
    chat.test.ts
    transcribe.test.ts
    speak.test.ts
    security.test.ts
docs/hackathon/
  eligibility.md
  api-contract.md
  privacy.md
  demo-script.md
  baseline-and-changelog.md
```

Use Express + zod + jose + a memory-bounded multipart parser (e.g. multer); native fetch/FormData; node\:test or Vitest + Supertest; use lockfile and SCA. Deployment as one small HTTPS service, platform secret manager, no persistent content or cloud ledger. Use accessible deployment provider agreed by team, not a hard-coded host. Do not deploy public unprotected billing endpoints.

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

### 6.3 Bulbul v4 Flash

POST `/text-to-speech`, JSON:

```json
{"model":"bulbul:v4-flash","text":"You spent 850 rupees on groceries.","language_code":"en-IN","speaker":"simran_en_customer","output_audio_codec":"wav","speech_sample_rate":22050,"pace":1.0}
```

REST uses **text**, **language_code**, not target_language_code (which appears in some third-party integrations). Response JSON `{"request_id":"...","audios":["<base64 WAV>"]}`. Validate size and WAV header; return binary audio/wav from proxy. 2500 characters upstream, app cap 1000 characters; split at sentence boundary only if required (prefer concise read-aloud). Choose approved persona IDs in official voice catalog and pin server-side mapping; documented examples `simran_en_customer` (English) and `ritu_hi_customer` (Hindi); Bengali persona ID must be selected and smoke-tested in catalog before completion. Do not invent voice IDs or use old v3 names. For unverified language, offer text and explicit English/Hindi playback instead of silent substitution. Audio playback optional; no auto-play in public. Reference: [https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/rest-api](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/rest-api) ; [https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/best-practices](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/best-practices) .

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

### Draft lifecycle and commit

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

## 9. Security and privacy controls

- Feature flag defaults off; non-secret `AI_PROXY_URL` build define only. Require HTTPS except isolated local debug with explicit debug-only config. No hardcoded bearer/API keys in Dart defines, APK, repo, logs, screenshots, examples, CI or Git history. Use server env secret and rotate on exposure.

- After consent use `AssistantDevice` for anonymous activation, secure local history and single-flight renewal. Disable clears history and session, attempts revocation and retains only the random installation identity. Keep the offline ledger independent.

- Rate limits apply to sessions (5/10 min per peer) and each installation (10 chat/min, 6 STT/min, 6 TTS/min, 2 concurrent). Keep short windows in memory and reserve UTC daily attempts atomically in Upstash on Render. Store counters only. A quota outage blocks paid requests. Keep the provider key and Redis token server-side.

- No content logs, analytics, crash reports containing text, audio or finance payloads. Only redacted request-id, model, status, elapsed time and token/byte counts. Disable hosting body logging; inspect config. Never store provider responses server-side. Enforce mp/time/character/token limits before calling vendor; allowlist MIME + WAV signature, request parser budgets; close connections on abort, cleanup.

- Explicit feature disclosure: Sarvam cloud receives audio for STT, text and consented summaries for LLM, and selected response text for TTS; data transmitted to vendor may be retained by it. Do not promise zero retention, zero training or legal compliance; model API data retention/training terms were not confirmed in retrieved docs. Ask Sarvam support for current terms and document them before public rollout. Use synthetic financial data in hackathon demos and live API tests.

- Redact obvious Aadhaar/PAN/account/UPI/phone/email patterns from typed transcript preview; warn regex imperfect. No ledger labels, receipts, notes, attachments, backup exports, raw transactions or loan counterparty names transmitted. Audio voice may contain identifiers, explicitly warn before upload; no claim of automatic audio anonymization.

- Treat transcript, tool output, user text and model response as untrusted. Prompt injection defenses are enforced at tool/scope and network layers, not just prompt. No remote tool config or arbitrary URLs. UI displays plain selectable text, never executes HTML/links/commands. Strip control chars, reject unknown fields. No LLM access to secrets, filesystem, FamilyService or DB connection.

- Apply microphone permission only when tapping record; permission denial offers text. Stop on app background, interruptions, disposal and cancel; delete clip/audio file after use, startup remove orphaned assistant-only temp files. Use app-private temp directory (path_provider), not shared media. Clear session deletes in-memory chat/drafts/audio; disabling prevents even health checks.

- Threat tests: stolen demo token/expired token, unauthenticated requests, forged model payload, prompt injection, data exfiltration request, malformed model args, oversized audio, retries, duplicate confirms, background/resume, feature off, Family record never passed.

## 10. UI/UX — match existing Carbon & Ice

Keep five original bottom-nav destinations; AI opens dedicated route from Personal Home AppBar (tooltip "Kuber AI"), optional analytics/budgets shortcut and optional Quick Add voice. No assistant entry in Family mode or invitations. Use carbonTheme, Glass, typography, safe area, accessible icons, touch targets >=48dp, keyboard insets, reduce motion and system font fallback for Bengali/Devanagari. Avoid a full redesign.

- First launch: short opt-in dialog explaining three data flows, no sign-in for offline features, cancel obvious. Feature unavailable if missing proxy. Settings: Enable AI, preferred response language, auto-detect speech, clear conversation, revoke demo access, disclosure. No automatic recording or speech by default.

- Assistant route: input field + send, mic, status states (idle/recording/transcribing/reviewing transcript/thinking/awaiting scope/pending draft/playing/error); one active turn at a time; cancel reverses safely. Prompt chips: "Where did my money go?", "Help me reduce spending by ₹5,000", "Add expense by voice".

- Recording: timer, 25s cap, stop/cancel; show uploaded language and editable transcript; user must choose Send. Audio recording and playback mutually exclusive, handle focus and phone interruptions. Voice-only interactions always have text equivalent.

- Consent sheet: preview outgoing aggregates, explicit Approve once or deny, no unrelated data. Explain cloud use before record; TTS read-aloud only on user tap (disclose text goes to service).

- Results: month + currency + as-of, actual total/budget/remaining, cuts by category, potential savings and shortfall, planned vs actual labels. Local values formatted consistently. No recommendation to skip essentials. Empty history politely requests existing data rather than fake results.

- Draft sheet: editable date, name, amount rupees, category, add/remove item, optional vendor, total, "Save to Personal ledger" button, cancel and no Family toggle. Stable op IDs until resolved. Show success only after commit. Back closes unsaved draft with discard confirmation. No dashboard clipping on return (wait route.completed).

- Read aloud: speaker/play/stop, clear loading/errors, no autoplay. If voice unavailable still show text. Use a short locally formatted confirmation for amounts; language tested for rupee reading.

## 11. Implementation sequence and branch ownership

Kickoff after organizer eligibility decision. Ankan works on `feature/sarvam-ai-integration-ankan`. Confirm Ayush's branch and the integration target with the team. No synthetic commit streak or claiming preexisting code as new. Use PRs with small vertical slices; both members review; B owns main.dart and package files to prevent conflicts. Document contract changes first. A = Ankan (suggested), B = teammate; swap by expertise.

| Day (IST) | Member A: backend + finance | Member B: Flutter + voice | Shared exit criterion |
| - | - | - | - |
| 1 — Fri Dec 25 | Proxy skeleton/session auth, live 105B smoke, canonical schemas; ledger summary/calculator unit tests; agree DTOs | Feature flag/preferences, assistant route and state using fake transport; recording/player packages, manifest; live STT/TTS smoke via dev proxy | Authenticated 3-model smoke via synthetic data; text-only UI reachable; commit and progress update |
| 2 — Sat Dec 26 | Tool dispatch and bounded multi-turn loop; privacy preview DTOs; actual spending/budget comparisons | Microphone, recording lifecycle, transcript edit/send; controller wiring; fake voice tests | Typed query returns correct local totals; voice transcript arrives and can be edited |
| 3 — Sun Dec 27 | Savings calculator/cuts/shortfall validation; proposal parsing and idempotent local persistence; proxy bounds | Editable draft UI, local save confirmation, audio response playback, language switch | Complete voice → transcript → 105B → review → save → Bulbul; no duplicate writes |
| 4 — Mon Dec 28 | Unit/security/contract tests, throttle/quota/timeout, payload inspection and baseline comparison | Widget/integration tests, offline/permission/cancel, Bengali/Hindi/Hinglish amount verification, layout/accessibility | All 3 services demonstrated in coherent savings flow; no manual ledger regression |
| 5 — Tue Dec 29 | Release candidate proxy configuration, docs/API/privacy/eligibility evidence, source scanner verification | Signed or debug demo APK per organizer instructions, fresh install & update test, demo recording | Demo ready, tests and acceptance results documented, real daily commits and update |
| Buffer — Wed Dec 30 | Check final Discord instructions, submit public repo and exact diff, verify eligibility and score | Complete video/app link, rehearse and verify submission | Submit ahead of confirmed cutoff; no risky last-minute changes |

If behind: remove compare_months, optional shortcuts and advanced languages before cutting consent, auth, confirmation, correctness or any of 3 live models.

## 12. Testing and acceptance criteria

### Automated

- Source baseline: from mobile directory run `flutter pub get`, `flutter analyze`, `flutter test`; record existing failures rather than fixing unrelated work. Use same SDK as current project. From proxy run `npm ci`, `npm run typecheck`, `npm test`, `npm audit` and dependency review. Format changed Dart and TS. No live credentials in tests.

- Ledger adapter tests (NativeDatabase.memory): unpaid vs paid bill, paid bill exactly once, recurring bill not generated by a read tool, first tag only, uncategorized/custom tag and projected lending, interest expenses, expense period boundaries/December rollover, empty data, missing budget, overspend negative remaining, exact local totals.

- Calculator: synthetic target above, zero/no target, insufficient categories, duplicate cuts, integer limits, percent baseline zero, partial-month comparison, cut above actual, protected category, no annual guarantees.

- Tool validation: malformed/unknown name, non-string arguments, overflow/fractional amount, invalid date, future expense, too many items, missing scope, denied consent, duplicate calls, round limit, nullable content, finish_reason length, invalid tool_call_id, interrupted network after tool response. No model may execute writes.

- Persistence: concurrent confirm taps; identical stable operation IDs and repeat attempt after uncertain result; transaction rollback on bad item; cancel -> no write; successful write refreshes dashboard/budgets. Test distinct same-price expenses not deduplicated accidentally.

- Transport: mock 200/400/401/402/403/413/429/500/503/timeout, malformed JSON, oversized body/invalid WAV, null language, absent optional fields, bounded message history, correct model IDs and upstream path/auth, no unknown client tools/system prompt allowed.

- Privacy: mock transport captures payload and proves no Family records/IDs/notes/vendor/loan names/documents, startup with AI disabled makes zero AI network calls, delete/revoke clears session, app-private audio cleanup, no token or finance log.

- UI: screen opens from Personal only, no route in Family, feature disabled/unconfigured states, consent accept/deny, denied mic fallback, transcript edit, playback/stop, background cancel, back from draft, validation and disabled duplicate save, long native-script text and 320dp screens, reduce motion. Test with fake transport/recorder/player rather than real plugins.

- Existing regression suite: mobile/test/backup_test.dart, recurring_test.dart, family_sync_test.dart, family_ui_test.dart, spending_test.dart, home_totals_test.dart, loan_and_entry_test.dart, app_update_test.dart, extraction_test.dart, review_test.dart, home_widgets_test.dart and remaining flutter test suite. Supabase permissions tests only if existing setup available; no changes needed.

### Manual/live tests (synthetic fixtures only)

1. Device fresh install: AI off; no auth/cloud without opt-in. Add normal bill, mark paid, record expense, budget, scan offline invoice and export/restore local backup.

2. Auth: anonymous sessions renew independently, invalid/expired token fails closed, quota limits return understandable message, no secrets in APK via strings/secret scan.

3. Typed query for a known fixture -> 105B calls tool -> exact Kuber totals with evidence period. Change expense, requery sees updated data.

4. Bengali: "আজ বাজারে ৮৫০ টাকা আর পেট্রোলে ৫০০ টাকা খরচ করেছি" -> Saaras transcript -> user edits/checks numbers -> separate ₹850 groceries + ₹500 transport -> total ₹1,350 in review -> confirm once -> expected two local expenses -> Bulbul read-aloud confirmation. Hindi and mixed English commands tested similarly. Model may request clarification; don't force inaccurate success.

5. Savings example in Section 8 produces exact ₹10,000 potential / ₹0 shortfall and leaves records untouched. A larger target shows shortfall instead of invented cuts.

6. Airplane mode during STT/LLM/TTS: clearly identify network issue, retain draft/text, allow cancel/manual offline entry; other app features unaffected.

7. Privacy inspect actual proxy logs/host logging and captured synthetic request payloads. No raw financial record export, credentials or Family data; permissions and role validation verified.

8. Existing user update: install candidate over signed previous APK using same signing key and valid greater build code only if authorized, existing personal ledger data intact. Do not publish normal update manifest for hackathon beta until approved.

### Definition of done (P0 release gates)

- [ ] Organizer acceptance of existing-project approach documented or submission plan explicitly revised.

- [ ] All three exact model IDs called successfully for real user-visible purposes, evidence of responses recorded using synthetic data only.

- [ ] 105B bounded validated tool loop; tool calls never write; numeric cards deterministic and reconcile with existing app.

- [ ] Accurate editable voice draft and explicit confirm, idempotent single commit, offline manual workflow unaffected.

- [ ] Bulbul playback tested in chosen languages; no false speech confirmation.

- [ ] Feature disabled by default and preferably restricted to hackathon build; no AI upload without appropriate consent.

- [ ] Authenticated proxy with bounded inputs, quota/cancellation and no secret in APK/repo.

- [ ] Local ledger schema and backups intact; Family not read or modified by AI.

- [ ] Unit, widget, proxy and existing regression tests run with results in notes (not claimed passing if unavailable).

- [ ] Demo on OnePlus/Android device, correct financial figures, permission-denied and network-error cases tested.

- [ ] Public source integration paths visible to scanner, real commits daily, no fake use. Readme notes actual privacy behavior, products and baseline/new contribution.

- [ ] Event's final submission instructions fulfilled, track set Save More Money, both team members credited.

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

Flutter run (example only; substitute actual deployed HTTPS URL):

```sh
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://your-demo-proxy.example
```

If release demo approved:

```sh
flutter build apk --release --split-per-abi --target-platform android-arm64 \
  --dart-define=KUBER_AI_ENABLED=true \
  --dart-define=AI_PROXY_URL=https://your-demo-proxy.example
```

Preserve existing Family and app-updater dart defines as appropriate to the demo build; never include secrets. Prefer isolated test fixtures/profile/device and avoid installing over a real ledger. Use dev proxy HTTPS or emulator debug only if necessary, never switch production cleartext security off. Do not add secret to build command.

## 14. Hackathon evidence and demo script

Aim for 90–120 seconds: explain problem (financial tracking friction/language barriers); show offline baseline in one shot; ask a spending question; display actuals tied to Analytics; speak Bengali/Hinglish purchase; edit parsed fields, confirm, show local total changes; tap playback; ask savings target; show deterministic potential and remaining gap; briefly show offline manual workflow and privacy controls. Synthetic fixtures only. Explicitly state Kuber was pre-existing and AI integration/new safeguards were built during sprint.

Maintain concise daily notes with real screenshots/test results, product evidence (redacted model ID, request path, synthetic response) and commit links. Post genuine progress on supported social channels, tag event accounts as requested, submit links through progress form with registered email, give meaningful feedback if discovered. Use final submission separately. No incentive gaming. Show three models actually executed through proxy, not just docs. Do not promise points or win outcome.

## 15. Decision log and unresolved items

| Decision | Reason / unresolved check |
| - | - |
| Keep local-first, not strict offline-only | Cloud inference necessarily transmits specific consented payloads. Existing optional Family Supabase is separate. |
| REST push-to-talk | Five-day feasibility; no streaming complexity. |
| Dedicated review vs editing BillEditor | Existing BillEditor lacks arbitrary prefilled batch route; reuse persistence API directly, no duplicate financial store. |
| Node TypeScript proxy | Proposed stack, not in existing repo. Hosting/provider and budget undecided. |
| Demo access-code auth | Restricted hackathon scope; not full public-user identity or production-grade distributed quotas. |
| No schema migration | Existing ledger covers all P0 workflows; bounded opt-in history in secure storage. |
| Product points | Confirm exact cap/credits/branch scanner and whether named models count individually. |
| Existing project eligibility | Await organizer reply; public text not definitive. |
| Bengali TTS persona / account quotas | Verify catalog and live smoke before language claim. |
| Retention and terms | Confirm model API-specific data handling before real-user rollout; no zero-retention promise. |
| Dependency versions | Resolve with current Flutter SDK and lockfile, check Android compatibility. |
| Audit limits | Relevant source bodies and recursive tree read only. No live APIs, builds, local checkout or actual tests run during plan preparation. |

## Sources (accessed 23 Dec 2026)

- Kuber public repository and snapshot: [https://github.com/CodeWithAnkan/Kuber](https://github.com/CodeWithAnkan/Kuber) ; [https://api.github.com/repos/CodeWithAnkan/Kuber/git/trees/0b52ab2229bc2ddf6dbb0712a08fb7c3c7f279bb?recursive=1](https://api.github.com/repos/CodeWithAnkan/Kuber/git/trees/0b52ab2229bc2ddf6dbb0712a08fb7c3c7f279bb?recursive=1) (snapshot/commit sourced via main branch).

- Hackathon rules: [https://www.sarvam.ai/year-end-hackathon](https://www.sarvam.ai/year-end-hackathon) ; registration [https://luma.com/b6qvpfh5](https://luma.com/b6qvpfh5)

- Chat reference: [https://docs.sarvam.ai/api-reference/chat/chat-completions-v2](https://docs.sarvam.ai/api-reference/chat/chat-completions-v2) ; guide [https://docs.sarvam.ai/api/token-factory/chat-completions](https://docs.sarvam.ai/api/token-factory/chat-completions)

- Saaras: [https://docs.sarvam.ai/api/api-guides-tutorials/models/saaras](https://docs.sarvam.ai/api/api-guides-tutorials/models/saaras) ; [https://docs.sarvam.ai/api-reference/speech-to-text/transcribe](https://docs.sarvam.ai/api-reference/speech-to-text/transcribe) ; [https://docs.sarvam.ai/api/api-guides-tutorials/speech-to-text/rest-api](https://docs.sarvam.ai/api/api-guides-tutorials/speech-to-text/rest-api)

- Bulbul: [https://docs.sarvam.ai/api/api-guides-tutorials/models/bulbul](https://docs.sarvam.ai/api/api-guides-tutorials/models/bulbul) ; [https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/rest-api](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/rest-api) ; [https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/best-practices](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/best-practices)

- Support/clarification: [https://docs.sarvam.ai/api/getting-started/help](https://docs.sarvam.ai/api/getting-started/help)

## Codex kickoff prompt

Read this plan, local AGENTS.md and current git status before editing. Compare current HEAD to the migrated Day 1 commit `0d7ba0a`. First report verified paths, any source drift, prerequisites and proposed milestone changes. Then implement only the agreed first vertical slice on the assigned branch with tests; do not modify financial schema, existing Family logic, OCR, backups or releases. Use the agreed API contract, fixture-only testing, explicit data consent and a secure stateless proxy. Keep all money in integer paise, tools read-only except local draft creation, and require user confirmation before using the existing atomic ledger write path. At the end list changed files, tests actually run, limitations, and the next milestone. Never commit secrets, fabricate test results or publish without approval.
