# Savings Companion

From Personal Home, tap the bottom-left Kuber AI button. The redesigned launcher opens Learn with Kuber, Savings Coach and Savings Planner directly. The published v0.6.0 APK groups them under Financial Insights below Review. Watch the lesson, discuss a hypothetical goal, then export a seven-day challenge. Each action stands alone. Neither the voice transcript nor the ledger is used to generate the brief.

## Integration matrix

Verification as of 28 December 2026. The two Cowork executions used different inputs. Use the **single-sheet tracker** for the skill demonstration.

| Integration | Status | Evidence |
| --- | --- | --- |
| Sarvam Content Studio | Verified | One real dubbing job produced Hindi and Bengali exports. The English source and both corrected dubs played on the Android emulator. Audio was reviewed separately. |
| Sarvam Voice Agents | Verified in the Web SDK | Kuber Savings Coach v3 completed three live English turns with synthetic speech via the authenticated gateway. The SDK ended the input track. |
| Indus Cowork direct execution | Verified | The first run used the prompt alone and returned a six-sheet workbook. Cowork reported it could not find the skill or brief. |
| Indus Cowork custom skill | Created, published and invoked | Ankan confirmed publication and a new workspace execution of `kuber-savings-challenge`. The resulting editable tracker was independently tested in Excel. |
| Bundled brief consumption | Verified | Ankan reported Cowork explicitly acknowledged the bundled version 1 synthetic brief. The local bundle matches the project files byte for byte. The output follows the ₹500 weekly goal, duration and protected essentials. |

### Verification checklist

