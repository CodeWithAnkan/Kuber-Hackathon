# Kuber assistant gateway

Use Node 22.20 or newer. From this directory run `npm ci`, `npm run typecheck`, `npm test` and `npm audit`. The test script compiles the TypeScript before running Node tests. Tests inject a synthetic upstream. Run the Dart fixture tests from the adjacent mobile directory.

## Savings Companion

For the optional Voice Agents session route and developer-only Content Studio job, see [Savings Companion](../docs/hackathon/savings-companion.md). The existing model key is used for dubbing. The Voice Agents SDK uses its own credential.

## Translation and languages

The authenticated `POST /api/v1/translate` route pins [Mayura v1](https://docs.sarvam.ai/api-reference/text/translate-text) and uses an eight-second timeout. Send `{"text":"How do I budget?","source":"en-IN","target":"ta-IN"}`. The reply includes `text`, `target` and `requestId`. Never send financial JSON, IDs or numeric values. Explicit language pairs use English on one side. Automatic source detection uses `auto`. The [language schema](src/schemas.ts) lists the eleven supported target codes. Translation shares device and global quotas and defaults to 100 daily attempts across the gateway. The [Bulbul catalog](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/voices) distinguishes Odia speaker IDs from the language code.

Budget routing narrows the tool set for straightforward current-budget questions. Recognized compound and historical requests retain the full tool set. A narrow completed purchase can offer the expense tool with automatic selection. Forcing that nested schema failed in an earlier live probe. The gateway checks recap labels and values in all eleven locales. The phone independently renders verified amounts and local details.

## Financial Insights and Smart Voice Entry

Personal Home → **Record Expenses** and blank Personal forms use the same Dictate dialog and review editor. Only purchase and savings checks require typed financial amounts. Budget, category, comparison and bill checks use recorded aggregates. A blank purchase reserve is serialized as zero paise. Intent takes only a masked question and language. General questions can open in the existing chat composer with no automatic submission.

To check a gateway before testing audio or summaries, POST an empty JSON object without authorization to each of `/api/v1/insights/intent`, `/api/v1/insights/assess`, `/api/v1/insights/discuss` and `/api/v1/dictate`. Expect HTTP 401 with `AUTH_REQUIRED` before body validation. HTTP 400 with `VALIDATION` can also come from the unknown-route handler. Check the configured origin and route registration before troubleshooting individual inputs. A successful chat request alone does not verify these routes.

All four routes use the installation bearer, no-store response, request ID, installation and global quotas, fixed upstream and error envelope of the existing assistant. Each handler can call its provider once. The gateway processes snapshots, recordings and results in memory. [Sarvam retention](https://docs.sarvam.ai/api/platform/data-retention) can be indefinite if unset. The organisation has enabled model training. Submitted content may be used for training. Verify the effective workspace default, Model APIs override and coverage of Dictate and Prism separately from [organisation settings](https://docs.sarvam.ai/api/platform/organisations-and-workspaces).

| POST under /api/v1 | Input | Response in addition to requestId | Daily allowance |
| --- | --- | --- | --- |
| insights/intent | language and question of at most 400 characters | A topic or `none` | DAILY_CHAT_LIMIT |
| insights/assess | Version 1 snapshot | snapshotId, action, pressure and attention | DAILY_PRISM_LIMIT, default 50 |
| insights/discuss | language, snapshot and assessment from the review | snapshotId and qualitative text | DAILY_CHAT_LIMIT |
| dictate | Multipart file, language and kind of expense or bill | kind, languageCode, transcript, text, ambiguous and items | DAILY_DICTATE_LIMIT, default 20 |

The operation caps count attempts across installations per UTC day. They allow 50 aggregate assessments and at most 500 seconds of Dictate audio daily by default. Change these server environment variables and restart the gateway to override them. Omit either to use its default or set it to 0 to disable only that operation. Blank, negative, fractional and unsafe integer values fail startup. The shared `DAILY_DEVICE_LIMIT` defaults to 100. The required `DAILY_GLOBAL_LIMIT` remains 0 in the example to prevent accidental spending. Set an approved positive global allowance and configure durable quotas before enabling provider requests. Each installation also has a six-per-minute limit on each of these two operations. Intent and discussion share the existing chat budget.

The app requires Kuber AI activation. Open Financial Insights from the Personal assistant. The optional question selects a topic using [105B](https://docs.sarvam.ai/api-reference/chat/chat-completions-v2). Review calculates on the device. Allow once shares a single summary with [Prism](https://docs.sarvam.ai/api-reference/decisions/systemone). Discuss sends the reviewed snapshot and assessment to the gateway for validation. 105B receives the topic, qualitative context, action, signals and any explicitly submitted follow-up. It receives no ledger figures from the snapshot. Users should omit private details from their questions. Neither 105B route enables tools. Reopen the review after two minutes, a date rollover or a ledger change. Numeric cards use local integer paise. Pressure and attention are advisory signals. The gateway excludes unaffordable purchase choices. When no positive allowance remains it selects postponement deterministically and asks Prism only for pressure and attention.

Example snapshot shape using synthetic figures. Generate a new opaque ID, current UTC timestamp and device-local date for each review.

```json
{"schemaVersion":1,"currency":"INR","snapshotId":"0123456789abcdef0123456789abcdef","asOf":"2026-12-27","generatedAt":"2026-12-27T10:00:00Z","facts":{"topic":"budget","budgetPaise":500000,"spentPaise":340000}}
```

[Gateway schemas](src/routes/insights.ts) and [mobile contracts](../mobile/lib/assistant/insights.dart) define the six topics and valid actions. Budget, category and purchase use the current month through today. Purchase subtracts all unpaid bills and a user-entered reserve from unspent budget. It does not measure cash on hand. Bills separate overdue, upcoming and recurring totals. Savings uses the previous completed month. Compare prefers the last two completed months when both have spending. Otherwise it compares the current and previous months through the same inclusive day, capped by the shorter month. Both windows need positive totals. Compare facts now carry `comparison` (`completed` or `monthToDate`) and `periods` (two inclusive ISO `{start,end}` ranges in newest-first order). The gateway derives the expected ranges from `asOf` and rejects inconsistent dates. Older v1 clients that omit both fields retain completed-month semantics.

The local strategy interface accepts a pair of monthly alternatives through `FinancialSnapshot.read(..., alternatives: (first, second))`. Parse each with `StrategyCandidate.fromJson`, for example `{"schemaVersion":1,"categoryReductions":[{"category":"dining","monthlyReductionPaise":5000}]}`. Supply the target separately from the user. Local validation excludes protected or excluded spending, duplicate categories and cuts above 20% of eligible spending. The built-in pair uses 10% and 20%. Only aggregate cuts leave the device. The phone computes projections and shortfalls. Deep Financial Analysis uses `/api/v1/insights/deep-analysis` to obtain the specialist pair. The previous completed month's eligible category totals must support two distinct positive reductions. Each category contributes at most its total in paise divided by five, rounded down. Older totals are optional context.

Smart Voice Entry is available on blank Personal expense and bill forms. [Dictate](https://docs.sarvam.ai/api-reference/dictate/clip) uses mono 16 kHz PCM WAV, 25 seconds maximum and a 2 MiB total upload cap. The adapter converts `unknown` and `od-IN` to `auto` and `or-IN`. A single `output_rules` request returns up to ten distinct purchase drafts or one bill. Silent, degraded or malformed replies fail closed. Empty, ambiguous or missing-amount results require clarification. Each item carries its own rupee string, description, seller, category and date. The phone separates calendar spans before matching prices in order, validates independent raw numeric evidence, and resolves relative dates locally. Day and month without a year use the device year for past purchases. Conflicting or ambiguous calendar values require review. For a completed expense, a weekday refers to its latest past occurrence. A same-day weekday or missing date requires selection. Check the transcript, edit or remove rows and confirm similar purchases before Save. One Drift transaction writes all approved rows with stable operation IDs. Conversation transcription still uses Saaras. For reviewed multi-date purchases the device coordinates separate validated one-date `propose_expenses` inputs in one editable batch, with dates keyed by operation ID. Confirmation uses `spendPurchases`. The provider tool schema remains unchanged.

### Multilingual assessments and entry

The gateway accepts the eleven codes in [schemas.ts](src/schemas.ts). Flutter uses `or_IN` for Odia, the gateway uses `od-IN`, and the [Dictate adapter](https://docs.sarvam.ai/api-reference/dictate/clip) alone converts it to `or-IN` and back. The other codes are `en-IN`, `hi-IN`, `bn-IN`, `ta-IN`, `te-IN`, `kn-IN`, `ml-IN`, `mr-IN`, `gu-IN` and `pa-IN`. See [Sarvam language conventions](https://docs.sarvam.ai/api/getting-started/supported-languages).

- `POST /api/v1/insights/assess` accepts the snapshot above plus a top-level `language`. Older callers omitting it get the original English templates. The app always sends its choice. [Prism](https://docs.sarvam.ai/api/token-factory/models/sarvam-prism) receives fixed guidance, localized questions and options, stable action keys and the same integer facts. The server validates the localized score legend before mapping it to a stable pressure code. A single permitted action, including urgent bills, is determined by rule.
- `POST /api/v1/insights/discuss` accepts `{language, snapshot, assessment, question?, history?}`. Each follow-up is at most 400 characters and tied to the same fresh assessment. The screen masks common identifiers before sending a question. After disclosure, at most three prior `{question?,text}` exchanges from this assessment are included. The gateway supplies the selected category, budget pace, purchase feasibility or trend direction as applicable. Only Flutter renders calculated amounts and percentages. The main assistant's history stays local. A safe English explanation for an Indic selection may make one separate, quota-controlled Mayura request through the existing translation route. Only the explanation is translated. A failed script or number check leaves the local card available. Hindi and Marathi share a script, so script checks cannot guarantee a correct translation.
- The phone divides a total goal by the requested number of months, rounding up to a paisa. Only the monthly target enters the savings snapshot. Category details beside budget and monthly comparison cards stay local. An increase is measured against the labelled earlier interval. Unknown tags are grouped as other.
- Smart Voice Entry sends one explicit-language clip in code-mixing mode. No Saaras fallback is required for these eleven languages. Dictate returns text in `output.text`, which the server parses and validates. The app checks one-to-one numeric evidence from the raw transcript when available. Independent sentence evidence can clear a mismatched date or seller for editing. Speech errors can survive both checks. Review every field before confirming, especially when the speaker corrected an amount or used a relative date.

Use this gateway version with the updated app. An older strict assessment endpoint can reject the added language field. The app does not retry in English.

## Shared Render gateway

Use `https://kuber-assistant-gateway.onrender.com` as the public origin. A root `.env` is unnecessary. After explicit opt-in the app creates a secure installation identity. POST only `deviceSecret` to `/api/v1/session` over HTTPS. The gateway hashes the random secret for quota attribution and issues a revocable 900-second bearer. A reinstall can create a new identity, so keep a global cap.

Health checks do not test provider access. A zero `DAILY_CHAT_LIMIT`, `DAILY_STT_LIMIT`, `DAILY_TRANSLATE_LIMIT` or `DAILY_TTS_LIMIT` blocks that operation before a provider request. A depleted gateway quota and an upstream 402 both produce `QUOTA_EXHAUSTED`. Check the deployed limits and provider usage before retrying. A chat exchange with one tool and a final answer needs two available chat requests.

## Local operation

1. Supply server environment variables using a private process environment or secret manager. The example file lists names and illustrative request caps. The process reads its environment at startup.
2. Use separate installation credentials generated on device. Remove obsolete code settings only after retiring the old gateway. Never copy Render secrets into the app.
3. Set each daily limit to 0 for a local run with billing disabled. A positive value authorizes that many provider attempts per UTC day across instances. Set live limits only after budget approval. A request count cannot guarantee a credit ceiling.
4. Run `npm run build` and `npm start`. The server binds to loopback on PORT (default 8080). Check `/healthz` locally. For mobile access, terminate HTTPS at a trusted reverse proxy on the same host. Cap request bodies and disable content, header and credential logging there. Express uses the socket peer for the redemption rate limit. A local reverse proxy shares this limit across clients, so enforce client IP limits at the edge too.

### Physical Android test over ADB

The local runner serves the same Express app over HTTPS on `127.0.0.1:8443`. Run `npm --prefix proxy run build` from the repository root, followed by `node proxy/phone-test.mjs prepare`. Preparation needs a JDK `keytool` on PATH and writes a 30-day certificate and its private files under the ignored `proxy/build/phone-test/` directory.

From `mobile/`, build with the public certificate and the test entry point. Keep the output separately before building the standard release again.

```powershell
$cert = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path '../proxy/build/phone-test/gateway.pem')))
flutter build apk --release --no-pub --target=tool/phone_test.dart --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://127.0.0.1:8443 "--dart-define=KUBER_PHONE_TEST_CERT=$cert"
New-Item -ItemType Directory -Force build/phone-test
Copy-Item build/app/outputs/flutter-apk/app-release.apk build/phone-test/app-local.apk
```

From the root, `node proxy/phone-test.mjs serve` enables route and session checks with provider calls disabled. `node --env-file=proxy/.env proxy/phone-test.mjs live` enables real Sarvam calls for the phone test. Live mode respects the local daily device, global and operation caps. The global cap defaults to 24 attempts if omitted. All operations share that cap. The runner keeps usage in memory and loses it on restart. Calls are billed at the provider. Use the application key only on the local gateway.

With `adb reverse tcp:8443 tcp:8443`, the phone's loopback connection reaches the PC. The test entry point trusts this gateway's certificate. If the certificate expires, move the old TLS directory aside and rerun preparation and the APK build. Use the usual Kuber AI opt-in to obtain a session.

## Demo constraints

Short windows, revocations, concurrency and turn deadlines are in memory. Each peer gets five session attempts per ten minutes. Each installation gets ten chats, six transcriptions, six translations and six speech requests per minute with two concurrent operations. Reverse proxies may share a peer limit. The gateway ignores caller-supplied forwarding headers.

### Durable daily quotas on Render

The free Render gateway automatically deploys from main. Coordinate approval before merging or changing settings. Configure these values before the new build goes live.

1. Use a dedicated free Upstash Redis database with eviction disabled. Preserve that database across releases. Keep `UPSTASH_REDIS_REST_URL` (the HTTPS origin ending in `.upstash.io`) and its write-capable `UPSTASH_REDIS_REST_TOKEN` on the server only. Keep `SARVAM_API_KEY`, the chat, STT and TTS limits, `DAILY_DEVICE_LIMIT` and `DAILY_GLOBAL_LIMIT` on Render. The fourth cap, `DAILY_TRANSLATE_LIMIT`, defaults to 100 if omitted. Set it explicitly when a different allowance is needed. The intended deployment targets 100 per installation and 1,000 globally per UTC day, subject to each operation’s cap. One tool continuation counts as another request.
2. Render and production require both Upstash settings. Local isolated tests can omit both to use in-memory counters. The legacy build still needs its original configuration until the rollout. Set caps conservatively during the switch because previous in-memory usage cannot be reconstructed automatically.
3. A single [Redis EVAL](https://upstash.com/docs/redis/sdks/ts/commands/scripts/eval) checks all three caps and reserves one slot per counter before each provider attempt. The keys contain the UTC day and either an installation digest, global scope or operation name. Values are counts with two-day cleanup. No financial content goes to Redis. Exhaustion returns 402. Missing storage, timeouts and ambiguous results block provider access with 503. A failed attempt can consume a slot. Health, login and renewal cost no provider quota.
4. Test against an isolated staging store with a one-call allowance and synthetic data after authorization. Verify the next call is blocked across restart and a new UTC day restores availability. Never reset the public counters to test. A revoked provider key returns a generic unavailable response and leaves Kuber's ledger accessible.

On Render the startup check uses a separate one-slot Redis key per UTC day, outside real allowances. It reports only the result and numeric caps. A failure prevents startup. Restarting the gateway invalidates bearer tokens. The client silently renews on demand with the same installation identity. A `/healthz` ping does not verify Redis or the provider.

See [API contract](../docs/hackathon/api-contract.md) for the authenticated speech integration and the mobile handoff. The HTTPS host and live model checks require separate approval.

## Reviewing synthetic Sarvam tests

For `sarvam-105b` on V2, keep `reasoning_effort` set to the string `"none"` as listed in the [model table](https://docs.sarvam.ai/api/token-factory/models). A live test using JSON null reached the 700-token cap without returning content. Require a visible `stop` answer after the tool exchange. Check Hindi and Hinglish tool selection before relying on it, as recommended in [Sarvam’s integration guide](https://docs.sarvam.ai/api/integration/pipecat-production-guide).

The [Day 1 checklist](../docs/hackathon/day-1.md) summarizes the original results. The probe writes the latest synthetic run to the Git-ignored `proxy/build/live-test-report.json` and prints the file path. Read `question` and then `calls` in order. Each call lists the model settings and number of prior exchanges, its accepted visible reply or validated tool call, any synthetic tool result supplied for the next exchange, and diagnostics. The report excludes credentials, headers, private reasoning and rejected response bodies.

The historical savings probe requires separate approval, a Render server environment with persistent quota settings, the mobile package configuration and a native Dart executable. It stops before billing if prerequisites fail. It uses at most four calls within the normal caps. Prefer the deployed authenticated routes for future checks. Never download server credentials for testing.

The synthetic prompt names both tools. An `answered` outcome indicates a visible reply after a local projection. The final call's `presentation` field identifies whether the model's recap passed validation (`model`) or the gateway supplied the deterministic recap (`corrected`). Compare the rupee amounts with the preceding tool result in integer paise.
