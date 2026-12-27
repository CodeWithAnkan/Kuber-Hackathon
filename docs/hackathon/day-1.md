# Day 1 · Ankan

## Closeout and 26 December restart

Work stopped after the 25 December 2026 IST implementation on `feature/sarvam-ai-integration-ankan`. Ankan completed both members’ local Day 1 work. Read this section before the older evidence below. No Day 2 implementation has started.

| State | Scope | Evidence or next action |
| --- | --- | --- |
| Completed | Ankan | Eight validated tool contracts, deterministic integer-paise savings and shortfall logic, multilingual 105B and Saaras, gateway authentication, limits and mobile HTTP transport. Real Personal ledger dispatch is still pending. |
| Completed | Member B tasks covered by Ankan | Personal-only entry, opt-in, reviewed text, secure activation, shared-code copy and autofill, silent session renewal, settings and authenticated Bulbul adapter. Device voice capture and playback remain pending. |
| Completed | Validation | 67 gateway tests, 269 Flutter tests with both public endpoints, clean Flutter analysis, ARM64 release compilation and 23 offline PowerShell checks. Four live speech requests passed before the shared-code amendment. The quota-store tests used a simulated Upstash service. |
| Completed | Update tooling | Startup and Settings checks, safe handling of missing manifests, validation and streaming checksum checks, signing initializer and PowerShell preparation, verification and publishing scripts. See [publishing instructions](../../UPDATE_PUBLISHING.md). |
| In progress | None | Leave the application at `0.4.2+12` and preserve all planning documents on the feature branch. |
| Blocked | Hosted demo | Requires authorization for Upstash setup, Render settings, integration and deployment. Render currently deploys commits to `main` automatically. Feature previews were disabled at closeout. |
| Blocked | First APK release | No dedicated keystore, signing properties, signed artifact, tag, release or hosted manifest. The public manifest returned 404. Signing, version change and publication require separate approvals. |
| Pending | Device acceptance and Day 2 | Verify real-device AI access and a two-version signed upgrade with synthetic data. Obtain milestone approval before starting either member’s Day 2 implementation. |

### First task tomorrow

