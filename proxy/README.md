# Kuber assistant gateway

Use Node 22.20 or newer. From this directory run `npm ci`, `npm run typecheck`, `npm test` and `npm audit`. The test script compiles the TypeScript before running Node tests. Tests inject a synthetic upstream. Run the Dart fixture tests from the adjacent mobile directory.

## Shared Render gateway

Use `https://kuber-assistant-gateway.onrender.com` as the public origin. A root `.env` is unnecessary. After opt-in the app fetches one permanent public code from `GET /api/v1/demo-code`. Anyone can use this demo and exhaust its shared limits. A session is revocable, but revoking it cannot ban a user who has the public code. Never present the code as a security boundary.

Health checks do not test provider access. A zero `DAILY_CHAT_LIMIT`, `DAILY_STT_LIMIT` or `DAILY_TTS_LIMIT` blocks that operation before a provider request. A depleted gateway quota and an upstream 402 both produce `QUOTA_EXHAUSTED`. Check the deployed limits and provider usage before retrying. A chat exchange with one tool and a final answer needs two available chat requests.

## Local operation

1. Supply server environment variables using a private process environment or secret manager. The example file lists names and illustrative request caps. The process reads its environment at startup.
2. Set `PUBLIC_DEMO_CODE` once to a dedicated public value with prefix `KUBER-` followed by 4–24 uppercase ASCII letters, digits or hyphens. Keep it constant across releases, redeployments and restarts. Never repurpose an old private code, a hash, the provider key or another secret. The gateway checks SHA-256 against the configured public value. The old `DEMO_ACCESS_CODE_HASHES` list is ignored.
3. Set each daily limit to 0 for a local run with billing disabled. A positive value authorizes that many provider attempts per UTC day on this instance. Set live limits only after budget approval. A request count cannot guarantee a credit ceiling.
4. Run `npm run build` and `npm start`. The server binds to loopback on PORT (default 8080). Check `/healthz` locally. For mobile access, terminate HTTPS at a trusted reverse proxy on the same host. Cap request bodies and disable content, header and credential logging there. Express uses the socket peer for the redemption rate limit. A local reverse proxy shares this limit across clients, so enforce client IP limits at the edge too.

## Demo constraints

Run one process. Short windows, concurrent calls and turn deadlines are in memory. Rate limits are 30 code reads per minute per peer and five session attempts per ten minutes per peer. All devices share the existing 10 chat and six requests per speech operation per minute, with two simultaneous operations. The application does not trust caller-supplied forwarding headers. A reverse proxy can cause multiple devices to share a peer limit.

### Durable daily quotas on Render

The free Render gateway automatically deploys from main. Coordinate approval before merging or changing settings. Configure these values before the new build goes live.

1. Use a dedicated free Upstash Redis database with eviction disabled. Preserve that database across releases. Keep `UPSTASH_REDIS_REST_URL` (the HTTPS origin ending in `.upstash.io`) and its write-capable `UPSTASH_REDIS_REST_TOKEN` on the server only. Keep `SARVAM_API_KEY`, the three daily caps and the stable `PUBLIC_DEMO_CODE` on Render. The app gets only the public code. Do not commit credentials.
2. Render and production require both Upstash settings. Local isolated tests can omit both to use in-memory counters. The legacy build still needs its original configuration until the rollout. Set caps conservatively during the switch because previous in-memory usage cannot be reconstructed automatically.
3. Before each provider attempt, a single [Upstash transaction](https://upstash.com/docs/redis/features/restapi#transactions) increments the operation's UTC-day counter and sets two-day cleanup. Only the day number, operation, aggregate count and expiry are stored. All gateway instances use the same keys. A count above the limit blocks the provider. A failed transaction blocks the request with 503. An interrupted attempt can consume a slot. Never retry automatically. The public endpoint, renewal and health checks do not consume provider quota.
4. Test against an isolated staging store with a one-call allowance and synthetic data after authorization. Verify the next call is blocked across restart and a new UTC day restores availability. Never reset the public counters to test. A revoked provider key returns a generic unavailable response and leaves Kuber's ledger accessible.

Restarting the gateway invalidates bearer tokens. The client silently renews on demand with the same public code. A `/healthz` ping does not verify Redis or the provider.

See [API contract](../docs/hackathon/api-contract.md) for the authenticated speech integration and the mobile handoff. The HTTPS host and live model checks require separate approval.

## Reviewing synthetic Sarvam tests

For `sarvam-105b` on V2, keep `reasoning_effort` set to the string `"none"` as listed in the [model table](https://docs.sarvam.ai/api/token-factory/models). A live test using JSON null reached the 700-token cap without returning content. Require a visible `stop` answer after the tool exchange. Check Hindi and Hinglish tool selection before relying on it, as recommended in [Sarvam’s integration guide](https://docs.sarvam.ai/api/integration/pipecat-production-guide).

The [Day 1 checklist](../docs/hackathon/day-1.md) summarizes the original results. The probe writes the latest synthetic run to the Git-ignored `proxy/build/live-test-report.json` and prints the file path. Read `question` and then `calls` in order. Each call lists the model settings and number of prior exchanges, its accepted visible reply or validated tool call, any synthetic tool result supplied for the next exchange, and diagnostics. The report excludes credentials, headers, private reasoning and rejected response bodies.

The savings probe runs only with explicit approval. From `proxy/`, build with `npm run build`, then run `node --env-file=.env dist/test/savings-smoke.js --live-synthetic` once. Use a native Dart executable on PATH or set `DART_EXE` to its absolute path. The probe needs the mobile package configuration. It starts an isolated gateway with its own quota of up to four paid chat calls, even when ordinary server quotas are zero. It stops on failure without retrying.

The synthetic prompt names both tools. An `answered` outcome indicates a visible reply after a local projection. The final call's `presentation` field identifies whether the model's recap passed validation (`model`) or the gateway supplied the deterministic recap (`corrected`). Compare the rupee amounts with the preceding tool result in integer paise.
