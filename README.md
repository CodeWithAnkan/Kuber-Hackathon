# Kuber × Sarvam AI

**Save More Money · Sarvam AI Year-End Hackathon**

Kuber is a local-first Flutter expense ledger. Ask where your money went, check unpaid bills or work out how much you could save. This branch targets **हिन्दी, বাংলা, தமிழ், తెలుగు, मराठी, ગુજરાતી, ಕನ್ನಡ, മലയാളം, ਪੰਜਾਬੀ, ଓଡ଼ିଆ and English**. The new gateway routes require a matching deployment. Your Personal ledger works offline. AI features require an internet connection and explicit opt-in.

> **“I spent ₹32,400 last month. Where could I cut ₹10,000?”**
>
> In a [synthetic savings walkthrough](#sarvam-105b-savings-walkthrough), Sarvam 105B suggested four cuts. Kuber checked them against eligible spending and calculated **₹22,400 projected spending** and **₹0 shortfall**. The nine amounts in the final answer matched the local calculation.

[Run on Android](#run-on-android) · [Try the assistant](#try-the-assistant) · [Privacy](#privacy-and-consent) · [Financial tools](#financial-tools) · [Test results](#verification) · [Daily progress](#daily-progress)

## Run on Android

Use Flutter 3.47 or newer with Dart 3.13 or newer within Dart 3.x and an Android device with USB debugging enabled. The continuation used Flutter 3.50.3 and Dart 3.14.3. From the repository root, run the following commands. Replace `DEVICE_ID` with the Android identifier shown by `flutter devices`.

```sh
cd mobile
flutter pub get --enforce-lockfile
flutter devices
flutter run -d DEVICE_ID --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://kuber-assistant-gateway.onrender.com
```

AI is **off by default**. These flags enable the assistant entry point and select the [shared development gateway](https://kuber-assistant-gateway.onrender.com/healthz). Live requests consume a shared allowance. Keep Sarvam and Upstash credentials on the server.

## Try the assistant

1. From **Personal Home**, tap the glowing AI button. Read the disclosure, check the opt-in box and select **Get Started**. Kuber creates an anonymous session for this installation. **Maybe Later** returns to Home.
2. Set the display language in Settings even while offline. In AI settings, choose a reply language or match the message automatically. Tap Send once. If masking changed sensitive text, inspect it before confirming.
3. Check the summary and dates before choosing **Allow once** or **Don’t allow**. Individual bill names, deadlines and custom labels are added locally. Local answers need no summary upload.
4. Ask “How can I save ₹5,000 every month?” The phone estimates reductions and any shortfall. Change the eligible categories under AI settings.
5. Try “Spent ₹150 on lunch, ₹80 on transport and ₹30 on tea.” Review each row, correct the date, edit or remove items, then choose **Confirm & Save** or **Discard**. A local receipt appears only after the ledger transaction succeeds.

### Voice input and playback

| Feature | How it works |
| --- | --- |
| **Saaras v4** · speech to text | Tap the microphone, review the audio disclosure and choose **Record**. Grant microphone access if prompted. **Stop** or the 25-second limit sends the clip for transcription. **Cancel** during recording discards it. Edit the transcript and tap **Send** to submit it to chat. |
| **Bulbul v4 Flash** · text to speech | Tap **Listen** on a reply, review the text or excerpt and choose **Play**. Pause, resume or stop playback. Kuber keeps the latest clip in memory for replay in the same language. |

**AI settings** lets you choose the reply language independently of automatic speech detection. If a request fails, review the message before retrying. A paid request is never retried automatically.

## Privacy and consent

- **Activation** enables the assistant and local history. Alpha 1 users opt in again once for direct submission, optional translation and structured history. Existing conversations stay local. Subsequent launches restore consent on the device. The [device service](mobile/lib/assistant/assistant_device.dart) renews sessions on demand.
- **Financial disclosure** applies to one question. The [controller](mobile/lib/assistant/assistant_controller.dart) can include an approved summary again while completing that turn. Denying a request returns only a denial status for that call. Raw ledger rows and private billing details stay outside the assistant’s requests.
- **Conversation history** stores up to 20 completed exchanges within 64 KiB of [secure local storage](mobile/lib/assistant/assistant_history.dart). Pending drafts are retained ahead of finished exchanges. Each new question starts with the current masked text and, for eligible mixed-language questions, an optional Mayura hint. Previous conversations, tool messages and audio are excluded from that new request.
- **Clear conversation history** removes saved exchanges from this device. **Revoke access and disable** also clears local activation and requests session revocation. Neither action changes the Personal ledger.

## Verification

**Local verification · 26 December 2026** — 358 Flutter tests passed after localization polish. The unchanged gateway previously passed 81 tests and the release scripts passed 23 offline checks. Flutter analysis, TypeScript typecheck and gateway build passed. Android release compilation verified Flutter AOT, Kotlin, Java and resources for `com.kuberai.mobile.dev.hackathon` version `0.4.2+12` without signing or installing an APK. The v8 reopening fixture uses synthetic records and the unchanged ledger schema. Drift printed debug warnings about multiple test ledgers. Gradle reported deprecated plugin features.

See the [eleven-language acceptance matrix](#language-verification) for the exact scope of synthetic and offline checks.

**Earlier Day 2 baseline · 26 December 2026** — 298 Flutter tests and 71 gateway tests passed. Flutter analysis, the gateway typecheck and the AI-enabled debug asset bundle also passed.

| Scope | Evidence |
| --- | --- |
| Chat and financial tools | [Controller and ledger tests](mobile/test/assistant/assistant_roundtrip_test.dart) use mocked HTTP and an in-memory Drift ledger to check approval, denial, invalidation, timeouts, savings, unsaved drafts and history restoration. |
| Interface and voice | [Screen tests](mobile/test/assistant/assistant_screen_test.dart) cover onboarding, review, retry, clearing and a 320dp layout with keyboard insets. [Voice tests](mobile/test/assistant/assistant_voice_test.dart) use a fake recorder and player with synthetic audio. |
| Gateway | [Offline tests](proxy/test/) cover authentication, quotas, request validation and mocked provider responses. |

**Still to verify on Android** — the device keyboard, microphone permissions, recording cleanup, speaker output, process restart and the complete multilingual flow through the deployed gateway. The [earlier live tests](#day-1-provider-checks) used synthetic inputs and are separate from these Flutter results.

## Architecture

The [Flutter conversation screen](mobile/lib/assistant/assistant_screen.dart) uses the existing Personal ledger and authenticated gateway. Only the gateway calls Sarvam.

```mermaid
flowchart LR
    subgraph Device["Flutter app"]
        Client["Assistant controller"]
        Tools["Personal tools"]
        Ledger["Personal ledger · Drift v8"]
        Math["Dart savings calculator"]
        Voice["Recording and playback"]
        Client -->|Validate tool call| Tools
        Tools -->|Read| Ledger
        Tools -->|Check proposed cuts| Math
        Tools -->|Local preview| Client
    end
    Client -->|Reviewed text and approved summaries| Gateway["Kuber gateway"]
    Voice -->|Audio or selected reply| Gateway
    Gateway -->|Chat and tool calls| Chat["Sarvam 105B"]
    Gateway -->|Transcribe| Speech["Saaras v4"]
    Gateway -->|Optional plain language translation| Translation["Mayura v1"]
    Client -->|Confirmed batch| Ledger
    Gateway -->|Synthesize| Playback["Bulbul v4 Flash"]
```

### On the device

- The [Personal Ledger](mobile/lib/ledger.dart) owns transactions and the existing atomic `spendItems` write path. The [assistant dispatcher](mobile/lib/assistant/assistant_ledger.dart) only reads the injected Personal ledger.
- The [HTTP transport](mobile/lib/assistant/assistant_transport.dart) validates and pairs tool calls with their results. The [voice controller](mobile/lib/assistant/assistant_voice.dart) uses the same authenticated transport and cleans up temporary audio.
- The [savings calculator](mobile/lib/assistant/savings_calculator.dart) starts with this month’s recorded spending through today. If it cannot support a cut, Kuber checks the previous 12 months, newest first. Naming a month fixes the baseline. Ask “What about last month?” immediately after a savings plan to reuse the target locally. The comparison shows how much of each suggested cut an older month could have supported. Kuber never scales a partial month up to a full month.
- Local cuts are capped at 20% per eligible category in integer paise. Dining, entertainment, shopping and subscriptions can each contribute once. Loan payments, bills and excluded categories are protected. Kuber checks provider proposals against approved eligible spending.
- [Projected spending and shortfall](mobile/lib/assistant/assistant_models.dart) are calculated locally. Projected spending is the baseline minus valid cuts. If the cuts fall short of the target, the difference is the shortfall. Otherwise the shortfall is zero. Projections never change the ledger.

### At the gateway

The [Express server](proxy/src/server.ts) keeps the Sarvam key on the server, fixes the upstream models and applies request limits and daily quotas. It has no finance database. Short rate windows and token revocations are in memory. The gateway reserves daily attempts in Upstash before contacting Sarvam. Redis stores daily counts under installation digests, global and operation keys.

| Endpoint | Gateway contract |
| --- | --- |
| `GET /healthz` | Check that the gateway is running. |
| `POST /api/v1/session` | Issue a revocable 15-minute bearer for a consenting installation. |
| `POST /api/v1/chat` | Send a validated turn to `sarvam-105b` with `reasoning_effort` set to `"none"`. |
| `POST /api/v1/transcribe` | Send up to 25 seconds of mono 16 kHz PCM16 WAV audio to `saaras:v4`. The entire multipart request is limited to 2 MiB. |
| `POST /api/v1/translate` | Optional conversational translation with `mayura:v1`. Only plain text up to 1,000 characters is accepted. Financial cards use local resources. |
| `POST /api/v1/speak` | Synthesize up to 1,000 characters of selected text with `bulbul:v4-flash` as mono 16 kHz PCM16 WAV. |
| `POST /api/v1/revoke` | Revoke the current session. |

Chat allows up to 16 messages, a 16 KiB JSON body, three tool rounds and five tool calls within 75 seconds. There are no automatic paid retries. Earlier live checks through the local authenticated gateway returned HTTP 200 for Bulbul requests in English, Hindi and Bengali and for a Hindi Saaras transcription. Physical-device playback remains pending.

### Financial tools

The [gateway tool definitions](proxy/src/tools.ts) and [Dart argument validators](mobile/lib/assistant/assistant_tools.dart) cover eight tools. The [Personal dispatcher](mobile/lib/assistant/assistant_ledger.dart) reads the existing ledger, prepares exact approval previews and never writes. The controller pauses for each disclosure decision and discards stale results on cancellation or ledger changes.

| Purpose | Tools |
| --- | --- |
| Review spending | `get_month_summary`, `get_category_breakdown`, `compare_months` |
| Check budgets and obligations | `get_budget_status`, `get_outstanding_summary`, `get_recurring_summary` |
| Review up to ten drafts before separate local confirmation | `propose_expenses` |
| Propose category cuts against a savings target | `propose_savings` |

## Run the assistant checks

Use Node.js 22.20 or newer for the gateway and the Flutter setup above for mobile. Start each block in the repository root. These tests use synthetic fixtures and require no Sarvam key.

**Gateway**

```sh
cd proxy
npm ci
npm run typecheck
npm test
```

**Flutter**

```sh
cd mobile
flutter pub get --enforce-lockfile
flutter analyze --no-pub lib test
flutter test --no-pub --concurrency=2 --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://kuber-assistant-gateway.onrender.com --dart-define=UPDATE_CHECK_URL=https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json
```

For a focused run, append `test/assistant` to the Flutter test command.

The gateway uses server-only Sarvam and Upstash credentials. Configure the two combined limits and four endpoint caps in Render using the [environment template](proxy/.env.example). Keep credentials and local test reports out of Git.

## Daily progress

### Day 1 · 25 December 2026

- **Completed** — Authenticated gateway, eight tool contracts, live English savings and transcription checks, and local savings validation.
- **Verified offline** — 52 gateway tests and 238 Flutter tests passed, including 23 assistant tests. TypeScript and Flutter analysis passed.

### Day 2 · 26 December 2026

- **Ankan · Member A** implemented anonymous activation and renewal, secure local history, the Personal Home entry, onboarding, the eight-tool dispatcher and persistent gateway quotas.
- **Ayush · Member B** connected the conversation UI, financial previews, bounded tool loop, local result cards, history controls, editable voice transcripts and on-demand playback.
- **Feature finalization** adds local confirmation and receipts, persistent display cards, conversational translation and an expanded language matrix. The Personal ledger keeps its v8 schema. No shared account or cloud synchronization is required.

## Language verification

The [financial regression tests](mobile/test/assistant/assistant_finalization_test.dart), [localized widget tests](mobile/test/assistant/essential_localization_test.dart) and [chat tests](mobile/test/assistant/assistant_roundtrip_test.dart) use synthetic records. **L** means local automated checks, **M** means mocked HTTP, **S** means a prior live synthetic check and **P** means an earlier synthetic voice or translation check. No cell implies physical-device acceptance.

| Language | Typed | STT | Mayura | Budget / category | Savings | Draft / save | Unpaid bills | Speech | Essential UI | Redirect |
|---|---|---|---|---|---|---|---|---|---|---|
| English en-IN | S, M | P | M, S target | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Hindi hi-IN | S, M | P | M | S, L / M, L | L | S, L / L | M, L | P, L | L | L |
| Bengali bn-IN | S, M | P | M, S source | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Tamil ta-IN | S, M | P | M, P target | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Telugu te-IN | S, M | P | M | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Marathi mr-IN | S, M | P | M | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Gujarati gu-IN | S, M | P | M | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Kannada kn-IN | S, M | P | M | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Malayalam ml-IN | S, M | P | M | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Punjabi pa-IN | S, M | P | M | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Odia od-IN | S, M | P | M | S, L / M, L | L | L / L | M, L | P, L | L | L |

- All 11 current-month questions returned a budget tool call for the correct month. The Hindi bus purchase returned one transport item for 4,700 paise dated that day. These checks stop at routing. All confirmation and ledger tests are local.
- Mayura translated a mixed Bengali and English question to English with a spending-related term. The prior English-to-Tamil check established target script. M includes mocked route coverage for each locale and separate Flutter tests for a Bengali hint, Tamil explanation, invalid figures and fallback. Translation quality needs native review.
- Previous Bulbul WAV clips were transcribed by Saaras in the expected locale with the amount 15. The new local checks cover speech text, localized budget cards and draft controls. Microphone accuracy, accent, pronunciation, real speaker output and Android font rendering remain unverified.
- In each locale the automated checks cover current- and previous-month savings follow-ups, one unrelated question, an editable Personal entry form, field validation, category mapping, the date picker, budget entry and financial cards. The 360 × 780 tests check draft confirmation under a light host theme and Carbon & Ice. Additional 320-pixel widget tests cover Settings, search, filters, loans and Analytics. Native review, TalkBack and device font checks remain open.

## Day 1 provider checks

**Ankan Chatterjee · Member A · 25 December 2026**

Ankan built the authenticated gateway, integrated Sarvam 105B and Saaras v4, defined eight financial tool contracts and implemented the local savings calculator.

| What was tested | Result | Evidence |
| --- | --- | --- |
| Sarvam 105B · live | 3 successful calls, 2 tool requests, 1 final answer | [Follow the conversation](#sarvam-105b-savings-walkthrough) |
| Savings arithmetic · local Dart | 4 category cuts, 9 of 9 amounts matched, no fallback | [Check the numbers](#how-the-four-cuts-add-up) |
| Saaras v4 · live | 5.825 seconds of English speech, HTTP 200, transcript matched | [Inspect the speech test](#saaras-v4-speech-to-text) |
| Hindi and Bengali · live | 4 transcriptions, 14 verified conversations, all 8 tools in each language | [See multilingual results](#hindi-and-bengali) |
| Gateway and Flutter · offline | 52 gateway tests and 23 Flutter assistant tests passed | [Run the checks](#run-the-assistant-checks) |

The English savings walkthrough explicitly named two tools. The Hindi and Bengali checks used natural requests with synthetic inputs through the local authenticated gateway.

## Sarvam 105B savings walkthrough

### The request

The [English test](proxy/test/savings-smoke.ts) ran on 25 December 2026, so “last month” meant November 2026.

> I spent ₹32,400 last month. I want to reduce my monthly spending by ₹10,000. How can I achieve that? Use `get_category_breakdown`, then `propose_savings`. Show the baseline, cuts, projected spending and shortfall in rupees using digits.

The model requested data first, then proposed cuts. The test supplied only synthetic category totals. A [Dart test bridge](mobile/test/assistant/savings_probe.dart) called the [assistant’s calculator](mobile/lib/assistant/savings_calculator.dart), without opening a database.

```mermaid
sequenceDiagram
    participant T as Synthetic test
    participant G as Kuber gateway
    participant S as Sarvam 105B
    participant D as Local Dart calculator
    T->>G: Ask for a monthly reduction of INR 10,000
    G->>S: 1. Send question and tool definitions
    S-->>G: Request November spending by category
    G-->>T: Validated tool request
    T->>G: Return five category totals
    G->>S: 2. Send aggregate spending in paise
    S-->>G: Propose four cuts
    G-->>T: Validated savings proposal
    T->>D: Check proposal against eligible amounts
    D-->>T: Projected spend and shortfall in paise
    T->>G: Return local projection
    G->>S: 3. Supply labeled rupee amounts, disable tools
    S-->>G: Final answer
    G-->>T: All nine labeled amounts match
```

### Three live calls

Each row represents one request to `POST /api/v1/chat` and its corresponding Sarvam `POST /v2/chat/completions` call. The last request disabled tools because Kuber already had a complete projection.

| Call | What Kuber sent | What 105B returned | Finish reason | Sarvam / gateway HTTP |
| ---: | --- | --- | --- | --- |
| 1 | Question and allowed tools | `get_category_breakdown` for `2026-11` | `tool_calls` | 200 / 200 |
| 2 | November category totals, explicitly labeled in paise | `propose_savings` with `targetPaise` of `1000000` and four cuts | `tool_calls` | 200 / 200 |
| 3 | Checked plan formatted in rupees | A visible monthly plan that passed validation unchanged | `stop` | 200 / 200 |

<details>
<summary>Inspect the synthetic request, model settings and token counts</summary>

The initial gateway request body is reproduced from the public test fixture. Authentication headers are omitted.

```json
{
  "turnId": "synthetic-savings",
  "language": "en-IN",
  "messages": [
    {
      "role": "user",
      "content": "I spent ₹32,400 last month. I want to reduce my monthly spending by ₹10,000. How can I achieve that? Use get_category_breakdown, then propose_savings. Show the baseline, cuts, projected spending and shortfall in rupees using digits."
    }
  ]
}
```

The [gateway](proxy/src/routes/chat.ts) adds the system prompt and tool definitions. It pins the model to `sarvam-105b` with `reasoning_effort: "none"`, `max_tokens: 700`, `temperature: 0.2`, `parallel_tool_calls: false` and `stream: false`. Token counts below cover this conversation only.

| Call | `tool_choice` | Prompt tokens | Completion tokens | Total |
| ---: | --- | ---: | ---: | ---: |
| 1 | `auto` | 1,634 | 24 | 1,658 |
| 2 | `auto` | 1,824 | 126 | 1,950 |
| 3 | `none` | 914 | 125 | 1,039 |
| **Total** | | **4,372** | **275** | **4,647** |

</details>

### How the four cuts add up

The table combines the synthetic November totals, the four cuts proposed by 105B and the balance left in each category. The **Other** category stays untouched. The figures describe a possible future month.

| Category | November spending | Proposed cut | Projected spending |
| --- | ---: | ---: | ---: |
| Dining | ₹6,500 | ₹2,500 | ₹4,000 |
| Shopping | ₹8,000 | ₹2,500 | ₹5,500 |
| Subscriptions | ₹2,500 | ₹2,000 | ₹500 |
| Entertainment | ₹4,000 | ₹3,000 | ₹1,000 |
| Other | ₹11,400 | ₹0 | ₹11,400 |
| **Total** | **₹32,400** | **₹10,000** | **₹22,400** |

**Target met in the projection.** The four cuts cover the requested ₹10,000. Subtracting them from ₹32,400 leaves ₹22,400. The remaining gap is ₹0. The user would still have to make those cuts to realize the savings.

<details>
<summary>Compare the local result with all nine amounts in the final answer</summary>

The gateway checked the title and each label–amount pair. The original English response passed. The deterministic fallback was unused.

| Label in the answer | Local value in paise | 105B answer |
| --- | ---: | ---: |
| Baseline spending | 3,240,000 | ₹32,400.00 |
| Target reduction | 1,000,000 | ₹10,000.00 |
| Dining cut | 250,000 | ₹2,500.00 |
| Shopping cut | 250,000 | ₹2,500.00 |
| Subscription cut | 200,000 | ₹2,000.00 |
| Entertainment cut | 300,000 | ₹3,000.00 |
| Total proposed reduction | 1,000,000 | ₹10,000.00 |
| Projected spending | 2,240,000 | ₹22,400.00 |
| Shortfall | 0 | ₹0.00 |

</details>

### What happens when the target is too high?

Kuber reports the gap instead of inventing additional savings. These [offline Dart cases](mobile/test/assistant/savings_calculator_test.dart) use a separate set of cuts totaling ₹10,000. The one-paisa case checks that rounding cannot turn a missed target into a success.

| Requested reduction | Valid cuts | Shortfall | Target met? |
| ---: | ---: | ---: | :---: |
| ₹10,000.00 | ₹10,000.00 | ₹0.00 | Yes |
| ₹10,000.01 | ₹10,000.00 | ₹0.01 | No |
| ₹12,000.00 | ₹10,000.00 | ₹2,000.00 | No |

### What changed during testing

| Issue observed | Change | Evidence |
| --- | --- | --- |
| With JSON `null` for reasoning effort, a live response reached the 700-token limit without visible text or a tool call. | Set `reasoning_effort` to the string `"none"` and kept the cap. | The final live run ended with `stop` after two tool calls. |
| One proposal treated the projected spend of ₹22,400 as the reduction target. | Defined `targetPaise` as the amount to cut. | The verified proposal requested a ₹10,000 reduction. |
| An earlier recap labeled eight paise amounts as rupees, inflating their displayed values by 100×. | Format the final figures in rupees before asking for the answer. Check each amount against its label. | All nine figures matched in the final run. [Offline tests](proxy/test/savings-recap.test.ts) also cover swapped labels, missing figures and extra claims. |

If the model returns an inconsistent recap, the [gateway](proxy/src/savings.ts) renders the approved figures directly without another paid request.

## Saaras v4 speech to text

**Live result.** Kuber submitted a 5.825-second synthetic English speech clip through the authenticated transcription route. The gateway returned **HTTP 200**. After normalization, the transcript matched the reference script. This verifies one English fixture. It does not establish multilingual accuracy or the accuracy of spoken currency amounts.

| Stage | Request or result |
| --- | --- |
| Client → Kuber | `POST /api/v1/transcribe` with a multipart WAV `file` and a `language` field |
| [Audio validation](proxy/src/routes/transcribe.ts) | Check the WAV structure, mono channel, 16 kHz sample rate, 16-bit PCM and duration. Rebuild the header to remove embedded metadata. |
| [Kuber → Sarvam](proxy/src/sarvam.ts) | `POST /speech-to-text` with `model=saaras:v4`, `mode=transcribe`, `language_code` and the sanitized audio as `clip.wav` |
| Response → client | Return `requestId`, `transcript`, nullable `languageCode` and optional `languageProbability`. The probability refers to language detection. |
| User control | The Flutter app lets the user edit and explicitly send the transcript. Transcription alone cannot save an expense. |

<details>
<summary>See an offline response example and audio boundary tests</summary>

The [mocked transcription test](proxy/test/transcribe.test.ts) sends a 25-second generated WAV with `language=unknown`. This example shows the gateway response when the provider omits the probability. The request ID is a placeholder. The live English script and audio are not included.

```json
{
  "requestId": "<generated per request>",
  "transcript": "Tea",
  "languageCode": null
}
```

| Offline input | Expected gateway behavior |
| --- | --- |
| Valid 25-second WAV | HTTP 200 with a mocked transcript |
| Stereo, truncated WAV, wrong MIME type or unsupported language | HTTP 400 before contacting Sarvam |
| Audio over 25 seconds or multipart body over 2 MiB | HTTP 413 before contacting Sarvam |
| Provider returns an invalid language probability | HTTP 502 |

The route accepts `en-IN`, `hi-IN`, `bn-IN` and `unknown` for automatic language detection. Hinglish still needs a live check.

</details>

### Hindi and Bengali

The [Flutter transport](mobile/lib/assistant/assistant_transport.dart) returns editable text. Chat is a separate request after review. The gateway converts Devanagari and Bengali digits to ASCII for the model while preserving the original transcript. The reply language is selected independently of speech detection.

| Synthetic check | हिन्दी · hi-IN | বাংলা · bn-IN |
| --- | --- | --- |
| Saaras v4 with explicit language and automatic detection | 2/2 correct language | 2/2 correct language |
| Two expenses from the transcript | Tea ₹25.50, bus ₹40.00 | Tea ₹25.50, bus ₹40.00 |
| Savings target in local digits | ₹१०,००० | ₹১০,০০০ |
| Dart projection on ₹32,400 spent | ₹22,400 projected, ₹0 shortfall | ₹22,400 projected, ₹0 shortfall |
| 105B tool selection across seven conversations | 8/8 tools | 8/8 tools |
| Final replies unchanged / replaced by checked recap | 5 / 2 | 5 / 2 |

Four initial requests prompted 105B to ask for clarification. The revised prompt supplies India’s date and the last completed month, and makes the vendor optional. In the final run, all 14 conversations returned the expected figures. Kuber used its localized recap for the Hindi monthly summary, both budget answers and the Bengali savings answer. These checks used synthetic audio and approved sample totals. No expenses were saved.

## Historical Render checks

These checks used synthetic inputs on 25 December 2026, when the Render build still used single-use codes. The current app uses anonymous activation. The current [gateway](proxy/src/routes/speak.ts) includes the Bulbul handler.

| Request | Expected protection | Observed HTTP |
| --- | --- | ---: |
| Health check | Public availability check | 200 |
| Chat without a token | Deny access | 401 |
| Redeem a valid single-use code | Issue a scoped session | 200 |
| English transcription | Match the normalized reference transcript | 200 |
| Monthly summary | Request the correct tool and return all four expected amounts | 200 / 200 |
| Speech synthesis | Blocked pending Bulbul handler registration | 400 |
| Revoke the session | Invalidate the token | 204 |
| Reuse the revoked token | Deny access | 401 |

See the [session tests](proxy/test/auth.test.ts) and [gateway security tests](proxy/test/security.test.ts) for offline checks.
