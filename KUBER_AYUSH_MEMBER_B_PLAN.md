# Kuber × Sarvam AI — Ayush (Member B)

**26 December update** — Start with the [Member A checklist](docs/hackathon/day-2.md) and [Ayush integration guide](docs/hackathon/api-contract.md). Anonymous activation and opt-in local history supersede the Day 1 flow. Ankan completed the glowing Personal Home button, Stitch onboarding, privacy opt-in, automatic activation, secure persistence, renewal and revocation. Ayush may restyle these without changing authentication logic.
**Owner:** Ayush · **Role:** Flutter experience, controller orchestration, voice and accessibility
**Track:** Save More Money · **Sprint:** 25–29 Dec 2026 IST · **Status:** [Day 2 implemented locally, hardware and live checks pending](docs/hackathon/day-2.md#member-b--26-december-2026)

## Member B update · 26 December 2026

Working branch `bmember`, based on the integrated runtime at `9c05618`. See [Day 2 evidence and integration](docs/hackathon/day-2.md#member-b--26-december-2026). This status supersedes the earlier schedule for the conversation UI, language picker and playback.

| Status | Work |
|---|---|
| Complete locally | Personal Home and Settings inject the root ledger. Chat review, request cancellation, explicit retry, completed history, clearing and language controls are connected. |
| Complete locally | The controller pairs tool requests and results, checks ledger changes, prompts separately for every financial disclosure and displays local summaries, projections and unsaved drafts. |
| Complete locally | Record with permission and a 25-second limit, review and edit Saaras transcripts, confirm Send, and play selected replies through Bulbul with pause, resume, stop and one in-memory replay cache. |
| Verified offline | All 298 Flutter tests and 71 gateway tests passed with synthetic inputs. Flutter widget previews were checked locally. |
| Pending | Android keyboard and language fonts, hardware recording, interruptions, private file removal, real audio output, process restart and live gateway checks. No Android device was listed. Paid tests need separate approval. |
| Day 3 | Ankan owns the atomic Personal writer. Ayush owns editable draft review, confirmation lock, verified receipt and refresh after save. Budget or savings writes are outside this delivery. |


## Revised ownership — takes precedence over master plan

Ankan owns 105B, Saaras, shared proxy infrastructure and mobile transport. Ayush owns Bulbul v4 Flash end-to-end (server route, upstream adapter, tests, playback and voice UI). Ankan registers Ayush’s route in server.ts and provides the authenticated, rate-limited fixed-origin request helper in sarvam.ts. Ayush must not edit shared infrastructure; coordinate schema/config changes with Ankan. Agree on POST /api/v1/speak on Day 1: Bearer token, JSON text and language, binary audio/wav response with request ID, standard error envelope. No direct Flutter-to-Sarvam requests or client API keys.

## Your mission
Turn Ankan's secure API and finance tools into a polished multilingual assistant. Own the user-facing flow: typed coaching, push-to-talk, transcript review, explicit data consent, editable Personal expense drafts, safe confirmation, and read-aloud. Preserve Kuber's offline baseline.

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

Additional backend files: `proxy/src/routes/speak.ts`, `proxy/src/services/bulbul.ts`, `proxy/test/speak.test.ts`. Implement the route using Ankan’s auth, quota and fixed-origin helper. Validate text (1–1000 characters) and supported language, pin model and persona server-side, enforce 20s deadline, validate bounded base64 WAV response, return binary audio/wav with request ID and no-store. Normalize errors; never log text/audio or secrets. Test success, invalid language/text, malformed/oversized audio, upstream timeout/quota, and unauthorized requests using mocks. Ankan owns route registration and shared schema/config changes. Verify Bengali persona before enabling it; use explicit supported-language fallback.

| Path | Deliverable |
| --- | --- |
| `mobile/lib/assistant/assistant_controller.dart` | State machine, fake/real transport via injection, bounded validated tool loop, consent, cancellation, draft status, audio playback and errors |
| `mobile/lib/assistant/assistant_preferences.dart` | Default-off preference, consent version, language and auto-detect |
| `mobile/lib/assistant/assistant_credentials.dart` | Ankan completed secure activation. Reuse the existing device service. |
| `mobile/lib/assistant/assistant_voice.dart` | Recorder/player interfaces, lifecycle, app-private WAV capture/cleanup; fake adapters for tests |
| `mobile/lib/assistant/assistant_screen.dart` | Dedicated assistant chat, chips, mic, text input, cancellation and status |
| `mobile/lib/assistant/assistant_review.dart` | Consent preview and editable local draft/confirmation sheet |
| `mobile/lib/assistant/assistant_cards.dart` | Authoritative actuals and local projected savings, pending draft/receipt |
| `mobile/lib/assistant/assistant_settings.dart` | Opt-in disclosure, language, clear/revoke, unavailable states |
| `mobile/lib/main.dart` | Inject optional dependencies; Personal AppBar route; await route.completed before existing refresh |
| `mobile/lib/settings.dart` | Optional AI entry/callback, leave backup/update intact |
| `mobile/pubspec.yaml`, `mobile/pubspec.lock` | Compatible record, just_audio, shared_preferences, flutter_secure_storage; no unrelated upgrades |
| `mobile/android/app/src/main/AndroidManifest.xml` | RECORD_AUDIO only, optional microphone feature; no cleartext or exported service |
| `mobile/lib/quick_add.dart` | P1 only, coordinate chooseEntry switch; omit until P0 is complete |
| `mobile/test/assistant/assistant_controller_test.dart`, `assistant_voice_test.dart`, `assistant_screen_test.dart`, `assistant_review_test.dart` | Controller/voice/widget tests using fakes |

Use the existing root ledger, `carbonTheme`, Glass, RupeeField, FormActions, confirmChange, editorRoute and parent refresh; keep all existing bottom navigation/Family, OCR, reminders, updates and backup code intact. Do not add a separate financial store. Never edit Ankan's core DTOs, transport, tools, ledger adapter or calculator directly; request a PR if contract changes needed.

## Implementation details — UI, voice and controller

## 10. UI/UX — match existing Carbon & Ice

Keep five original bottom-nav destinations; AI opens dedicated route from Personal Home AppBar (tooltip "Kuber AI"), optional analytics/budgets shortcut and optional Quick Add voice. No assistant entry in Family mode or invitations. Use carbonTheme, Glass, typography, safe area, accessible icons, touch targets >=48dp, keyboard insets, reduce motion and system font fallback for Bengali/Devanagari. Avoid a full redesign.

- First launch: short opt-in dialog explaining three data flows, no sign-in for offline features, cancel obvious. Feature unavailable if missing proxy. Settings: Enable AI, preferred response language, auto-detect speech, clear conversation, revoke demo access, disclosure. No automatic recording or speech by default.

- Assistant route: input field + send, mic, status states (idle/recording/transcribing/reviewing transcript/thinking/awaiting scope/pending draft/playing/error); one active turn at a time; cancel reverses safely. Prompt chips: "Where did my money go?", "Help me reduce spending by ₹5,000", "Add expense by voice".

- Recording: timer, 25s cap, stop/cancel; show uploaded language and editable transcript; user must choose Send. Audio recording and playback mutually exclusive, handle focus and phone interruptions. Voice-only interactions always have text equivalent.

- Consent sheet: preview outgoing aggregates, explicit Approve once or deny, no unrelated data. Explain cloud use before record; TTS read-aloud only on user tap (disclose text goes to service).

- Results: month + currency + as-of, actual total/budget/remaining, cuts by category, potential savings and shortfall, planned vs actual labels. Local values formatted consistently. No recommendation to skip essentials. Empty history politely requests existing data rather than fake results.

- Draft sheet: editable date, name, amount rupees, category, add/remove item, optional vendor, total, "Save to Personal ledger" button, cancel and no Family toggle. Stable op IDs until resolved. Show success only after commit. Back closes unsaved draft with discard confirmation. No dashboard clipping on return (wait route.completed).

- Read aloud: speaker/play/stop, clear loading/errors, no autoplay. If voice unavailable still show text. Use a short locally formatted confirmation for amounts; language tested for rupee reading.

- Dependency injection: use typed AssistantTransport and local assistant interfaces from Ankan. Build screens against deterministic fake transport/tool results first; use real transport from runtime configuration only after opt-in and authentication. No network at startup or when disabled.
- State transitions: unavailable/disabled -> opt-in -> authenticated idle -> recording/transcribing -> editable transcript -> explicit submit -> thinking -> awaiting scope -> thinking -> results or pending draft -> confirmation/save -> committed receipt -> optional playback. Typed input skips recording. Errors preserve input or uncommitted draft; cancel/dispose prevents stale async callbacks; use generation/turn IDs and mounted checks. Only one active request or capture at a time. Display retry explicitly, never retry paid request automatically. Clear/revoke stops requests and deletes local transient data.
- Tool loop and result rendering: call only Ankan's validated dispatcher. Retain canonical paired tool messages, enforce 3 rounds/5 calls and 75 seconds total; don't execute arbitrary function names. Prompt approval with exact aggregate preview before it goes over network. Recompute/display numeric cards using local results and never trust generated figures. Text is plain selectable text; do not execute HTML or links.
- Voice entry: mono 16 kHz PCM WAV, 25s cap; permission on tap, show timer/error and cancel, no background capture. Store clips in assistant-private temp directory, clean after use/on startup. Use `transcribe` with unknown (auto) or en-IN/hi-IN/bn-IN; nullable detected language is valid. Do not interpret language probability as transcript accuracy. Preserve editable text and require explicit Send.
- Read aloud: explicit tap, select supported language, send only selected text (max 1000 chars), validated binary WAV from backend, stop on route exit/background, clean file. Recording and playback mutually exclusive. Default no autoplay. Model cannot claim save success; generate receipt from confirmed local result only. Unverified Bengali persona: offer text or explicit Hindi/English selection and state limitation.
- Draft review: validate date, name/category, rupee amount with parsePaise, editable rows and optional vendor, same date/vendor in a batch, visible total and Personal-only label. No Family toggle. Ankan owns persistence; controller locks Save until completion and uses stable IDs on uncertain result. On successful save notify parent once after route settles; cancellation never writes.

## Voice/API boundary reference (Ankan integrates Saaras; Ayush integrates Bulbul)

### 6.2 Saaras v4

POST `/speech-to-text`, multipart/form-data. Fields: file (audio/wav or documented m4a), model=saaras\:v4, mode=transcribe, language_code=unknown (auto) or chosen en-IN/hi-IN/bn-IN. App records mono 16 kHz PCM WAV if supported; prefer standard header, not raw PCM. Let multipart library set boundary. Optional keyterms JSON field only if useful and no personal data. 30-second upstream cap, 25-second client cap, proxy validates real WAV header/duration and limits to 2 MiB. Accept WAV only for MVP to avoid complex decoding and compressed-media abuse.

```json
{"request_id":"example","transcript":"আজ বাজারে ৮৫০ টাকা খরচ করেছি","language_code":"bn-IN","language_probability":0.97}
```

Language code may be null; probability may be absent. This is language confidence, NOT confidence of transcription or monetary accuracy. Always show editable transcript; never auto-send or save based on it. Reference: [https://docs.sarvam.ai/api-reference/speech-to-text/transcribe](https://docs.sarvam.ai/api-reference/speech-to-text/transcribe) ; [https://docs.sarvam.ai/api/api-guides-tutorials/models/saaras](https://docs.sarvam.ai/api/api-guides-tutorials/models/saaras) .

### 6.3 Bulbul v4 Flash — your upstream implementation

POST `/text-to-speech`, JSON:

```json
{"model":"bulbul:v4-flash","text":"You spent 850 rupees on groceries.","language_code":"en-IN","speaker":"simran_en_customer","output_audio_codec":"wav","speech_sample_rate":22050,"pace":1.0}
```

REST uses **text**, **language_code**, not target_language_code (which appears in some third-party integrations). Response JSON `{"request_id":"...","audios":["<base64 WAV>"]}`. Validate size and WAV header; return binary audio/wav from proxy. 2500 characters upstream, app cap 1000 characters; split at sentence boundary only if required (prefer concise read-aloud). Choose approved persona IDs in official voice catalog and pin server-side mapping; documented examples `simran_en_customer` (English) and `ritu_hi_customer` (Hindi); Bengali persona ID must be selected and smoke-tested in catalog before completion. Do not invent voice IDs or use old v3 names. For unverified language, offer text and explicit English/Hindi playback instead of silent substitution. Audio playback optional; no auto-play in public. Reference: [https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/rest-api](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/rest-api) ; [https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/best-practices](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/best-practices) .

- Feature flag defaults off; non-secret `AI_PROXY_URL` build define only. Require HTTPS except isolated local debug with explicit debug-only config. No hardcoded bearer/API keys in Dart defines, APK, repo, logs, screenshots, examples, CI or Git history. Use server env secret and rotate on exposure.

- After consent use `AssistantDevice` for anonymous activation, secure local history and single-flight renewal. Disable clears history and session, attempts revocation and retains only the random installation identity. Keep the offline ledger independent.

- Explicit feature disclosure: Sarvam cloud receives audio for STT, text and consented summaries for LLM, and selected response text for TTS; data transmitted to vendor may be retained by it. Do not promise zero retention, zero training or legal compliance; model API data retention/training terms were not confirmed in retrieved docs. Ask Sarvam support for current terms and document them before public rollout. Use synthetic financial data in hackathon demos and live API tests.

- Redact obvious Aadhaar/PAN/account/UPI/phone/email patterns from typed transcript preview; warn regex imperfect. No ledger labels, receipts, notes, attachments, backup exports, raw transactions or loan counterparty names transmitted. Audio voice may contain identifiers, explicitly warn before upload; no claim of automatic audio anonymization.

- Treat transcript, tool output, user text and model response as untrusted. Prompt injection defenses are enforced at tool/scope and network layers, not just prompt. No remote tool config or arbitrary URLs. UI displays plain selectable text, never executes HTML/links/commands. Strip control chars, reject unknown fields. No LLM access to secrets, filesystem, FamilyService or DB connection.

- Apply microphone permission only when tapping record; permission denial offers text. Stop on app background, interruptions, disposal and cancel; delete clip/audio file after use, startup remove orphaned assistant-only temp files. Use app-private temp directory (path_provider), not shared media. Clear session deletes in-memory chat/drafts/audio; disabling prevents even health checks.

## Member B handoff

Ankan completed the 25 December implementation. Review the [Member B evidence](docs/hackathon/day-1.md#member-b-handoff). Start with the [Day 2 controller handoff](docs/hackathon/day-2.md#start-here-ayush). Reuse the plugins and authenticated Bulbul route. The controller already restores consent and renews sessions through the device service. Connect the Personal dispatcher, consent preview and history controls before voice integration.

## Daily implementation checklist

| Date | Your work | Handoff / done condition |
| --- | --- | --- |
| Fri 25 Dec | Resolve plugins, manifest, config/preferences/credentials; Personal route and basic chat with fake transport; agree contract; scaffold Bulbul route/service and mocks | Text-only assistant reachable, off by default, fake fixture works; joint authenticated STT/TTS smoke when dev proxy ready. |
| Sat 26 Dec | Record/stop/cancel, private clip cleanup, transcript editing, consent preview, bounded controller tool loop | Real transcript editable; typed query tool result matches Analytics; fake recorder/controller tests. |
| Sun 27 Dec | Finish Bulbul route/service tests and live synthetic smoke; build draft review, confirmation lock, success receipt, deterministic cards, playback and language switch | End-to-end voice -> Saaras -> 105B -> local review/save -> Bulbul; cancel/duplicate confirm safe. |
| Mon 28 Dec | Widget/integration tests, airplane mode, denied permission, interruption, text fallback, native fonts, 320dp layout/accessibility | Bengali/Hindi/Hinglish synthetic purchase and numeric accuracy checked; no offline or Family regressions. |
| Tue 29 Dec | Build approved debug/signed demo APK; fresh install and approved update test; capture 90–120s demo and screenshots | App and evidence ready; provide UX/test results and demo script to Ankan. |
| Wed 30 Dec (buffer) | Rehearse and check video/app link, support final submission | Ensure actual live three-model evidence, both credited, no private data. |

P1: optional Quick Add/Analytics/Budget shortcuts and expanded language support only after P0; if behind, keep text mode, consent, safe confirmation, privacy and all three models.

## Tests you own

- UI: screen opens from Personal only, no route in Family, feature disabled/unconfigured states, consent accept/deny, denied mic fallback, transcript edit, playback/stop, background cancel, back from draft, validation and disabled duplicate save, long native-script text and 320dp screens, reduce motion. Test with fake transport/recorder/player rather than real plugins.

- Existing regression suite: mobile/test/backup_test.dart, recurring_test.dart, family_sync_test.dart, family_ui_test.dart, spending_test.dart, home_totals_test.dart, loan_and_entry_test.dart, app_update_test.dart, extraction_test.dart, review_test.dart, home_widgets_test.dart and remaining flutter test suite. Supabase permissions tests only if existing setup available; no changes needed.

- Controller: fake transport for null content/tool calls, paired IDs, denied scope, duplicate/malformed call, max rounds/calls, timeout and cancellation, stale response after discard, no write until confirm, clear/revoke/offline and exactly one refresh after successful commit.
- Recording: fake recorder/player, 25s cap, permission denied, background and interruption, cancel and disposal delete temporary clip; playback and recording mutually exclusive.
- Widget: consent preview exact scope, transcript editable, errors retry manually, invalid amount/date category, draft back/discard, confirm lock, actual vs projected distinction, selectable native scripts and semantics, no entry in Family.
- Coordinate with Ankan for end-to-end payload capture and privacy assertion (no Family, raw transaction or credentials); run whole existing suite, record actual outcomes.

1. Device fresh install: AI off; no auth/cloud without opt-in. Add normal bill, mark paid, record expense, budget, scan offline invoice and export/restore local backup.

3. Typed query for a known fixture -> 105B calls tool -> exact Kuber totals with evidence period. Change expense, requery sees updated data.

4. Bengali: "আজ বাজারে ৮৫০ টাকা আর পেট্রোলে ৫০০ টাকা খরচ করেছি" -> Saaras transcript -> user edits/checks numbers -> separate ₹850 groceries + ₹500 transport -> total ₹1,350 in review -> confirm once -> expected two local expenses -> Bulbul read-aloud confirmation. Hindi and mixed English commands tested similarly. Model may request clarification; don't force inaccurate success.

5. Savings example in Section 8 produces exact ₹10,000 potential / ₹0 shortfall and leaves records untouched. A larger target shows shortfall instead of invented cuts.

6. Airplane mode during STT/LLM/TTS: clearly identify network issue, retain draft/text, allow cancel/manual offline entry; other app features unaffected.

8. Existing user update: install candidate over signed previous APK using same signing key and valid greater build code only if authorized, existing personal ledger data intact. Do not publish normal update manifest for hackathon beta until approved.

## Run and build (approved separate hackathon repository)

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

```sh
# From mobile/
flutter test test/assistant/assistant_controller_test.dart test/assistant/assistant_voice_test.dart test/assistant/assistant_screen_test.dart test/assistant/assistant_review_test.dart
flutter test
```

## Definition of done (your side)

- [ ] Assistant available only in Personal mode when configured and opted in; settings revoke/disable works.
- [ ] Typed coaching displays consented, deterministic totals, local spending cuts and shortfall.
- [ ] Record and edit multilingual transcript; explicit Send; no voice auto-save.
- [ ] Draft reviewed and saved exactly once via existing ledger adapter; total and receipt correct; refresh existing dashboard.
- [ ] Bulbul playback is explicit, supported language tested, no false confirmation or autoplay.
- [ ] Text remains usable when mic denied or TTS unavailable; normal app workflows work without internet or AI.
- [ ] Android layout/accessibility, widget/controller/voice and regressions tested; report limitations.
- [ ] Synthetic demo and screenshots, approved build and handoff to Ankan.

## Demo plan

Aim for 90–120 seconds: explain problem (financial tracking friction/language barriers); show offline baseline in one shot; ask a spending question; display actuals tied to Analytics; speak Bengali/Hinglish purchase; edit parsed fields, confirm, show local total changes; tap playback; ask savings target; show deterministic potential and remaining gap; briefly show offline manual workflow and privacy controls. Synthetic fixtures only. Explicitly state Kuber was pre-existing and AI integration/new safeguards were built during sprint.

Maintain concise daily notes with real screenshots/test results, product evidence (redacted model ID, request path, synthetic response) and commit links. Post genuine progress on supported social channels, tag event accounts as requested, submit links through progress form with registered email, give meaningful feedback if discovered. Use final submission separately. No incentive gaming. Show three models actually executed through proxy, not just docs. Do not promise points or win outcome.

## Codex kickoff prompt — Ayush
```text
Read this role plan, master plan, local AGENTS.md and current git status/HEAD. Work in the agreed separate hackathon repository on Ayush's agreed feature branch. First report verified baseline, dependency compatibility and missing contract decisions. Implement only Day 1's feature gating/preferences, Personal assistant route and text-only UI/controller with an injected fake transport, plus Bulbul route/service scaffolding and mocked tests. Coordinate DTO signatures with Ankan; implement your assigned Bulbul route/service/tests using shared proxy helpers; do not duplicate or edit his shared proxy infrastructure/transport/ledger/calculator, access Family data, modify financial schema or commit credentials. Add widget/controller tests; report actual commands/results, changed files, remaining blockers and what you need from Ankan. Do not publish or alter original Kuber.
```

## Sources (accessed 23 Dec 2026)

- Kuber public repository and snapshot: [https://github.com/CodeWithAnkan/Kuber](https://github.com/CodeWithAnkan/Kuber) ; [https://api.github.com/repos/CodeWithAnkan/Kuber/git/trees/0b52ab2229bc2ddf6dbb0712a08fb7c3c7f279bb?recursive=1](https://api.github.com/repos/CodeWithAnkan/Kuber/git/trees/0b52ab2229bc2ddf6dbb0712a08fb7c3c7f279bb?recursive=1) (snapshot/commit sourced via main branch).

- Hackathon rules: [https://www.sarvam.ai/year-end-hackathon](https://www.sarvam.ai/year-end-hackathon) ; registration [https://luma.com/b6qvpfh5](https://luma.com/b6qvpfh5)

- Chat reference: [https://docs.sarvam.ai/api-reference/chat/chat-completions-v2](https://docs.sarvam.ai/api-reference/chat/chat-completions-v2) ; guide [https://docs.sarvam.ai/api/token-factory/chat-completions](https://docs.sarvam.ai/api/token-factory/chat-completions)

- Saaras: [https://docs.sarvam.ai/api/api-guides-tutorials/models/saaras](https://docs.sarvam.ai/api/api-guides-tutorials/models/saaras) ; [https://docs.sarvam.ai/api-reference/speech-to-text/transcribe](https://docs.sarvam.ai/api-reference/speech-to-text/transcribe) ; [https://docs.sarvam.ai/api/api-guides-tutorials/speech-to-text/rest-api](https://docs.sarvam.ai/api/api-guides-tutorials/speech-to-text/rest-api)

- Bulbul: [https://docs.sarvam.ai/api/api-guides-tutorials/models/bulbul](https://docs.sarvam.ai/api/api-guides-tutorials/models/bulbul) ; [https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/rest-api](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/rest-api) ; [https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/best-practices](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/best-practices)

- Support/clarification: [https://docs.sarvam.ai/api/getting-started/help](https://docs.sarvam.ai/api/getting-started/help)
