# Kuber — Your Money, Your Language


**An AI-powered, multilingual personal finance assistant that helps you understand your spending and save more.**


[![Hackathon](https://img.shields.io/badge/Sarvam%20Year--End%20Hackathon-Save%20More%20Money-6945b8)](https://www.sarvam.ai/year-end-hackathon)
[![Development](https://img.shields.io/badge/Status-Actively%20Building-blue)](https://github.com/CodeWithAnkan/Kuber-Hackathon/commits/main/)
[![Android](https://img.shields.io/badge/Android-v0.5.0-3DDC84)](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/tag/v0.5.0)
[![Languages](https://img.shields.io/badge/Languages-11-orange)](#your-money-in-your-language)
[![Sarvam](https://img.shields.io/badge/Sarvam%20AI-6%20integrations-5B42B9)](#powered-by-sarvam-ai)


> **Knowing where your money went is not the same as knowing how to save more of it.**


Kuber turns everyday financial records into practical, personalised guidance. Speak or type in your preferred language, understand where your budget is going, identify realistic opportunities to save, and record expenses without navigating complicated forms.


Built for the **Save More Money** track of the [Sarvam AI Year-End Hackathon](https://www.sarvam.ai/year-end-hackathon).


**Development status:** Building. The current Android release is available for hands-on testing while the team continues improving the project through 29 December 2026. The final hackathon submission is still pending.


[**Download Android APK (v0.5.0)**](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/download/v0.5.0/kuber-signed.apk) · [Release notes](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/tag/v0.5.0) · [Gateway status](https://kuber-assistant-gateway.onrender.com/healthz) · [Try Kuber](#try-kuber)


| 6 Sarvam AI products | 10 Indian languages + English | 8 financial tools | 502 reported automated checks |
| :---: | :---: | :---: | :---: |

## The problem


Managing money should not require financial expertise, spreadsheets or fluency in English.


Many students, working professionals and everyday Indian households know they need to save more but struggle to identify which expenses to reduce, how much they can realistically save, and whether upcoming bills will leave enough money for their goals. Traditional expense trackers record transactions and display charts; users still have to interpret the numbers and decide what to do next.


Kuber bridges that gap. It combines a local-first expense ledger with conversational financial intelligence, so a question such as **“How can I save ₹5,000 this month?”** can become a practical, category-level plan based on the user's own recorded spending.


The objective is not simply to make expense tracking faster. It is to make financial understanding more accessible and everyday saving more achievable.


## What makes Kuber different


- **Financial intelligence grounded in the user's records:** Instead of generic advice, Kuber uses verified budget, spending and obligation summaries to answer questions.

- **Voice-first expense management:** Describe several purchases in one sentence, review the generated drafts, and explicitly confirm them to save to the ledger.

- **Goal-based savings:** Identify eligible discretionary spending, calculate achievable reductions and disclose any gap to the requested target.

- **Indian-language accessibility:** Use the assistant and essential application workflows in English or ten Indian languages, with localized financial amounts, dates and categories.

- **Privacy by design:** The Personal ledger remains on the device. AI is opt-in; financial disclosure is purpose-bound and separately approved when needed.

- **Reliable financial calculations:** Local integer-paise arithmetic and validated tool calls keep important amounts independent of unchecked model output.


This is more than a chatbot attached to an expense tracker. Kuber connects natural-language interaction, real financial context, deterministic calculation and a user-controlled transaction workflow.


## Try Kuber


### Install the app


1. Open the [Android APK download](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/download/v0.5.0/kuber-signed.apk) on an Android phone.

2. Install the APK. Android may ask you to permit installation from your browser or file manager.

3. Add a few sample expenses, configure a monthly budget or record outstanding bills in the Personal ledger.

4. Tap the glowing AI button on the Personal dashboard, read the disclosure and opt in. No registration or manually issued access code is required.

5. Select a language and start a text or voice conversation.


The Personal ledger works offline. AI features require internet access and use a shared, limited gateway allowance.


### Try these examples


| Ask or say | What Kuber does |
| --- | --- |
| “How much of my budget have I used this month?” | Shows budget, spending, remaining amount, and category-level context when available. |
| “How can I save ₹5,000 this month?” | Computes a personalized savings projection from recorded spending, protecting excluded and obligated expenses. |
| “What about last month?” | Reuses the preceding savings target for a historical comparison when the follow-up is recognized. |
| “I spent ₹150 on lunch, ₹80 on transport and ₹30 on tea.” | Prepares separate editable expense drafts; saves only after explicit confirmation. |
| “Which bills are still unpaid?” | Summarizes outstanding amounts and shows locally stored bill names and actual due dates. |
| “What are my recurring expenses?” | Summarizes recurring commitments using the ledger. |


Use the microphone for speech input and **Listen** to hear a response. Transcripts can be edited before sending, and no financial write occurs merely because the assistant has recognized a purchase.


### New in the 0.5.1 source build

Prism and Dictate require the updated gateway and Android build `0.5.1+14`. The published download above is v0.5.0.

### Record one or more expenses

In an AI-enabled build, choose **Personal Home → Record Expenses** below the totals. Activate Kuber AI first if prompted. The shortcut opens **Smart Voice Entry**. Recording starts only after you choose **Record** and grant microphone access. Say the shop, amount and date for each purchase. **Stop** or the 25-second limit sends the clip to Dictate. Cancel before submission to discard it.

Review the transcript and each draft. You can correct individual merchants, dates, categories and amounts, or remove a purchase. Only **Save expense** or **Save expenses** writes to the Personal ledger, with an extra review for similar purchases. Blank expense and bill forms still offer **Smart Voice Entry**. The chat microphone is for transcribing a message.

### Financial Insights

Open **Financial Insights** from Kuber AI. Choose a topic or use **Send · 105B** to match a question to one. To take a general question to the regular assistant, choose **Open question in chat** when the chat composer is empty. Check the masked text and tap Send there. Opening the draft makes no request.

| Check | What you need |
| --- | --- |
| Budget or category | A monthly budget or a limit for the selected category. Spending comes from the ledger. |
| Spending trend | Spending in both previous completed months. |
| All unpaid bills | An outstanding bill or recurring commitment. |
| Purchase price | A monthly budget and a positive purchase price. An empty optional reserve means ₹0. The result compares spending with the budget and cannot establish a bank balance. |
| Potential savings | A positive total goal and a positive whole number of months. The monthly target rounds up to the nearest paisa. Comparing cuts requires eligible past spending. |

**Review** calculates locally. **Allow once · Prism** shares the reviewed summary. **Discuss with AI** requests a separate explanation. If the service declines a valid summary, the preview remains available until it expires or becomes stale.

### Demo and screenshots


The current public build can be tested using the APK above. A recorded end-to-end demo is planned for the final submission.


<!-- Before final submission, add the real demo URL and screenshots captured from the current app. Recommended: Personal dashboard, AI onboarding, budget breakdown, savings plan, editable expense draft and bill details. Use synthetic records and relative image paths. Do not use outdated mockups as proof of working features. -->


## From spending to saving


The savings engine uses the user's actual recorded activity, not an invented income or budget. It considers the current month through today, looks at older recorded months if necessary, and respects a specifically requested period. It never extrapolates a partial month into a full month.


For the local recommendation path, eligible categories are capped at a 20% reduction. Loan-managed expenses, bill-linked expenses, essential or unsupported categories, and categories excluded by the user are not selected for cuts.


### Illustrative example


Suppose a user recorded these expenses in a selected month and wants to reduce spending by ₹5,000:


| Category | Recorded spending | Possible reduction (20% cap) |
| --- | ---: | ---: |
| Dining | ₹6,500 | ₹1,300 |
| Shopping | ₹8,000 | ₹1,600 |
| Subscriptions | ₹2,500 | ₹500 |
| Entertainment | ₹4,000 | ₹800 |
| Other / protected spending | ₹11,400 | ₹0 |
| **Total** | **₹32,400** | **₹4,200** |


| Savings target | Suggested reduction | Projected spending | Remaining shortfall |
| ---: | ---: | ---: | ---: |
| ₹5,000 | ₹4,200 | ₹28,200 | ₹800 |


This is an illustrative calculation using the current local recommendation policy, not a claim about an actual user's finances or guaranteed savings. Kuber reports the shortfall instead of inventing an extra ₹800 in cuts. The ledger is not modified by a projection.


See the [local savings calculator](mobile/lib/assistant/savings_calculator.dart), [financial regression tests](mobile/test/assistant/assistant_finalization_test.dart) and [historical live provider walkthrough](#historical-sarvam-105b-savings-walkthrough).


## Powered by Sarvam AI


Six Sarvam products support conversation, voice entry and financial assessments. Kuber keeps ledger access, verification and writes on the phone.


| Sarvam product | What it enables in Kuber | Implementation |
| --- | --- | --- |
| **Sarvam 105B** (`sarvam-105b`) | Interpret financial questions, select validated tools, extract expense proposals and produce contextual financial responses. | [Chat route](proxy/src/routes/chat.ts) · [Tool definitions](proxy/src/tools.ts) · [Controller](mobile/lib/assistant/assistant_controller.dart) |
| **Saaras v4** (`saaras:v4`) | Turn spoken purchases and financial questions into editable text, including multilingual speech. | [Transcription route](proxy/src/routes/transcribe.ts) · [Voice controller](mobile/lib/assistant/assistant_voice.dart) |
| **Bulbul v4 Flash** (`bulbul:v4-flash`) | Read selected financial explanations and confirmations aloud in the response language. | [Speech route](proxy/src/routes/speak.ts) · [Voice service](proxy/src/services/bulbul.ts) |
| **Mayura v1** (`mayura:v1`) | Assist with eligible mixed-language or Romanized questions and localize eligible plain-language explanations. | [Translation route](proxy/src/routes/translate.ts) · [Controller](mobile/lib/assistant/assistant_controller.dart) |
| **Prism** (`sarvam-prism`) | Assess a reviewed summary, flag financial pressure and select a feasible action. Ask 105B to explain the result. | [Assessment route](proxy/src/routes/insights.ts) · [Local calculations](mobile/lib/assistant/insights.dart) |
| **Dictate** (`dictate-v1-2026-11-04`) | Turn one recording into up to ten independent expense drafts or one unpaid bill. | [Dictate route](proxy/src/routes/dictate.ts) · [Draft validation](mobile/lib/assistant/dictation.dart) |


### A practical voice-to-ledger journey


```mermaid

flowchart TD

    A["Speak or type a financial question"] --> B{"Voice input?"}

    B -->|Yes| C["Saaras v4: editable transcript"]

    B -->|No| D["Review text and send"]

    C --> D

    D --> E["Validated local intent / eligible Mayura translation"]

    E --> F{"Local answer or AI tool needed?"}

    F -->|AI needed| G["Sarvam 105B: validated financial tool call"]

    G --> H["Consent for requested financial context"]

    H --> I["Local ledger / deterministic calculation"]

    F -->|Local answer| I

    I --> J["Financial explanation or editable draft"]

    J --> K["Bulbul v4 Flash: optional speech playback"]

    J --> L{"Expense draft?"}

    L -->|Confirm and save| M["Atomic local ledger write"]

    L -->|Discard| N["No financial write"]

    R["Record Expenses"] --> T["Dictate with audio consent"]
    T --> U["Check each amount, merchant and date"]
    U --> L

```


The app uses local recognition or calculation when it can answer safely without a paid request. Mayura never replaces authoritative financial figures, dates or structured tool payloads. This design reduces unnecessary requests and makes important financial operations independently verifiable.


## Your money, in your language


Kuber supports **10 Indian languages plus English**, across the assistant and localized Personal application workflows.


| Language | Sarvam language code |
| --- | --- |
| हिन्दी — Hindi | `hi-IN` |
| বাংলা — Bengali | `bn-IN` |
| தமிழ் — Tamil | `ta-IN` |
| తెలుగు — Telugu | `te-IN` |
| मराठी — Marathi | `mr-IN` |
| ગુજરાતી — Gujarati | `gu-IN` |
| ಕನ್ನಡ — Kannada | `kn-IN` |
| മലയാളം — Malayalam | `ml-IN` |
| ਪੰਜਾਬੀ — Punjabi | `pa-IN` |
| ଓଡ଼ିଆ — Odia | `od-IN` |
| English | `en-IN` |


Speech language detection and reply language may be selected independently. Localized resources cover essential Personal and assistant screens, amounts, validation messages, dates, categories and accessible labels. Flutter uses `or_IN` for Odia. The gateway accepts `od-IN` and converts it to `or-IN` for Dictate.


All eleven languages have automated coverage, with live synthetic budget-tool routing and voice round-trip evidence across all eleven. Translation has targeted live probes and mocked locale coverage, not exhaustive live validation for every language pair.


See the [language verification matrix](#language-verification) and [localization tests](mobile/test/assistant/localization_polish_test.dart).


## Architecture


```mermaid

flowchart LR

    subgraph Phone["Android device · Flutter"]

        UI["Personal dashboard and assistant"]

        C["Assistant controller"]

        L["Local Drift v8 ledger"]

        D["Financial tools and savings arithmetic"]

        H["Secure activation and conversation history"]

        UI --> C

        C --> D

        D --> L

        C --> H

        C -->|Confirmed expense batch| L

    end

    C -->|Authenticated HTTPS: masked text and approved summaries| P["Node.js / Express gateway · Render"]

    P --> Q["Upstash Redis: daily quota counters"]

    P --> S["Sarvam 105B"]

    P --> STT["Saaras v4"]

    P --> TTS["Bulbul v4 Flash"]

    P --> TR["Mayura v1"]

    P --> PR["Prism"]
    P --> DI["Dictate"]

```


| Layer | Technology / responsibility |
| --- | --- |
| Mobile | Flutter, Dart, Material UI, Carbon & Ice design |
| Local data | Drift / SQLite, integer-paise ledger, local projections |
| Gateway | Node.js, TypeScript, Express, Zod validation |
| Deployment | Render HTTPS service |
| Quotas | Upstash Redis with installation, operation and global limits |
| AI | Sarvam REST APIs |
| Distribution | Signed Android APK, checksum-verified update manifest on GitHub Releases |


### Financial tools


The [gateway tool definitions](proxy/src/tools.ts), [argument validators](mobile/lib/assistant/assistant_tools.dart) and [Personal dispatcher](mobile/lib/assistant/assistant_ledger.dart) define eight tools:


| Financial capability | Tool |
| --- | --- |
| Monthly spending summary | `get_month_summary` |
| Category breakdown | `get_category_breakdown` |
| Budget status | `get_budget_status` |
| Outstanding bills | `get_outstanding_summary` |
| Recurring commitments | `get_recurring_summary` |
| Month comparison | `compare_months` |
| Editable expense proposal | `propose_expenses` |
| Savings proposal | `propose_savings` |


Tool drafts and financial reads cannot directly modify the ledger. Explicit confirmation invokes the existing [atomic Personal ledger write path](mobile/lib/ledger.dart), with idempotent operation identifiers and interrupted-save recovery.


### Gateway API


| Endpoint | Purpose |
| --- | --- |
| `GET /healthz` | Gateway health status |
| `POST /api/v1/session` | Issue a short-lived installation-scoped bearer |
| `POST /api/v1/chat` | Validated chat and financial tool round trips |
| `POST /api/v1/transcribe` | Transcribe validated mono PCM WAV audio, up to 25 seconds |
| `POST /api/v1/speak` | Synthesize selected text, up to 1,000 characters |
| `POST /api/v1/translate` | Translate eligible plain text, up to 1,000 characters |
| `POST /api/v1/insights/intent` | Match a masked question and language to an assessment topic |
| `POST /api/v1/insights/assess` | Assess an approved local snapshot with Prism |
| `POST /api/v1/insights/discuss` | Explain a validated assessment or answer a follow-up with 105B |
| `POST /api/v1/dictate` | Prepare editable expense or bill drafts from a WAV recording up to 25 seconds |
| `POST /api/v1/revoke` | Revoke a session |


Chat is bounded to 16 messages, a 16 KiB JSON body, three tool rounds, five tool calls, and a 75-second turn deadline. Recording requests are limited to a 2 MiB multipart body. All models are pinned server-side; there are no automatic paid provider retries.


See [gateway source](proxy/src/server.ts), [model configuration](proxy/src/config.ts) and [provider transport](proxy/src/sarvam.ts).


## Privacy, accuracy and user control


Financial information is personal. Kuber is designed around keeping the ledger on the user's device.


- AI activation is optional and uses an anonymous installation-specific identity rather than asking users to register or enter a shared code.

- Session credentials are held in secure local storage, renewed on demand and revocable. Each bearer lasts 15 minutes.

- The gateway requests only the financial summaries needed for the current turn, after separate approval where required. Raw ledger rows and private bill details are kept out of those requests.

- Sarvam may retain submitted audio, questions and summaries and use them for training. Review the disclosure before sharing.

- Sensitive text is masked; the app asks the user to review when masking changes their message.

- Conversation history is kept locally (up to 20 completed exchanges within 64 KiB), with pending-draft retention. Prior conversations and audio are not automatically uploaded with a new question.

- Expense drafts can be edited, confirmed or discarded. A receipt is displayed only after the local save succeeds.

- Amounts are calculated in integer paise; model proposals and recaps are checked against authoritative local values.

- API keys and Redis credentials remain server-side. Redis persists daily request counts, and the deployed gateway requires its production quota configuration.

- Disabling AI or clearing its history does not delete the Personal ledger.


See [device authentication](mobile/lib/assistant/assistant_device.dart), [history](mobile/lib/assistant/assistant_history.dart), [gateway authentication](proxy/src/auth.ts), [quota enforcement](proxy/src/quota.ts) and [security tests](proxy/test/security.test.ts).


Kuber helps users understand their own spending and explore possible budget adjustments. Its savings estimates are not guarantees or regulated investment recommendations.


## Developer setup


### Run Flutter on Android


Requires Flutter 3.47 or newer, a compatible Dart 3.x version (at least 3.13), and an Android device or emulator. The recorded verification used Flutter 3.50.3 and Dart 3.14.3.


```sh

git clone https://github.com/CodeWithAnkan/Kuber-Hackathon.git

cd Kuber-Hackathon/mobile

flutter pub get --enforce-lockfile

flutter devices

flutter run -d DEVICE_ID --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://kuber-assistant-gateway.onrender.com --dart-define=UPDATE_CHECK_URL=https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json

```


Replace `DEVICE_ID` with the identifier listed by `flutter devices`. The flags enable the assistant entry point; the user still needs to opt in.


### Build the universal Android APK

From `mobile/`, use the standard Flutter entry point and the hosted gateway for the distribution build. The app takes its version and build number from `pubspec.yaml`. Configure Android signing first.

```sh
flutter build apk --release --no-pub --target=lib/main.dart --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://kuber-assistant-gateway.onrender.com --dart-define=UPDATE_CHECK_URL=https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json
```

The universal APK is written to `build/app/outputs/flutter-apk/app-release.apk`. The separate phone test below uses a local HTTPS gateway.

### Run the gateway


Requires Node.js 22.20.0 or newer. The public HTTPS gateway can be used for testing without building your own server, subject to its shared allowance.


```sh

cd proxy

npm ci

npm run build

npm start

```


Before starting, configure environment variables in your shell or hosting provider using [proxy/.env.example](proxy/.env.example). Do not commit actual credentials. For live requests, configure your own Sarvam API key and the required Upstash REST URL and token. Set the global daily quota above zero only when intentional live usage is desired.


Deploy the matching gateway using an HTTPS host; the mobile configuration validates the gateway URL and requires HTTPS. The server listens on the configured `PORT` (default 8080). Check the deployment via `GET /healthz`.


See [proxy documentation](proxy/README.md) for gateway details.


The gateway defaults to 50 Prism assessments and 20 Dictate attempts per UTC day. Set `DAILY_PRISM_LIMIT` and `DAILY_DICTATE_LIMIT` to adjust these caps. Intent and discussion use the chat allowance. Global and installation limits also apply.

### Test the full AI flow on your phone before deploying

Use the signed local test APK in `mobile/build/phone-test/app-local.apk` with the gateway running on your computer. The phone reaches it over HTTPS through Android Debug Bridge. **Get Started** creates the usual anonymous installation session. The local test APK includes the public certificate for this computer's gateway.

Run `npm --prefix proxy run build` from the repository root, followed by `node proxy/phone-test.mjs prepare`. Preparation needs a JDK `keytool` on PATH and writes a 30-day certificate and its private files under the ignored `proxy/build/phone-test/` directory.

After installing Flutter dependencies, from `mobile/`, build with the public certificate and the test entry point. This command overwrites the usual release output. Copy the test APK separately and rebuild from `lib/main.dart` with the hosted gateway for distribution.

```powershell
$cert = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path '../proxy/build/phone-test/gateway.pem')))
flutter build apk --release --no-pub --target=tool/phone_test.dart --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://127.0.0.1:8443 "--dart-define=KUBER_PHONE_TEST_CERT=$cert"
New-Item -ItemType Directory -Force build/phone-test
Copy-Item build/app/outputs/flutter-apk/app-release.apk build/phone-test/app-local.apk
```

From the repository root, start the gateway with your existing server key in `proxy/.env`. The live command enables up to 24 Sarvam provider attempts for this local process. Use a test ledger and synthetic audio.

```powershell
node --env-file=proxy/.env proxy/phone-test.mjs live
```

In another terminal, connect the phone with Android debugging enabled. Run these commands. If you have several devices connected, choose the target using `adb -s DEVICE_ID`.

```powershell
adb reverse tcp:8443 tcp:8443
adb install -r mobile/build/phone-test/app-local.apk
```

Open Kuber and activate AI from Personal Home. Add a test budget and spending, then check **Financial Insights → Budget → Review → Allow once · Prism → Discuss with AI**. Try a category with a limit and a purchase with a price. From **Record Expenses**, say two synthetic purchases with different shops and dates. Check the drafts, edit one, save and verify both in the ledger. The chat composer, microphone and **Listen** also use this local gateway. To check Mayura, send a mixed-language question that triggers the optional translation hint.

Stop the gateway with Ctrl+C after testing. This local process uses in-memory limits which reset on restart. Use `node proxy/phone-test.mjs serve` to verify the connection with provider calls disabled.

## Verification


**Reported local verification as of 27 December 2026:**


| Verification | Result |
| --- | --- |
| Flutter regression tests, including localization polish | 384 passed |
| Gateway automated tests | 95 passed |
| Offline release automation checks | 23 passed |
| **Total automated checks** | **502 passed** |
| Flutter static analysis | Passed |
| TypeScript typecheck and gateway build | Passed |
| Android source version | 0.5.1, build 14 |
| Signed local phone test, build 13 | Developer verified the AI workflow against the local gateway before the version bump |
| GitHub public manifest and signed APK | Download and integrity checks passed |


These counts come from recorded local development and release checks. They are not all live AI-provider requests. The developer reported successful hands-on testing of the current build; comprehensive physical-device acceptance across all languages, native pronunciation, accessibility settings and production quota/restart behavior still require broader verification.


### Reproduce offline checks


Gateway tests use synthetic fixtures and mocked provider responses; the commands below do not require a live Sarvam key.


```sh

cd proxy

npm ci

npm run typecheck

npm test

```


From the repository root:


```sh

cd mobile

flutter pub get --enforce-lockfile

flutter analyze --no-pub lib test

flutter test --no-pub --concurrency=2 --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://kuber-assistant-gateway.onrender.com --dart-define=UPDATE_CHECK_URL=https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json

```


To run offline release checks on Windows, from the root:


```powershell

.\scripts\Test-KuberRelease.ps1

```


| What is verified | Source |
| --- | --- |
| Consent, tool calls, numeric accuracy, savings and local draft confirmation | [Round-trip tests](mobile/test/assistant/assistant_roundtrip_test.dart) · [Financial finalization tests](mobile/test/assistant/assistant_finalization_test.dart) |
| Onboarding, voice lifecycle and interactive cards | [Assistant screen tests](mobile/test/assistant/assistant_screen_test.dart) · [Voice tests](mobile/test/assistant/assistant_voice_test.dart) |
| Multilingual UI, categories, localized numbers and narrow layouts | [Essential localization](mobile/test/assistant/essential_localization_test.dart) · [Localization polish](mobile/test/assistant/localization_polish_test.dart) |
| Authentication, quota limits, malformed input and translation | [Gateway tests](proxy/test/) |
| Financial assessments, conditional inputs and voice draft confirmation | [Insights tests](mobile/test/assistant/insights_test.dart) · [Dictate tests](mobile/test/assistant/dictation_test.dart) · [Gateway checks](proxy/test/insights.test.ts) |
| Release manifest and signature validation | [Release checks](scripts/Test-KuberRelease.ps1) · [Release script](scripts/Publish-KuberRelease.ps1) |


### Current Android release


| Item | Value |
| --- | --- |
| Version | v0.5.0 |
| Build code | 13 |
| Application ID | `com.kuberai.mobile.dev.hackathon` |
| Personal ledger schema | Drift v8 |
| APK | [kuber-signed.apk](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/download/v0.5.0/kuber-signed.apk) |
| Update manifest | [latest.json](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json) |
| APK SHA-256 | `74cc52d58b271554c88e20b9b30d8c4bc51a30230b31f53d14fe63fd6e01dbd3` |


In-app update checks use GitHub Releases. Android installation remains user-controlled and the updater verifies the APK's expected SHA-256 before proceeding.


## Hackathon progress


This project is under active development. The APK is an available testing milestone, **not the final hackathon submission**.


| Date | Status | Progress |
| --- | --- | --- |
| 25 December | Completed | Secure gateway, authenticated Sarvam 105B and Saaras, initial financial contracts and live synthetic checks; AI frontend and speech work started. |
| 26 December | Completed testing milestone | Anonymous activation, local history, financial consent and dispatch, voice integration, fourth Sarvam product (Mayura), ten Indian languages plus English, editable/confirmable expense drafts, localized UI and signed v0.5.0 APK. |
| 27 December | Tested locally | Financial Insights with Prism, follow-up questions with 105B and editable Dictate proposals in eleven languages. The developer completed a local Android walkthrough. |
| 28–29 December | Planned | Continue physical-device testing, multilingual evaluation, financial edge-case improvements, UI refinements, demo preparation and final submission documentation. |


[View development commits](https://github.com/CodeWithAnkan/Kuber-Hackathon/commits/main/) · [View published releases](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases)


Planned items will be marked complete only as they are delivered and verified.


## Team


- **Ankan Chatterjee — Member A:** Gateway and backend, deployment, authentication, financial tools and calculations, Sarvam integrations, final integration, localization and release engineering.

- **Ayush — Member B:** Day 2 conversation UI and controller integration, financial consent previews, result cards, voice recording and playback, editable transcripts and history controls.


Built for the [Sarvam AI Year-End Hackathon](https://www.sarvam.ai/year-end-hackathon), **Save More Money** track.


## Evaluation evidence


The following sections make the project's evidence easy to find without requiring readers to inspect the entire repository.


| Project-score area | Where to evaluate Kuber |
| --- | --- |
| Working end-to-end experience | [Install and try the APK](#try-kuber), [voice-to-ledger workflow](#a-practical-voice-to-ledger-journey), [verification](#verification) |
| Meaningful Sarvam integration | [Six products and source implementations](#powered-by-sarvam-ai), [live provider evidence](#day-1-provider-checks) |
| Real-world usefulness | [The problem](#the-problem), [savings example](#from-spending-to-saving), [financial tools](#financial-tools) |
| Original approach | [What makes Kuber different](#what-makes-kuber-different), [language accessibility](#your-money-in-your-language), [privacy and accuracy](#privacy-accuracy-and-user-control) |
| User experience and polish | [Installation](#try-kuber), [locale verification](#language-verification), [developer setup](#developer-setup), [release verification](#current-android-release) |


## Language verification

Synthetic live checks through a local gateway covered Prism assessments, 105B explanations and Dictate in all eleven languages. Voice tests checked independent amounts, dates and merchants. Tamil and Kannada required rephrasing for some bulk entries, and a Punjabi bill needed clearer future wording. Users can correct recognized details before saving. The phone keeps financial amounts in integer paise and translates eligible plain-language explanations separately.


Reported synthetic and local verification: **L** = local automated checks, **M** = mocked HTTP, **S** = prior live synthetic check, **P** = earlier synthetic voice or translation check. No cell establishes comprehensive physical-device acceptance.


| Language | Typed | STT | Mayura | Budget / category | Savings | Draft / save | Unpaid bills | Speech | Essential UI | Redirect |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| English | S, M | P | M, S target | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Hindi | S, M | P | M | S, L / M, L | L | S, L / L | M, L | P, L | L | L |
| Bengali | S, M | P | M, S source | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Tamil | S, M | P | M, P target | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Telugu | S, M | P | M | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Marathi | S, M | P | M | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Gujarati | S, M | P | M | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Kannada | S, M | P | M | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Malayalam | S, M | P | M | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Punjabi | S, M | P | M | S, L / M, L | L | L / L | M, L | P, L | L | L |
| Odia | S, M | P | M | S, L / M, L | L | L / L | M, L | P, L | L | L |


- All eleven live synthetic current-month budget questions returned the expected budget tool and month. This verifies routing; the financial arithmetic and local writes were tested separately.

- A Hindi bus purchase generated a transport proposal for 4,700 paise. Persistence was verified locally rather than through paid provider requests.

- Mayura live checks included Bengali-English mixed input and English-to-Tamil translation. Additional languages have mocked coverage.

- Prior synthetic Bulbul-to-Saaras round trips returned transcripts with the expected amount in every locale. Accent quality, physical microphone accuracy and native wording require human evaluation.

- Local checks include multilingual historical savings follow-ups, validation, label round-trips, date pickers, budget entry, bills, 320-pixel and 360-pixel layouts, and translation completeness.


## Historical technical evidence


The following appendix preserves the original Day 1 provider evidence from 25 December. These were earlier synthetic engineering experiments, not a representation of the current local recommendation policy or current deployed authentication flow.


## Day 1 provider checks


**Ankan Chatterjee · Member A · 25 December 2026**


Ankan built the authenticated gateway, integrated Sarvam 105B and Saaras v4, defined eight financial tool contracts and implemented the local savings calculator.


| What was tested | Result | Evidence |
| --- | --- | --- |
| Sarvam 105B · live | 3 successful calls, 2 tool requests, 1 final answer | [Follow the conversation](#historical-sarvam-105b-savings-walkthrough) |
| Savings arithmetic · local Dart | 4 category cuts, 9 of 9 amounts matched, no fallback | [Check the numbers](#how-the-four-cuts-add-up) |
| Saaras v4 · live | 5.825 seconds of English speech, HTTP 200, transcript matched | [Inspect the speech test](#saaras-v4-speech-to-text) |
| Hindi and Bengali · live | 4 transcriptions, 14 verified conversations, all 8 tools in each language | [See multilingual results](#hindi-and-bengali) |
| Gateway and Flutter · offline | 52 gateway tests and 23 Flutter assistant tests passed | [Run the checks](#reproduce-offline-checks) |


The English savings walkthrough explicitly named two tools. The Hindi and Bengali checks used natural requests with synthetic inputs through the local authenticated gateway.


## Historical Sarvam 105B savings walkthrough


### The request


This earlier tool-driven synthetic experiment used different proposed reductions from the current local 20% recommendation path. It verifies tool calling, exact arithmetic and recap validation, rather than promising the same savings in v0.5.0.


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


At the time of this Day 1 experiment the route accepted English, Hindi, Bengali and automatic detection. The current implementation accepts all eleven listed language codes and automatic detection.


</details>


### Hindi and Bengali


The [Flutter transport](mobile/lib/assistant/assistant_transport.dart) returns editable text. Chat is a separate request after review. These historical tests checked Devanagari and Bengali digits and preserved the original transcript in the client. The reply language is selected independently of speech detection.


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
