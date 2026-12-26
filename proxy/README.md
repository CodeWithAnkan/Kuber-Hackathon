# Kuber assistant gateway

Use Node 22.20 or newer. From this directory run `npm ci`, `npm run typecheck`, `npm test` and `npm audit`. The test script compiles the TypeScript before running Node tests. Tests inject a synthetic upstream. Run the Dart fixture tests from the adjacent mobile directory.

## Translation and languages

The authenticated `POST /api/v1/translate` route pins [Mayura v1](https://docs.sarvam.ai/api-reference/text/translate-text) and uses an eight-second timeout. Send `{"text":"How do I budget?","source":"en-IN","target":"ta-IN"}`. The reply includes `text`, `target` and `requestId`. Never send financial JSON, IDs or numeric values. Explicit language pairs use English on one side. Automatic source detection uses `auto`. The [language schema](src/schemas.ts) lists the eleven supported target codes. Translation shares device and global quotas and defaults to 100 daily attempts across the gateway. The [Bulbul catalog](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/voices) distinguishes Odia speaker IDs from the language code.

Budget routing narrows the tool set for straightforward current-budget questions. Recognized compound and historical requests retain the full tool set. A narrow completed purchase can offer the expense tool with automatic selection. Forcing that nested schema failed in an earlier live probe. The gateway checks recap labels and values in all eleven locales. The phone independently renders verified amounts and local details.

## Shared Render gateway

Use `https://kuber-assistant-gateway.onrender.com` as the public origin. A root `.env` is unnecessary. After explicit opt-in the app creates a secure installation identity. POST only `deviceSecret` to `/api/v1/session` over HTTPS. The gateway hashes the random secret for quota attribution and issues a revocable 900-second bearer. A reinstall can create a new identity, so keep a global cap.

Health checks do not test provider access. A zero `DAILY_CHAT_LIMIT`, `DAILY_STT_LIMIT`, `DAILY_TRANSLATE_LIMIT` or `DAILY_TTS_LIMIT` blocks that operation before a provider request. A depleted gateway quota and an upstream 402 both produce `QUOTA_EXHAUSTED`. Check the deployed limits and provider usage before retrying. A chat exchange with one tool and a final answer needs two available chat requests.

## Local operation

1. Supply server environment variables using a private process environment or secret manager. The example file lists names and illustrative request caps. The process reads its environment at startup.
2. Use separate installation credentials generated on device. Remove obsolete code settings only after retiring the old gateway. Never copy Render secrets into the app.
3. Set each daily limit to 0 for a local run with billing disabled. A positive value authorizes that many provider attempts per UTC day across instances. Set live limits only after budget approval. A request count cannot guarantee a credit ceiling.
4. Run `npm run build` and `npm start`. The server binds to loopback on PORT (default 8080). Check `/healthz` locally. For mobile access, terminate HTTPS at a trusted reverse proxy on the same host. Cap request bodies and disable content, header and credential logging there. Express uses the socket peer for the redemption rate limit. A local reverse proxy shares this limit across clients, so enforce client IP limits at the edge too.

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
