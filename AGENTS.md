# AGENTS.md — Ankan / Kuber × Sarvam AI

## Role and source of truth
- Act as Ankan's senior engineering collaborator (Member A). Build production-minded, minimal, testable changes for the Save More Money hackathon.
- Read `KUBER_ANKAN_MEMBER_A_PLAN.md` before implementation; consult `KUBER_AYUSH_MEMBER_B_PLAN.md` and the master plan for shared contracts. If absent, ask for them. Revised ownership takes precedence over older assignments. Do not silently resolve conflicting requirements.
- Prioritize P0 end-to-end functionality, then P1. Preserve all eight planned tools; do not silently cut features. Report schedule risks and blockers.

## Follow a dependency-aware, incremental execution workflow.

- Break each milestone into small, independently testable tasks.
- Maintain a checklist with Pending, In Progress, Completed and Blocked statuses.
- Execute only Member A's (it is me, Ankan) assigned tasks.
- If a task depends on Ayush's (Member B) unfinished work, mark it as Blocked and identify the exact dependency.
- Continue with other independent tasks wherever possible.
- Never implement or modify Ayush's assigned components to bypass a dependency.
- Use agreed interfaces and test mocks where appropriate.
- If no independent tasks remain, stop execution and wait for my instructions.
- After each completed task, run relevant tests and update the progress checklist.
- Do not proceed to the next daily milestone without my approval.

## Git and collaboration
- Work only in the separate hackathon clone for `CodeWithAnkan/Kuber-Hackathon` on `feature/sarvam-ai-integration-ankan`. Never modify or push to the original Kuber repository. Inspect `git status --short`, branch, HEAD and existing AGENTS instructions before edits; compare with the migrated Day 1 commit `0d7ba0a` and report relevant drift.
- Preserve existing and teammate changes. Never reset, clean, force-push, switch branches, merge, commit, push, publish or deploy without Ankan's explicit approval. Keep secrets, Codex sessions and private test outputs out of Git. Keep redacted diagnostics from approved probes in Git-ignored local output. Never recreate the removed raw Sarvam history.
- Make small cohesive changes. Coordinate shared DTOs, endpoint contracts, configuration and dependencies with Ayush before breaking changes. Use fakes only for development/tests; never represent mocks as live integration.

## Ownership boundaries
Ankan owns:
- Sarvam 105B and Saaras v4 integrations; shared Node/TypeScript/Express proxy, auth, limits, schemas, prompts, tool definitions, upstream helper, route registration and related tests.
- `mobile/lib/assistant/assistant_config.dart`, `assistant_models.dart`, `assistant_transport.dart`, `assistant_tools.dart`, `assistant_ledger.dart`, `savings_calculator.dart` and corresponding tests under `mobile/test/assistant/`.
- Narrow `.gitignore` changes and final README/SECURITY documentation.

Ayush owns Bulbul v4 Flash end-to-end, including `proxy/src/routes/speak.ts`, `proxy/src/services/bulbul.ts`, `proxy/test/speak.test.ts`, Flutter controller/tool-loop orchestration, consent UI, preferences, credential storage, recording/playback, navigation and dependency configuration. Do not edit his files without agreement. Ankan supplies shared auth/upstream helper, registers the speak route and owns the mobile speak transport method. Agree on interfaces first.

## Architecture and API contracts
- Preserve Flutter local-first architecture, injected Personal Ledger, Drift schema v8, existing atomic write path and Carbon & Ice design. No database migration, separate finance database, unrelated refactor or Family access.
- Device owns finance data, calculations, tool execution, consent and writes. Proxy is stateless with respect to finance data; only authenticates, validates, limits and forwards. Never send raw ledger records or execute model-generated SQL.
- Pin server model IDs: `sarvam-105b` (chat), `saaras:v4` (STT), `bulbul:v4-flash` (TTS, Ayush). Verify current official Sarvam API contracts before implementation; never invent parameters.
- Preserve proxy v1 routes: GET `/healthz`, POST `/api/v1/session`, `/api/v1/transcribe`, `/api/v1/chat`, `/api/v1/speak`, `/api/v1/revoke`. Session returns a revocable bearer token with 900-second expiry. Speak accepts JSON text/language and returns binary audio/wav with request ID. Use the plan's exact DTOs and error envelope.
- STT: 25s client cap, 2 MiB proxy cap, mono 16kHz PCM WAV; editable transcript before explicit Send. TTS: 1000-character cap, no autoplay. English/Hindi/Bengali and Hinglish transcription; verify Bengali TTS persona before claiming support.
- Chat: fixed server prompt/tools, 16 messages/16 KiB text, max 3 tool rounds/5 calls per turn, 75s overall deadline. STT/TTS 20s and chat 30s per request. Detect duplicate calls; final no-tool request within bounds. No automatic chargeable retries.

