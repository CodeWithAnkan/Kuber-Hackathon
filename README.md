# Kuber × Sarvam AI

**Save More Money · Sarvam AI Year-End Hackathon**

Kuber is a local-first Flutter expense ledger. Its assistant is designed to answer questions such as “Can I save ₹10,000 next month?” using the Personal Ledger on the device. Dart calculates the figures. Sarvam explains them.

**Day 1 · 25 December 2026** — The gateway supports chat and transcription. A synthetic test connects the gateway to the Dart savings calculator. The assistant is off by default, and the Flutter conversation flow is still in development.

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
- The [assistant contracts](mobile/lib/assistant/) define messages, consent, tool arguments, expense drafts and an [interface for network requests](mobile/lib/assistant/assistant_transport.dart). The mobile flow requires separate consent for audio, text and financial summaries. Only approved aggregates may leave the device. Raw ledger rows stay local.
- The [savings calculator](mobile/lib/assistant/savings_calculator.dart) uses integer paise. It checks each proposed cut against eligible spending from the last completed month. Eligible categories are dining, entertainment, shopping and subscriptions. A category can appear only once.
- [Projected spending and shortfall](mobile/lib/assistant/assistant_models.dart) are calculated locally. Projected spending is the baseline minus valid cuts. If the cuts fall short of the target, the difference is the shortfall. Otherwise the shortfall is zero. Projections never change the ledger.

### At the gateway

The [Express server](proxy/src/server.ts) keeps the Sarvam key on the server, fixes the upstream models and applies request limits and daily quotas. It has no finance database. Sessions, revocations and counters are held in memory on one instance.

| Endpoint | Day 1 behavior |
| --- | --- |
| `GET /healthz` | Check that the gateway is running. |
| `POST /api/v1/session` | Exchange a single-use access code for a 15-minute bearer token. |
| `POST /api/v1/chat` | Send a validated turn to `sarvam-105b` with `reasoning_effort` set to `"none"`. |
| `POST /api/v1/transcribe` | Send up to 25 seconds of mono 16 kHz PCM16 WAV audio to `saaras:v4`. The entire multipart request is limited to 2 MiB. |
| `POST /api/v1/revoke` | Revoke the current session. |

Chat allows up to 16 messages, a 16 KiB JSON body, three tool rounds and five tool calls within 75 seconds. There are no automatic paid retries. The optional `/api/v1/speak` route is unregistered pending Bulbul v4 Flash integration.

### Financial tools

The [gateway tool definitions](proxy/src/tools.ts) and [Dart argument validators](mobile/lib/assistant/assistant_tools.dart) cover eight tools. The mobile dispatcher that executes them against the ledger is pending.

| Purpose | Tools |
| --- | --- |
| Review spending | `get_month_summary`, `get_category_breakdown`, `compare_months` |
| Check budgets and obligations | `get_budget_status`, `get_outstanding_summary`, `get_recurring_summary` |
| Draft up to 10 expenses for review and explicit confirmation | `propose_expenses` |
| Propose category cuts against a savings target | `propose_savings` |

The [gateway savings check](proxy/src/savings.ts) converts the local result into exact rupee amounts for the model. If the reply fails the amount checks, the gateway returns a summary built from the local figures.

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

See the [gateway setup guide](proxy/README.md) for configuration, HTTPS and the separate paid probes. Keep credentials and local test reports out of Git.

## Daily progress

### Day 1 · 25 December 2026

- **Offline checks** — 32 gateway tests and 10 Flutter assistant tests passed. TypeScript and targeted Flutter analysis passed.
- **Live savings check** — The [synthetic conversation](proxy/test/savings-smoke.ts) explicitly requested `get_category_breakdown` and `propose_savings`. Across three 105B calls, the model returned a plan and a final answer. All nine figures matched the [Dart result](mobile/test/assistant/savings_probe.dart) without a fallback.
- **Live transcription** — Saaras v4 matched the expected English transcript after normalization.

| Synthetic monthly baseline | Savings target | Proposed cuts | Projected spending | Shortfall |
| ---: | ---: | ---: | ---: | ---: |
| ₹32,400 | ₹10,000 | ₹10,000 | ₹22,400 | ₹0 |

**Still pending** — Connect the Flutter client, controller and tool dispatcher, add consent and expense confirmation screens, and integrate voice playback. Test tool selection without naming the tools and verify multilingual conversations end to end.
