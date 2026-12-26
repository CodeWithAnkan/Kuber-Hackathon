# 26 December · Member A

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
flutter test @flags test/assistant
flutter test @flags
Pop-Location
```

The gateway tests inject provider responses and simulate the quota store. The mobile tests use simulated secure storage, HTTP and real in-memory Personal ledgers. Physical-device storage, deployment, live Redis persistence and provider calls remain unverified for this revision.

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
