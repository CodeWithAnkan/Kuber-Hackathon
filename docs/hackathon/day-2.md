# 26 December · Member A

## Feature finalization · Ankan across both roles

### Localization polish

| Status | Check |
|---|---|
| Completed | Extended the static Personal copy for loans, repayment terms and consequences, update and restore dialogs, filters, spending exports, reminders and launcher widgets. Search matches localized category labels while preserving stored tags. No translation requests or gateway changes. |
| Completed | All 13 checks in `mobile/test/assistant/localization_polish_test.dart` passed. They check script coverage, placeholders, source labels, immediate preference changes and rereads, Indian number grouping, dates, percentages, and narrow layouts in all eleven languages. The 320-pixel test caught a Telugu filter action using the system's long clear-text tooltip. It now uses a dedicated reset label. |
| Completed | Full Flutter suite passed 358/358 in 2m 46s. Flutter analysis found no issues. Offline Android release compilation passed in 2m 52s without packaging or signing. Flutter uses `or-IN` for Odia and the stored Sarvam code stays `od-IN`. |
| Pending | Native review of grammar, interest and repayment wording, voice prompts and dialects. On Android verify glyph shaping, large accessibility fonts, TalkBack, reminder delivery and widget refresh. System permission screens follow the phone language. Merchant names, custom tags, imported text and release notes retain their source text. |
| Blocked | Signing, publishing, deployment and remote Git changes still need approval. |

### Final requirements audit

**Completed on 26 December.** Recovered the interrupted session’s successful 344-test Flutter log. A new regression failed for “और पिछले महीने?” because the follow-up parser only stripped English relative periods. After the fix the full Flutter run passed **345/345**, including 22 relative month follow-ups across 11 locales. Flutter analysis found no issues. Gateway typecheck, build and **81/81** tests passed. All **23/23** offline release checks passed. This gives 426 application and gateway tests plus 23 release checks. No fresh provider calls were needed.

**Android compilation passed.** Offline Gradle verified Flutter release AOT, Kotlin, Java and resources with the public AI and updater settings. The merged manifest reports `com.kuberai.mobile.dev.hackathon`, version `0.4.2`, code `12`, recording and installer permissions. No release packaging or signing ran. Follow up on Gradle deprecations and the debug warnings about multiple test Ledger instances.