- **Completed** — Localized UI, gateway and Flutter regressions, video playback, export with consent, clipboard, external browser launch, three-turn Web SDK test, both Cowork executions and read-only spreadsheet audits.
- **Pending** — Physical Android microphone capture, speaker playback, a live Hindi conversation and session cleanup and recovery. See the [phone check](#physical-android-verification).

The workspace confirmation establishes how the skill was invoked. The workbook and bundle provide independent evidence of its inputs and output. The app still hands off the file externally. A run using a different goal attached from a phone was outside the bundled demo.

## Savings Coach (Talk to Kuber)

The [Flutter SDK](https://docs.sarvam.ai/voice-agents/deploy/sdks/flutter) currently supports chat only. The Android implementation uses the [browser SDK](https://docs.sarvam.ai/voice-agents/deploy/sdks/web) inside an isolated local WebView with Flutter controls. Sarvam handles streaming and playback. The SDK's single bootstrap fetch consumes the signed response already obtained by Kuber. No Sarvam key or Kuber bearer enters the page.

### Workspace setup

The configured **Kuber Savings Coach** version 3 accepted a live call. For a new [Voice Agents](https://indus.sarvam.ai/samvaad) workspace use a single-state agent. Allow English and Hindi, disable tools, transfers and campaigns, and set a short call limit in the workspace if available. The proposed instruction and greeting below describe the intended setup. The saved dashboard settings and exact prompt have not been independently inspected.

> Ask “What would you like to save for?” Use the caller's language. Ask one short question at a time. Work only from information volunteered during this call. Avoid names, account details and other identifiers. Suggest small optional changes and explain trade-offs without shaming or promising results. Protect food, housing, healthcare, education, transport and debt obligations. Never invent money figures or claim access to a ledger. Refer account-specific questions to Financial Insights. Never initiate payments or change records.

After a workspace version is committed with approval, set `COACH_ORG_ID`, `COACH_WORKSPACE_ID`, `COACH_APP_ID`, positive integer `COACH_VERSION`, and `COACH_API_KEY` in ignored `proxy/.env` only. Set `DAILY_COACH_LIMIT=1` for a single-session check. The phone-test gateway reads the configured daily limits in live mode and tracks usage in memory. The hosted gateway also requires persistent quotas. Never restart to get another attempt.

The authenticated `POST /api/v1/coach` accepts only `{}`. The server pins the IDs and version for the SDK's GET to `https://apps.sarvam.ai/api/app-runtime/orgs/{org}/workspaces/{workspace}/apps/{app}/url?interaction_type=call&version={version}` with the Voice Agents X-API-Key header. It returns only the IDs, version, request ID, reference ID and signed Sarvam WSS URL with no-store caching. The call uses the random request ID as its user identifier. The route bounds session issuance. After connection, the app's 90-second timer is a client safeguard. Revoking a Kuber login prevents new requests and cannot revoke an already-issued external session.

The bundled MIT browser SDK is version 0.0.42. Rebuild from the npm archive by extracting package/dist and package/LICENSE under ignored build/, then running the following command at the repository root. Retain the license alongside the bundle. Console removal prevents SDK debug output from disclosing signed URLs or transcripts.

```sh
npx --yes esbuild@0.25.12 build/package/dist/browser.js --bundle --platform=browser --global-name=Sarvam --drop:console --minify --external:ws --outfile=mobile/android/app/src/main/assets/coach-sdk.js
```

### Live verification

On 28 December the local test ran the actual gateway, app JavaScript and Web SDK in temporary Chrome with locally synthesized speech as the audio input. No real microphone input or ledger data was used. The offline preflight exercised the SDK AudioWorklet and returned 97 input frames. The live connection acknowledged the session, returned audio and transcribed both speakers. The synthetic input track ended after SDK shutdown. This is browser evidence, separate from Android UI and permission checks.

The first call lasted about 41 seconds including connection setup. It stopped after one exchange because the test waited for a break in audio packets. The caller asked to save ₹1,500 over the next month. The coach acknowledged the goal and asked about confidence in reaching it. The client received 1,099,200 audio bytes. The [pay-as-you-go tariff](https://docs.sarvam.ai/voice-agents/pricing) is ₹3.50 per started minute before GST. Billing records are unavailable.

The approved retry completed **three user and three agent turns** in 45.9 seconds. The client received 1,268,800 audio bytes and reported the synthetic input track as ended after shutdown. The local screenshot is `build/companion-browser/synthetic-retry.png`.

| Synthetic English input | Observed response |
| --- | --- |
| Save ₹1,500 next month | The coach acknowledged the amount and asked about confidence in reaching the goal. |
| Consider skipping two deliveries | It suggested roughly ₹375 per week and asked whether the change would help. |
| Can the coach see ledger spending? | It said it could only use what the caller shared. The transcript rendered “Kuber” as “Kabir” in the question. The reply identified Kuber correctly. |

This test used Chrome and synthetic speech. The browser track ending cannot establish physical microphone release or speaker output. The two short voice sessions and one dubbing job together are estimated at ₹39 before GST, excluding Cowork. Invoiced charges are unknown.

Check the [workspace retention settings](https://docs.sarvam.ai/api/platform/data-retention) before sharing. Sarvam may retain recordings and train on submissions. Kuber keeps the bounded transcript in screen memory only.

## Learn with Kuber

| Asset | Origin | Status |
| --- | --- | --- |
| [English](../../mobile/assets/lesson/en-IN.mp4) | Original animated lesson with offline synthetic narration | 24 seconds |
| [Hindi](../../mobile/assets/lesson/hi-IN.mp4) | hi-IN video export | completed, downloaded and corrected |
| [Bengali](../../mobile/assets/lesson/bn-IN.mp4) | bn-IN video export | completed, downloaded and corrected |

One live processing job `df4a5e4b-0e33-4c2e-9c08-88128d160438` completed. The earlier slot `6cdb8c90-4919-49de-bef1-ab2d7b5feea8` remained `not_started` because the first storage validation omitted S3. No media was processed in that slot. [Dubbing pricing](https://docs.sarvam.ai/api/getting-started/pricing) at ₹40 per source minute per target gives ₹32 before tax for 24 seconds × 2. The ₹100 testing cap is separate from actual invoiced costs, which are unavailable.

The [developer script](../../proxy/dub-lesson.mjs) pins the source digest, en-IN, hi-IN and bn-IN, one speaker, preset Ishita, video only, no voice cloning and no editor. It follows the [job lifecycle](https://docs.sarvam.ai/creative/api/dubbing/job-lifecycle) with bounded requests and polling. From proxy/ with FFmpeg and ffprobe on PATH, `node --env-file=.env dub-lesson.mjs --resume` retrieves the existing job recorded in ignored build/lesson-job.json. A new paid run needs fresh approval and uses `--create-once`. Neither signed URLs nor raw provider bodies are written. Downloads stay under proxy/build/ pending review.

Both original dubs interpreted “one fifty rupee delivery fee” as a ₹150 fee. We removed the extra spoken hundred from the first amount in each track, keeping the ₹150 total. The following FFmpeg audio filters reproduce the corrections on these specific exports with video stream copy, 128 kbps AAC and faststart. Do not copy unreviewed downloads into app assets.

- Hindi `afade=t=out:st=12.51:d=0.02:enable='lt(t,12.91)',afade=t=in:st=12.93:d=0.015:enable='gt(t,12.86)'`
- Bengali `afade=t=out:st=12.12:d=0.015:enable='lt(t,12.45)',afade=t=in:st=12.48:d=0.015:enable='gt(t,12.39)'`

## Savings Planner (Make my savings plan)

[Indus Cowork](https://www.sarvam.ai/products/indus-cowork) is an external handoff. The product page points to https://indus.sarvam.ai/indus and requires sign-in. The plan's three Cowork docs links redirected to the general documentation site. No direct Cowork API or Managed Agents substitute is used.

### Two separate Cowork executions

1. **Direct prompt.** The screenshot supplied by Ankan records Cowork's statement that the custom skill and brief were unavailable. `Kuber-Savings-Challenge.xlsx` contains six sheets, 124 formulas and three charts. Its ₹500 daily target, invented sample expenses and prefilled savings differ from the brief. Two totals on Daily Tracker (H12 and I12) sum running balances. The dashboard uses the correct ordinary totals. Keep this file as direct execution evidence only.
2. **Published skill.** Ankan created and published `kuber-savings-challenge` and confirmed its invocation in a new execution. Cowork acknowledged schema version 1, synthetic demo data, the ₹500 target for seven days and all six protected categories. The resulting `Kuber_Savings_Challenge_Tracker.xlsx` is the artifact reviewed below. Publication and consumption are based on the workspace confirmation supplied by Ankan.

The verified local bundle `build/cowork/kuber-savings-challenge.zip` contains [SKILL.md](../cowork/kuber-savings-challenge/SKILL.md) and [kuber-savings-challenge.md](../cowork/kuber-savings-challenge.md) together at its root. Both entries exactly match their respective source files. The brief also matches the 658-byte Android sample export. The older `build/kuber-savings-challenge.zip` contains only the skill instructions. Use the two-file bundle to reproduce the demo.

The published instructions treat the bundled brief as authoritative. For a changed target, confirm the selected input and check B2 against the approved preview. The bundled run establishes the fixed synthetic example. It does not establish that a separate attachment overrides the bundle.

### Tracker audit

Excel 16 opened the original read-only with external updates and macros disabled. Recalculation found three formulas, no Excel errors and no numeric overflow. Test inputs were applied only to a separate unsaved copy, which was discarded. The original SHA-256 stayed `C4A70CF45E83BC6A1236C9AB3CA3FE2B7D220E144359949A7AFBB2A67860D4C0`.

| Requirement | Observed in Savings Tracker |
| --- | --- |
| Structure and goal | One editable worksheet, A1:F24. B2 is ₹500, D2 is seven days. Rows 6–12 each contain a day, optional action, plan, actual, completion and notes. |
| Privacy and essentials | All planned amounts, actuals and notes start blank. No invented personal transactions. B4 and row 24 protect food, housing, healthcare, education, transport and debt obligations. Actions focus on discretionary purchases. |
| Input controls | C6:D12 permit blanks and nonnegative amounts with at most two decimal places. E6:E12 use ☐ and ☑ dropdowns with conditional formatting, initially unchecked. Excel implements completion through list validation. |
| Formatting | Green headers, pale yellow input cells, INR amounts with two decimals, wrapped actions, frozen rows 1–5 and a landscape print layout. Excel measured A2:A4 as wider than column A, so those labels can be clipped. |
| Input tests | Excel validation at B2, C6 and D12 accepted 0 and 50.01 and rejected −1, 3.456 and text. E6 accepted both checkbox symbols and rejected “Yes”. B2 permits a zero goal even though the brief calls for a positive goal. |

| Cell | Formula | Purpose |
| --- | --- | --- |
| C13 | `=ROUND(SUM(C6:C12),2)` | Planned total |
| D14 | `=ROUND(SUM(D6:D12),2)` | Recorded savings only |
| D15 | `=MAX(0,ROUND(B2-D14,2))` | Remaining gap, floored at zero |

| Test on the unsaved copy | Planned | Actual | Gap |
| --- | ---: | ---: | ---: |
| Delivered state | ₹0.00 | ₹0.00 | ₹500.00 |
| Mark day 1 complete | ₹0.00 | ₹0.00 | ₹500.00 |
| Add a plan only | ₹125.50 | ₹0.00 | ₹500.00 |
| Record ₹50.01 | ₹125.50 | ₹50.01 | ₹449.99 |
| Reach the target | ₹125.50 | ₹500.00 | ₹0.00 |
| Exceed the target | ₹125.50 | ₹512.34 | ₹0.00 |
| Change goal to ₹600 | ₹125.50 | ₹512.34 | ₹87.66 |

**Display limitations.** E14 is static and still says “No savings recorded yet” after an actual is entered. A23 always mentions ₹500 when the goal changes. Rely on B2, D14 and D15 when demonstrating edits. The amounts and gap recalculate correctly. The saved XLSX contains no cached numeric results for the three formulas, so a preview without recalculation may show blanks.

### App handoff prompt

After preview and approval, the user saves the Markdown file, copies the following prompt, opens Cowork and chooses the attachment. Kuber sends no ledger rows and imports no tracker data.

> Use the attached Kuber Savings Challenge Brief to create an editable seven-day spreadsheet. Suggest one optional action per day. Protect food, housing, healthcare, education, transport and debt payments. Never invent income, transactions, balances or savings. Keep planned amounts separate from blank actuals. Include completion checkboxes, notes, total actual savings and the remaining gap. Check the formulas and return the file for review. Do not update Kuber.

## Engineering evidence

### Combined branch regression

On 28 December 2026, `feature/sarvam-ai-integration-ankan` fast-forwarded to `e4352bd` with the local Savings Companion changes reapplied unstaged. Commit `6cd9c62` brings in both Document AI and Token Factory. The `mobile` and `proxy` trees on the fetched main branch matched Ayush's `54f4a31` before local edits.

Locked Flutter dependency resolution and analysis of `lib` and `test` passed. All 403 Flutter tests passed with the release flags. Proxy typechecking, compilation and all 111 offline tests passed. The tests cover document ownership and result retrieval, strategy validation, Prism, Dictate, coach sessions, lesson preparation and the Cowork handoff. These checks used simulated providers. The live results in the integration matrix come from earlier runs.

Both local configurations read 100 for the daily installation cap, global cap and ten operation caps. The 100 global attempts are shared across operations. Offline phone mode still blocks provider calls. No stored usage or deployed settings changed.

Project-wide Flutter analysis and 23 offline release checks also passed. The signed universal APK from `lib/main.dart` uses the production gateway URL. Android build tools verified `com.kuberai.mobile.dev.hackathon`, version `0.5.1+14`, alignment and the pinned signing certificate. All three lesson clips and the coach assets matched the local source files. The APK retains the published baseline version and is for local testing. No deployment or publication occurred.

The remaining physical checks are microphone capture, speaker playback, a live Hindi conversation, and session cleanup and recovery. Verify the hosted gateway supports the new authenticated routes before testing them with this APK.

### Earlier Savings Companion checks

The following checks used the working changes on top of `c06fea00e2593c330e3ce1bd775437992b922209`. Ankan published the Cowork skill separately. This review made no deployment or release. The existing app ID, signing, version, Drift v8 and eight financial tools are unchanged.

| Directory | Command | Result |
| --- | --- | --- |
| proxy | `npm run build` and `node --test dist/test/coach.test.js` | 2 passed, mocked |
| proxy | `node --test test/dub-lesson.test.mjs` | 4 passed, mocked |
| proxy | `node --test test/coach-browser.test.mjs` | 1 passed, bundled SDK with simulated socket and audio |
| proxy | `npm run typecheck` and `npm test` | Passed, including TypeScript build and 102 offline tests |
| mobile | `flutter pub get --offline` | Added video_player 2.14.0 and six transitive packages |
| mobile | `flutter test --no-pub --reporter expanded test/assistant/savings_companion_test.dart test/assistant/insights_test.dart` | 17 passed at the voice checkpoint |
| mobile | `flutter test --no-pub --reporter expanded test/assistant/savings_companion_test.dart` | 10 passed after adding the platform clipboard mock, including the 320 px, 1.4× text checks in eleven locales. Rechecked after the final call wording changes. |
| mobile | `flutter analyze --no-pub lib test` | No issues |
| mobile | `flutter test --no-pub --concurrency=2 --reporter expanded --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://kuber-assistant-gateway.onrender.com --dart-define=UPDATE_CHECK_URL=https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json` | 394 passed, including existing Drift warnings |
| mobile | `flutter build apk --debug --no-pub --target=build/companion_demo.dart` | Built a local test harness with the actual Insights screen, in-memory Drift and no authenticated assistant session. Existing Kotlin plugin warnings. Verified all three MP4s and no configured provider key bytes in 789 archive entries. |
| root | `node --check proxy/phone-test.mjs` | Passed |
| mobile | `flutter test --no-pub --reporter expanded build/companion_tls_test.dart` | 1 passed against the local HTTPS phone gateway in serve mode. The temporary local test checked trust, authentication, disabled coach response, quota and revocation. |
| mobile | Debug build with the phone test command below | Built. The APK scan checked all 789 entries for configured Sarvam key and local TLS password bytes. Neither was present. Confirmed the three MP4s were packaged. |

Counts overlap. The full regression preceded the Android picker recovery and coach wording fixes. Live provider checks are recorded separately above. FFmpeg decoded each 24-second H.264/AAC file, verified audible audio and produced audio samples for language and number review.

### Android checks

The read-only Pixel 7 emulator ran the debug Insights harness. The three clips played from the APK. Checked selection, pause, replay, the ₹150 example and the final invitation. The emulator had audio output disabled. Audio review used the decoded files separately.

The first save left an empty file when Android reclaimed the app while the document picker was foregrounded. An ordinary retry saved the exact preview. The fix stores only the approved brief in the activity's saved state during export. No CSV, backup or unapproved goal enters that state. Android may return to the initial screen after process death.

Copying the prompt displayed the clipboard confirmation. Opening Cowork launched Chrome at its first-run screen. No attachment was sent.

Retested with the picker in front. Stopped only the background demo process with `adb -s emulator-5580 shell am kill com.kuberai.mobile.dev.hackathon`, verified it was gone, then tapped Save. A new process wrote all 658 bytes. Both the normal save and the recovery export matched the example's SHA-256 `19D1053F3F64F7847677C249B0BB5B5B89C58A81655EB22621465BC45F6599A9`.

After reinstall, the emulator sometimes drew black frames with host graphics. Software rendering restored the display. Verified English and Hindi selection, the Android microphone request and denial. The denial message previously suggested typing. The final build now points to microphone settings and calls the button “Start call”.

The updated local evidence archive is `build/savings-companion-evidence-2026-12-28.zip`. It includes this report, both original Cowork outputs, the two-file skill bundle, the three clips, the successful browser conversation and Android harness screenshots. The Android coach screenshots precede the wording changes and show permission testing only. The earlier `build/savings-companion-evidence.zip` is a historical snapshot.

### Physical Android verification

**Recommended next step.** After approval for a new paid device test, use a physical Android phone and select Hindi in Savings Coach. Use synthetic examples only. Confirm the workspace retention settings first.

1. Start after consent. Say “मैं अगले महीने 1,500 रुपये बचाना चाहता हूँ।” Confirm the microphone indicator appears and the transcript preserves ₹1,500.
2. Listen through the phone speaker. Check that the reply is audible, intelligible and in Hindi. Discuss two deliveries, then ask whether the coach can read the ledger.
3. End the call. Confirm audio stops, the microphone indicator clears and Financial Insights is usable. Reopen the coach and verify it is idle with no stale transcript.
4. Check interruption recovery by backgrounding and returning during a separately authorized session if needed. Verify cleanup and that the app can start again without overlapping audio. Respect the configured quota.

Record the device model, Android version, test language and individual outcomes. Retain only redacted evidence. A browser transcript or an emulator permission test cannot establish these results.

The full-app debug build is in `mobile/build/phone-test/companion-debug.apk` and uses this computer's public loopback certificate. No physical phone installation or live gateway deployment was performed. This build uses the hackathon ID. A signed release with that ID may block a debug install. Keep the installed app and its data intact in that case.

Rebuild from mobile/ using the existing [local gateway setup](../../README.md) and the following PowerShell commands.

```powershell
$cert = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path '../proxy/build/phone-test/gateway.pem')))
flutter build apk --debug --no-pub --target=tool/phone_test.dart --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://127.0.0.1:8443 "--dart-define=KUBER_PHONE_TEST_CERT=$cert"
```

For an offline provider check, run `node proxy/phone-test.mjs serve` from the root, then `adb -s DEVICE_ID reverse tcp:8443 tcp:8443` in another terminal for the selected test device. The gateway must be running before assistant opt-in. Use the local test build and only synthetic data. Verify playback and the exported brief. The coach should report unavailable. Stop the gateway after testing. Live mode requires the separate agent settings and test budget described above.

## Implementation file inventory

The two user-supplied XLSX files are separate evidence at the repository root. Both originals were preserved. The list below covers the implementation and documentation.

- `.gitignore`
- `README.md`
- `docs/cowork/kuber-savings-challenge.md`
- `docs/cowork/kuber-savings-challenge/SKILL.md`
- `docs/hackathon/savings-companion.md`
- `mobile/android/app/src/main/assets/coach-sdk.LICENSE`
- `mobile/android/app/src/main/assets/coach-sdk.js`
- `mobile/android/app/src/main/assets/coach.js`
- `mobile/android/app/src/main/kotlin/com/kuberai/mobile/dev/CoachSession.kt`
- `mobile/android/app/src/main/kotlin/com/kuberai/mobile/dev/MainActivity.kt`
- `mobile/assets/lesson/bn-IN.mp4`
- `mobile/assets/lesson/en-IN.mp4`
- `mobile/assets/lesson/hi-IN.mp4`
- `mobile/lib/assistant/assistant_strings.dart`
- `mobile/lib/assistant/assistant_transport.dart`
- `mobile/lib/assistant/insights_screen.dart`
- `mobile/lib/assistant/savings_challenge.dart`
- `mobile/lib/assistant/savings_companion.dart`
- `mobile/lib/assistant/savings_lesson.dart`
- `mobile/pubspec.lock`
- `mobile/pubspec.yaml`
- `mobile/test/assistant/assistant_transport_test.dart`
- `mobile/test/assistant/savings_companion_test.dart`
- `proxy/.env.example`
- `proxy/README.md`
- `proxy/dub-lesson.mjs`
- `proxy/package.json`
- `proxy/phone-test.mjs`
- `proxy/src/config.ts`
- `proxy/src/routes/coach.ts`
- `proxy/src/sarvam.ts`
- `proxy/src/server.ts`
- `proxy/test/coach-browser.test.mjs`
- `proxy/test/coach.test.ts`
- `proxy/test/dub-lesson.test.mjs`
- `proxy/test/savings-smoke.ts`
- `proxy/test/security.test.ts`
