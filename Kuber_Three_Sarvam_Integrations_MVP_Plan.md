# Kuber MVP Implementation Plan — Voice Agents, Content Studio & Indus Cowork

**Project:** Kuber — Sarvam AI Year-End Hackathon, Save More Money track  
**Target:** Three small, demonstrable integrations with clear user value  
**Timebox:** Two days  
**Owner:** Ankan, preserving existing team ownership boundaries

## 0. Mission and success criteria

Implement three distinct experiences:

1. **Voice Agents — Talk to Kuber:** a real-time multilingual savings coach.
2. **Content Studio — Learn with Kuber:** one short financial-literacy video dubbed into Hindi and Bengali using Sarvam's Dubbing API.
3. **Indus Cowork — Make my savings plan:** a user-approved handoff from Kuber to Cowork, which produces an editable seven-day savings tracker.

This is an MVP, not a broad product expansion. Do not redesign Kuber, replace existing integrations, migrate the database, or build a generic agent platform.

The work is complete only when each product has a real, evidenced outcome; the three features form one coherent demo; secrets remain server-side; only synthetic data or explicitly approved minimal summaries leave the device; and existing Kuber functionality remains intact.

## 1. Mandatory repository reconnaissance

Before editing:

1. Read `AGENTS.md`, `KUBER_ANKAN_MEMBER_A_PLAN.md`, the latest implementation plan and README.
2. Inspect `git status --short`, branch, HEAD and recent commits. Preserve all user changes. Do not switch branches, commit, push, merge, deploy or publish.
3. Inspect Flutter navigation, assistant patterns, gateway authentication, provider helpers, quotas, configuration, tests and design tokens.
4. Check the current Sarvam API contracts and account entitlements before implementation.
5. Reuse the existing Carbon & Ice design system and localization conventions.
6. Maintain a checklist with `Pending`, `In Progress`, `Completed` and `Blocked`.

### Architecture constraints

- Preserve Flutter local-first architecture and Drift v8.
- Device-side calculations, consent and ledger writes remain authoritative.
- Sarvam API keys stay on the gateway; never embed them in Flutter, assets, `--dart-define`, logs or APK.
- Never send raw ledger rows, row IDs, notes, account details or personally identifying information.
- Use synthetic data for live verification and demo evidence.
- These integrations must never create, edit, delete or pay financial transactions.
- No database migration for this MVP.
- Do not modify Ayush-owned components without agreement.
- Do not add dependencies unless the chosen documented integration requires them.

---

## 2. Sarvam Voice Agents — “Talk to Kuber”

### Objective

Add a **Talk to Kuber** entry point inside the existing Financial Insights experience. It launches one real Sarvam Voice Agent: `Kuber Savings Coach`.

The coach helps users reason about a savings goal, asks one question at a time and suggests small optional actions. It is not a transaction agent.

### MVP scope

- One single-state agent.
- English and Hindi initially. Add Bengali only if it is straightforward to configure and verify.
- One supported app launch method.
- Show connecting, active, ended and error states.
- Provide a clear end-session control.
- Display a transcript if the chosen supported channel exposes one.
- No outbound campaigns, rented phone numbers, contact lists, payments or autonomous ledger access.

### Agent instructions

Use instructions equivalent to:

> You are Kuber's friendly savings coach. Help the user think through a realistic savings goal using only information they explicitly provide in this conversation. Ask one concise question at a time. Respect essentials such as food, housing, healthcare, education, transport and debt obligations. Never pressure or shame the user, invent income or expenses, or guarantee savings. Offer small optional actions and explain trade-offs. Do not claim to access the user's Kuber ledger. If account-specific figures are requested, ask the user to consult Kuber Financial Insights. Never initiate payments or change financial records.

### Critical integration constraint

Current official Sarvam documentation states that the Flutter SDK supports **chat only**, not voice playback on Android. Do not use it to claim an in-app voice call.

Preferred implementation:

