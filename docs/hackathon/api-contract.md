# Day 2 handoff for Ayush

## Current contract after integration

Ankan now covers both roles. This section supersedes the historical handoff below.

- English, Hindi, Bengali, Tamil, Telugu, Marathi, Gujarati, Kannada, Malayalam, Punjabi and Odia use `en-IN`, `hi-IN`, `bn-IN`, `ta-IN`, `te-IN`, `mr-IN`, `gu-IN`, `kn-IN`, `ml-IN`, `pa-IN` and `od-IN`. Automatic speech detection uses `unknown`. Bulbul uses dedicated v4 Flash personas, including the `or` voice tag for Odia.
- Authenticated `POST /api/v1/translate` accepts exactly `{"text":"How can I budget?","source":"en-IN","target":"ta-IN"}`. The response carries `requestId`, `text` and `target`. Source may be `auto`. Use English as one side for explicit pairs. The proxy sets `mayura:v1`, modern colloquial mode, international numerals and an eight-second upstream limit. Reject empty input, more than 1,000 characters, numeric facts, credentials and structured payloads. The per-operation cap is `DAILY_TRANSLATE_LIMIT` (default 100), subject to existing combined device and global caps. Same bearer, no-store, quota and error envelope as chat.
- The client can attach one translation hint to a masked mixed-language question. It retains the original. The client rejects expense and savings proposals on turns augmented with a hint. An English explanation without figures may be localized once before display and playback. Translation failure preserves the original. Static interface text and verified facts use local resources.
- All eight tool schemas remain available. Disclosing a financial summary requires a current, approved snapshot. Denial sends only status. Private category labels, individual bills, saved chat and draft identifiers never enter tool results. The phone adds full local details to the display card separately.
- A local savings estimate prefers observed spending through today when it supports a cut. Otherwise search the previous 12 months newest first for eligible spending. If only protected spending exists, show the latest observed period and the full shortfall. An explicit month fixes the baseline, including when it has no records. Missing activity prompts clarification. Never extrapolate a partial month.
- Local cuts use integer paise and at most one fifth of each eligible category, excluding loan and bill payments and user exclusions. Compare with the next older active month when possible. A comparison scenario applies only the supported part of each cut in that month. These are display-only fields (`comparisonStart`, `comparisonPaise`, `monthlyScenarioPaise`). No projected result changes the ledger.
- A short month-only follow-up can reuse the immediately preceding single savings report’s target on the device. The same language rules govern month selection and follow-up recognition. Other messages start a fresh turn. A historical budget question must not use the present-month local fallback.
- Consent version 4 requires one new opt-in after Alpha 1. The installation identity, preferences and v1 history key are retained. The controller stores display-only `ReplyContent` in bounded secure history. The 20-entry, 64 KiB history evicts completed exchanges before pending drafts. A full set of pending drafts can prevent saving another exchange. The local draft enters editing, then confirming, then committed or discarded. Only an explicit save writes `Ledger.spendItems`. Stable item IDs and transactional reconciliation prevent duplicate retries. A restart checks for the confirmed IDs rather than inserting again. Clearing chat removes local drafts and receipts while preserving saved transactions.

## Historical Day 2 contract

