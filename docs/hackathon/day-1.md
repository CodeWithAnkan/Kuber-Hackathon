# Day 1 · Ankan

Local work began 24 December 2026 IST on `hackathon/ankan` at `0b52ab2`. An existing Android application ID edit belongs to the working tree.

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
| Completed | Numeric wording verification | The early month-summary text was unavailable. The saved live savings reply includes the ₹32,400 baseline, four cuts, projected spend and shortfall. Each matches the Dart projection. |
| Completed | Synthetic 105B history | 22 proxy tests passed. Dart probe analysis passed. Approved run saved to sarvam-test-history.json. |
| Completed | Rejected completion diagnostics | 5 recorder tests passed. The first run reached category breakdown, then provider 200 and gateway 502. The separately approved diagnostic run stopped with finish reason length, 700 completion tokens and no visible text or tool. See [synthetic history](sarvam-test-history.json). |
| Completed | Verify approved 105B setting | Sent reasoning_effort null with max_tokens 700. Build, typecheck, formatting and 24 gateway tests passed. Three approved conversations used five live 105B requests in total. Offline Dart examples verified ₹22,400 projected spending and a separate ₹7,000 shortfall. |
| Completed | Diagnose the 700-token failure | The JSON null request reached get_category_breakdown, then ended at 700 tokens without text or a tool call. The gateway rejected the truncation. |
| Completed | Verify V2 reasoning setting | 14 focused tests passed. With `"none"`, both tool calls completed. The probe rejected the second call because 105B supplied the projected spending of ₹22,400 as the requested reduction. |
| Completed | Clarify the reduction target | Defined targetPaise as the requested reduction. The live English test returned get_category_breakdown, propose_savings and a visible stop answer. All three requests returned 200. The Dart projection and reply agree on ₹10,000 in cuts, ₹22,400 projected spending and ₹0 shortfall. Five of six approved calls used. All 25 gateway tests, typecheck, build and formatting passed. |
| Pending | Unprompted tool selection and language coverage | The synthetic English question named both tools. Verify natural requests and Hindi, Hinglish and Bengali tool selection separately when approved. |
| Completed | Temporary development HTTPS endpoint | Verified 24 Dec 2026 via Cloudflare Quick Tunnel. Health 200, anonymous chat 401, session 200, revoke 204, revoked token 401. Two-hour lifetime, scheduled end 17:20 IST. |