1. Verify the current documented Voice Agents web/API session flow and workspace entitlement.
2. Prefer the documented Web SDK in a Flutter WebView only if the session can be securely bootstrapped.
3. If the Web SDK requires credentials that must not be exposed in the APK, implement a narrow gateway bootstrap using the exact official documented server-side flow. Never return a permanent Sarvam API key to Flutter.
4. If secure in-app bootstrap is not supported within the timebox, use the official hosted agent experience as an explicit external handoff. Label it honestly; do not pretend it is embedded.
5. Do not invent a token endpoint or build custom audio/WebSocket orchestration unless necessary and fully verifiable.

Official docs:
- https://docs.sarvam.ai/voice-agents/overview
- https://docs.sarvam.ai/voice-agents/deploy/sdks/web
- https://docs.sarvam.ai/voice-agents/deploy/sdks/flutter
- https://docs.sarvam.ai/voice-agents/introduction

### Example journey

1. User opens Financial Insights and taps **Talk to Kuber**.
2. Kuber explains the service and asks the user to start.
3. Agent greets: “What would you like to save for?”
4. User: “I want to save ₹1,500 over the next month.”
5. Agent: “What small expense could you comfortably reduce?”
6. User: “Maybe two food deliveries.”
7. Agent suggests a possible action, clearly presented as optional and not guaranteed savings.
8. User ends the session and returns to Financial Insights.

### Completion definition

Complete only when:

- A real Voice Agent exists in the Sarvam workspace and has a saved/deployed version.
- The documented channel launches from the Kuber entry point.
- A real conversation completes at least three user/agent turns.
- The agent handles the ₹1,500 example without claiming ledger access.
- The user can end the session and microphone/session resources are stopped.
- Permission denial, connection failure and cancellation are handled.
- The permanent API key is absent from client code, assets, APK and logs.
- Evidence is captured: redacted agent configuration, session screenshot/recording and synthetic transcript.

Out of scope: phone-number provisioning, campaigns, direct ledger tools, persistent recordings, and more than three languages.

---

## 3. Sarvam Content Studio — “Learn with Kuber”

### Objective

Add a small **Learn with Kuber** section with one short financial-literacy clip available in English, Hindi and Bengali.

This must use a real Sarvam Dubbing job. The completed clips may be generated once and bundled/hosted as static demo assets; the app does not need to generate a new dub on every launch.

### MVP scope

- One original 20–30 second Kuber-branded English video.
- One Dubbing API job targeting Hindi and Bengali.
- Store completed English, Hindi and Bengali clips as approved app assets or approved static hosting.
- Add a language selector and video player.
- Attribute the content to Sarvam Content Studio.
- No user-uploaded video, voice cloning, editor workflow or dynamic generation UI.

### Exact demo narration

**Title: “One small habit. A little more savings.”**

> Want to save a little more this week? Start with one small habit. Before ordering food, pause and check whether you already have something at home. If you choose to skip one ₹50 delivery fee on three days, that is ₹150 you could keep. Small choices add up. Choose what works for you.

Use synthetic rupee examples. Do not imply that every user can or should save this amount.

### Dubbing API implementation

Use the official asynchronous Dubbing API lifecycle:

1. Create a dubbing job.
2. Upload raw media bytes to the returned short-lived signed upload URL.
3. Start the job.
4. Poll live status.
5. Poll export status and download each completed export.

Important:
- One job can target multiple languages.
- Keep `editor_flow: false`; editor flow doubles cost and is not intended for API integrations.
- Request only required outputs.
- A completed job does not mean every export is ready. Check each export's individual status.
- Dubbing's Odia code is `or-IN`, not Kuber's `od-IN`; this MVP only targets `hi-IN` and `bn-IN`.

Official docs:
- https://docs.sarvam.ai/creative/studio-overview
- https://docs.sarvam.ai/creative/api/dubbing/overview
- https://docs.sarvam.ai/api-reference/creative-agents-dubbing/create-dub
- https://docs.sarvam.ai/creative/api/dubbing/how-to/specify-language-codes

### Secure implementation

- Use a developer-only script or one-off gateway task for the fixed demo clip.
- Keep `SARVAM_API_KEY` in server/local ignored environment only.
- Do not expose arbitrary media upload or job creation to ordinary app users.
- Do not log or persist signed upload/download URLs.
- Keep temporary files out of Git unless explicitly approved.
- Store only final approved clips in app assets or approved hosting.

