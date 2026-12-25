# Day 1 handoff for Ayush

Review `feature/sarvam-ai-integration-ankan` in [Kuber-Hackathon](https://github.com/CodeWithAnkan/Kuber-Hackathon) for the gateway, shared Flutter interfaces and all eight tool definitions. The [Day 1 checklist](day-1.md) records completed checks and pending integrations.

Both developers use `https://kuber-assistant-gateway.onrender.com`. After consent the controller fetches a single public code from the gateway. Retain `PUBLIC_DEMO_CODE` unchanged. The permanent value is not a security boundary. The gateway compares SHA-256, issues a separate revocable 900-second token for each login and shares usage limits across all devices. Keep the Sarvam key and Upstash credentials server-side. Deployment and live restart verification are pending approval.

The Flutter controller owns consent, orchestration, cancellation, credential storage and playback. When the configuration is enabled, use `HttpAssistantTransport(config, session: () => activeSession)` from `mobile/lib/assistant/`. Use the controller’s `RenewingTransport` wrapper for chat, transcription and speech. It shares pending renewals and retries once only on a locally expired session or a gateway 401 with matching request ID and AUTH_REQUIRED before any provider call. Never automatically retry timeouts or other failures. The fake in `mobile/test/assistant/assistant_transport_test.dart` uses synthetic values. The text controller handles runtime opt-in, authentication and reviewed messages. Tool execution requires the Day 2 dispatcher and approval flow.

## Mobile sequence

- The public build settings are `KUBER_AI_ENABLED` (off by default) and `AI_PROXY_URL` (defaults to Render). Gate assistant use on both feature availability and runtime consent. An unavailable config disables all AI requests. Never supply secrets through build defines.
- Use `demoCode()` for anonymous HTTPS retrieval after opt-in. Call `redeemSession(accessCode)` and save the code and session together in origin-bound secure storage. On disable, cancel active work, revoke and clear local credentials even if the network fails.
- Use `AssistantLanguage.values` for the picker. Show each `label` (English, हिन्दी, বাংলা) and pass its `code` to chat. For speech input use the selected code or `AssistantLanguage.detectSpeech`. Automatic detection is only for transcription. Use `AssistantLanguage.fromCode(transcript.languageCode)` for an optional suggestion. Keep the selected reply language when detection is missing or unsupported.
- Obtain audio consent and call `transcribe(VoiceClip(bytes), language)`. Display the editable transcript. Language probability describes detection only. Send reviewed text after explicit Send. Warn about identifiers before capture and redact sensitive text before submission.
- Give each turn a fresh opaque ID and reuse it for each continuation. Start a 75-second timer on submission. Abort via `cancel()` and discard stale results. Allow at most three tool rounds and five calls. Stop on malformed, duplicate or over-budget requests. Keep paired history within 16 messages and the 16 KiB JSON request limit.
- Validate each call with `validateTool(call, localToday)`, then call `AssistantTools.prepare(turnId, call.id, arguments)`. Use the returned local card and show the exact snapshot preview for approval. Call `decide(activeTurnId: ..., approved: ...)` once, append the original assistant call and matching tool result, then request the explanation. Discard previews on scope change, write, restore, cancellation or disposal. Keep prior financial results out of subsequent turns.
- For a draft, share only `draft_ready`. Review the editable items and Personal-only total. Lock confirmation, freeze the batch and call `saveConfirmed(batch)` only after explicit consent. Preserve operation IDs on uncertain outcomes. A successful receipt drives the refresh after the route settles.
- For explicit playback, send only selected text. The controller owns temporary audio cleanup. Bengali playback depends on an approved, verified persona.

## Gateway v1

All content routes use a proxy Bearer session. Responses include `X-Request-ID` and `Cache-Control: no-store`. Languages are en-IN, hi-IN and bn-IN. Transcription also accepts unknown. The gateway uses the India calendar for relative dates and outer validation. Device-local dates remain authoritative for tools.

| Route | Request | Successful response |
|---|---|---|
| GET /healthz | Empty | {"status":"ok"} |
| GET /api/v1/demo-code | No bearer or body | accessCode only, 30 requests per minute per peer |
| POST /api/v1/session | JSON accessCode | accessToken, expiresIn (900 seconds) |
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

The approved month example is in `proxy/test/chat.test.ts`. All eight example argument objects and rejection cases live in `proxy/test/tool-cases.json`. The shared result shapes are in `proxy/src/schemas.ts`. Keep local descriptions, notes, vendors, custom tags and record IDs off the result wire.

### Errors

```json
{"error":{"code":"RATE_LIMITED","message":"Try again in a moment.","requestId":"r2","retryable":true}}
```

Map 400 VALIDATION, 401 AUTH_REQUIRED, 402 QUOTA_EXHAUSTED, 403 FORBIDDEN, 413 TOO_LARGE, 429 RATE_LIMITED, 502 UPSTREAM_BAD_RESPONSE, 503 UNAVAILABLE and 504 TIMEOUT. Honor Retry-After in seconds. Treat offline and cancellation as local errors.

## Speak route integration

The gateway registers the protected `speak` route by default. Session verification and rate limits run before the strict JSON schema. The server chooses one persona per language. The shared upstream helper pins the model, host, daily allowance and 20-second deadline. Invalid audio returns a sanitized 502. Valid responses carry audio/wav, a request ID and no-store.

The adapter expects one bounded base64 WAV with mono 16-bit PCM at 16 kHz. Day 1 route tests inject synthetic upstream responses. The approved live synthetic probe passed through this local gateway for all three speakers. Verify Render and device playback separately. Preserve explicit text selection and manual playback.

## Runtime access in the Android demo

The app starts with consent off. Use the Personal app bar or Personal Settings to opt in. Choose Use demo code or Autofill and Connect. The Copy control shares only the public code. Settings → Kuber AI → Demo Access Code shows the saved value. Old private records are discarded on migration. After activation the controller keeps the code, short-lived session and consent record in secure storage, bound to the HTTPS origin. Reply language and detection preferences are ordinary local preferences. The app retains one exchange in memory and sends only the reviewed text for each new turn. Tool requests stop locally in this milestone.

Revocation clears local access even when the gateway is offline. Check the displayed warning if remote revocation fails. Each redeployment invalidates existing tokens. Renew on demand. The public code and Upstash daily counters survive restarts with the same configuration. Disabling AI revokes the current token only. Keep short windows and concurrency limits in memory. Quota-store failure or provider authorization failure returns a sanitized 503 and leaves the local ledger available.
