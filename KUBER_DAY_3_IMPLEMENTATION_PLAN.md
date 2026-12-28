# Kuber — Day 3–5 Implementation Plan

**Date:** 27 December 2026  
**Track:** Sarvam AI Year-End Hackathon — Save More Money  
**Published baseline:** Kuber v0.5.0, build 13  
**Development strategy:** Sequential — Ankan completes and hands off before Ayush starts.

## 1. Purpose and source of truth

This document is the active Day 3–5 implementation plan. It supersedes historical dates, ownership assignments, model scope and unfinished implementation sequencing in the original `KUBER_ANKAN_MEMBER_A_PLAN.md` and `KUBER_AYUSH_MEMBER_B_PLAN.md` wherever they conflict.

Preserve the original plans as historical implementation records. Do not delete useful technical decisions from them. The following original invariants remain authoritative unless repository inspection proves an existing implementation differs and the change is explicitly reviewed:

- Flutter remains local-first.
- The existing injected Personal Ledger and Drift schema v8 remain the financial source of truth.
- Financial calculations use integer paise and deterministic local code.
- Existing atomic/idempotent ledger write paths are reused.
- Financial drafts require review and explicit user confirmation.
- No AI provider receives direct database access or executes model-generated SQL.
- No Family data is exposed to AI workflows.
- Consent, installation isolation, authentication, revocation, quotas and privacy boundaries remain enforced.
- Existing Carbon & Ice design language and 11-language localization are preserved.
- Existing Sarvam integrations and released v0.5.0 behavior must not regress.

If `AGENTS.md`, old member plans, this plan, current code or official provider documentation conflict, inspect the actual implementation, identify the conflict and use engineering judgement. Do not silently resolve material scope, ownership, security or contract conflicts.

## 2. Product objective

Kuber should become a coherent personal financial intelligence system, not a collection of disconnected model calls.

The eight Sarvam product integrations have distinct responsibilities:

| Product | Kuber responsibility | Status at start of this plan |
|---|---|---|
| Sarvam 105B | Understand financial questions, invoke approved tools and explain validated results | Existing |
| Saaras v4 | Conversational speech transcription | Existing |
| Bulbul v4 Flash | Speech playback | Existing |
| Mayura | Translation/localization support | Existing |
| Prism | Structured assessment of financial decisions and alternatives | Ankan |
| Dictate | Polished/context-aware speech-to-form input | Ankan |
| Document AI | Extract structured information from receipts/invoices and, if feasible, statements | Ayush |
| Token Factory | Specialist model reasoning and candidate savings strategies | Ayush |

Do not claim that an integration is complete merely because an endpoint returns HTTP 200. Demonstrate a distinct user-facing capability, validated data flow, failure handling and tests.

## 3. Team ownership and sequential execution

### Ankan — Member A

Owns:

- Shared gateway architecture and integration registration.
- Shared authentication, configuration, quotas, schemas and upstream request conventions.
- Shared mobile assistant transport and orchestration boundaries.
- Sarvam Prism integration.
- Sarvam Dictate integration.
- Kuber Financial Insights.
- Smart Voice Entry.
- Prism ↔ Sarvam 105B application-level orchestration.
- Shared contracts and final integration/release coordination.

### Ayush — Member B

Starts only after Ankan's work is complete, tested, committed, pushed with approval and handed off.

Owns:

- Sarvam Document AI integration.
- Smart Document Capture.
- Sarvam Token Factory specialist model integration.
- Deep Financial Analysis.
- Typed strategy-candidate output compatible with Ankan's Prism assessment interface.
- Feature-specific UI, services, models and tests.

### Sequential gates

1. **Gate A — Ankan implementation:** Build shared contracts/infrastructure, Prism, Financial Insights, 105B collaboration, Dictate and Smart Voice Entry.
2. **Gate B — Ankan stabilization:** Run focused and full regression, document actual outcomes, resolve defects and update this plan.
3. **Gate C — Handoff:** Ankan commits and pushes only after explicit approval. Record exact baseline commit SHA, API contracts, shared file ownership and test commands.
4. **Gate D — Ayush implementation:** Ayush starts from the agreed baseline and implements Document AI and Token Factory. Do not ask him to start in parallel.
5. **Gate E — Combined integration:** Ankan reviews and integrates Ayush's work, resolves conflicts deliberately and runs combined regression.
6. **Gate F — Release readiness:** Physical-device, privacy, localization, cost/quota and release checks. Deployment, signing, main merge and publication require separate approval.

## 4. Architecture to preserve

```text
Kuber Flutter
├── Existing AI assistant
│   ├── Sarvam 105B
│   ├── Saaras v4
│   ├── Bulbul v4 Flash
│   └── Mayura
├── Financial Insights (Ankan)
│   ├── Prism structured assessments
│   └── 105B explanations
├── Smart Voice Entry (Ankan)
│   └── Dictate
├── Smart Document Capture (Ayush)
│   └── Document AI
└── Deep Financial Analysis (Ayush)
    └── Token Factory specialist model

        ↓ authenticated, bounded requests

Node/Express Kuber Gateway
├── Existing installation auth and revocation
├── Provider-specific adapters
├── Global and operation-specific quotas
├── Validation, deadlines, cancellation and error mapping
└── Redis-backed usage limits

        ↓ minimum necessary data

Kuber local financial engine
├── Drift v8 Personal ledger
├── Integer-paise calculations
├── Privacy-filtered financial snapshots
├── Editable draft validation
└── Explicit confirmation and atomic local writes
```

The local ledger and deterministic engine remain the source of truth. Providers interpret, extract, assess or propose; they do not authoritatively calculate balances or write financial records.

## 5. Ankan workstream — Prism and Financial Insights

### 5.1 Verify Prism before implementation

Official reference to verify:
https://docs.sarvam.ai/api-reference/decisions/systemone

Inspect the current official documentation and confirm the endpoint, model identifier, request/response schemas, supported decision types, limits, billing and error behavior. Use supported `noul`, `choice` and `score` question types only where the current API documents them. Do not infer undocumented financial capabilities.

### 5.2 User-facing capabilities

Build a dedicated Financial Insights experience, integrated naturally into Kuber's existing AI/navigation patterns:

- Budget and category spending pressure.
- Savings opportunity assessments.
- Purchase affordability assessments.
- Outstanding bill urgency and recurring commitment prioritization.
- Comparison of predefined alternatives.
- Historical period comparisons where reliable local data exists.
- “Discuss with AI” action that asks 105B to explain a validated assessment.

These are Kuber-defined decision workflows. Define explicit, testable criteria and handle insufficient data. Do not label a Prism score as a probability of financial success or a guaranteed outcome.

### 5.3 Example

User: “Can I afford a ₹3,000 smartwatch while saving ₹5,000 every month?”

1. Kuber reads only the required, consented local data.
2. The deterministic engine calculates verified balances, budget availability and commitments.
3. Kuber creates a bounded, privacy-filtered snapshot.
4. Prism evaluates predefined alternatives such as buy now, postpone or choose a lower-cost option.
5. Kuber validates the result against the same snapshot.
6. 105B explains the assessment in natural language.
7. Flutter renders numeric facts from local validated values, not model-generated prose.

### 5.4 Proposed route

`POST /api/v1/insights/assess`

Use existing route conventions if different. Implement typed validation, auth, operation quota, deadline, safe errors, request IDs and snapshot freshness checks.