### Example journey

1. User opens **Learn with Kuber**.
2. Sees “One small habit. A little more savings.”
3. Selects English, Hindi or Bengali.
4. The corresponding pre-generated clip plays.
5. User can pause, replay or switch language.
6. End card invites the user to discuss their own goal with Kuber.

### Completion definition

Complete only when:

- A real Sarvam Dubbing job has completed.
- English source, Hindi dub and Bengali dub exist.
- Each export has an individual `completed` status and was downloaded successfully.
- All three clips play on Android.
- Language selection plays the correct clip.
- No clip is silent, corrupt or obviously mismatched.
- The screen identifies this as educational content using synthetic examples.
- Evidence includes redacted job details, target languages and playable outputs.

Out of scope: voice cloning, user uploads, dynamic generation, video editor and eleven-language dubbing.

---

## 4. Indus Cowork — “Make my savings plan”

### Important product distinction

Indus Cowork is a separate Sarvam work environment for multi-step tasks and editable artifacts. Do not confuse it with Sarvam Managed Agents APIs or claim Cowork is embedded in Flutter.

For this MVP, implement a genuine, user-approved handoff:

- Kuber prepares a challenge brief.
- User previews and approves the brief.
- Kuber exports the Markdown file and copies a task prompt.
- User opens Indus Cowork and attaches the file.
- Cowork produces an editable seven-day savings tracker.
- User can download the result.

Do not claim direct in-app Cowork API integration unless a currently supported public API is verified and available.

Official references:
- https://www.sarvam.ai/products/indus-cowork
- https://docs.sarvam.ai/cowork/use-cases/overview
- https://docs.sarvam.ai/cowork/build/chat
- https://docs.sarvam.ai/cowork/build/skills

### MVP scope

- Add **Make my savings plan** to Financial Insights.
- Generate `kuber-savings-challenge.md` locally.
- Include only the user's chosen goal, duration, preferences and minimal derived totals explicitly approved for export.
- Provide **Preview**, **Copy Cowork prompt** and **Open Indus Cowork** actions.
- Include a reusable skill at `docs/cowork/kuber-savings-challenge/SKILL.md`.
- Run Cowork with a synthetic sample brief and produce an editable tracker.
- Capture a screenshot or sample output for judging.

### Challenge brief example

```markdown
# Kuber Savings Challenge Brief
Schema version: 1
Data classification: Synthetic demo data

Savings goal: ₹500
Duration: 7 days
Preferred approach: Small discretionary spending changes
Protected essentials: Food, housing, healthcare, education, transport, debt obligations

Optional user-approved context:
- Weekly discretionary budget: ₹1,200
- User-selected action idea: Review food delivery spending

Create a realistic seven-day savings challenge.
Do not assume income or invent transactions.
Do not recommend reducing protected essentials or missing debt payments.
Distinguish a target from money actually saved.

Return an editable tracker with columns:
Day, suggested action, planned amount, actual amount saved,
completed, notes.
Include total actual savings and remaining gap to target.
```

The app must preview the brief before export. Use synthetic demo values by default if no real summary is explicitly approved. Never silently insert ledger values.

### Cowork skill requirements

The skill must instruct Cowork to:

1. Read the attached challenge brief.
2. Ask for missing goal/duration instead of guessing.
3. Create seven small, optional actions.
4. Protect essential spending and debt obligations.
5. Never fabricate income, transactions, balances or savings.
6. Distinguish planned savings from actual savings.
7. Produce an editable tracker with the required columns.
8. Calculate totals only from supplied values.
9. Review output for unsupported claims and arithmetic errors.
10. Return the artifact for review; never claim to update Kuber's ledger.

### Example Cowork prompt

> Use the attached Kuber Savings Challenge Brief to create a seven-day savings tracker. My target is ₹500 over seven days. Suggest small optional actions, but do not reduce food, transport, healthcare or debt payments. Create an editable spreadsheet with one row per day, planned amount, actual amount saved, completion checkbox and notes. Clearly show total actually saved and the remaining gap. Do not invent transactions or claim planned savings have already happened.

