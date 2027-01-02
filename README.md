# Kuber — Make Every Rupee Count.
<p align="center">
  <img src="assets/kuber-wordmark.png" alt="Kuber logo" />
</p>

<p align="center">
  <strong>Your money. Your language. A clearer way to save.</strong><br/>
  An AI-powered, multilingual personal finance assistant built for everyday India.
</p>

<p align="center">
  <a href="https://www.sarvam.ai/year-end-hackathon"><img src="https://img.shields.io/badge/Sarvam%20AI%20Year--End%20Hackathon-Save%20More%20Money-6945b8" alt="Sarvam AI Year-End Hackathon"/></a>
  <img src="https://img.shields.io/badge/Android-v0.7.1-3DDC84" alt="Android v0.7.1"/>
  <img src="https://img.shields.io/badge/Languages-11-orange" alt="11 languages"/>
  <img src="https://img.shields.io/badge/Sarvam%20AI-11%20integrations-5B42B9" alt="Eleven Sarvam integrations in source"/>
</p>

> **Tracking tells you where your money went. Kuber helps you decide what to do next.**

Kuber turns everyday financial records into practical, understandable actions. Ask where your money is going, find realistic ways to save, understand upcoming bills, or record several purchases in one natural voice entry — in the language you are comfortable using.

Built for the **Save More Money** track of the [Sarvam AI Year-End Hackathon](https://www.sarvam.ai/year-end-hackathon).

<p align="center">
  <a href="https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/kuber-signed-v0.7.1.apk"><strong>⬇ Download the latest published Android APK</strong></a>
  &nbsp;·&nbsp;
  <a href="https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest">Release notes</a>
  &nbsp;·&nbsp;
  <a href="https://kuber-assistant-gateway.onrender.com/healthz">Gateway status</a>
</p>

---

## What's new in Kuber 0.7.1

- **Record Expenses** on Personal Home shows how **Sarvam Dictate** turns one recording into editable drafts. The microphone responds to speech and a countdown shows the time left. Tap **Stop** to submit, or **Cancel** to discard before the 25-second limit. Review each draft before saving.
- **Kuber Assistant** introduces **Sarvam 105B** for financial questions, **Saaras v4** for editable transcripts, **Bulbul v4 Flash** for reading replies aloud and **Mayura v1** for translation. Choosing a reply language does not itself translate a message. The translation indicator appears only during a translation request.
- **Listen** lets you expand the speech preview before approving playback. After the audio loads, follow the waveform, seek, pause, resume or stop.

Open **Kuber AI** from Personal Home to find eight destinations in one animated launcher. Six redesigned experiences give Kuber Assistant, Financial Insights, Deep Financial Analysis, Savings Coach, Savings Planner and Learn with Kuber their own screens. Smart Voice Entry and Smart Document Capture are one tap away. The launcher respects Android’s reduced motion setting.

All **eleven Sarvam integrations** are included. Lessons play offline. Live AI features require a connection and available gateway quota.

## Why Kuber?

Most expense trackers show charts and totals. The difficult part comes next: understanding what those numbers mean and deciding what can realistically change.

Kuber connects a private, on-device financial ledger to conversational AI and deterministic financial calculations. Instead of generic tips, it can use approved summaries of your own spending to help answer questions such as:

- *Can I save ₹5,000 this month?*
- *Which category is eating into my budget?*
- *What bills do I still need to pay?*
- *Can I afford this purchase without crossing my budget?*
- *I bought groceries, had lunch and paid for transport — can you record all three?*

The goal is to make financial awareness useful, accessible and actionable — not another spreadsheet to maintain.

## What you can do with Kuber

### 1. Turn spending into a savings plan

- Get a clear monthly budget summary: budget, spent and remaining.
- Use **Financial Insights** to compare two completed months. When only the current and previous months have comparable data, Prism shows a labelled month-to-date comparison with both date ranges.
- Set a savings target and duration to calculate the monthly amount required.
- Identify eligible discretionary spending and see possible reductions.
- See a shortfall when the requested target is not supported by available spending data — Kuber does not invent savings.
- Check how much budget a proposed purchase would leave after bills and your savings reserve. Budget headroom alone cannot establish how much cash you have.

### 2. Record expenses naturally with Dictate

Choose **Smart Voice Entry** in the Kuber AI launcher. Describe one purchase or several in a single recording. Kuber turns the recording into separate expense drafts with merchant, amount, date and category.

- Include different dates in one recording, even when you mix languages. For example, say “I spent ₹450 on groceries yesterday and ₹120 on tea today.”
- Edit each merchant, amount, date or category independently.
- Remove an item without re-recording everything.
- Review the complete draft and total before saving.
- Nothing enters the ledger until you explicitly confirm.

### 3. Ask questions in your language

Ask **Kuber Assistant** by text or voice, or continue a Prism assessment with Sarvam 105B. Try “Should I spend less on shopping?” after checking a category budget. Kuber uses the approved context to suggest trade-offs and calculates the amount left and percentage used on your phone. You can also review a transcript before sending it or listen to selected replies.

Kuber supports **English and ten Indian languages** across its multilingual assistant experience.

### 4. Review a receipt or compare savings strategies

Choose either service directly from the Kuber AI launcher.

- **Smart Document Capture** lets you review a camera photo, a gallery image or the first page of a PDF before upload. Check the extracted fields and confidence warnings, choose expense or bill, then edit and confirm. Only the reviewed total enters the ledger. Refunds and transfers flagged during review are blocked.
- **Deep Financial Analysis** uses discretionary expenses from the last completed month. Check which categories count, how many expenses qualify and how much you spent. If records are missing, add a historical expense. Approve the summary to compare two Token Factory strategies. Kuber checks both locally and shows the projected savings and any shortfall against your goal.

### 5. Learn, practise and track savings

These three destinations work independently of your ledger.

- **Learn with Kuber** plays a 24-second example offline in [English](mobile/assets/lesson/en-IN.mp4), [Hindi](mobile/assets/lesson/hi-IN.mp4) or [Bengali](mobile/assets/lesson/bn-IN.mp4). Both translated tracks came from one Sarvam Content Studio job. We corrected the spoken fee in each dub to match ₹50 × 3 = ₹150.
- **Savings Coach** lets you discuss a goal in a live, two-way call with Sarvam Voice Agents. Start a call, grant microphone access and talk through your options. You can mute the microphone or end the session at any time.
- **Savings Planner** previews a seven-day challenge. Approve the Markdown export, save it, copy the prompt and open Indus Cowork externally. Kuber leaves attachment and submission to you. A direct Cowork run produced a sample workbook. A separate run invoked the published `kuber-savings-challenge` skill with its bundled ₹500 demo brief and produced an editable tracker. For a different goal, check which brief Cowork uses before relying on the result.

The app creates the brief on the phone. Only attach the file after reviewing the goal and protected expenses. Keep the returned workbook separate from the ledger.

## Repository Architecture

[![Architecture diagram of codewithankan/kuber-hackathon](https://gitdiagram.com/codewithankan/kuber-hackathon/diagram.png)](https://gitdiagram.com/codewithankan/kuber-hackathon?utm_source=readme&utm_medium=picture)

## See how Kuber works

### 1. AI architecture

Kuber keeps personal financial data and deterministic calculations on the phone. The gateway securely brokers only the AI requests and approved context needed for each task.

```mermaid
flowchart LR
    subgraph DEVICE["Android device · Flutter"]
        UI["Kuber UI"]
        AC["Assistant controller"]
        CONSENT["Consent & privacy gate"]
        TOOLS["Validated financial tools"]
        LEDGER[("Local Drift / SQLite ledger")]
        UI --> AC
        AC --> TOOLS
        TOOLS <--> LEDGER
        AC --> CONSENT
    end

    CONSENT -->|"Approved context · HTTPS"| GW

    subgraph CLOUD["Kuber gateway · Node.js / Express"]
        GW["Authentication & validation"]
        LIMITS["Rate limits"]
        REDIS[("Upstash Redis")]
        ROUTER["Provider router"]
        GW --> LIMITS
        LIMITS <--> REDIS
        LIMITS --> ROUTER
    end

    subgraph SARVAM["Sarvam AI services"]
        CHAT["Sarvam 105B · Chat & tools"]
        STT["Saaras v4 · Transcription"]
        TTS["Bulbul v4 Flash · Speech"]
        TRANS["Mayura v1 · Translation"]
        PRISM["Prism · Financial assessment"]
        DICTATE["Dictate · Structured expense drafts"]
        DOC["Document AI · Receipt and invoice fields"]
        SPECIALIST["Token Factory · Savings options"]
        COACH["Voice Agents · Signed call"]
    end

    ROUTER --> CHAT
    ROUTER --> STT
    ROUTER --> TTS
    ROUTER --> TRANS
    ROUTER --> PRISM
    ROUTER --> DICTATE
    ROUTER --> DOC
    ROUTER --> SPECIALIST
    ROUTER -->|"Short-lived call ticket"| COACH
    UI <-->|"Consented audio via Web SDK"| COACH
    LESSON["Bundled Content Studio videos"] --> UI
    UI -->|"User exports and attaches brief"| COWORK["Indus Cowork"]
    DOC -->|"Fields for review"| AC
    SPECIALIST -->|"Candidates for local validation"| AC

    CHAT -->|"Validated answer / tool request"| AC
    PRISM -->|"Assessment result"| AC
    DICTATE -->|"Editable expense proposals"| AC
    STT -->|"Editable transcript"| AC
    TTS -->|"Audio response"| UI
    TRANS -->|"Translated text"| AC
```

### 2. AI question-to-insight flow

A normal assistant question and a structured Prism assessment take different paths. Both rely on the user's approved financial context; the model never gets direct database access.

```mermaid
flowchart TD
    Q["User asks a financial question"] --> LANG{"Mixed-language input?"}
    LANG -->|"Yes, when eligible"| MAYURA["Mayura translation"]
    LANG -->|"No"| INTENT["Resolve question intent"]
    MAYURA --> INTENT

    INTENT --> PATH{"Which experience?"}
    PATH -->|"Conversation"| CHAT["Authenticated gateway → Sarvam 105B"]
    CHAT --> TOOL{"Validated financial tool needed?"}
    TOOL -->|"Yes"| LOCAL["Flutter reads approved local ledger data"]
    LOCAL --> CHAT
    TOOL -->|"No"| ANSWER["Generate contextual answer"]
    CHAT --> ANSWER

    PATH -->|"Financial Insights"| SNAP["Calculate and preview local assessment inputs"]
    SNAP --> APPROVE["User approves sharing once"]
    APPROVE --> PRISM["Prism assesses approved summary"]
    PRISM --> EXPLAIN["105B explains result / follow-up"]

    ANSWER --> SPEECH{"Listen to response?"}
    EXPLAIN --> SPEECH
    SPEECH -->|"Yes"| BULBUL["Bulbul v4 Flash"]
    SPEECH -->|"No"| DISPLAY["Show response"]
    BULBUL --> DISPLAY
```

### 3. Dictate: voice-to-ledger flow

Dictate turns one recording into separate expense drafts. The user can correct every item and nothing is saved until confirmation.

```mermaid
flowchart TD
    START["Personal Home → Record Expenses"] --> PERMISSION["Microphone permission & recording consent"]
    PERMISSION --> RECORD["Record one or multiple purchases"]
    RECORD --> UPLOAD["Secure upload to Kuber gateway"]
    UPLOAD --> DICTATE["Sarvam Dictate structures the recording"]
    DICTATE --> VALIDATE["Validate amounts, dates, merchants & categories"]
    VALIDATE --> DRAFTS["Show independent editable expense drafts"]
    DRAFTS --> REVIEW["User edits or removes individual items"]
    REVIEW --> CONFIRM{"Explicitly confirm save?"}
    CONFIRM -->|"Yes"| ATOMIC["Atomic local ledger write"]
    CONFIRM -->|"No"| DISCARD["Discard drafts · no ledger change"]
    ATOMIC --> RECEIPT["Show saved confirmation"]
```

## Sarvam integrations

| Sarvam product | Role in Kuber |
|---|---|
| **Sarvam 105B** | Understands financial questions, selects validated tools, explains assessments and supports follow-ups. |
| **Saaras v4** | Transcribes spoken questions and voice input into editable text. |
| **Bulbul v4 Flash** | Reads selected responses and confirmations aloud. |
| **Mayura v1** | Supports eligible translation and mixed-language experiences. |
| **Sarvam Prism** | Assesses approved financial summaries and helps surface financial pressure and possible actions. |
| **Sarvam Dictate** | Converts a voice recording into structured, editable expense or bill drafts. |
| **Document AI** | Extracts receipt and invoice details for review before saving. |
| **Token Factory** | Runs a server-selected specialist model to propose two savings strategies. |
| **Voice Agents** | Runs the savings coach through a signed Web SDK session. |
| **Content Studio** | Supplies the Hindi and Bengali dubs bundled with the app. |
| **Indus Cowork** | Creates an editable tracker in an external workspace after user approval. |

### How each Sarvam integration works

Follow the data through Kuber’s eleven Sarvam integrations. These animated architecture diagrams illustrate the implemented workflows using synthetic examples; they are not recordings of live provider calls.

#### Sarvam 105B — Grounded financial conversation

![Sarvam 105B: Ask about money → 105B + tools → Verified totals → Render answer](assets/sarvam-flows/sarvam-105b.gif)

Model requests tools; Kuber validates, computes and controls ledger access.

#### Saaras v4 — Speak a question instead of typing

![Saaras v4: Record speech → Validate audio → Transcribe → Review & send](assets/sarvam-flows/saaras-v4.gif)

Transcription does not write to the ledger. Sending to chat is a separate action.

#### Bulbul v4 Flash — Hear financial guidance in your language

![Bulbul v4 Flash: Select answer → Send speech text → Synthesize speech → Play response](assets/sarvam-flows/bulbul-v4-flash.gif)

Only selected speech text goes to synthesis; authoritative numbers stay local.

#### Mayura v1 — Bridge mixed-language conversations

![Mayura v1: Mixed input → Guard the text → Translate → Use translated text](assets/sarvam-flows/mayura-v1.gif)

Financial amounts, dates and structured tool payloads stay outside translation.

#### Sarvam Prism — Turn financial context into assessments

![Sarvam Prism: Preview snapshot → Route request → Assess options → Review insights](assets/sarvam-flows/prism.gif)

Local calculations remain authoritative; the follow-up explanation uses 105B.

#### Sarvam Dictate — One recording, multiple editable entries

![Sarvam Dictate: Record expenses → Dictate → Review drafts → Confirm & save](assets/sarvam-flows/dictate.gif)

Each draft is editable; no expense is recorded until explicit confirmation.

#### Document AI — From receipt or invoice to a reviewed entry

![Document AI: Preview receipt → Extract fields → Review details → Confirm entry](assets/sarvam-flows/document-ai.gif)

No automatic posting. Flagged refunds and internal transfers are blocked.

#### Token Factory — Compare two financial strategies

![Token Factory: Set savings goal → Specialist model → Validate scenarios → Compare options](assets/sarvam-flows/token-factory.gif)

The server selects the specialist model; Kuber validates its proposed figures.

#### Voice Agents — Talk to the Kuber Savings Coach

![Voice Agents: Open coach → Signed ticket → Live conversation → End session](assets/sarvam-flows/voice-agents.gif)

The coach does not access Kuber’s ledger or accounts.

#### Content Studio — Dub once, learn offline in the app

![Content Studio: Original lesson → Dub lesson → Review & bundle → Learn with Kuber](assets/sarvam-flows/content-studio.gif)

Content Studio runs during production of the lessons, not on each playback.

#### Indus Cowork — Export a practical seven-day savings challenge

![Indus Cowork: Preview challenge → Export brief → Cowork skill → Editable tracker](assets/sarvam-flows/indus-cowork.gif)

User controls the handoff. The published skill demo used its bundled brief.

### Eleven supported languages

| Language | Code | Language | Code |
|---|---|---|---|
| English | `en-IN` | Hindi | `hi-IN` |
| Bengali | `bn-IN` | Tamil | `ta-IN` |
| Telugu | `te-IN` | Kannada | `kn-IN` |
| Malayalam | `ml-IN` | Marathi | `mr-IN` |
| Gujarati | `gu-IN` | Punjabi | `pa-IN` |
| Odia | `od-IN` | | |

Language support spans the assistant and key localized application workflows. Users can review and correct recognized speech before it is used.

## Built for trust, not just conversation

Financial software must get the numbers and the user's control right.

- **Local-first ledger:** Personal financial records are stored on the device using Drift/SQLite.
- **Deterministic calculations:** Authoritative amounts use integer paise and are calculated locally — not invented by a language model.
- **Explicit consent:** Sharing a financial summary with Sarvam requires a separate user action.
- **No silent writes:** Expense proposals remain drafts until the user confirms them.
- **Minimal disclosure:** The gateway receives only the context needed for the requested AI operation, subject to the app's consent flow.
- **Protected credentials:** Provider API keys and Redis credentials stay on the server; installation credentials are stored securely on-device.
- **User control:** Users can edit or discard drafts and disable AI without deleting their local ledger.

AI-generated explanations are suggestions, not a substitute for checking important financial decisions. Sarvam may retain submitted data according to its policies; review the in-app disclosure before sharing.

## Technology

| Layer | Technology |
|---|---|
| Android application | Flutter, Dart |
| Local financial data | Drift, SQLite |
| Financial logic | Local deterministic calculations, integer paise |
| AI gateway | Node.js, TypeScript, Express, Zod |
| Quotas | Upstash Redis |
| AI capabilities | Sarvam AI APIs |
| Distribution | Signed universal Android APK and GitHub Releases |

The mobile app owns the ledger, financial tools, validation and confirmation flow. The gateway authenticates requests, enforces limits, validates payloads and routes requests to the selected Sarvam service.

## Try Kuber

1. Install the signed APK for your test build or download the [latest published Android APK](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/download/v0.7.1/kuber-signed-v0.7.1.apk).
2. Add a few sample expenses, a monthly budget and (optionally) an outstanding bill. You can try this sample [ledger](https://drive.google.com/file/d/18NPXeyuUUn75QKAPSu-p6Pby-uNg2_6v/view?usp=sharing). Open Kuber → Settings → Choose backup → Select this saved file.
3. Open Kuber AI from Personal Home and review the consent information before activating AI.
4. Try **Financial Insights** with a budget or category question.
5. Try **Smart Voice Entry** and describe two purchases on different dates.
6. Edit a draft, confirm it, and verify the saved entries in your ledger.

The Personal ledger works locally. AI features require an internet connection and access to the hosted gateway.

### Suggested demo prompts

| Try saying or asking | See Kuber do |
|---|---|
| “How much of my budget have I used this month?” | Summarize budget, spending and remaining amount. |
| “How can I save ₹5,000 over the next month?” | Calculate a grounded savings plan and show any shortfall. |
| “Where am I spending the most?” | Explain category-level spending. |
| “Which bills are still unpaid?” | Summarize outstanding obligations. |
| “I spent ₹450 at the supermarket, ₹120 on tea and ₹800 at the pharmacy.” | Create three separate editable expense drafts. |
| “Can I afford a purchase of ₹2,000?” | Compare the purchase with available budget context. |

Use synthetic data for demonstrations. Do not enter real account credentials or other sensitive information into an AI conversation.

## Verification

The **0.7.1** Android test build uses version code **17**. The signed universal APK supports ARM64, ARMv7 and x86_64. Flutter tests use synthetic recordings and gateway responses. On Android, check microphone permissions, speech levels, the automatic stop, transcript editing and playback with a sample question.

The previous **0.7.0** release was tested on a physical Android phone. Its live checks with synthetic data covered purchase and category discussions, spending comparisons, savings shortfalls, multi-date dictation and a two-way Savings Coach conversation.

## Project evaluation

Kuber is designed to demonstrate the five dimensions of the hackathon judging rubric:

| Judging dimension | What Kuber demonstrates |
|---|---|
| **Does it work?** | A usable end-to-end flow: financial question → reviewed context → AI guidance, and voice recording → editable drafts → confirmed local save. |
| **Sarvam depth** | Eleven integrations cover chat, transcription, speech, translation, assessment, voice entry, document extraction, savings analysis, live coaching, dubbed lessons and the external Cowork handoff. |
| **Usefulness** | Practical budgeting, savings planning, category insights, bill awareness and faster expense logging for everyday users. |
| **Originality** | A local-first financial assistant combining deterministic money calculations, multilingual AI and consent-based voice-to-ledger workflows. |
| **Polish** | A focused Android experience, eleven-language support, editable drafts, clear consent and reproducible verification evidence. |

## Run locally

### Requirements

- Flutter 3.50.3 (or a compatible recent stable release)
- Dart 3.14.3 (provided by Flutter)
- Node.js 22.20.0 or newer
- Android SDK and a connected device or emulator

### Run the Android app

```bash
git clone https://github.com/CodeWithAnkan/Kuber-Hackathon.git
cd Kuber-Hackathon/mobile
flutter pub get --enforce-lockfile
flutter devices
flutter run -d DEVICE_ID \
  --dart-define=KUBER_AI_ENABLED=true \
  --dart-define=AI_PROXY_URL=https://kuber-assistant-gateway.onrender.com \
  --dart-define=UPDATE_CHECK_URL=https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json
```

Replace `DEVICE_ID` with the identifier shown by `flutter devices`.

### Run the gateway

```bash
cd proxy
npm ci
npm run typecheck
npm test
npm run build
npm start
```

Set the server environment before `npm start`. For local use, copy the [configuration template](proxy/.env.example) to an ignored file in `proxy` and use `node --env-file=.env dist/src/server.js` after building. Keep credentials on the server. For Render, use the `proxy` root, run `npm ci --include=dev && npm run build`, start with `npm start` and check `/healthz`. A healthy response indicates the web process is available. It cannot confirm provider access or remaining quota.

The gateway needs `SARVAM_API_KEY`, `DAILY_GLOBAL_LIMIT`, `DAILY_CHAT_LIMIT`, `DAILY_STT_LIMIT` and `DAILY_TTS_LIMIT`. Live requests also need `UPSTASH_REDIS_REST_URL` and a write-capable `UPSTASH_REDIS_REST_TOKEN`. Keep the same Redis store across deployments. Use a single instance because session signing and revocation state are process-local.

Each upstream attempt counts against the installation, shared global and operation limits for the UTC day. A zero limit blocks that operation. Use nonnegative integers and keep paid features disabled until approved.

| Operation | Daily limit |
|---|---|
| All requests from one installation | `DAILY_DEVICE_LIMIT` |
| Translation, Prism and Dictate | `DAILY_TRANSLATE_LIMIT`, `DAILY_PRISM_LIMIT`, `DAILY_DICTATE_LIMIT` |
| Document upload and extraction | `DAILY_DOCUMENT_LIMIT` |
| Each status poll and result retrieval | `DAILY_DOCUMENT_READ_LIMIT` |
| Token Factory savings strategies | `DAILY_ANALYSIS_LIMIT` |
| Voice Agents call tickets | `DAILY_COACH_LIMIT` |

Document uploads, document reads, deep analysis and coach tickets default to disabled. The specialist model is selected on the server through `ANALYSIS_MODEL`. To enable `POST /api/v1/coach`, configure `COACH_API_KEY`, `COACH_ORG_ID`, `COACH_WORKSPACE_ID`, `COACH_APP_ID` and `COACH_VERSION` together. Missing required settings prevent startup. Never pass these settings to Flutter.

For offline regression, run `flutter analyze` and `flutter test --concurrency=2` from `mobile`, `npm test` from `proxy` and `./scripts/Test-KuberRelease.ps1` from the repository root in PowerShell. The tests use synthetic data.

## Project

- **Track:** Save More Money — [Sarvam AI Year-End Hackathon](https://www.sarvam.ai/year-end-hackathon)
- **Repository:** [CodeWithAnkan/Kuber-Hackathon](https://github.com/CodeWithAnkan/Kuber-Hackathon)
- **Android release** · [Latest published build](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest)
- **Update manifest:** [latest.json](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json)
- **Gateway health:** [kuber-assistant-gateway](https://kuber-assistant-gateway.onrender.com/healthz)

### Team

- **Ankan Chatterjee** — Gateway and backend, financial logic, Sarvam integrations, localization, security and release engineering.
- **Ayush Raj** — Assistant UI, consent previews, conversation and voice interaction, Smart Document Capture and Deep Financial Analysis across Flutter and the gateway.

---

<p align="center">
  <strong>Kuber — because saving more starts with understanding better.</strong>
</p>