## 6. Ankan workstream — Prism and 105B orchestration

This is application-level orchestration between two API capabilities, not two independent agents freely debating.

- 105B interprets user intent and decides whether a structured assessment is useful.
- Kuber constructs the bounded request and invokes Prism.
- Prism returns structured evaluation.
- Kuber validates the result and links it to the originating snapshot.
- 105B explains the validated result.
- Kuber renders trusted numeric cards separately from generated prose.

Controls:

- Bounded calls and strict timeouts.
- No recursive model loops.
- No arbitrary model-to-model tool execution.
- No direct database access.
- No stale snapshot reuse after relevant ledger changes.
- No model-created monetary facts.
- No financial outcome guarantees.
- Clear insufficient-data and provider-unavailable states.

Establish a typed strategy-evaluation interface that Ayush's Token Factory feature can consume later. Do not implement Ayush's specialist service as a placeholder.

## 7. Ankan workstream — Dictate and Smart Voice Entry

### 7.1 Verify Dictate

Official documentation to inspect:
https://docs.sarvam.ai/api/api-guides-tutorials/dictate/overview

Confirm the current short-clip endpoint, model, audio constraints, request and response fields, structured-output behavior, language codes, pricing and error cases. Do not assume Dictate shares Saaras language-code conventions.

Keep Saaras for conversational transcription. Dictate serves a distinct purpose: polished/context-aware text and supported structured form extraction.

### 7.2 Initial scope

Prioritize:

1. Single expense.
2. Multiple expenses in one utterance.
3. Bill entry.

Extend to other forms only after these work reliably.

Example: “I spent five hundred, sorry, four hundred and fifty rupees at Reliance Smart yesterday, mostly groceries.”

Kuber should produce an editable proposal with ₹450, merchant, locally resolved date and suggested category. Ambiguous or missing fields must be clarified rather than invented.

### 7.3 Proposed route

`POST /api/v1/dictate`

Reuse the shared auth, quota and upstream conventions. Bound audio size/duration, validate provider output, enforce deadlines and cancellation, and return safe normalized errors.

### 7.4 User flow

1. User explicitly starts Smart Voice Entry.
2. Flutter records a bounded clip and discloses external processing.
3. Audio is sent through the authenticated gateway.
4. Dictate returns polished text and optional supported structured output.
5. Kuber validates amount, date, merchant and category independently.
6. User reviews and edits the draft.
7. Existing atomic local confirmation path saves it.
8. A success receipt appears only after the write succeeds.

Never save automatically. Test corrections, multiple expenses, regional numerals, code-mixing, relative dates, ambiguity, missing fields, unsupported language and provider failure.

## 8. Ayush workstream — Document AI and Smart Document Capture

Ayush starts only after Gate C.

Official references to verify:
- https://docs.sarvam.ai/api/api-guides-tutorials/document-ai/overview
- https://docs.sarvam.ai/api-reference/doc-ai/job/extract

Verify supported formats, upload requirements, schema definitions, asynchronous job lifecycle, limits, retention, deletion and pricing.

Priority:

1. Receipts.
2. Bills/invoices.
3. Bank statements only if time and documented support permit.

Extract only fields actually present: merchant/biller, date, due date, amount/currency, supported line items, description and available confidence/source information.

Implement authenticated upload, bounded file validation, explicit consent, async job submission/status/result retrieval, installation ownership, expiry, restart-safe metadata where necessary, duplicate detection and editable review.

Proposed routes (reconcile with gateway conventions):
- `POST /api/v1/documents`
- `GET /api/v1/documents/:jobId`
- Import/confirmation should reuse the existing local draft/write flow; do not create a second transaction persistence system.

Important safeguards:

- Never accept arbitrary external URLs.
- Never log document contents or extracted sensitive fields.
- Do not permanently retain documents unless necessary, disclosed and approved.
- A receipt total must not be double-counted with its line items.
- Transfers and refunds must not be blindly classified as expenses.
- Missing due dates remain missing.
- Uncertain fields require review.
- Every job and result is installation-scoped.

## 9. Ayush workstream — Token Factory and Deep Financial Analysis

Official reference to verify:
https://docs.sarvam.ai/api/token-factory

Token Factory is a model platform. Verify actual model availability, identifier, endpoint, auth, schemas, structured-output support, context limits, pricing and rate limits before choosing a model.

Benchmark `glm5.3-flash` as an initial candidate only if it is currently available and documented; compare alternatives only when quality, latency or cost justifies it. Keep model selection server-configured.

Use cases:

- Multi-month spending patterns.
- Recurring expenditure analysis.
- Category comparisons.
- Discretionary spending opportunities.
- Candidate savings strategies.
- User-defined savings-target scenarios and trade-offs.

Flow:

1. User explicitly requests Deep Financial Analysis.
2. Kuber builds a consented, privacy-filtered financial snapshot.
3. Token Factory model proposes structured strategy candidates.
4. Kuber's deterministic engine validates every amount, period and category limit.
5. Valid candidates are passed to Ankan's Prism assessment interface.
6. Prism evaluates the alternatives.
7. 105B explains the selected strategy.
8. Flutter renders assumptions, comparisons and projected outcomes clearly.

The specialist model is not the financial calculator or source of truth. Distinguish historical actuals, user-provided assumptions and projections. If a target is infeasible, show the shortfall.

## 10. Shared contracts

### 10.1 Financial snapshot

Use a versioned, typed contract adapted to actual Kuber models. Illustrative JSON:

```json
{
  "schemaVersion": 1,
  "currency": "INR",
  "period": {
    "start": "2026-10-01",
    "endExclusive": "2027-01-01"
  },
  "generatedAt": "2026-12-27T10:00:00Z",
  "budgetPaise": 2500000,
  "spentPaise": 1845000,
  "remainingPaise": 655000,
  "categoryTotals": [
    {"category": "dining", "spentPaise": 450000}
  ],
  "dataCoverage": {
    "complete": true,
    "missingFields": []
  }
}
```

Illustration only. Do not convert unknown/missing values to zero. Do not send raw transaction rows, notes, account identifiers, unnecessary merchant histories or private labels.

### 10.2 Strategy candidate

Illustrative shape for Ayush's Token Factory output:

```json
{
  "schemaVersion": 1,
  "targetPaise": 3000000,
  "durationMonths": 6,
  "strategies": [
    {
      "id": "strategy-1",
      "title": "Reduce discretionary dining",
      "categoryReductions": [
        {
          "category": "dining",
          "monthlyReductionPaise": 50000
        }
      ],
      "assumptions": [
        "Existing essential commitments remain unchanged"
      ]
    }
  ]
}
```

Kuber independently verifies feasibility. A model cannot mark its own figures as verified.

### 10.3 Ownership and proposed routes

| Route | Purpose | Owner |
|---|---|---|
| `POST /api/v1/insights/assess` | Prism assessment | Ankan |
| `POST /api/v1/dictate` | Dictate processing | Ankan |
| `POST /api/v1/documents` | Document submission | Ayush |
| `GET /api/v1/documents/:jobId` | Document job status/result | Ayush |
| `POST /api/v1/insights/deep-analysis` | Token Factory analysis | Ayush |

These are proposed route names, not permission to ignore existing conventions. Ankan owns shared auth, config, quota registration, server registration, upstream helpers and shared mobile transport. Ayush owns isolated feature modules and requests shared changes through Ankan.

## 11. Security, privacy and financial invariants