### Example journey

1. User chooses ₹500 over seven days.
2. Kuber calculates available context locally.
3. User previews and approves the Cowork brief.
4. Kuber exports the Markdown file and copies the task prompt.
5. User taps **Open Indus Cowork**.
6. User attaches the brief and submits the prompt.
7. Cowork returns an editable tracker.
8. User downloads it. No Kuber ledger entries are created.

### Completion definition

Complete only when:

- Kuber generates the brief from a defined schema.
- User previews and approves the exact export content.
- No unapproved private ledger data is included.
- The Cowork skill exists and is imported/created in the workspace.
- A real Cowork run produces an editable seven-day tracker.
- Tracker distinguishes planned from actual savings and invents no financial facts.
- External handoff is clearly labelled; the app does not pretend Cowork is embedded.
- Evidence includes brief, skill, prompt, generated tracker and Cowork screenshot.

Out of scope: direct Cowork API, automatic database/Drive access, background tasks, autonomous payments or ledger writes, and automatic import of Cowork output.

---

## 5. Unified UI

Add one compact **Savings Companion** section inside the existing Financial Insights screen. Do not create a new navigation system.

```text
Savings Companion
Small steps. Clearer goals.

[ Learn with Kuber ]
Watch a short savings lesson
English · हिन्दी · বাংলা

[ Talk to Kuber ]
Have a conversation with your savings coach

[ Make my savings plan ]
Create a seven-day challenge with Indus Cowork
```

Requirements:

- Reuse existing cards, typography, spacing and Carbon & Ice colors.
- Every card opens a real working experience.
- Implement loading, success, empty, permission and error states.
- Identify external handoffs clearly.
- No fake controls, decorative microphone buttons or inert CTAs.
- Localize new UI using the existing localization approach.
- Verify narrow Android screens and larger text scaling.
- Preserve existing Financial Insights and Dictate entry points.

---

## 6. Gateway, configuration, security and cost

### Configuration

Add only configuration required by the verified official integration route. Follow existing config parsing and validation. Do not duplicate existing environment variables.

Potential settings include Voice Agent app/workspace identifiers and a secure session bootstrap configuration, plus fixed demo asset paths. Do not expose provider API keys to Flutter.

### Privacy

- HTTPS only.
- Validate payload size, MIME type and media format.
- Bound all network timeouts and dubbing polling.
- Never log API keys, signed URLs, audio/video bytes or financial details.
- No arbitrary user media upload for this MVP.
- No raw ledger data sent to any of the three products.
- Require explicit preview/approval before exporting financial summaries.
- Use synthetic data for evidence.
- No new financial-data store.

### Cost controls

- Voice Agents: one short test conversation; no campaigns or rented numbers.
- Content Studio: one 20–30 second clip and one job for two target languages; no editor flow.
- Cowork: one synthetic brief and one artifact-generation run.
- Record actual usage where available; never present estimates as invoiced expenditure.
- Do not repeat paid calls for test counts.

---

## 7. Focused testing strategy

Do not rerun the full suite repeatedly when files have not changed. Unit tests must not make paid provider calls.

### Voice Agents

Local checks:
- Launch configuration validation.
- Session cleanup and end-session behaviour.
- Permission denial and connection error UI.
- Transcript rendering if available.
- No permanent credential in client bundle.

One live check:
- One synthetic three-turn conversation.
- Confirm end-session cleanup.
- Capture evidence.

### Content Studio

Local checks:
- Request builder uses exact target language codes.
- Polling handles timeout and partial export failure.
- Signed URLs are not logged or persisted.
- Language selector maps to correct clip.

One live check:
- One source clip, one job, Hindi and Bengali exports.
- Verify each export status and play all outputs.

### Cowork

Local checks:
- Brief schema and required fields.
- Preview equals exported bytes.
- Unapproved sensitive fields excluded.
- Skill and prompt include all safety rules.

One live check:
- One synthetic brief passed to Cowork.
- Confirm editable tracker returned.
- Check calculations and output claims.

Run targeted tests for touched modules, then one final regression if shared infrastructure changed. Run the full suite only if justified by the scope of changes.

