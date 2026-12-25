# Kuber assistant gateway

Use Node 22.20 or newer. From this directory run `npm ci`, `npm run typecheck`, `npm test` and `npm audit`. The test script compiles the TypeScript before running Node tests. Tests inject a synthetic upstream. Run the Dart fixture tests from the adjacent mobile directory.

## Shared Render gateway

Use `https://kuber-assistant-gateway.onrender.com` as the public origin. A root `.env` is unnecessary. Each developer supplies their own original code at session redemption. Use a fresh code for each session on a running instance. Keep the Sarvam key and comma-separated SHA-256 hashes in Render's server environment.

Health checks do not test provider access. A zero `DAILY_CHAT_LIMIT`, `DAILY_STT_LIMIT` or `DAILY_TTS_LIMIT` blocks that operation before a provider request. A depleted gateway quota and an upstream 402 both produce `QUOTA_EXHAUSTED`. Check the deployed limits and provider usage before retrying. A chat exchange with one tool and a final answer needs two available chat requests.

## Local operation

1. Supply server environment variables using a private process environment or secret manager. The example file lists names and illustrative request caps. The process reads its environment at startup.
2. Generate each single-use code privately with at least 128 random bits. Use the SHA-256 hex digest of its exact UTF-8 text in the comma-separated `DEMO_ACCESS_CODE_HASHES` list. Share the original code only through an approved private channel. Supply the provider key only to the gateway.
3. Set each daily limit to 0 for a local run with billing disabled. A positive value authorizes that many provider attempts per UTC day on this instance. Set live limits only after budget approval. A request count cannot guarantee a credit ceiling.
4. Run `npm run build` and `npm start`. The server binds to loopback on PORT (default 8080). Check `/healthz` locally. For mobile access, terminate HTTPS at a trusted reverse proxy on the same host. Cap request bodies and disable content, header and credential logging there. Express uses the socket peer for the redemption rate limit. A local reverse proxy shares this limit across clients, so enforce client IP limits at the edge too.

## Demo constraints

Use one process. Restarting rotates the session key and resets revocations, redemption state and counters. Before restarting, replace code hashes and reconcile remaining quotas. The server keeps rate counters and opaque turn deadlines in memory. The device owns finance calculations and persistence. Treat any provider timeout as potentially billed.

See [API contract](../docs/hackathon/api-contract.md) for the in-progress speak integration and the mobile handoff. The HTTPS host and live model checks require separate approval.

## Reviewing synthetic Sarvam tests

For `sarvam-105b` on V2, keep `reasoning_effort` set to the string `"none"` as listed in the [model table](https://docs.sarvam.ai/api/token-factory/models). A live test using JSON null reached the 700-token cap without returning content. Require a visible `stop` answer after the tool exchange. Check Hindi and Hinglish tool selection before relying on it, as recommended in [Sarvam’s integration guide](https://docs.sarvam.ai/api/integration/pipecat-production-guide).

The [Day 1 checklist](../docs/hackathon/day-1.md) summarizes the original results. The probe writes the latest synthetic run to the Git-ignored `proxy/build/live-test-report.json` and prints the file path. Read `question` and then `calls` in order. Each call lists the model settings and number of prior exchanges, its accepted visible reply or validated tool call, any synthetic tool result supplied for the next exchange, and diagnostics. The report excludes credentials, headers, private reasoning and rejected response bodies.

The savings probe runs only with explicit approval. From `proxy/`, build with `npm run build`, then run `node --env-file=.env dist/test/savings-smoke.js --live-synthetic` once. Use a native Dart executable on PATH or set `DART_EXE` to its absolute path. The probe needs the mobile package configuration. It starts an isolated gateway with its own quota of up to four paid chat calls, even when ordinary server quotas are zero. It stops on failure without retrying.

The synthetic prompt names both tools. An `answered` outcome indicates a visible reply after a local projection. The final call's `presentation` field identifies whether the model's recap passed validation (`model`) or the gateway supplied the deterministic recap (`corrected`). Compare the rupee amounts with the preceding tool result in integer paise.