Review `feature/sarvam-ai-integration-ankan` in [Kuber-Hackathon](https://github.com/CodeWithAnkan/Kuber-Hackathon) for the gateway, shared Flutter interfaces and all eight tool definitions. The [Day 1 checklist](day-1.md) records completed checks and pending integrations.

Use `https://kuber-assistant-gateway.onrender.com` after rollout. The [Day 2 checklist](day-2.md) tracks deployment separately. Ankan completed the Home entry, activation screen, anonymous sessions and local saving of completed chat turns.

## Mobile sequence

- The public build settings are `KUBER_AI_ENABLED` (off by default) and `AI_PROXY_URL` (defaults to Render). Gate assistant use on both feature availability and runtime consent. An unavailable config disables all AI requests. Never supply secrets through build defines.
- `AssistantController` already owns `AssistantDevice(config)`. It calls `await device.restore()` without a network request. The Personal Home button opens onboarding if needed. Get Started calls `await device.activate(consentGranted: true)` after explicit opt-in. Reuse `device.transport` for all three operations. Renewal is single-flight. Only a verified gateway AUTH_REQUIRED rejection allows one replay.
- Call `device.history.load()` for display and `device.history.clear()` on request. The current text path already calls `append` on a successful final answer. Preserve it for completed tool turns. Invalidate pending callbacks before clearing. Store no partial replies, tool messages or audio. Never add display history to a request. Disable via `await device.disable()`, handle false as unconfirmed remote revocation and dispose the instance on shutdown.
- Use `AssistantLanguage.values` for the picker. Show each `label` (English, हिन्दी, বাংলা) and pass its `code` to chat. For speech input use the selected code or `AssistantLanguage.detectSpeech`. Automatic detection is only for transcription. Use `AssistantLanguage.fromCode(transcript.languageCode)` for an optional suggestion. Keep the selected reply language when detection is missing or unsupported.
- Obtain audio consent and call `transcribe(VoiceClip(bytes), language)`. Display the editable transcript. Language probability describes detection only. Send reviewed text after explicit Send. Warn about identifiers before capture and redact sensitive text before submission.
- Give each turn a fresh opaque ID and reuse it for each continuation. Start a 75-second timer on submission. Abort via `cancel()` and discard stale results. Allow at most three tool rounds and five calls. Stop on malformed, duplicate or over-budget requests. Keep paired history within 16 messages and the 16 KiB JSON request limit.
- Construct `PersonalAssistantTools(personalLedger)` at submission. Await `tools.prepareCall(turnId, call)` for each original typed call. Display `prepared.snapshot!.preview` locally and ask separately for each scope. Append the original assistant message and `snapshot.decide(activeTurnId: id, approved: choice)` exactly once. A denial returns only a status. Use `tools.discard()` on ledger change, restore, cancellation, new turn or disposal. Cancel the transport and discard stale callbacks before leaving Personal.
- A savings proposal needs approval of the last completed month's category breakdown in that turn. Display `prepared.plan` separately from actual spending. A pending `prepared.draft` stays on device. Send only `AssistantToolResult.draftReady(call.id)`. Do not expose a save action or success receipt until the Day 3 writer is approved and tested.
- For explicit playback, send only selected text. The controller owns temporary audio cleanup. Bengali playback depends on an approved, verified persona.

## Gateway v1

All content routes use a proxy Bearer session. Responses include `X-Request-ID` and `Cache-Control: no-store`. Languages are en-IN, hi-IN and bn-IN. Transcription also accepts unknown. The gateway uses the India calendar for relative dates and outer validation. Device-local dates remain authoritative for tools.

| Route | Request | Successful response |
|---|---|---|
| GET /healthz | Empty | {"status":"ok"} |
| POST /api/v1/session | JSON with only deviceSecret (32 random bytes encoded as unpadded base64url) | accessToken, expiresIn (900 seconds) |
| POST /api/v1/revoke | Authenticated, empty | 204 |
| POST /api/v1/chat | JSON turnId, language, messages | requestId, assistantMessage, finishReason, optional usage |
| POST /api/v1/transcribe | Multipart file and language, 2 MiB total, mono PCM16 WAV at 16 kHz, up to 25 seconds | requestId, transcript, nullable languageCode, optional languageProbability |
| POST /api/v1/speak | JSON text (1–1000 characters), language | Binary audio/wav, 16 kHz mono PCM16 |

The gateway supplies the prompt, eight tools and model settings. Send only user, assistant and paired tool messages. Chat has a 30-second provider timeout, speech requests have 20 seconds. A new turn ID starts a new timer. Never retry a chargeable request automatically.

### Synthetic chat exchange

```json
{"turnId":"t1","language":"en-IN","messages":[{"role":"user","content":"What did I spend in December 2026?"}]}
```

```json
{"requestId":"r1","assistantMessage":{"role":"assistant","content":null,"tool_calls":[{"id":"c1","type":"function","function":{"name":"get_month_summary","arguments":"{\"month\":\"2026-12\"}"}}]},"finishReason":"tool_calls"}
```

Append the returned assistantMessage and one matching result. A denial is always generic.

```json
{"role":"tool","tool_call_id":"c1","content":"{\"status\":\"denied\"}"}
```

An approved preview for the example call would contain the following synthetic values.

```json
{"ok":true,"scope":"personal","currency":"INR","period":{"start":"2026-12-01","endExclusive":"2027-01-01","asOf":"2026-12-26"},"spentPaise":12345,"budgetPaise":null,"remainingPaise":null,"outstandingPaise":0}
```

Use the exact preview string as tool content via `decide`. All eight example argument objects and rejection cases live in `proxy/test/tool-cases.json`. The shared result shapes are in `proxy/src/schemas.ts`. Keep local descriptions, notes, vendors, custom tags and record IDs off the result wire.

### Errors

```json
{"error":{"code":"RATE_LIMITED","message":"Try again in a moment.","requestId":"r2","retryable":true}}
```

Map 400 VALIDATION, 401 AUTH_REQUIRED, 402 QUOTA_EXHAUSTED, 403 FORBIDDEN, 413 TOO_LARGE, 429 RATE_LIMITED, 502 UPSTREAM_BAD_RESPONSE, 503 UNAVAILABLE and 504 TIMEOUT. Honor Retry-After in seconds. Treat offline and cancellation as local errors.

## Speak route integration

The gateway registers the protected `speak` route by default. Session verification and rate limits run before the strict JSON schema. The server chooses one persona per language. The shared upstream helper pins the model, host, daily allowance and 20-second deadline. Invalid audio returns a sanitized 502. Valid responses carry audio/wav, a request ID and no-store.

The adapter expects one bounded base64 WAV with mono 16-bit PCM at 16 kHz. Day 1 route tests inject synthetic upstream responses. The approved live synthetic probe passed through this local gateway for all three speakers. Verify Render and device playback separately. Preserve explicit text selection and manual playback.

## Runtime access in the Android demo

The device stores up to 20 completed exchanges within 64 KiB of origin-bound secure storage. Disable clears consent, session and history, retaining the random installation identity for quota continuity. A restart invalidates gateway tokens. Renewal uses the same local identity. Daily limits count provider attempts across all devices and installations separately. A quota-store failure or revoked provider key produces a sanitized 503. Keep Personal finances accessible offline.

See `mobile/test/assistant/assistant_device_test.dart` for the two-client HTTP fixture and `assistant_dispatch_test.dart` for ledger data, consent and proposal examples.