- Provider keys remain server-side.
- Every route uses existing installation auth and authorization.
- Explicit consent precedes audio, document or financial aggregate transmission.
- Send minimum necessary data.
- Enforce installation isolation, quotas, deadlines, cancellation and response limits.
- Never log secrets, audio, document contents or raw financial records.
- No model receives direct DB access or executes SQL.
- All authoritative money calculations use integer paise and deterministic local code.
- No AI-generated transaction is saved without editable review and explicit confirmation.
- Keep ordinary local finance functionality working when a provider is unavailable.
- Preserve Drift v8 unless a separately reviewed migration is genuinely required.
- Use synthetic data for live provider tests; paid calls require approval.
- Verify provider retention and deletion terms; do not promise unverified zero-retention or no-training behavior.

## 12. Testing and verification

### Ankan
- Prism request/response validation and each used decision type.
- Insufficient and stale financial snapshots.
- 105B ↔ Prism bounded orchestration and provider failures.
- Dictate correction, multi-expense, regional numeral, date and ambiguity tests.
- User edit/confirmation and no automatic write.
- Existing Saaras/Bulbul/Mayura and eight financial tool regression.
- Auth, quotas, timeouts, cancellation, privacy and installation isolation.

### Ayush
- Receipt/invoice extraction, missing/conflicting fields and malformed responses.
- Async job polling, expiry, restart recovery and installation isolation.
- Upload size/type validation and duplicate documents.
- Totals versus line items, transfers and refunds.
- Token Factory structured output, invalid monetary proposals and impossible targets.
- Strategy candidate compatibility with Prism.
- Consent, quotas, provider failures and localization.

### Combined
- Flutter tests and static analysis.
- Gateway typecheck, build and tests.
- Offline release checks.
- Drift v8 compatibility.
- Eleven-language regression.
- Physical-device checks for microphone, audio playback, uploads, Indic typography, accessibility and large fonts.
- Verify actual provider calls separately from mocks.

Never report a test or live integration as passed unless actually executed successfully. Record pre-existing failures separately.

## 13. Git and release controls

- Ankan works on `feature/sarvam-ai-integration-ankan`.
- Ayush starts from the exact Ankan handoff baseline on his agreed feature branch.
- Preserve all existing changes and teammate work.
- No reset, clean, force-push, branch switch, merge, commit or push without explicit approval.
- No production deployment, main merge, signing change, application ID/version change or publication without separate approval.
- Keep private planning and implementation notes on the feature branch unless intentionally approved for public release.
- Do not modify the published v0.5.0 release.

## 14. Roadmap

### Android interaction fixes · 27 December 2026

| Status | Work and evidence |
| --- | --- |
| Completed | Reviewed seven Android screenshots and traced Home, the editor, Insights, chat, HTTP error mapping and route registration. The budget and category previews were already valid. Flutter had assigned an amount message to every Insights HTTP 400, including questions and post-consent requests. |
| Completed | AI-enabled Personal Home shows **Record Expenses** under the totals. It opens the existing Smart Voice Entry dialog. Cancel returns to Home. A valid proposal opens the same editor as blank-form dictation. Review, row removal, duplicate checks and explicit atomic save are unchanged. |
| Completed | Review reads only the selected topic's inputs. Budget, category, comparison and bills use the ledger. A missing category limit prompts a limit or category change. A purchase requires a positive price and treats an omitted reserve as zero. Savings requires a positive total and whole positive month count. Amount and duration errors appear next to their fields in all eleven languages. |
| Completed | A masked 105B question is independent of the assessment form. **Open question in chat** fills an empty composer for separate review and Send. It never overwrites an existing draft. A rejected assessment keeps the valid local card, subject to freshness checks. |
| Completed | Local gateway build and 95 tests passed, including a shopping category with only cap and spending, and authentication before request validation on all four routes. No new paid provider calls for these UX changes. |
| Completed | Flutter analysis reported no issues. All 384 tests passed with AI enabled. An additional 11/11 local checks at 320 × 700 confirmed that Home's recording button is visible and tappable, the dialog can be cancelled and purchase and savings errors appear inline for each language. Seven existing Drift warnings remain in test fixtures. |
| Completed | Universal APK rebuilt locally with the flags in Reproduction below. Android build tools confirmed version 0.5.0+13, unchanged application ID, arm64-v8a, armeabi-v7a and x86_64, APK signature v2 and the same signing certificate as the prior local build. The Kotlin Gradle Plugin compatibility warnings remain. |
| Blocked | On the configured Render origin, empty unauthenticated POSTs returned HTTP 400 VALIDATION for the three Insights routes and Dictate, while chat returned HTTP 401 AUTH_REQUIRED. This is consistent with the older catch-all handler. The deployed revision is unverified. A matching gateway is required for remote end-to-end use. No deployment was made. |
| Pending | Ankan runs the full physical Android workflow against the local gateway and signs off before Render rollout. Verify microphone, accessibility and real provider results on-device. |

The latest `mobile/build/app/outputs/flutter-apk/app-release.apk` is 111,006,200 bytes with SHA-256 `06586D077AA8E8F679063392AAAABC8B9E24AD4627C37163DA13616B82143CE4`. The earlier multilingual build is preserved at `mobile/build/pre-ux-universal.apk`. The one-off layout test and sanitized test logs are under the ignored build directories.

This UX change touches `mobile/lib/{main,dashboard,capture}.dart`, `mobile/lib/assistant/{assistant_screen,assistant_strings,insights_screen,voice_entry}.dart`, `mobile/test/assistant/{assistant_screen,dictation,insights}_test.dart`, `proxy/test/insights.test.ts`, `README.md`, `proxy/README.md` and this local plan. Gateway runtime contracts and the financial engine are unchanged.

#### Local phone test before Render

The earlier local AI checks used a gateway running on the developer's computer. The physical Android check now uses the current gateway, anonymous installation sessions, and Android's reverse port forwarding to `https://127.0.0.1:8443`. The local test entry point in `mobile/tool/phone_test.dart` loads its public certificate from a build flag. `proxy/phone-test.mjs` creates the temporary TLS files and starts the existing gateway with process-local test quotas. The private key and provider credential stay on the computer.

The Dart transport passed a loopback HTTPS smoke test with provider calls disabled. It rejected the untrusted certificate on a standard connection, then reached the running gateway with its test certificate. The eight protected routes returned the expected authentication error without a bearer. Anonymous session creation, quota rejection and revocation succeeded through the mobile transport. Device installation and live AI interaction are Ankan's next check.

### Multilingual refinement · 27 December 2026

Ankan authorized this continuation on `feature/sarvam-ai-integration-ankan` at `89b676acf48f7c411830932ed7419a247b88c2c2` with the uncommitted Gate A work present. That SHA alone does not contain the working implementation. No deployment or repository handoff took place.

