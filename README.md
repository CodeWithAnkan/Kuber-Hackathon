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
  <img src="https://img.shields.io/badge/Android-v0.6.0-3DDC84" alt="Android v0.6.0"/>
  <img src="https://img.shields.io/badge/Languages-11-orange" alt="11 languages"/>
  <img src="https://img.shields.io/badge/Sarvam%20AI-11%20integrations-5B42B9" alt="Eleven Sarvam integrations in source"/>
</p>

> **Tracking tells you where your money went. Kuber helps you decide what to do next.**

Kuber turns everyday financial records into practical, understandable actions. Ask where your money is going, find realistic ways to save, understand upcoming bills, or record several purchases in one natural voice entry — in the language you are comfortable using.

Built for the **Save More Money** track of the [Sarvam AI Year-End Hackathon](https://www.sarvam.ai/year-end-hackathon).

<p align="center">
  <a href="https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/download/v0.6.0/kuber-signed.apk"><strong>⬇ Download Kuber for Android</strong></a>
  &nbsp;·&nbsp;
  <a href="https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/tag/v0.6.0">Release notes</a>
  &nbsp;·&nbsp;
  <a href="https://kuber-assistant-gateway.onrender.com/healthz">Gateway status</a>
</p>

---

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
- Explore category-level spending and month-over-month trends.
- Set a savings target and duration to calculate the monthly amount required.
- Identify eligible discretionary spending and see possible reductions.
- See a shortfall when the requested target is not supported by available spending data — Kuber does not invent savings.
- Review purchase affordability and prioritize outstanding bills.

### 2. Record expenses naturally with Dictate

Use **Personal Home → Record Expenses** to open Smart Voice Entry. Describe one purchase or several in a single recording. Kuber turns the recording into separate expense drafts with merchant, amount, date and category.

- Supports multiple purchases in one utterance.
- Edit each merchant, amount, date or category independently.
- Remove an item without re-recording everything.
- Review the complete draft and total before saving.
- Nothing enters the ledger until you explicitly confirm.

### 3. Ask questions in your language

Chat naturally with Kuber using text or voice. Ask follow-up questions, explore bills and recurring commitments, and hear selected responses with speech playback.

Kuber supports **English and ten Indian languages** across its multilingual assistant experience.

### 4. Review a receipt or compare savings strategies

Open **Personal AI → Financial Insights** to review a receipt or compare savings strategies. Both features require a connection and available gateway quota.

- **Smart document capture** lets you review a camera photo, a gallery image or the first page of a PDF before upload. Check the extracted fields and confidence warnings, choose expense or bill, then edit and confirm. Only the reviewed total enters the ledger. Refunds and transfers flagged during review are blocked.
- **Potential savings → Deep financial analysis** uses your target and duration to compare two monthly spending cuts. Review the eligible category totals before sharing. Kuber checks both strategies against the local ledger and shows projected savings and any shortfall. You can separately approve a Prism assessment and a 105B explanation.

### Savings Companion in Kuber 0.6.0

Open **Kuber AI → Financial Insights** and scroll below Review. These actions have no access to ledger entries.

- **Learn with Kuber** plays a 24-second example offline in [English](mobile/assets/lesson/en-IN.mp4), [Hindi](mobile/assets/lesson/hi-IN.mp4) or [Bengali](mobile/assets/lesson/bn-IN.mp4). Both translated tracks came from one Sarvam Content Studio job. We corrected the spoken fee in each dub to match ₹50 × 3 = ₹150.
- **Talk to Kuber** completed a live three-turn English conversation through the gateway and bundled Web SDK with synthetic speech. Version 3 discussed a ₹1,500 goal and confirmed it could not read the ledger. A live Hindi call, microphone capture, speaker playback and session cleanup and recovery on a physical Android phone remain to be checked. The gateway disables new sessions by default.
- **Make my savings plan** previews a seven-day challenge. Approve the Markdown export, save it, copy the prompt and open Indus Cowork externally. Kuber leaves attachment and submission to you. A direct Cowork run produced a sample workbook. A separate run invoked the published `kuber-savings-challenge` skill with its bundled ₹500 demo brief and produced an editable tracker. For a different goal, check which brief Cowork uses before relying on the result.

See the [integration matrix and evidence](docs/hackathon/savings-companion.md#integration-matrix), [tracker audit](docs/hackathon/savings-companion.md#tracker-audit) and [Cowork skill](docs/cowork/kuber-savings-challenge/SKILL.md).

| Gateway route | Purpose |
|---|---|
| `POST /api/v1/coach` | Request a short-lived Voice Agents connection for the configured coach in Kuber 0.6.0 |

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
    end

    ROUTER --> CHAT
    ROUTER --> STT
    ROUTER --> TTS
    ROUTER --> TRANS
    ROUTER --> PRISM
    ROUTER --> DICTATE
    ROUTER --> DOC
    ROUTER --> SPECIALIST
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

1. Download and install the [Kuber v0.6.0 Android APK](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/download/v0.6.0/kuber-signed.apk).
2. Add a few sample expenses, a monthly budget and (optionally) an outstanding bill.
3. Open Kuber AI from Personal Home and review the consent information before activating AI.
4. Try **Financial Insights** with a budget or category question.
5. Try **Record Expenses** and speak two or three synthetic purchases.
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

The release passed the following local checks with synthetic data. Provider responses were simulated during this regression.

| Check | Result |
|---|---:|
| Flutter regression tests | **403 passed** |
| Gateway automated tests | **111 passed** |
| Flutter static analysis | Passed |
| TypeScript typecheck and gateway build | Passed |
| Multilingual narrow-screen checks | **11/11 passed** |
| Android release | `0.6.0+15` |

Earlier live checks through the local gateway covered four synthetic documents and three savings scenarios. The app blocked a refund and an internal transfer. Prism and 105B responses passed automated checks across eleven languages. Physical Android verification of the new workflows, native-speaker review and verification on the deployed gateway remain pending.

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

The new routes default to zero daily attempts. Set approved positive server limits for `DAILY_DOCUMENT_LIMIT`, `DAILY_DOCUMENT_READ_LIMIT` and `DAILY_ANALYSIS_LIMIT` before use. Document status checks and result retrieval each consume a read. The specialist defaults to `glm5.3-flash` through `ANALYSIS_MODEL`.

Configure the required environment variables using [`proxy/.env.example`](proxy/.env.example). Keep Sarvam and Redis credentials private; never commit real secrets. See [`proxy/README.md`](proxy/README.md) for deployment and API details.

## Project

- **Track:** Save More Money — [Sarvam AI Year-End Hackathon](https://www.sarvam.ai/year-end-hackathon)
- **Repository:** [CodeWithAnkan/Kuber-Hackathon](https://github.com/CodeWithAnkan/Kuber-Hackathon)
- **Android release:** [v0.6.0](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/tag/v0.6.0)
- **Update manifest:** [latest.json](https://github.com/CodeWithAnkan/Kuber-Hackathon/releases/latest/download/latest.json)
- **Gateway health:** [kuber-assistant-gateway](https://kuber-assistant-gateway.onrender.com/healthz)

### Team

- **Ankan Chatterjee** — Gateway and backend, financial logic, Sarvam integrations, localization, security and release engineering.
- **Ayush** — Assistant UI, consent previews, conversation and voice interaction, Smart Document Capture and Deep Financial Analysis across Flutter and the gateway.

---

<p align="center">
  <strong>Kuber — because saving more starts with understanding better.</strong>
</p>
