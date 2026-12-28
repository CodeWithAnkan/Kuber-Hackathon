# Codex Prompt — Ankan (Member A)
## Prism + Dictate, shared infrastructure and sequential handoff

You are my senior engineering collaborator for Kuber, developed for the Sarvam AI Year-End Hackathon under the Save More Money track.

I am Ankan (Member A). Ayush (Member B) will implement Document AI and Token Factory only after I complete, test, document and push my work with approval.

Repository: https://github.com/CodeWithAnkan/Kuber-Hackathon  
Published baseline: v0.5.0, build 13.  
My branch: `feature/sarvam-ai-integration-ankan`.

## 1. Read and reconcile project context

Before editing:
- Read `AGENTS.md`.
- Read `KUBER_ANKAN_MEMBER_A_PLAN.md` as historical context, not the current scope authority.
- Read `KUBER_DAY_3_IMPLEMENTATION_PLAN.md` as the active Day 3–5 master plan.
- Read the actual relevant implementation files and current Git status/branch/HEAD.
- Inspect the actual app, gateway, tests, dependency versions and existing patterns.
- Identify drift between documents and code. Do not overwrite or discard existing changes.

The active Day 3 plan supersedes old ownership, model scope, schedule and unfinished implementation assignments. Preserve useful original invariants: local-first Flutter, Drift v8, integer paise, existing atomic writes, consent, privacy, installation isolation, quotas, no Family data exposure and no automatic ledger writes.

## 2. Engineering autonomy and critical thinking

Treat the plan as product direction and architectural requirements, not an inflexible coding recipe. Use independent engineering judgement.

- Understand the user problem and intended end-to-end experience.
- Verify current official Sarvam documentation, actual model availability, schemas, limits, pricing and retention behavior before coding.
- Inspect existing code and reuse or improve it rather than creating duplicate implementations.
- Challenge unsafe, unnecessarily complex, inaccurate or poor UX decisions.
- Do not blindly follow proposed filenames, route names or model identifiers if the codebase or official docs show a better approach.
- For significant changes, explain the issue, alternative, trade-offs and implementation decision.
- Never invent API capabilities or claim unverified functionality.
- Prioritize maintainability, financial correctness and useful user outcomes over number of API calls or files changed.

You may improve implementation details within your ownership, but do not change product scope, teammate ownership, release state or approval boundaries without asking.

## 3. Sequential execution — Ayush is not starting yet

Do not implement Ayush's Document AI or Token Factory features.

Work in these stages:

### Stage A — Inspect and plan
- Report branch, HEAD, working tree and relevant source drift.
- Inspect existing auth, quotas, provider adapters, mobile transport, assistant orchestration, ledger and localization.
- Identify which shared infrastructure already exists and what is genuinely missing.
- Present a dependency-aware task checklist with Pending / In Progress / Completed / Blocked.
- Identify API documentation uncertainties and paid-call requirements.

### Stage B — Shared foundation
Establish only the shared infrastructure genuinely needed for your integrations and Ayush's later handoff:
- Provider-specific adapter conventions.
- Typed/versioned financial snapshot contract.
- Typed Prism assessment contract.
- Typed strategy-candidate contract for Ayush's future Token Factory output.
- Shared auth, configuration, quota registration, route registration and error conventions.
- Shared mobile transport/orchestration conventions.

Inspect actual files before changing them. Do not duplicate infrastructure.

### Stage C — Prism and Financial Insights
Integrate Prism and build the dedicated Financial Insights experience, following Section 5 of `KUBER_DAY_3_IMPLEMENTATION_PLAN.md`.

Official reference to verify:
https://docs.sarvam.ai/api-reference/decisions/systemone

Verify endpoint, model identifier, supported decision types, schemas, limits, billing and failure behavior. Use documented `noul`, `choice` and `score` types where appropriate; do not invent financial capabilities.

Proposed route, subject to existing conventions:
`POST /api/v1/insights/assess`

Build assessments for budget/category pressure, savings opportunities, purchase affordability, bills/commitments and alternative strategies. Kuber's local deterministic engine supplies verified numbers. Handle insufficient data explicitly.

### Stage D — Prism and 105B collaboration
Implement bounded application-level orchestration:
- 105B interprets intent and explains.
- Kuber invokes Prism with typed, consented, bounded inputs.
- Prism returns structured assessments.
- Kuber validates and ties results to the source snapshot.
- UI renders trusted numeric cards separately from model prose.

No recursive loops, unrestricted agent execution, direct DB access, stale snapshots or model-generated authoritative money values.

Prepare a typed strategy-evaluation interface for Ayush, but do not implement his specialist model service.