| Status | Work and evidence |
| --- | --- |
| Completed | Reconciled the branch, implementation, current Sarvam documentation and prior evidence. Preserved the existing installation, Redis, opt-in, Drift v8 and Personal write paths. |
| Completed | Localized the six Insights questions, Prism question endings, score legend and action options. Filtered impossible bill choices before scoring. Added 105B follow-ups, a script check and a bounded translation fallback. |
| Completed | Monthly goal calculation rounds up in integer paise. The phone displays the target even when no historical projection is available. Budget breakdowns and changes between the last two completed months remain local. |
| Completed | Added native voice guidance, per-item checks for aligned sentences, regional amount and date checks, isolated edits and retry. The existing transaction saves only after confirmation. |
| Completed | Gateway typecheck, build, 93/93 mocked tests, offline npm audit, Flutter analysis, 19/19 focused tests and 377/377 full tests with AI enabled. The focused count overlaps the full count. |
| Completed | Synthetic live language matrix below. Ankan authorized a ₹50 maximum for this run. |
| Completed | Local universal APK built and verified. Android signature v2 passed with the same certificate as the earlier local APK. The published release is unchanged. |
| Blocked | Physical microphone, accessibility and native-speaker review require hardware and reviewers. Workspace retention and external Redis configuration were not independently confirmed. |
| Pending | Approval for any commit, push, deployment, publication or handoff. Ayush's modules remain out of scope. |

#### Language matrix and interpretation