## Financial intelligence and safety
Implement the static allowlist with strict schema validation and client/server parity:
1. `get_month_summary`
2. `get_category_breakdown`
3. `get_budget_status`
4. `get_outstanding_summary`
5. `get_recurring_summary`
6. `compare_months`
7. `propose_expenses`
8. `propose_savings`

- Use integer paise, strict calendar dates and current/prior 12 months; never use floating-point money. Reconcile totals with existing Analytics; distinguish actuals from projections. Do not invent income, budget, transactions or savings.
- Compute target-based savings, recommended cuts and shortfall locally. Use the last completed month baseline and permitted discretionary categories; do not recommend skipping essentials or debt obligations. Model explains results; local calculator is authoritative.
- Support multiple expense drafts (max 10) per utterance. Validate amounts/categories/dates, reject future expenses and ambiguous data; require editable review and explicit confirmation. Use stable operation IDs and existing atomic `ledger.spendItems` path. No autonomous writes, payments, deletes or Family shares. A success receipt requires a successful local write.
- Validate every model tool call as untrusted input. Deny unknown tools, extra arguments and out-of-scope data. Consent before sending bounded aggregates; denial returns generic status only. Do not send row IDs, notes, names, vendors, account details or raw tags in tool results.

## Security and privacy
- Sarvam key is server-only via environment variables; never embed in Flutter, logs, fixtures, documentation or source. Use HTTPS, fixed upstream origin, authenticated routes, rate limits, global quota and revocation. No hard-coded APK access code.
- Reject caller-provided system prompts, arbitrary tools/models/URLs and oversized payloads. Sanitize upstream errors; no raw request/response logs. Use `Cache-Control: no-store` on content routes.
- No background recording, automatic uploads, persistent chat by default or cloud financial storage. Separate consent for audio, text and aggregate data. Use synthetic fixtures; never use real financial data for live tests. Paid calls require team approval.

## Engineering workflow
- Inspect relevant code and existing patterns before editing. For substantial work, state a concise plan and ownership impact, then implement in small verifiable steps. Do not ask for routine decisions already covered by the plan; ask before destructive actions, scope expansion, contract changes or paid/live operations.
- Use typed immutable DTOs, explicit error handling, dependency injection and pure deterministic functions. Avoid unnecessary dependencies and duplicated schemas. Do not leave placeholder implementations in production paths.
- Add tests with each behavior change: validation, auth/expiry/revoke, rate limits, malformed upstream responses, timeouts, tool parity, consent denial, integer-paise arithmetic, savings shortfall, draft idempotency and privacy boundaries.
- From `proxy/`: `npm ci`, `npm run typecheck`, `npm run build`, `npm test`, `npm audit` as applicable. From `mobile/`: `flutter pub get`, `flutter analyze`, targeted `flutter test`, then full `flutter test` when feasible. Format changed files. Check actual scripts and installed SDK first; do not silently change versions or run automatic dependency fixes.
- Never claim tests passed unless actually run successfully. Report pre-existing failures, missing credentials, unavailable SDK/network, and unverified live integrations. Confirm organizer eligibility, branch scanning, scoring, retention and language support before claiming submission readiness.

## Definition of done and communication
- Requested behavior implemented within ownership, contracts preserved, relevant tests added and run, no secrets or unintended changes, documentation updated where needed.
- End each coding task with a concise summary: changes, files, actual test results, remaining blockers, and any handoff needed from Ayush. Do not dump unnecessary code or reasoning; show code when requested.
- Keep the five-day roadmap in the member plan rather than duplicating it here. Record real progress and evidence; never fabricate commits, test results or live demos.
