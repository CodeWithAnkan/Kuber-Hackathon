# Kuber × Sarvam AI

**Save More Money · Sarvam AI Year-End Hackathon**

> **I spent ₹32,400 last month. Where could I cut ₹10,000?**
>
> In Kuber’s synthetic test, Sarvam 105B proposed four spending cuts. Kuber checked each one and calculated **₹22,400 in projected spending** with **₹0 shortfall**. The model’s final answer matched all nine amount checks.

Kuber is a local-first Flutter expense ledger. It uses Saaras v4 for transcription and Sarvam 105B to suggest spending cuts. Dart checks the plan in integer paise, so a user can see exactly where the money would come from. No money moved and no ledger entry changed during these tests.

## Day 1 at a glance

**Ankan Chatterjee · Member A · 25 December 2026**

Ankan built the authenticated gateway, integrated Sarvam 105B and Saaras v4, defined eight financial tool contracts and implemented the local savings calculator.

| What was tested | Result | Evidence |
| --- | --- | --- |
| Sarvam 105B · live | 3 successful calls, 2 tool requests, 1 final answer | [Follow the conversation](#sarvam-105b-savings-walkthrough) |
| Savings arithmetic · local Dart | 4 category cuts, 9 of 9 amounts matched, no fallback | [Check the numbers](#how-the-four-cuts-add-up) |
| Saaras v4 · live | 5.825 seconds of English speech, HTTP 200, transcript matched | [Inspect the speech test](#saaras-v4-speech-to-text) |
| Hindi and Bengali · live | 4 transcriptions, 14 verified conversations, all 8 tools in each language | [See multilingual results](#hindi-and-bengali) |
| Gateway and Flutter · offline | 52 gateway tests and 23 Flutter assistant tests passed | [Run the checks](#run-the-assistant-checks) |

The English savings walkthrough explicitly named two tools. The Hindi and Bengali checks used natural requests with synthetic inputs through the local authenticated gateway. The Flutter assistant is off by default. The in-app flow still needs integration and device testing.

[Architecture](#architecture) · [All eight tools](#financial-tools) · [Daily progress](#daily-progress)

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
| User control | The planned Flutter flow lets the user edit and explicitly send the transcript. Transcription alone cannot save an expense. |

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

</details>

## Architecture

Solid arrows show working connections. Dashed arrows show where the Flutter assistant will connect.

```mermaid
flowchart LR
    subgraph Device["Flutter app"]
        Ledger["Personal Ledger · Drift v8"]
        Client["Assistant controller and HTTP client"]
        Math["Dart savings calculator"]
        Client -.->|Read approved totals| Ledger
        Client -.->|Validate proposed cuts| Math
    end
    Probe["Synthetic savings test"] -->|Dart fixture| Math
    Probe -->|Authenticated chat| Gateway
    Client -.->|HTTPS| Gateway["Node.js / Express gateway"]
    Gateway -->|Chat and tool calls| Chat["Sarvam 105B"]
    Gateway -->|Speech to text| Speech["Saaras v4"]
```

### On the device

- The [Personal Ledger](mobile/lib/ledger.dart) owns transactions and the existing atomic `spendItems` write path. The assistant has no access to Family data.
- The [assistant contracts](mobile/lib/assistant/) define messages, consent, tool arguments and expense drafts. The [HTTP transport](mobile/lib/assistant/assistant_transport.dart) sends authenticated requests to the gateway. The mobile flow requires separate consent for audio, text and financial summaries. Only approved aggregates may leave the device. Raw ledger rows stay local.
- The [savings calculator](mobile/lib/assistant/savings_calculator.dart) uses integer paise. It checks each proposed cut against eligible spending from the last completed month. Eligible categories are dining, entertainment, shopping and subscriptions. A category can appear only once.
- [Projected spending and shortfall](mobile/lib/assistant/assistant_models.dart) are calculated locally. Projected spending is the baseline minus valid cuts. If the cuts fall short of the target, the difference is the shortfall. Otherwise the shortfall is zero. Projections never change the ledger.

### At the gateway

The [Express server](proxy/src/server.ts) keeps the Sarvam key on the server, fixes the upstream models and applies request limits and daily quotas. It has no finance database. Short rate windows and token revocations are in memory. The updated gateway reserves daily attempts in Upstash before contacting Sarvam. Redis stores daily counts under installation digests, global and operation keys.

| Endpoint | Gateway contract |
| --- | --- |
| `GET /healthz` | Check that the gateway is running. |
| `POST /api/v1/session` | Issue a revocable 15-minute bearer for a consenting installation. |
| `POST /api/v1/chat` | Send a validated turn to `sarvam-105b` with `reasoning_effort` set to `"none"`. |
| `POST /api/v1/transcribe` | Send up to 25 seconds of mono 16 kHz PCM16 WAV audio to `saaras:v4`. The entire multipart request is limited to 2 MiB. |
| `POST /api/v1/speak` | Synthesize selected text with `bulbul:v4-flash` as mono 16 kHz PCM16 WAV. |
| `POST /api/v1/revoke` | Revoke the current session. |

Chat allows up to 16 messages, a 16 KiB JSON body, three tool rounds and five tool calls within 75 seconds. There are no automatic paid retries. The local authenticated gateway returned HTTP 200 for live Bulbul requests in English, Hindi and Bengali, and for a Hindi Saaras transcription. Physical-device playback remains pending.

### Financial tools

The [gateway tool definitions](proxy/src/tools.ts) and [Dart argument validators](mobile/lib/assistant/assistant_tools.dart) cover eight tools. The [Personal dispatcher](mobile/lib/assistant/assistant_ledger.dart) reads the existing ledger, prepares exact approval previews and never writes. Expense drafts remain local. Financial preview and the controller tool loop remain pending.

| Purpose | Tools |
| --- | --- |
| Review spending | `get_month_summary`, `get_category_breakdown`, `compare_months` |
| Check budgets and obligations | `get_budget_status`, `get_outstanding_summary`, `get_recurring_summary` |
| Draft up to 10 expenses for review and explicit confirmation | `propose_expenses` |
| Propose category cuts against a savings target | `propose_savings` |

### Access controls

The shared development gateway is [Kuber on Render](https://kuber-assistant-gateway.onrender.com/healthz). The shared demo is public. Everyone shares the usage allowance. The server keeps the Sarvam key and Redis credentials private.

Launch from `mobile/` with the public settings below. AI defaults to off. The new client service supports anonymous activation after explicit consent, silent renewal and up to 20 completed exchanges stored locally. Each new turn starts with the reviewed question. Only individually approved tool summaries leave Personal. On Personal Home, tap the glowing AI button, check the privacy disclosure and choose Get Started. Maybe Later returns to Home. Returning users go directly to chat.

```sh
flutter run --dart-define=KUBER_AI_ENABLED=true --dart-define=AI_PROXY_URL=https://kuber-assistant-gateway.onrender.com
```

The following historical checks used synthetic inputs against the earlier single-use Render build on 25 December 2026, before the local renewal and Bulbul changes.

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

## Run the assistant checks

Use Node.js 22.20 or newer and a Flutter SDK with Dart 3.13 or newer within Dart 3.x. Start each block in the repository root. These tests use synthetic fixtures and require no Sarvam key.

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
flutter pub get
flutter analyze --no-pub lib/assistant test/assistant
flutter test --no-pub test/assistant
```

The gateway uses server-only Sarvam and Upstash credentials. Configure the two combined limits and three endpoint caps in Render using the [environment template](proxy/.env.example). Keep credentials and local test reports out of Git.

## Daily progress

### Day 1 · 25 December 2026

- **Completed** — Authenticated gateway, eight tool contracts, live English savings and transcription checks, and local savings validation.
- **Verified offline** — 52 gateway tests and 238 Flutter tests passed, including 23 assistant tests. TypeScript and Flutter analysis passed.

### Day 2 · 26 December 2026

Tap the glowing AI button opposite Add on Personal Home. Review the disclosure, opt in and tap Get Started. Kuber opens a separate anonymous session for that installation. Later visits restore consent and renew the session on demand. Each question starts fresh, and disabling AI clears saved chat history.

The [onboarding screen](mobile/lib/assistant/assistant_onboarding.dart) and [Personal dispatcher](mobile/lib/assistant/assistant_ledger.dart) are implemented. The gateway checks persistent daily quotas before each provider request. The offline suite covers two simulated installations with separate ledgers and histories.

**Still pending** — Connect the controller tool loop, financial previews, microphone, voice review and playback, conversation history controls and confirmation-only expense saving. Verify the complete multilingual flow on a device.