Flutter locale, gateway and Dictate codes are distinct contracts. The [Prism model card](https://docs.sarvam.ai/api/token-factory/models/sarvam-prism) describes English, ten Indian languages and Hinglish without individually naming the ten. We verified direct localized question and criterion processing for each row, retaining a common English policy and stable keys. No Prism translation call or client-supplied prompt. [105B and Mayura](https://docs.sarvam.ai/api/getting-started/models) cover the eleven-language set. [Dictate](https://docs.sarvam.ai/api-reference/dictate/clip) documents all eleven directly. See [provider codes](https://docs.sarvam.ai/api/getting-started/supported-languages). The existing Saaras v4 path remains conversational.

Each Prism cell identifies the scenario in the final synthetic live matrix. All eleven passed topic selection, localized scale validation, permitted action, matching snapshot, explanation and follow-up script and number checks. The questions were also used as follow-up prompts. The tests are distributed across the six topics, not every topic in every language. A script check cannot distinguish Marathi from Hindi or certify semantic fluency. Mayura was exercised with mocks for safe English-only explanations. It never translates the financial card, and an unusable reply leaves the original language selected.

| Language | Flutter | Gateway | Dictate | Direct Prism and 105B | Native Dictate bulk |
| --- | --- | --- | --- | --- | --- |
| English | en_IN | en-IN | en-IN | Category | Pass |
| Hindi | hi_IN | hi-IN | hi-IN | Purchase | Pass |
| Bengali | bn_IN | bn-IN | bn-IN | Budget | Pass, supplied example |
| Tamil | ta_IN | ta-IN | ta-IN | Savings | Pass after rephrasing |
| Telugu | te_IN | te-IN | te-IN | Bills | Pass |
| Kannada | kn_IN | kn-IN | kn-IN | Category | Pass after rephrasing |
| Malayalam | ml_IN | ml-IN | ml-IN | Purchase | Pass |
| Marathi | mr_IN | mr-IN | mr-IN | Compare | Pass |
| Gujarati | gu_IN | gu-IN | gu-IN | Budget | Pass |
| Punjabi | pa_IN | pa-IN | pa-IN | Savings | Pass |
| Odia | or_IN | od-IN | or-IN | Bills | Pass |

#### Live evidence and limitations

- Used a local authenticated Express app, synthetic installation secrets, in-memory test quotas and the existing adapters over real HTTPS. No public endpoint or persistent quota settings were changed. The sanitized metadata recorded 224 successful provider requests comprising 22 Prism, 66 105B, 68 Bulbul v4 Flash and 68 Dictate. One sandbox-denied request also consumed a local reservation. The probe reserved ₹36.215 of the ₹50 cap using conservative per-request allowances and [posted rates](https://docs.sarvam.ai/api/getting-started/pricing). This is a budget estimate, not an invoice.
- The first English 105B script check and Gujarati intent check failed. After tightening the prompt the full second matrix passed. Follow-ups are stateless, scoped to the reviewed result, and omit earlier turns. Questions may themselves include private data. Masking is best effort.
- The Flutter parser checked live gateway results in memory. Bulk pass requires three ordered prices of ₹450, ₹120 and ₹800, independent yesterday, today and Monday dates, groceries, dining and health, and three distinct nonempty sellers. Exact merchant spelling is not guaranteed. A local regression checks Bengali spellings and regional numerals. Tamil and Kannada each had an incorrect amount or missing seller in earlier clips. Rephrased clips with spoken number words passed. Speech recognition can repeat the same mistake in both text fields. The first bulk probe used a wrong list separator in the report. The corrected rerun is the basis for the matrix.
- The correction series produced the final ₹450 and today's date in all eleven. Odia's suggested category differed from groceries. The first Punjabi bill date was wrong. After clarifying future-tense wording, all eleven bills matched ₹900, tomorrow and utilities. An unnamed biller stays blank and must be supplied before confirmation. No live data was written to a ledger. Cancellation, editing, duplicate review, rollback and replay were verified locally with fake audio and in-memory Drift.
- Git-ignored diagnostics are in `proxy/build/eleven-{ai,meta,cost}.ndjson`, `mobile/build/eleven-check.ndjson` and local test logs. The one-off probes are outside normal test discovery. No raw recording, response body, key or private session belongs in Git. The prior workspace training and [retention](https://docs.sarvam.ai/api/platform/data-retention) caveats still apply.
- Gateway files touched in this continuation are `proxy/src/insight-labels.ts`, `proxy/src/prompt.ts`, `proxy/src/routes/{insights,dictate}.ts`, `proxy/test/{insights,transcribe}.test.ts` and `proxy/README.md`. Flutter files are `mobile/lib/assistant/{assistant_strings,assistant_transport,insights,insights_screen,dictation,voice_entry}.dart`, `mobile/lib/capture.dart` and `mobile/test/assistant/{assistant_transport,insights,dictation}_test.dart`. This plan is ignored locally. The tracked gateway README records the contract changes.

#### Reproduction

The build produced `mobile/build/app/outputs/flutter-apk/app-release.apk` (110,989,760 bytes, SHA-256 `BA15ECCD13F178EDB21E20E1DCEEBDDF8E68CA1258F82DFAA054AED8B96F4F9D`). Android build tools reported `com.kuberai.mobile.dev.hackathon`, version 0.5.0+13, arm64-v8a, armeabi-v7a and x86_64. The previous local output is preserved at `mobile/build/pre-eleven-universal.apk`. Flutter warned about future Kotlin Gradle Plugin compatibility for the app, package_info_plus and record_android. No toolchain settings changed.

An additional local widget sweep passed at 320 logical pixels and 1.35× text scale across all eleven locales, from total and months entry through localized savings preview and edit without transmission. The first narrow preview test could not locate an off-screen lazy child. The short form now uses a scrolling column. The masked-intent test now waits for the text change to enable Send and also asserts a separately masked follow-up. The full run retained seven existing Drift multiple-instance debug warnings in test fixtures. No application database setup changed.

Run `npm run typecheck`, `npm run build` and `npm test` from `proxy/`. From `mobile/`, use the existing dependencies and public build flags. The release output requires the existing signing prerequisites. The updated gateway must be available before the new routes and language field will work against a remote host.

```powershell
flutter analyze --no-pub lib test
flutter test --no-pub --concurrency=2 --reporter expanded --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://kuber-assistant-gateway.onrender.com --dart-define=UPDATE_CHECK_URL=https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json
flutter build apk --release --no-pub --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://kuber-assistant-gateway.onrender.com --dart-define=UPDATE_CHECK_URL=https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json
```

### Initial Gate A evidence · 27 December

Historical results before remediation. See the remediation section below for current defaults, live verification and the independent purchase editor.

| Status | Dependency and work |
| --- | --- |
| Completed | Stage A. Baseline `89b676acf48f7c411830932ed7419a247b88c2c2` on Ankan's branch. Existing AGENTS.md edit preserved. Node 22.20.0, npm 10.9.3, Flutter 3.50.3, Dart 3.14.3. Baseline proxy typecheck, build and 81 synthetic tests passed. |
| Completed | Stage B. Extended allowlisted models, installation scopes, quota counters, fixed upstream binding and renewing mobile transport. Both caps initially defaulted to zero. Eight tools unchanged. |
| Completed | Stage C implementation. Personal Insights covers budget, category, purchase, savings, bills and monthly comparisons. Tested freshness, paise, missing evidence, private labels and mocked Prism responses. |
| Completed | Stage D implementation. Optional masked question to 105B, local review, consent for Prism, separate consent for discussion. One upstream call per action. Local cards, bounded model prose and stale-result rejection. |
| Completed | Stage E implementation. Dictate in blank Personal forms. Tested corrections, regional digits, ambiguous input, calendar rollover, cancellation, editable bill and same-price bulk expense confirmations with a fake microphone. |
| Pending | Gate B and handoff remain outside the approved remediation. No handoff SHA yet. |
| Completed | Ankan subsequently approved paid verification with synthetic inputs. See the results below. |

The active repository is v0.5.0+13, Drift v8. Historical ownership and three-model descriptions are stale. The original bulk editor shared a date and merchant. Voice purchases now have independent fields. A budget is a spending limit and cannot establish cash on hand.

#### Local checks and scope

- Gateway `npm run typecheck` and `npm test` passed. The latter built TypeScript and passed 87/87 synthetic tests. Existing dependencies were reused.
- Mobile `flutter analyze --no-pub lib test` reported no issues. The existing assistant suite passed 164 tests before the new feature tests were added. The sandboxed Flutter test and Dart formatter processes stalled and were stopped. Repeats with normal SDK access succeeded.
- `flutter test --no-pub --concurrency=2 --reporter expanded test/assistant test/ledger_test.dart test/loan_and_entry_test.dart test/ledger_screen_test.dart test/recurring_test.dart` passed 208 tests. Existing finalization and recurring fixtures emitted Drift debug warnings about multiple Ledger instances. After masking the optional Insights question and extending the bulk test, `flutter test --no-pub --reporter expanded test/assistant/dictation_test.dart test/assistant/insights_test.dart` passed all 10 feature tests. The runs overlap.
- Gateway tests inject synthetic providers. Mobile tests use mocked HTTP, a fake recorder and in-memory Drift. No live calls, physical device, deployment or release checks. Eleven-language narrow preview and decline were exercised. Speech quality, actual provider output and translation quality still need independent validation.
- [Gateway and mobile contracts](proxy/README.md#financial-insights-and-smart-voice-entry) document exact routes, inputs and strategy adapter. The monthly strategy pair compares distinct aggregate cuts. Ankan owns registration and shared contracts. No Document AI or Token Factory module was added. The starting SHA above is not an Ayush baseline.

#### Gate A file inventory

- Gateway configuration and registration in `proxy/.env.example`, `proxy/src/{auth,config,limits,sarvam,server}.ts` and `proxy/src/routes/{transcribe,dictate,insights}.ts`.
- Gateway tests in `proxy/test/{insights.test,savings-smoke,security.test,transcribe.test}.ts`.
- Personal integration in `mobile/lib/{main,capture}.dart` and `mobile/lib/assistant/{assistant_controller,assistant_screen,assistant_strings,assistant_transport,dictation,insights,insights_screen,voice_entry}.dart`.
- Mobile tests in `mobile/test/assistant/{assistant_transport_test,dictation_test,insights_test}.dart`.
- Documentation in `proxy/README.md` and this Git-ignored plan. Existing AGENTS.md changes remain Ankan's.

Official references checked on 27 December

- [Prism](https://docs.sarvam.ai/api-reference/decisions/systemone) uses POST /v2/systemone and sarvam-prism. JSON state and typed questions, 32,768 tokens per question, 2–255 choices or 2–10 levels. A bad question can reject the whole request. The service deadline is 60 seconds. Use shorter local deadlines.
- [Dictate clip](https://docs.sarvam.ai/api-reference/dictate/clip) uses multipart POST /v2/dictate with a dated model. Upstream allows 30 seconds and 10,000,000 bytes. Retain the app's 25-second mono PCM limit. Translate unknown/od-IN to auto/or-IN only for Dictate. Output rules return text to parse. Silence and degraded output can still return 200.
- [Pricing](https://docs.sarvam.ai/api/getting-started/pricing) lists ₹4 per million Prism input tokens and ₹0.50 per Dictate minute on pay as you go, including silence. Repeated successful requests are billed again. [Limits](https://docs.sarvam.ai/api/getting-started/rate-limits) list 150 clips/minute on this tier. Confirm actual account limits before live calls.
- [Data policy](https://docs.sarvam.ai/api/platform/data-retention) defaults to indefinite retention until configured. Changes apply prospectively. [Training](https://docs.sarvam.ai/api/platform/faq) is separately controlled by the organisation owner.

### Gate A remediation · 27 December 2026

Ankan's branch `feature/sarvam-ai-integration-ankan` remains at `89b676acf48f7c411830932ed7419a247b88c2c2`. The initial Gate A changes were already in the working tree. The following evidence supersedes the initial results above. No commit, push, merge, deployment, publication, handoff or work on Ayush's features.

| Verification | Status | Evidence |
| --- | --- | --- |
| Implemented | Completed locally | Operation defaults, constrained purchase choices, qualitative discussion, independent voice rows, transaction and privacy notices. |
| Mock-tested | Completed | 89 gateway tests and 14 focused Dart tests passed. See full regression below. |
| Live-provider verified | Completed for specified synthetic successes | Real key on local Express, all six Prism topics and three decision types, 105B budget flow, Dictate English and Hindi. Degradation flags, timeouts and forged responses tested with fixtures. |
| Physical-device verified | Blocked | No connected Android hardware reported by ADB. Widget and transport tests only. |
| Workspace-configured | Partial, blocked on effective retention | Ankan confirmed training ON and the four dashboard values below. No signed-in dashboard connection. |
| Gate B | Pending | No handoff or release approval requested or assumed. |

#### Quotas and configuration

The earlier zero defaults deliberately disabled paid operations. The new server-only `DAILY_PRISM_LIMIT=50` and `DAILY_DICTATE_LIMIT=20` are gateway-wide UTC daily attempt caps. Twenty maximum-length clips bound the default to 500 seconds of audio. More short assessments are allowed given Prism's token pricing. These are testable defaults, not measured account limits. Override either in the server environment and restart. Omission uses the default, explicit 0 disables that operation, and invalid values fail configuration. The required global cap and per-installation cap still apply. The example global cap remains 0 until explicitly configured. The installed local environment was missing the global cap and persistent Redis, and had chat, speech recognition and synthesis set to 0. Neither that file nor deployed settings changed.

The verification app supplied global and installation caps of 20 each per local process, chat 6, synthesis 2, STT and translation 0, and default Prism and Dictate caps. It used the existing injected transport with real HTTPS and in-memory quotas. The initial 20-attempt ceiling included one sandbox network denial. A separate bounded allowance of six Prism attempts covered purchase diagnosis, remaining topics and rechecks. Production still requires durable Redis. No external quota store was exercised. Tests cover malformed settings, allowed requests, HTTP 402 before a further provider attempt, independent installations, minute limits, shared caps and chat availability after both new operation caps are spent.

#### Financial and voice behavior

- The actual order is optional masked question to 105B for intent, local snapshot and review, consent for Prism, validated assessment, separate consent for 105B explanation, Flutter display. The intent route sees no ledger. The local in-memory Drift budget and expense gave the same spending and remainder as the overview before and after the response. A first upstream discussion returned 200 but failed validation. The diagnostic did not retain the original body. The gateway now sends only qualitative context and action to the explainer. The rerun rendered the explanation with no digits or currency signs and the same paise card. The app still rejects invalid or stale responses.
- Real Prism replies passed choice-key, distribution, highest-probability selection, score/legend, weighted-score and bounded noul checks. Noul is thresholded as an attention signal. The gateway rejected the same unaffordable purchase scenario twice. Diagnostics on the repeat showed a “fits” recommendation. It now removes that choice before calling Prism and validates the result again. With no positive allowance only postponement is safe. That path requests score and noul and supplies the action deterministically. Final live cases passed with two, zero and three provider action choices respectively. A request with no bearer returned 401 (`091babad-b134-4644-afa5-7bdf44ef5d08`), missing budget evidence returned 400 (`c22ac4dc-7df7-4736-93cc-e759c93e246b`), both before provider use. Local insufficient data also blocks assessment.
- Dictate sent one multipart clip with codemix mode and structured `output_rules` per submission. Both finished text and raw transcript were present for spoken clips. English correction from ₹500 to ₹450, yesterday, Reliance Smart and groceries passed. The three-purchase clip also produced ₹120 at a tea shop today under dining and ₹800 at a pharmacy on Monday under health. Hindi produced three distinct merchant fields and the expected amounts, dates and categories. Exact Hindi merchant spelling was not asserted. The bill due tomorrow passed. A one-second silent upload returned empty speech with upstream 200 and was rejected with 502. No live response set a degradation flag. Tests inject both clip and nested output degradation.
- English, Hindi/English and Bengali/English parser fixtures cover local digits and separate dates. Completed purchases use the latest past weekday. A weekday matching today or missing date requires a selection. Gregorian dates must round-trip and fall within 1900–2100, with no future expenses. Blank, ambiguous, unsupported, out-of-order or surplus amounts require correction. Ten items are accepted and eleven rejected. Review keeps independent descriptions, merchants, amounts, categories and dates. Tests cover cancel, edits, removal, same-price duplicate review and explicit confirmation. An injected failure on row two rolled back the entire batch. Reusing stable IDs after retry created no extra entries.

#### Workspace evidence and outstanding steps

Ankan supplied these readings directly. No dashboard controls were changed.

| Setting | Verified value or next check |
| --- | --- |
| Organisation → General → Model training | **ON**, explicitly accepted by Ankan. Submitted content may be used for training. |
| Content Agents | 1 month |
| Voice Agents | 24 months |
| Public signed URLs | Disabled |
| Session idle timeout | No timeout |
| Workspace default | Unknown. Read the effective Retention period. An unset period permits indefinite retention. |
| Model APIs / general Sarvam API calls | Unknown. Record whether inherited or overridden, the effective period and shortest available option. Sarvam documents 0 days for Model APIs. |
| Dictate | Unknown. Confirm coverage for audio, transcript, finished text and structured output. Voice Agents does not establish the Dictate period. |
| Prism | Unknown. Confirm coverage for state, questions and answers. |

1. Match the gateway key label to the correct organisation and workspace using [Organisations and workspaces](https://docs.sarvam.ai/api/platform/organisations-and-workspaces). Keep account identifiers and keys private.
2. Under Settings → Workspace → Data policy, read the default and each product row without changing toggles. Record the effective period, override state and shortest supported period consistent with required functionality. Only the organisation Owner can change retention. An off override inherits the workspace default. Changes affect future data only. See [Data retention](https://docs.sarvam.ai/api/platform/data-retention) and [Platform FAQ](https://docs.sarvam.ai/api/platform/faq).
3. If Dictate and Prism have no named rows, obtain confirmation from Sarvam support on the applicable product policy and any exceptions for each endpoint. Send only redacted settings or a written confirmation to close this check. No claim of zero retention or training exclusion.
4. On a connected physical phone with an authorized test gateway, test permission denial, cancellation/backgrounding, timeout and cache cleanup, mixed-language microphone capture, editing/removal, double-tap Save, reopen and verify Analytics, and offline manual entry. Check the separate Insights consents and rejected requests. No real customer data.

Privacy review found in-memory multipart processing, no-store content responses, safe gateway errors and quota metadata without payload logging. The device uses temporary WAV files in the app cache, deletion after capture/cancel and best-effort stale cleanup on reopening. This is not a secure-erasure guarantee. Voice proposals stay in memory until review. The app discloses possible training in all eleven locales. The synthetic verification WAVs were removed after testing. Only sanitized metrics and diagnostics were recorded in ignored build directories.

#### Live verification log

25 real provider requests on 27 December. Totals from reported usage were 2,834 Prism input tokens, 0 Prism output tokens, 392 chat prompt and 155 completion tokens, and 64.1 Dictate seconds with 137 words. Bulbul supplied the synthetic Hindi clip without token usage in this probe. These are usage metrics, not a billing statement. HTTP columns show provider / gateway. Milliseconds measure upstream fetch and metadata parsing, excluding UI and local processing. Usage shows input / output tokens or seconds / words. Request IDs were taken from provider headers or response identifiers and the gateway response header. One sandbox-denied connection is excluded. The Flutter test used the real mobile transport and a local process bridge to authenticated Express routes. No public service was deployed.

| Check | HTTP | ms | Usage | Sarvam ID | Kuber ID |
| --- | --- | ---: | --- | --- | --- |
| Budget | 200 / 200 | 310 | 204 / 0 | `20261227_4bd3f8c7-fe21-4d39-8860-ac9b55a8d2c4` | `2c77f4c9-93f7-4a7e-ba0c-8089dcd4190d` |
| Dictate correction | 200 / 200 | 1617 | 7.675s / 12w | `20261227_4dd3e784-b1cc-4639-bd0a-9ae0b8c151c7` | `2111645c-0b3a-40a5-8ed9-71675f266cef` |
| Dictate mixed | 200 / 200 | 1154 | 14.12s / 31w | `20261227_c4f954d9-2198-4bdd-ab1c-77704619c96b` | `808523cc-674c-4481-8a4b-718d6921f863` |
| Dictate bill | 200 / 200 | 1082 | 4.875s / 13w | `20261227_fd0a0bde-dab6-4eaa-aa00-d6540e7cbdc8` | `c1f7fccc-d494-4197-9830-2baf8f2d4856` |
| Bulbul Hindi fixture | 200 / audio received | 1411 | unreported | `20261227_7134eff5-0611-43ab-8a34-7fe0688ab435` | unrecorded |
| Flutter intent 1 | 200 / 200 | 249 | 69 / 2 | `20261227_1f69976f-c2f0-4685-a9e6-86030675706c` | `e1e9aba1-5b2c-4d2f-90db-f7237b97b4ad` |
| Flutter budget 1 | 200 / 200 | 110 | 204 / 0 | `20261227_f3082abb-ae16-4624-adde-17bbdc465ff7` | `05240388-6fdc-4bbb-9789-ac3e239add0f` |
| Flutter discussion 1 | 200 / 502 | 538 | 137 / 113 | `20261227_97def76b-619a-414d-8cac-029c87fa76be` | `ab1abc8c-6ddc-4c87-b1ad-e63acc574a75` |
| Flutter correction | 200 / 200 | 1141 | 7.675s / 12w | `20261227_bb102882-149d-4675-9aaa-8c47b17a5696` | `3c5654bb-79a2-4b7f-b8a5-2287f2ed6e62` |
| Flutter mixed | 200 / 200 | 1258 | 14.12s / 31w | `20261227_a35c8d84-05a2-4139-acb4-60c57afa0e35` | `4b2c8b28-aaec-459f-90cf-1f2774e5ed6f` |
| Flutter bill | 200 / 200 | 1153 | 4.875s / 13w | `20261227_6a06ecfb-d799-410a-ab4d-cbf3aa40cf82` | `793bf72c-2d00-4a98-bfb2-b40520c4971b` |
| Flutter Hindi | 200 / 200 | 1281 | 9.76s / 25w | `20261227_57c2cb01-561d-4f1c-b6c1-515de90e38b0` | `078f7f9d-e7ac-4e2a-8fc3-ea639d525fae` |
| Flutter intent 2 | 200 / 200 | 234 | 69 / 2 | `20261227_a31eb88f-131a-4e8f-bf9a-f1c2da7c08b3` | `acf202c4-c249-43e7-9b93-13025a427810` |
| Flutter budget 2 | 200 / 200 | 94 | 204 / 0 | `20261227_9249055d-27d9-42af-8b50-b57d65a47892` | `f3104d13-6c0f-4f05-bb7b-3e8f75901885` |
| Flutter discussion 2 | 200 / 200 | 199 | 117 / 38 | `20261227_df5cebc6-4e96-460d-80ed-9f3fa1b98d9e` | `314b96e6-dfce-480e-9ca1-b5dcc98aa36e` |
| Purchase before fix | 200 / 502 | 1165 | 264 / 0 | `20261227_b38d7132-cd6e-4613-ba8c-18fce9dbe815` | `e53a78c6-964c-4da9-9a9d-fbd1b8ec13a9` |
| Savings | 200 / 200 | 85 | 262 / 0 | `20261227_18f39f40-1b2d-4657-9068-cb27dbaa491f` | `43d7c79e-80f0-4212-af81-c0a959890f67` |
| Bills | 200 / 200 | 96 | 274 / 0 | `20261227_63ec47f0-5870-421f-b8b3-1be2843fa70e` | `60d38b6c-dd3a-4cec-b958-0c1c656db2bf` |
| Dictate silence | 200 / 502 | 504 | 1s / 0w | `20261227_ed4c1150-8cbd-4958-9167-e1780304d9d5` | `9b93b252-1d67-404e-90e5-aa63d75117c3` |
| Purchase diagnostic | 200 / 502 | 235 | 264 / 0 | `20261227_e3122782-f76d-497f-86b8-27ac9228d491` | `8c8e5620-8729-48d7-a7f9-bc850eec9635` |
| Compare | 200 / 200 | 131 | 199 / 0 | `20261227_3c075a11-8996-4a61-8ed3-4df18b94692b` | `c8c593c6-ad5b-4035-96f6-2e9b1b716054` |
| Category | 200 / 200 | 90 | 218 / 0 | `20261227_dfaf2f1b-c969-478a-96c2-49469255ca88` | `bd1f2d01-a2ec-439c-9188-cf1d8aa598bd` |
| Purchase limited | 200 / 200 | 273 | 270 / 0 | `20261227_ecfcf350-09f7-4f38-800c-eb1f17ab79a3` | `c09ec0a3-cc3e-4753-b357-1fb9904d3acb` |
| Purchase exhausted | 200 / 200 | 84 | 207 / 0 | `20261227_910fe661-47b6-4d32-81fd-ccfbcbcdcbcc` | `146a5676-fa3e-47f4-88ed-5c9c6508af5a` |
| Purchase sufficient | 200 / 200 | 106 | 264 / 0 | `20261227_a5b28f58-2615-43b1-b716-75c98f2de2f4` | `607ece12-e9aa-43c8-916b-8536aa7dbef8` |

#### Remediation files and tests

- Gateway changes in `proxy/.env.example`, `proxy/src/config.ts`, `proxy/src/routes/dictate.ts`, `proxy/src/routes/insights.ts`, `proxy/test/security.test.ts`, `proxy/test/transcribe.test.ts`, `proxy/test/insights.test.ts` and `proxy/README.md`.
- Mobile changes in `mobile/lib/assistant/assistant_screen.dart`, `mobile/lib/assistant/assistant_strings.dart`, `mobile/lib/assistant/assistant_tools.dart`, `mobile/lib/assistant/dictation.dart`, `mobile/lib/capture.dart`, `mobile/lib/ledger.dart`, `mobile/test/assistant/dictation_test.dart` and `mobile/test/assistant/insights_test.dart`.
- Local evidence in `KUBER_DAY_3_IMPLEMENTATION_PLAN.md` (ignored), `proxy/build/gate-probe.mjs`, `proxy/build/gate-live-meta.ndjson`, `mobile/build/live_gate_test.dart`, `mobile/build/gate-live-first.json`, `mobile/build/gate-live-checks.json`, `mobile/build/gate-a-check.log`, `mobile/build/gate-a-focus.log` and `mobile/build/gate-a-full.log`. Temporary probe code is outside automated test discovery and requires fresh synthetic fixtures to repeat voice tests.

- From `proxy/`, `npm run typecheck`, `npm run build` and `npm test` passed, 89/89 with no skips. From `mobile/`, `flutter analyze --no-pub` found no issues. `flutter test --no-pub --reporter expanded --concurrency=2` passed 372/372. Existing dependencies were reused. The initial 371-pass, one-failure run exposed a tap before narrow-screen scrolling settled after the new disclosure. The test now waits for layout before both taps and retains both assertions. An overlapping focused run encountered a Flutter file access error. The independent focused rerun passed 14/14. The focused count overlaps the full suite.
- Regression coverage includes all eight static tools (`get_month_summary`, `get_category_breakdown`, `get_budget_status`, `get_outstanding_summary`, `get_recurring_summary`, `compare_months`, `propose_expenses`, `propose_savings`), all eleven locales (en, hi, bn, ta, te, mr, gu, kn, ml, pa, od), activation denial, preview and decline, local-first workflows, v8 reopen, write replay, auth/expiry/revocation, unavailable providers, timeouts and quotas. Eleven-language coverage is local and simulated. Live speech tests covered English and Hindi only.

The passing full suite emitted seven Drift debug warnings about multiple Ledger instances in existing finalization, backup, recurring and spending fixtures. No migration or application database initialization changed. `git diff --check -- mobile proxy` passed with Git line-ending notices. The earlier `AGENTS.md` edit is untouched.

### Day 3 — Ankan
- Inspect actual repository and historical plan drift.
- Establish shared contracts/infrastructure.
- Implement Prism and Financial Insights.
- Connect Prism with 105B.
- Implement Dictate and Smart Voice Entry.
- Run focused and full regression.

### Day 3 handoff gate
- Stabilize, document and obtain approval to commit/push.
- Publish exact baseline SHA and Ayush handoff instructions.
- Only then may Ayush begin.

### Day 4 — Ayush
- Implement Document AI and Smart Document Capture.
- Implement Token Factory and Deep Financial Analysis.
- Produce validated strategy candidates compatible with Prism.
- Run feature tests and hand off.

### Day 5 — Combined
- Integrate both tracks.
- Run full regression and security review.
- Verify all eleven languages and physical-device behavior.
- Update README, demo evidence and hackathon submission.
- Prepare release only after explicit approval.

## 15. Definition of done

### Ankan
- [ ] Prism works through authenticated gateway.
- [ ] Financial Insights shows validated assessments.
- [ ] 105B explains Prism results through bounded orchestration.
- [ ] Dictate produces validated editable form proposals.
- [ ] No unconfirmed ledger writes.
- [ ] Existing integrations and eight financial tools remain functional.
- [ ] Shared contracts and handoff are documented.
- [ ] Tests and actual provider verification are reported accurately.

### Ayush
- [ ] Document AI async lifecycle and installation ownership work.
- [ ] Receipts/invoices produce editable drafts.
- [ ] Duplicate and financial classification safeguards work.
- [ ] Token Factory produces typed strategy candidates.
- [ ] Kuber validates candidates deterministically.
- [ ] Prism handoff works against the agreed interface.
- [ ] Tests and actual provider verification are reported accurately.

### Combined
- [ ] All eight integrations have distinct, demonstrable purposes.
- [ ] No financial record is saved without explicit confirmation.
- [ ] Local-first architecture and Drift v8 are preserved.
- [ ] Eleven-language support remains intact.
- [ ] Combined regression and physical-device checks pass.
- [ ] Release and deployment approvals are obtained separately.

## 16. Final architectural principle

**Kuber is the financial source of truth. Sarvam provides intelligence around that truth.**

- 105B understands and explains.
- Prism evaluates decisions.
- Dictate converts speech into form proposals.
- Document AI extracts information from financial documents.
- Token Factory provides specialist reasoning.
- Saaras transcribes conversational speech.
- Bulbul speaks results.
- Mayura supports translation.
- Kuber validates, calculates, protects and saves financial data.

## Final AI functional remediation · 28 December 2026

This is maintenance on the integrated feature branch after the v0.6.0 release. The version remains 0.6.0+15. The earlier gate dates and ownership plan describe the original work.

| Status | Evidence |
| --- | --- |
| Completed | Deep Analysis shows the required completed month, eligible entries, eligible spending, allowed categories and the smallest additional historical expense that could support two different positive cuts. The maximum is the sum of each eligible category total divided by five, rounded down in paise. The minimum depends on remaining capacity and category remainders. The ordinary editor opens at the required month. Insufficient capacity for the goal produces a shortfall. |
| Completed | Spending Trends prefers two completed months. As a fallback it compares equal day counts through the earlier of today's day and the previous month's last day. Both endpoints validate the inclusive intervals. The card identifies missing windows. The authenticated gateway and real Prism accepted a synthetic month-to-date comparison. |
| Completed | Reproduced the exact purchase totals with Prism and 105B. The baseline assessment returned fits. A successful English response contained “recorded” and no digits or currency signs. Flutter's write-claim guard treated this adjective as a completed write before checking the script. The narrower guard still rejects write claims. The local calculation leaves ₹12,075 of budget assuming unchanged bills and reserve. Cash remains unknown. |
| Completed | The specialist, trend, purchase and shopping tests used an authenticated local Express gateway with synthetic installations, in-memory test limits and real Sarvam HTTPS. The shopping follow-up gave a different actionable answer. Flutter calculated ₹2,900 remaining and 85.5% used. One intermediate category reply failed gateway validation. The final end-to-end check passed. Validation and Mayura fallback remain in place. |
| Completed | Typed and reviewed Saaras messages use the same controller. The four-purchase example produced the expected categories and four dates, totaling ₹13,000. Editable dates survive history, removal, confirmation and replay checks. Existing Drift v8 spendPurchases remains the only transaction path. No provider was needed to parse this example. |
| Completed | Live English and Hindi synthetic audio reached Dictate and the Flutter parser. Both produced two merchants, groceries and dining, ₹450 and ₹120 for 3 and 8 November. A previous provider result assigned years without spoken years. Calendar spans are now separated before price validation. Ambiguous numeric dates stay open for correction. Eleven scripts were covered locally. |
| Completed | Render's live gateway issued a valid v3 ticket for the requested agent with a synthetic installation. The connector exposed configuration names only. A successful ticket verifies available quota at test time, not its configured ceiling. The Android emulator reproduced a Chromium audio device failure with RECORD_AUDIO granted. Adding MODIFY_AUDIO_SETTINGS restored active, listening, level and speaking events through the real Render ticket. The separate bundled SDK test completed three synthetic user and agent turns, delivered 1,179,200 audio bytes and ended the input track. No physical microphone was used. |
| Completed | Node 22.20.0 typecheck and build passed. All 113 gateway tests passed. Flutter 3.50.3 passed 416 tests with one feature-flagged launcher test skipped in the default run. |
| Completed | The skipped launcher test and seven additional Coach status tests passed with AI enabled. Final Flutter analysis found no issues. npm audit found zero vulnerabilities. Drift printed debug warnings in tests that open multiple ledgers. The Android build warned about future Kotlin plugin migration. No dependency, schema or build settings changed. |
| Completed | Signed universal retest APK at `build/kuber-remediation.apk` (115,105,901 bytes). Verified production URLs in arm64, pinned certificate, package, unchanged version, 16 KiB alignment, arm64-v8a, armeabi-v7a, x86_64, both audio permissions, bundled SDK, JavaScript wrapper and the three lesson assets. SHA-256 `faacfc318d353bbca818ac0d9ee6d285970340fa90bc0d68bf387785fa9b909e`. |
| Completed | The local `build/kuber-gateway-remediation.patch` passes `git apply --check` against a separate archive of the deployed sources. Scope is the three gateway source files, two tests and the Coach wrapper used by the SDK test. No environment or database migration is required. |
| Blocked | Production rollout requires Ankan's approval. The connected Render service auto-deploys main from proxy/. The local patch was checked against the live source at 5e4861e1594c9020325b5e08cab42cf4ff94ee0b. It includes the browser wrapper used by the gateway SDK regression. Keep development notes and the other mobile sources on the feature branch. |
| Pending | After approved rollout, confirm the deployed revision, probe authentication and the new comparison and history contracts, then retest on Android. Check both sides of a real call, mute, background termination and restart. Keep the APK unpublished until physical verification. |

The approved synthetic verification budget was ₹100. No provider invoice or workspace-specific retention guarantee was obtained. Verification notes contain only sanitized results. Synthetic audio fixtures and test harnesses remain in ignored build directories. See the [gateway contracts](proxy/README.md), [Voice Agents Web SDK](https://docs.sarvam.ai/voice-agents/deploy/sdks/web), [Dictate clip reference](https://docs.sarvam.ai/api-reference/dictate/clip), [Prism reference](https://docs.sarvam.ai/api-reference/decisions/systemone), [model pricing](https://docs.sarvam.ai/api/getting-started/pricing) and [workspace controls](https://docs.sarvam.ai/api/platform/faq).
