# Day 1 handoff for Ayush

Review `feature/sarvam-ai-integration-ankan` in [Kuber-Hackathon](https://github.com/CodeWithAnkan/Kuber-Hackathon) for the gateway, shared Flutter interfaces and all eight tool definitions. The [Day 1 checklist](day-1.md) records completed checks and pending integrations.

Both developers use `https://kuber-assistant-gateway.onrender.com`. Each developer redeems a different original code privately at runtime. Render receives the comma-separated SHA-256 hashes through `DEMO_ACCESS_CODE_HASHES` and holds the Sarvam key. Each code works once per running gateway instance and issues a 15-minute session. Expiration and revocation do not make that code reusable. The gateway has TTS disabled until the Bulbul route is integrated and enabled.

The Flutter controller owns consent, orchestration, cancellation, credential storage and playback. When the configuration is enabled, use `HttpAssistantTransport(config, session: () => activeSession)` from `mobile/lib/assistant/`. It reads the current session for each protected request. The fake in `mobile/test/assistant/assistant_transport_test.dart` uses synthetic values. The local dispatcher and controller integration are pending.

## Mobile sequence

- The public build settings are `KUBER_AI_ENABLED` (off by default) and `AI_PROXY_URL` (defaults to Render). Gate assistant use on both feature availability and runtime consent. An unavailable config disables all AI requests. Never supply secrets through build defines.
- Call `redeemSession(accessCode)` and keep the returned session in secure storage. On disable, cancel active work, revoke and clear local credentials even if the network fails.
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
| POST /api/v1/session | JSON accessCode | accessToken, expiresIn (900 seconds) |
| POST /api/v1/revoke | Authenticated, empty | 204 |
| POST /api/v1/chat | JSON turnId, language, messages | requestId, assistantMessage, finishReason, optional usage |
| POST /api/v1/transcribe | Multipart file and language, 2 MiB total, mono PCM16 WAV at 16 kHz, up to 25 seconds | requestId, transcript, nullable languageCode, optional languageProbability |
| POST /api/v1/speak | JSON text (1–1000 characters), language | Binary audio/wav, pending Ayush’s handler |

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

Ayush supplies an Express RequestHandler in `proxy/src/routes/speak.ts`, the Bulbul adapter in `proxy/src/services/bulbul.ts`, and `proxy/test/speak.test.ts`. Ankan wires the handler through the `speak` option of `createApp` once available. The shared middleware authenticates and rate-limits before parsing JSON. In the handler, validate using `speechRequest.parse(req.body)` and enforce the supported persona mapping. Pass only the validated provider fields to `upstreamFor(res)(payload)` from `sarvam.ts`. This function selects the fixed URL, model, key, deadline and quota, then returns bounded JSON as unknown. Validate the audio array, decoded size and WAV header before replying. Throw `GatewayError` on failure. The request ID is available in `res.locals.requestId`.

The TTS handler is absent from the running gateway until wired. Confirm the export name and the mobile credential provider interface with Ankan before integration.
