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