Never claim a live call, dubbing job, Cowork run, device test or test suite passed unless it actually ran.

---

## 8. Two-day execution sequence

### Day 1 — Voice Agents and Content Studio

| Order | Task | Completion evidence |
|---|---|---|
| 1 | Verify Voice Agents entitlement and supported app-session route | Exact documented launch method recorded |
| 2 | Create/configure Kuber Savings Coach | Agent saved/deployed |
| 3 | Add Kuber entry point and secure launch | Three-turn live session succeeds |
| 4 | Create 20–30 second source video | Source clip reviewed |
| 5 | Run one Hindi/Bengali dubbing job | Both exports completed and downloaded |
| 6 | Add player and language selector | Three clips play on Android |

**Day 1 checkpoint:** Report any product-access or secure-session blocker. Do not replace a failed live integration with a mock.

### Day 2 — Cowork and final demo

| Order | Task | Completion evidence |
|---|---|---|
| 1 | Implement challenge brief preview/export | Correct Markdown file generated |
| 2 | Create/import Cowork skill | Skill visible and usable |
| 3 | Run Cowork on synthetic brief | Editable tracker produced |
| 4 | Add external handoff UI | Open link and copy prompt work |
| 5 | Verify all three journeys on Android | Screenshots/video evidence |
| 6 | Update README and evidence notes | Accurate integration descriptions |

### Stop conditions

Stop and report only if:
- Required entitlement or credential is unavailable.
- Official docs do not support the intended route.
- The only proposed route exposes a permanent secret in the APK.
- Work requires unapproved changes to Ayush-owned components or shared contracts.
- The two-day timebox is at risk.

If one product is blocked, complete the other two and report the blocker precisely.

---

## 9. Final handoff report

Codex must report:

### Voice Agents
- Agent name and deployed version.
- Supported channel and app launch method.
- Languages verified.
- Live session evidence.
- Known limitations.

### Content Studio
- Source clip path.
- Dubbing job ID (non-secret).
- Target languages and individual export statuses.
- Final asset paths and playback evidence.

### Cowork
- Skill path and workspace import status.
- Challenge brief example.
- Cowork run evidence.
- Generated tracker path and validation notes.
- Explicit confirmation that this is an external handoff, not embedded Cowork.

### Engineering
- Exact changed-file inventory.
- Actual targeted test commands and results.
- Build result, if built.
- Required configuration still missing.
- Remaining blockers and actual cost/usage evidence.
- Git branch, HEAD and working-tree status.
- Confirmation that nothing was committed, pushed, merged, deployed or published unless separately approved.

Do not claim all three integrations are complete unless each product's completion definition above is met.

---

## 10. Official documentation — source of truth

Re-check current API contracts before coding. Do not rely on remembered endpoint names or old examples.

**Voice Agents**
- https://docs.sarvam.ai/voice-agents/overview
- https://docs.sarvam.ai/voice-agents/deploy/sdks/web
- https://docs.sarvam.ai/voice-agents/deploy/sdks/flutter
- https://docs.sarvam.ai/voice-agents/introduction

**Content Studio**
- https://docs.sarvam.ai/creative/studio-overview
- https://docs.sarvam.ai/creative/api/dubbing/overview
- https://docs.sarvam.ai/api-reference/creative-agents-dubbing/create-dub
- https://docs.sarvam.ai/creative/api/dubbing/how-to/specify-language-codes

**Indus Cowork**
- https://www.sarvam.ai/products/indus-cowork
- https://docs.sarvam.ai/cowork/use-cases/overview
- https://docs.sarvam.ai/cowork/build/chat
- https://docs.sarvam.ai/cowork/build/skills

---

## Final instruction to Codex Astra

Use your own engineering judgement to inspect the repository, resolve implementation details from current official documentation, and choose the smallest robust solution that satisfies these acceptance criteria.

Do not blindly follow this document where the repository or current official API contract proves a detail is outdated. Explain the discrepancy, adapt safely and preserve the intended user outcome.

Prioritise real, demonstrable product usage over architecture for its own sake. Finish one integration end-to-end before starting the next. Never report a mock, external link or static asset as a live API integration when it is not.