The workspace includes Ayush’s Day 2 integration and the subsequent Personal-only changes. Earlier counts below describe successive revisions and overlap. The [language matrix](../../README.md#language-verification) distinguishes local tests, simulated services and prior provider evidence.

| Section | Implementation and evidence | Remaining limit |
|---|---|---|
| 1. Responses | The old recap doubled as chat and speech. `ReplyContent` and `Report` separate verified cards, explanations and speech. Tool results are checked before display. | Explanations use local templates for financial facts. Free text is filtered conservatively. |
| 2. Mayura | The authenticated translation route shares quota and timeout handling. Mixed-language hints retain the original. Numeric payloads and translated proposals are rejected. | Previous live evidence covers two translation directions. The new route awaits deployment. |
| 3. Languages | Persistent language preferences, script detection, local strings and localized Personal inputs. Tests cover all 11 choices, including date pickers and native numerals. | Romanization and shared scripts can be ambiguous. Secondary UI and native wording need review. |
| 4. Budgets | The old display reused a reduced disclosure that grouped unknown primary tags under Other. Entertainment was already allowed. Local rows now normalize the primary tag and retain custom categories and configured limits. A fixture checks ₹31,000 of ₹50,000, 62% usage and Entertainment. Recognized historical questions skip the current-month fallback. | The exact device tag remains unverified. Check primary tag order and spelling locally. The ledger has no separate refund posting type. |
| 5. Savings | The prior fixed month could be empty. Prefer eligible month-to-date activity, respect explicit periods, protect essentials and show comparison, supported cuts and shortfall. A test reproduced Hindi follow-up context loss. Shared period matching now covers current and prior month in all 11 locales without chat requests. | The comparison is a scenario based on recorded expenses. It cannot establish missing transactions or income. |
| 6. Recognition | Ordinary spending statements were sometimes answered in prose. Local recognition and validated proposals now produce reviewable drafts. Tests cover native digits, mixed language, multi-item, relative dates and negation. | Ambiguous purchases and uncommon number phrases may require rewording. |
| 7. Writes | Previously read-only drafts now support edits, removal, discard and explicit confirmation. Tests exercise second-row rollback, repeated saves, journal recovery and persisted receipts. | Stable IDs protect retries of the same draft. A new independent purchase cannot always be deduplicated by meaning. |
| 8. Scope | The general-chat path allowed unrelated replies. Local redirection, prompt restrictions and output checks cover the screenshot and translated inputs. | Domain classification is heuristic. Tool validation and consent remain independent. |
| 9. Bills | Totals alone lacked dates. Private local rows supply actual or missing dates, overdue and upcoming markers and recurring details. Only approved aggregates can leave. | Check real bill and schedule presentation on Android. |
| 10. Speech | Bulbul receives a short, reviewed takeaway with localized currency, dates and percentages. Synthetic audio and mocked cancellation tests exist. | Listen on hardware and check accent, interruptions and playback cleanup. |
| 11. Submission | Routine typed messages use one tap. Masked changes, transcript edits and financial disclosure retain separate controls. | Redaction cannot recognize every identifier. |
| 12. UI | Cards replace duplicated reports. Tests cover the keyboard composer at 320dp and localized forms, budgets, bills, projections and draft controls at 360 × 780. | Review large system fonts and OEM keyboard insets. |
| 13. Family removal | Removed navigation, cloud integration, deep links, separate assets, dependencies and tests. Drift stays v8. A file-backed fixture reopens existing Personal and inert legacy records. | No physical Alpha 1 upgrade has been performed for this revision. |
| 14. Reliability | Existing installation sessions, revocation, deadlines, bounded tool requests and Redis reservations cover the expanded gateway. Offline tests simulate Redis failure and restarts. | Verify translation quota and fail-closed behavior against the deployed revision after approval. |
| 15. Execution | Reused existing work, reproduced the period bug, applied a focused client fix and ran the integrated checks. | No redesign or infrastructure additions in the verification pass. |
| 16. Acceptance | See the verification record and language matrix. Live samples were synthetic. | Automated checks do not establish native-language accuracy or hardware acceptance. |
| 17. Boundaries | Local feature branch only. Version, identity and signing settings retained. | Approval is required for Git publication, rollout and release actions. |
| 18. Deliverables | README, this audit and the [current contract](api-contract.md) describe the implementation, evidence and handoff. | After approval, stage source and new tests together, review the public certificate pin separately and keep internal plans off main. |

### Progress history

| Status | Evidence or next check |
|---|---|
| Completed | Fetched main at `8e2335b`. Applied the change since the common runtime baseline `9c05618`, including Ayush’s `ba628ff`. All 13 initial files matched Git blobs. Ankan’s branch remains at `52df52b` with local changes. |
| Completed | Separated verified local report cards, spoken summaries and explanations. Retained aggregate consent. Local-only details include custom categories, individual bill names and due dates. |
| Completed | Added authenticated Mayura, expanded language choices, single-tap text, transcript editing, local savings projections and editable drafts. Save journals the confirmed batch in secure history before atomic ledger insertion. |
| Completed | Removed shared household screens, cloud dependencies, native sharing and deep links. Personal Drift v8 schema unchanged. Existing legacy tables remain inert. |
| Completed | Gateway typecheck, build and 76 tests. The synthetic voice loop returned an audio file and a transcript containing 15 for all eleven languages. Budget routing initially missed several prompts. With constrained selection, eleven live prompts selected December 2026 budget status. For Hindi tea, required nested selection returned HTTP 400. Auto with a single candidate yielded 1,500 paise. Mayura returned Tamil script for an English budgeting question. These used the local gateway and live providers, without production Redis. |
| Completed | Continuation on `52df52b`. Recovered earlier 310 Flutter and 76 gateway test results. Rechecked the untracked sources, provider contracts, temporary probes and release settings. No branch integration repeated. |
| Completed | TypeScript typecheck, build and 80/80 gateway tests passed. npm audit reported zero vulnerabilities. Mocked Redis tested the translation cap across restarts, revocation and no-store responses. |
| Completed | 330/330 Flutter tests passed with Flutter 3.50.3 and Dart 3.14.3. Static analysis found no issues. Draft actions were reachable at 360 × 780 in 11 locales under Carbon and a light host theme. The suite also covers the small Personal editor, masked review and a 320dp composer with keyboard insets. |
| Completed | Synthetic file-backed v8 reopening preserved spending, budget, category limit, outstanding amount, recurring schedule and legacy family_local state. The ledger source matches 9c05618 and origin/main. Tests for consent v4, old text history, repeated confirmations, journal recovery and retention passed. Multiple test ledgers still cause debug-only Drift warnings. |
| Completed | Live, synthetic and bounded to one Mayura and twelve 105B calls. The mixed Bengali prompt returned English finance text. Eleven remaining-budget questions selected the correct current month. The Hindi bus ticket returned one transport proposal for 4,700 paise dated today. [Acceptance matrix](../../README.md#language-verification). |
| Completed | Offline Android release AOT, Kotlin, Java and resource tasks passed using the public assistant and update settings. The release scripts passed 23 offline checks. Gradle reports deprecated plugin features. No APK was signed or published. |
| Completed | Local release manifests contain no Family links or cloud plugins. The public certificate fingerprint was present before this work and stays untracked. Server credentials, signing files, probes and test logs remain ignored. |
| In progress | Native language quality and physical upgrade acceptance. Check less common descriptions and dates, partial UI translations, custom tags, font fallback, speech and the private device’s Entertainment configuration. |
| Pending | Validate native wording, narrow-screen rendering, mixed speech, simultaneous calls, interruptions, restart recovery and a signed upgrade from the actual Alpha 1 on a physical device. |
| Blocked | Production rollout, main integration and signing or publishing require approval. No remote changes in this milestone. |

## Earlier Day 2 evidence

The assignments and commands below are historical. Ankan now covers both roles. Use the checklist above for current status.

| Status | Scope |
|---|---|
| Completed | Anonymous installation sessions, local history and renewal. 21 focused Flutter tests passed. |
| Completed | Gateway authentication, daily reservations and isolated startup check. Typecheck, build and 71 offline tests passed. |
| Completed | Upstash settings supplied privately by Ankan. Ankan reports 100 per installation, 1,000 globally and 100 per operation. Render exposes names only. Check the effective numeric caps in the new deployment's quota check. |
| Completed | All eight tools in the read-only dispatcher. 18 focused dispatch and language checks passed. Three device tests passed including two Personal ledgers over synthetic HTTP. |
| Completed | Flutter analysis found no issues. All 59 assistant tests and 279 total Flutter tests passed with public build settings. The complete run includes the assistant suite. Existing backup, recurring and spending tests emitted Drift warnings about multiple Ledger instances. |
| Completed | [Integration guide](api-contract.md), controller fixtures, documentation and local diff review. |
| Completed | Ankan connected the Stitch Personal Home button, opt-in, onboarding, anonymous activation, restoration, failure recovery, session renewal, disable and local saving of completed text exchanges. |
| Completed | Final Flutter analysis and unsigned Flutter asset bundle passed. All 279 tests passed after replacing width arithmetic with flexible Home button spacing. The 24 focused Home and ledger regressions also passed. |
| In progress | Selective integration, Render rollout and live verification. |
| Pending | Ayush owns remaining Stitch screens, voice flow, financial preview, tool orchestration, history display and clearing controls. |
| Blocked | Signing and release await integrated testing and separate approval. |

## Start here, Ayush

On your own feature branch, save any local changes privately and merge the runtime branch first. Review the internal API guide on Ankan's branch. Do not merge Ankan's planning commits into main.

```powershell
git status --short --branch
git fetch origin
git merge --no-edit origin/main
git show origin/feature/sarvam-ai-integration-ankan:docs/hackathon/api-contract.md
```

For a dirty tree, run `git stash push -u -m "Ayush before Day 2"` before merging. Apply that stash with `git stash apply --index 'stash@{0}'` after the merge succeeds. Retain the stash until the result is verified. If a merge conflicts, resolve it first or use `git merge --abort` before restoring the stash.

Read [the mobile sequence and wire examples](api-contract.md). Ankan owns the working Home entry and activation logic. Reuse the controller's existing `device` and `device.transport`. Do not create a second session manager. Adapt the styling to the remaining Stitch designs as needed.

1. Begin with editable voice review and financial consent. Preserve the checked opt-in, Get Started, Maybe Later, loading, retry and restored-session paths. Keep disclosure decisions for audio, text, approved financial aggregates and speech separate.
2. For each new user turn start the 75-second timer and a new `PersonalAssistantTools` with the injected Personal ledger. Use `prepareCall(turnId, call)` directly. The dispatcher validates each call. The controller owns the loop and cancellation. Keep the original messages paired. Stop after the final no-tool answer, on a duplicate, on timeout or on a typed failure. Never retry a paid attempt.
3. Show exact preview, scope and dates. Amounts are integer paise. Outstanding covers all unpaid bills. Upcoming includes today through day six. Comparisons use elapsed days with a month-end clamp. A zero prior amount has no percentage. Custom categories collapse into other. A mixed other group has no inferred limit. Savings require a separately approved last-month breakdown. Only non-bill, non-loan discretionary spending is eligible. Drafts are local and unsaved.
4. Add recording, stop, cancel, private file cleanup, Saaras review, Bulbul playback, history display and explicit clearing. Extend controller, voice and widget tests. Save a completed turn only once. Use the two-client fixture in `mobile/test/assistant/assistant_device_test.dart`, the eight read and proposal cases in `assistant_dispatch_test.dart` and `proxy/test/tool-cases.json`. These are synthetic tests. They do not verify the new screens or physical devices.

## Deployment and release gates

- Starting point 77ccefb on `feature/sarvam-ai-integration-ankan`. Ankan approved publishing the tested feature branch and a single runtime commit based on main. Keep internal documents off main. Deploy once through main.
- Render contains all required setting names. The gateway no longer reads code settings. A startup check uses its own one-slot Redis key per UTC day, outside the user quotas. The first boot should log created-and-limited and a restart that day should log retained. A reinstall may reset installation identity but cannot reset the global allowance.
- Live verification approved for one synthetic call per model, without retries. Do not reset counters or log credentials. Store test results separately from the release commit.
- Defer signing, version increment, publication and two-version testing until both members' changes are integrated and separately approved. Reuse the existing PowerShell workflow. The first manifest 404 is expected. Verify public checksums and a user-confirmed upgrade with synthetic financial data on Android.
- Day 3 persistence of confirmed drafts has not begun.

## Reproduce offline checks

From the repository root with the existing SDK and dependencies, use PowerShell.

```powershell
Push-Location proxy
npm run typecheck
npm test
Pop-Location
Push-Location mobile
flutter analyze --no-pub lib test
$flags = @('--no-pub','--reporter','expanded','--concurrency=2','--dart-define=KUBER_AI_ENABLED=true','--dart-define=AI_PROXY_URL=https://kuber-assistant-gateway.onrender.com','--dart-define=UPDATE_CHECK_URL=https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json')
flutter test @flags
Pop-Location
./scripts/Test-KuberRelease.ps1
Push-Location mobile/android
$defines = ($flags | Where-Object { $_ -like '--dart-define=*' } | ForEach-Object {
  [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($_.Substring(14)))
}) -join ','
./gradlew.bat --offline --max-workers=2 :app:compileFlutterBuildRelease :app:compileReleaseKotlin :app:compileReleaseJavaWithJavac :app:processReleaseResources "-Pdart-defines=$defines"
Pop-Location
```

Use the Android Studio JBR for Gradle. The gateway tests inject provider responses and simulate the quota store. The mobile tests simulate secure storage and HTTP and use in-memory and file-backed Personal ledgers. Earlier live provider samples are separate from the offline regression. Physical-device storage, deployment and live Redis persistence remain unverified for this revision.


## Member B · 26 December 2026

### Starting point

`bmember` starts from `main` at `9c05618`. The remote Member A branch at `52df52b` has the same mobile and gateway runtime. Its additional instructions, plans and release scripts do not need merging. The original controller accepted only final text, rejected every tool reply and never loaded completed exchanges into the screen. Both entry points lacked the injected ledger. The composer disabled suggestions and autocorrect.

### Stitch review and delivered behavior

The supplied archive had twelve HTML and PNG pairs. The Flutter implementation uses Carbon & Ice, Geist, native script fallback, Glass and existing navigation. The HTML and reference images stay outside the app.

| Reference | Starting state and result |
|---|---|
| Personal Home and 01 onboarding | Existing glow, opt-in and anonymous activation retained. Home and Personal Settings pass the same ledger. Activation respects the retry delay. |
| 03 AI Home | Replaced the two text suggestions with an orb, language choices, four editable prompts and a multiline composer. |
| 04 conversation | Replaced the single exchange with scrollable local history, distinct bubbles, selectable emphasis and lists, copy, review again, and local financial cards. |
| 05 recording | New microphone disclosure, permission, level meter, elapsed time, stop and cancel. Stop or 25 seconds requests transcription. |
| 06 transcript | New editable review, record again, masking preview and explicit confirmation. Speech detection leaves the reply preference intact. |
| 07 playback | New explicit text preview, synthesis, progress, pause, resume and stop. Long replies offer a bounded excerpt. One clip stays in memory for replay until replacement, background, clear, disable or exit. |
| 08 permission | New question, scope, dates, rupee amounts and expandable exact payload. Allow once applies to this turn. Denial sends only the generic status for that call. |
| 09 transaction draft | New local, read-only batch and total. No save or success receipt. |
| 10 budget and savings | Actual budget and category cards plus local estimated cuts, projected spend and shortfall. The last completed month and the projection require separate approvals. No budget or goal writes. |
| 11 settings | Language, speech detection, privacy explanation and confirmed local clearing or revocation. Playback stays manual. |
| 12 recovery | Visible waiting, cancellation, review and user-initiated retry, quota, offline, microphone, session and service failures. No manual codes. |

### Interfaces and privacy

- The route reuses `AssistantDevice.restore()`, `activate()`, `device.transport` and `device.history`. Completed question and answer text persist. Local data cards, raw tool results, drafts, transcripts before Send and audio are not added to history. Each new question starts with only the reviewed message.
- The controller uses one `PersonalAssistantTools` per turn. It calls `prepareCall`, `ConsentSnapshot.decide` and `discard`. It checks SQLite change counters before continuation, stops at 75 seconds and respects three rounds, five calls and existing transport validation. The gateway requests one call at a time. No schema, gateway, auth, quota, transport, dependency, Family or release changes.
- Android recording uses the existing record plugin and the app cache under `kuber-ai`. Mono PCM16 WAV at 16 kHz is sent through the authenticated endpoint. Playback uses just_audio. The app removes temporary files on completion or cancellation and checks for stale WAVs on reopening.
- The message field uses multiline text, newline action, visible text, autocorrect and suggestions, no autofill hints and no personalized IME learning. A physical device must confirm OEM keyboard behavior.

### Offline evidence and open checks

Flutter 3.50.4 and Dart 3.14.4 with the locked dependencies. Flutter analysis was clean and the AI-enabled debug asset bundle built successfully. The three local Flutter previews are under `mobile/ui-previews/bmember-day2/`. The local SDK command is `& "$env:LOCALAPPDATA\kuber-flutter\bin\flutter.bat"` in PowerShell if Flutter is absent from PATH. The full AI-enabled Flutter suite passed 298 tests, including 19 additional tests. The gateway typecheck and 71 offline tests passed. Mock HTTP, synthetic audio, fake recorder and player, real in-memory Drift and simulated secure storage were used. Widget rendering at 390 × 844 used the app font and a local script fallback. The narrow composer test used 320 × 640 with keyboard insets. Existing debug warnings about multiple Ledger instances remain.

ADB listed no device. No chargeable Sarvam requests were made. No current physical-device screenshot set was found alongside the supplied Stitch references. The three original reports were investigated against code, tests and local renders. Android, hardware and live results remain open.

### Integration for Ankan

1. Fetch `origin`, check `git log --oneline origin/main..origin/bmember` and review `git diff origin/main...origin/bmember -- mobile`. The application and tests are in `797782f`. Keep the documentation commit on `bmember`.
2. Apply the reviewed mobile commit on the approved integration branch with `git cherry-pick 797782f`. Retain both `personalLedger: widget.ledger` arguments and the existing Family guard. Do not bring internal plans or signing scripts into main.
3. From `mobile`, run `flutter pub get --enforce-lockfile`, then the Flutter checks above. Use the following development command with the actual ADB serial.

```powershell
flutter run -d DEVICE_ID --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://kuber-assistant-gateway.onrender.com
```

4. On a synthetic installation check decline and activation, restart, keyboard, Personal versus Family, mic denial, cancel, background, file cleanup, language fonts and local history clearing. With separate provider approval check a general reply, approved and denied financial requests against Analytics, transcript editing and one selected reply played twice. Confirm replay uses the cache. Check a restarted or expired session without resending stored history. Stop if quota is exhausted.
5. Day 3 requires a separate decision before adding editing, stable-ID confirmation, atomic persistence, receipt and refresh. Ankan retains integration, Render, signing, versioning, APK, manifest and GitHub Release ownership.