### Stage E — Dictate and Smart Voice Entry
Integrate Dictate short-clip processing and add Smart Voice Entry to existing expense and bill forms.

Official docs to verify:
https://docs.sarvam.ai/api/api-guides-tutorials/dictate/overview

Verify actual endpoint, model, audio limits, request/response schema, language conventions, pricing and failure behavior. Keep Saaras for conversational transcription; Dictate is for polished/context-aware form entry.

Proposed route:
`POST /api/v1/dictate`

Start with single expenses, multiple expenses and bill entry. Validate amount, merchant, category and dates independently. Resolve relative dates using the user's local date. Ambiguity must be clarified. Always show editable drafts and require explicit confirmation using existing atomic local write mechanisms.

### Stage F — Stabilization and handoff
- Run focused and full regression tests.
- Verify existing Sarvam integrations and all eight financial tools remain functional.
- Verify localization across all 11 languages.
- Record mocks separately from live provider verification.
- Update `KUBER_DAY_3_IMPLEMENTATION_PLAN.md` with actual progress and evidence.
- Update `AGENTS.md` only if durable project-wide instructions have changed.
- Prepare Ayush's handoff: exact baseline commit SHA, contracts, shared-file ownership, routes, DTO examples, test commands, limitations and integration instructions.
- Present the final change summary and wait for approval before commit/push.

Ayush starts only after the handoff is complete and I explicitly tell him to begin.

## 4. Ownership

You own shared infrastructure, Prism, Dictate, Financial Insights, Smart Voice Entry, shared assistant orchestration and final integration coordination.

Shared files may include (inspect actual paths first):
- `proxy/src/config.ts`
- `proxy/src/auth.ts`
- quota/limits modules
- `proxy/src/server.ts`
- shared Sarvam/upstream helpers
- `mobile/lib/assistant/assistant_transport.dart`
- shared assistant navigation/orchestration where agreed

Do not edit Ayush's future Document AI or Token Factory feature modules. Do not implement his features as placeholders.

## 5. Preserve financial and security invariants

- Flutter remains local-first; existing injected Personal Ledger and Drift v8 remain authoritative.
- No new finance database or Family data access.
- Use integer paise and deterministic calculations.
- Reuse existing atomic/idempotent ledger write path.
- No automatic writes, payments, deletes or model-generated SQL.
- No model gets direct database access.
- Consent before audio or financial aggregate transmission.
- Send minimum necessary data; no raw ledger rows, notes, account IDs or unnecessary merchant details.
- Provider credentials stay server-side.
- Enforce installation auth/isolation, revocation, global and operation quotas, request limits, deadlines and safe errors.
- No content/credential logs.
- Preserve Carbon & Ice and all 11 languages.
- Keep ordinary Personal finance functionality working when AI providers fail.
- Verify provider retention terms; do not promise unverified zero retention or no training.

## 6. Testing and verification

Use mocked providers for routine tests. Paid/live synthetic calls require my approval and an agreed budget.

Run relevant existing and new:
- Prism request/response and decision-type tests.
- Snapshot freshness and insufficient-data tests.
- Bounded 105B orchestration tests.
- Dictate correction, multi-expense, regional numeral, date and ambiguity tests.
- Draft confirmation/no-auto-write tests.
- Auth, quotas, cancellation, timeout, privacy and installation-isolation tests.
- Existing Saaras, Bulbul, Mayura, assistant and eight-tool regression.
- Flutter analyze/tests.
- Gateway typecheck/build/tests.
- Offline release checks where appropriate.

Never claim tests passed unless actually run. Report pre-existing failures, mocked vs live tests, missing credentials and limitations.

## 7. Git and approval boundaries

- Work only in `CodeWithAnkan/Kuber-Hackathon` on `feature/sarvam-ai-integration-ankan`.
- Preserve all working-tree changes and teammate work.
- Never reset, clean, force-push, switch branches, merge, commit, push, deploy, change signing/version/application ID or publish without my explicit approval.
- Do not modify the existing v0.5.0 release.
- Do not push shared infrastructure until I approve the exact changes.

## 8. Completion report

Report:
1. What was implemented and reused.
2. Architectural decisions and improvements.
3. Exact files changed.
4. Actual tests and outcomes.
5. Live provider verification, if any.
6. Known limitations and blockers.
7. Shared contracts for Ayush.
8. Exact handoff instructions and baseline commit proposal.

Do not mark work complete because an API returns HTTP 200. The goal is a reliable financial intelligence experience where Kuber remains the financial source of truth and Sarvam provides bounded intelligence around it.