1. Confirm the feature branch, clean index and remote tip. Recheck Render’s deployment branch before any integration. Never push to main as part of setup.
2. With approval, prepare a dedicated free Upstash Redis database for daily counters only. Follow [gateway setup](../../proxy/README.md#durable-daily-quotas-on-render) for the current settings. Use the same database across restarts. The earlier environment template on GitHub predates the shared-code rollout.
3. With separate Render approval, set a single permanent `PUBLIC_DEMO_CODE` and the server-only `UPSTASH_REDIS_REST_URL` and `UPSTASH_REDIS_REST_TOKEN`. Keep the Sarvam key and daily caps server-side. Retain the old configuration while the old gateway still needs it. Account for earlier in-memory usage when switching over.
4. Before any approved integration, verify the precise source diff and exclude internal planning documents and their history from main. After approved deployment, check health, public code retrieval, two independent sessions, revocation and silent renewal. Test quota continuity across a restart using isolated counters. Obtain approval before any further provider calls.
5. Resume signing only with separate permission. Back up the first signing identity, approve a higher version, verify the signed APK, then prepare the manifest. Publish only with explicit approval. Verify both public assets and an in-place upgrade before claiming the channel works.

### Historical evidence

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
| Completed locally | Register production speak handler | See the Member B handoff below for live verification. |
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
| Partial | In-app language selection and voice playback | The picker is available. Playback follows in the voice milestone. |

## Member B handoff

Ankan implemented Ayush’s 25 December scope locally on `feature/sarvam-ai-integration-ankan` starting at `233bebf`. The newer baseline already included Render configuration, authenticated Flutter HTTP, language definitions and multilingual financial recap safeguards. Keep the existing Flutter DTOs and gateway contracts.

| State | Work | Verification or dependency |
|---|---|---|
| Completed | Android setup, default-off consent, secure credentials and language preferences | Plugin resolution succeeded. Microphone hardware is optional. Permission requests start with recording in the next milestone. Consent and temporary session are bound to the gateway origin. |
| Completed | Personal Home and Settings, text-only controller | The real HTTP adapter is injected by default. UI tests use fake transports. Each turn sends one reviewed message. Cancel, clear, revoke, denial, storage failure, expiry and stale requests have test coverage. Tool calls end the turn locally. |
| Completed | Speech handler and adapter | The protected route uses the shared provider client, auth, fixed model, quotas and deadline. Tests cover validation, malformed audio, authorization, quota and timeout. Two local authenticated replays using synthetic Hindi and Bengali WAVs from earlier tests returned matching bytes. |
| Completed | Regression checks | Flutter analysis passed. 253 Flutter tests passed with default flags. 91 targeted tests passed with AI and updates enabled together, including Personal and Family navigation. Gateway typecheck, build and 61 tests passed. |
| Completed | Android compile | Release bundle, ARM64 Dart AOT, Java and Kotlin compilation passed with both public endpoints. Flutter configuration restored the local version fields after direct Gradle initially used defaults. The merged manifest confirms the pubspec version, package ID, installer permission and optional microphone. Signing and installation need separate verification. |
| Completed | Live synthetic speech through the local authenticated gateway | One Hindi Saaras transcription (93 characters) and three Bulbul responses (English 102,444 bytes, Hindi 84,524 bytes, Bengali 122,924 bytes) returned HTTP 200 from both Sarvam and the gateway. Validated mono PCM16 16 kHz WAV. No retries or 105B calls. |
| Blocked | Deployed gateway and device checks | Requires approval to configure Render and Upstash and deploy the updated gateway. Playback, listening quality and microphone capture remain unverified. |
| Blocked | Release upgrade test | Local release signing properties are missing. The signed-out latest manifest check returned HTTP 404. Create the first dedicated certificate after approval, then verify a signed higher-code upgrade on an isolated device after release approval. |
| Pending | Day 2, 26 December | Resume after Ankan authorizes the milestone. |

### Pre-Day 2 authentication and release checks

| State | Scope | Evidence |
| --- | --- | --- |
| Completed | Reusable access | Fetch the permanent public code after opt-in. Show Copy and Autofill during activation and Demo Access Code in AI settings. Renew only when needed. Discard pre-demo private records before displaying anything. |
| Completed | Verification | Gateway typecheck, build and 63 tests passed. Flutter analysis passed and all 263 tests in the first full run passed with both endpoints enabled. ARM64 release compilation, Kotlin, Java and merged manifest checks passed for the unchanged 0.4.2+12. |
| Completed | Update checks | Startup stays quiet on missing manifests. Settings explains unavailable updates. Reject malformed checksums, unexpected channels and version mismatches. Stream the signed file for integrity verification. |
| Completed | Release scripts | Run `scripts/Test-KuberRelease.ps1` for the 23 offline checks. The signing initializer passed a dry run only. Public GitHub showed no stable release and HTTP 404 for latest.json. |
| Blocked | First release | Separate approvals for signing, version, Git, deployment and publication. Verify both public assets, then test an upgrade with synthetic data on a device. The local UPDATE_PUBLISHING.md contains the full Windows procedure. |

### Public demo amendment

- Final local checks passed with the public demo flow. Flutter analysis reported no issues and 269 tests passed with AI and updates enabled. ARM64 release compilation, Kotlin, Java and manifest processing succeeded. The compiled app includes both URLs and demo-code lookup. The package and version remain unchanged. No signing or device installation was performed.
- Completed locally. One shared public code replaces individual distribution. Upstash stores UTC daily operation counters only. Short rate windows and concurrency limits are shared in memory. Only validated gateway authentication failures permit one automatic renewal. Provider rejection keeps the last exchange and shows an AI availability message.
- Gateway typecheck and 67 tests passed. Simulated Upstash transactions cover restarts, concurrent instances, HTTP failures, invalid results and midnight rollover. The four earlier synthetic live speech calls predate this amendment. No further provider calls were made.
- Blocked on rollout. Render is on the free plan without a disk and auto-deploys from main. Before merging, approve a dedicated free Upstash database, configure the environment described in `proxy/README.md`, then verify the actual deployment. No service settings were changed. A shared public code permits anyone to consume the allowance.

### Member B starting point after Day 2 approval

1. Start with `mobile/lib/assistant/assistant_voice.dart` and voice lifecycle tests. Use the existing recording and audio plugins. Request permission on tap, enforce 25 s mono 16 kHz PCM16, cancel on interruption and clean only assistant temp files.
2. Add audio disclosure and editable transcript review in `assistant_screen.dart`. Reuse the controller’s detection and reply preferences. Keep transcription separate from message review and Send.
3. Replace the safe tool stop in `AssistantController.send` with the bounded loop after Ankan supplies the Personal dispatcher. Validate calls, show the exact consent snapshot, handle denial and discard stale results. Respect the separate confirmation milestone for writes and playback.
4. Test real-device renewal, secure storage and revocation with the public demo code. Reuse the controller’s renewing transport for every voice call. Validate narrow-screen rendering and text fallback after mic denial.

### APK and update handoff

Use the public options together from `mobile/` when a release is authorized.

```powershell
flutter build apk --release --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://kuber-assistant-gateway.onrender.com --dart-define=UPDATE_CHECK_URL=https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json
```

The app ID is `com.kuberai.mobile.dev.hackathon` and the baseline is `0.4.2+12`. Keep the existing Family build settings. Retain the same application ID and signing certificate, increase the actual installed version code above 12 and all prior distributed builds, and hash the final signed file. Attach `latest.json` with the APK URL, SHA-256, release notes, version name and version code to the stable hackathon release. Startup checks show a temporary View notice. Settings also checks manually. Download and Android installation require user action. The URL above targets the separate hackathon repository. Public access to both assets is required.
