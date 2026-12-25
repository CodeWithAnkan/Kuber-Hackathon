# Day 1 · Ankan

Work began 24 December 2026 IST. The independent repository `CodeWithAnkan/Kuber-Hackathon` contains the migrated Day 1 implementation and Android application ID change at `0d7ba0a` on `feature/sarvam-ai-integration-ankan`. The checks below were recorded before migration.

| Status | Task | Evidence or dependency |
|---|---|---|
| Completed | Shared Dart interfaces and proxy scaffold | 3 Flutter tests passed. Offline lockfile check, npm ci, typecheck and audit passed. |
| Completed | Session, limits and gateway | 6 gateway tests passed including simultaneous redemption, expiry and limits. |
| Completed | Static tools and parity | 7 proxy tests and 2 targeted Dart tool tests passed using shared fixtures. |
| Completed | Upstream helper and 105B | 12 proxy tests passed. Chat uses an injected synthetic provider. |
| Completed | Saaras WAV transcription | 15 proxy tests passed including the 25 second boundary and 2 MiB rejection. |
| Completed | Finance fixtures and consent tests | 9 assistant tests passed including in-memory Ledger, savings arithmetic, stale scope and consent denial. |
| Completed | Regression and handoff | 16 proxy tests, build, typecheck, clean install, npm audit (0 findings), zero-quota loopback health check and handoff examples passed. Flutter analysis clean, 224 tests passed with existing Drift warnings. |
| Blocked | Register production speak handler | Ayush’s route, service and tests |
| Completed | Live Saaras v4 smoke | One approved request. Gateway returned 200 and matched the script for a 5.825-second licensed synthetic speech fixture. |
| Completed | Live 105B tool-call exchange | Reproduced whitespace rejection, normalized blank tool content, and passed all 18 proxy tests. A fresh live request and paired synthetic result returned 200 for both tool_calls and stop. |
| Completed | Numeric wording verification | The early month-summary text was unavailable. The live savings reply includes the ₹32,400 baseline, four cuts, projected spend and shortfall. Each matches the Dart projection. |
| Completed | Synthetic 105B probe | 22 proxy tests passed. Dart probe analysis passed. The raw test history was removed for privacy. |
| Completed | Rejected completion diagnostics | 5 recorder tests passed. The first run reached category breakdown, then provider 200 and gateway 502. The separately approved diagnostic run stopped with finish reason length, 700 completion tokens and no visible text or tool. |
| Completed | Verify approved 105B setting | Sent reasoning_effort null with max_tokens 700. Build, typecheck, formatting and 24 gateway tests passed. Three approved conversations used five live 105B requests in total. Offline Dart examples verified ₹22,400 projected spending and a separate ₹7,000 shortfall. |
| Completed | Diagnose the 700-token failure | The JSON null request reached get_category_breakdown, then ended at 700 tokens without text or a tool call. The gateway rejected the truncation. |
| Completed | Verify V2 reasoning setting | 14 focused tests passed. With `"none"`, both tool calls completed. The probe rejected the second call because 105B supplied the projected spending of ₹22,400 as the requested reduction. |
| Completed | Clarify the reduction target | Defined targetPaise as the requested reduction. The live English test returned get_category_breakdown, propose_savings and a visible stop answer. All three requests returned 200. The Dart projection and reply agree on ₹10,000 in cuts, ₹22,400 projected spending and ₹0 shortfall. Five of six approved calls used. All 25 gateway tests, typecheck, build and formatting passed. |
| Pending | Remaining language coverage | The original English savings question named both tools. Hindi and Bengali checks are recorded below. Hinglish and in-app verification remain pending. |
| Completed | Temporary development HTTPS endpoint | Verified 24 Dec 2026 via Cloudflare Quick Tunnel. Health 200, anonymous chat 401, session 200, revoke 204, revoked token 401. Two-hour lifetime, first scheduled end 17:20 IST. A fresh tunnel from the verified build passed the same checks with scheduled expiry at 18:52 IST on 24 Dec. |

## Migration cleanup, 25 December 2026

- Completed the console-only savings probe. All five mocked probe tests passed.
- Updated the workspace and branch references. Verified Git exclusions for session records and private reports.
- Node 22.20.0 offline install, typecheck, build and formatting checks passed. All 25 gateway tests passed, including the five probe tests. The cleanup used mocked providers throughout.
- Updated the synthetic probe to write the latest redacted run to the ignored `proxy/build/live-test-report.json`. All 25 offline gateway tests passed again, including the file replacement and redaction check.

## Savings retest, 25 December 2026

- Completed the authenticated HTTPS retest. Saaras matched the synthetic transcript. The 105B tool calls and Dart projection were correct, but the answer labeled eight paise amounts as rupees.
- Completed local snapshot checks. All 10 Flutter assistant tests passed and assistant analysis was clean.
- Completed the savings recap safeguards. TypeScript checks, formatting and all 32 offline gateway tests passed. The gateway checks each labeled rupee amount against the approved local result and can render the same figures deterministically.
- Completed one live English 105B conversation through the rebuilt local gateway. All three requests returned 200 with `reasoning_effort` set to `"none"`. All nine displayed amounts matched the Dart calculation, including ₹22,400.00 projected spending and ₹0.00 shortfall. The original model response passed validation. Hindi and Bengali recaps were tested offline only.

## Render verification, 25 December 2026

- Completed the public Flutter configuration and separate-code authentication checks. All 46 gateway tests and 11 assistant tests passed. The four transport tests also passed with both explicit Render and custom origins. Flutter analysis of lib and test found no issues.
- Completed live HTTPS verification after raising the zero daily caps. The gateway issued a 900-second session, returned the expected English transcript, requested `get_month_summary` and returned the correct synthetic November figures. Revocation returned 204 and the revoked token received 401. The gateway response does not identify whether a recap was corrected.
- Blocked speech synthesis. The deployed speak endpoint returned 400 with and without authorization. Ayush's Bulbul implementation is required before registration and live WAV verification.

## Hindi and Bengali verification, 25 December 2026

| Status | Task | Evidence or dependency |
|---|---|---|
| Completed | Mobile HTTP transport and language selection contract | Flutter analysis clean. 23 assistant tests passed within 238 full-suite passes. Two additional offline replays reconstructed mobile responses using synthetic live results and WAV fixtures. |
| Completed | Speech input | Generated two synthetic audio fixtures. Four live Saaras v4 requests through the local gateway returned HTTP 200. Explicit selection and automatic detection preserved both amounts and identified both languages. Hindi had a minor wording difference. |
| Completed | Financial chat | Four initial 105B requests asked for clarification. Supplied known dates and clarified optional vendor rules. The next 30 calls across 14 conversations selected all eight tools in each language. Ten final replies were unchanged. Four used checked recaps. Both ₹10,000 plans projected ₹22,400 spending and zero shortfall. |
| Completed | Gateway checks | 52 tests passed. Build, typecheck and formatting passed. The new gateway changes were tested locally with synthetic data and live Sarvam APIs. Render was unchanged. |
| Pending | Device finance integration | Ankan's local dispatcher and confirmed draft save are scheduled separately. No ledger writes were tested through the mobile assistant. |
| Blocked | In-app language selection and voice playback | Ayush owns the controller, consent, picker, recording, review and playback. Generating synthetic audio fixtures did not exercise the production speak route. |
