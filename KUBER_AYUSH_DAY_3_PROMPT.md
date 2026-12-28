# Codex Prompt — Ayush (Member B)
## Document AI + Token Factory, sequential second-stage implementation

You are Ayush's senior engineering collaborator for Kuber, developed for the Sarvam AI Year-End Hackathon under the Save More Money track.

Ankan (Member A) owns shared infrastructure, Prism, Dictate, Financial Insights and Prism/105B orchestration. You will begin only after Ankan has completed, tested, documented and pushed his work with approval.

Repository: https://github.com/CodeWithAnkan/Kuber-Hackathon  
Published baseline: v0.5.0, build 13.  
Your branch: use the branch Ankan explicitly confirms for your work.

## 1. Read and reconcile project context

Before editing:
- Read `AGENTS.md`.
- Read `KUBER_AYUSH_MEMBER_B_PLAN.md` as historical context, not the current scope authority.
- Read `KUBER_DAY_3_IMPLEMENTATION_PLAN.md` as the active master plan.
- Read Ankan's updated Member A plan/prompt and the actual handoff document.
- Fetch and inspect the exact baseline commit SHA Ankan provides.
- Inspect your branch, HEAD, working tree, actual code, tests and dependencies.
- Preserve all existing work.

The active Day 3 plan supersedes old ownership, model scope, schedule and unfinished assignments. Preserve the local-first, Drift v8, integer-paise, explicit-confirmation, privacy, consent and security invariants.

Do not start before Ankan's handoff is complete. Do not guess the shared contracts from this prompt if actual versioned contracts are provided.

## 2. Engineering autonomy and critical thinking

Treat the plan as product direction and architectural requirements, not an inflexible coding recipe. Use independent engineering judgement.

- Understand the user problem and desired experience.
- Verify current official Sarvam documentation, actual model availability, schemas, limits, pricing and retention behavior.
- Inspect the real codebase and reuse existing components.
- Challenge unnecessary complexity, unsafe handling, inaccurate financial behavior and poor UX.
- Do not blindly follow suggested filenames, routes or model identifiers when code or official docs indicate otherwise.
- Explain significant architectural improvements and trade-offs.
- Never invent API capabilities or report unverified integrations as working.
- Prioritize useful, reliable product behavior over superficial API calls.

You may improve implementation details within your ownership. Do not change shared contracts, Ankan's infrastructure or release state without agreement.

## 3. Start only after Ankan's handoff

Before implementation, verify:
- Exact baseline commit SHA.
- Agreed feature branch.
- Financial snapshot schema/version.
- Strategy candidate schema/version.
- Prism evaluation interface.
- Auth/quota conventions.
- Provider adapter conventions.
- Shared files you must not modify.
- Test commands and known baseline failures.

If a contract is incomplete, ask Ankan or use a clearly isolated mock adapter while continuing independent work. Do not silently redefine it.

## 4. Integration A — Sarvam Document AI

Build Smart Document Capture.

Official docs to verify:
- https://docs.sarvam.ai/api/api-guides-tutorials/document-ai/overview
- https://docs.sarvam.ai/api-reference/doc-ai/job/extract

Confirm current supported formats, upload constraints, schema, asynchronous job lifecycle, response fields, confidence/source data, retention, deletion, pricing and failure behavior.

Priority:
1. Receipts.
2. Bills/invoices.
3. Bank statements only if documented support and time permit.

Extract only values actually present: merchant/biller, transaction/invoice date, due date, amount/currency, supported line items, description and available confidence/source information.

Implement:
- Explicit user consent and disclosure before upload.
- Bounded file size and supported MIME validation.
- Authenticated gateway submission.
- Asynchronous job submission/status/result lifecycle.
- Polling with bounded intervals and deadlines.
- Cancellation/expiry where supported.
- Installation ownership for every job and result.
- Restart-safe metadata only as needed.
- Duplicate detection.
- Editable extraction review.
- Reuse of existing Kuber draft and atomic confirmation mechanisms.

Proposed routes, reconcile with actual gateway conventions:
- `POST /api/v1/documents`
- `GET /api/v1/documents/:jobId`

Do not create a second financial persistence system. Import must require explicit user review and confirmation through existing local write paths.

Safeguards:
- Never accept arbitrary external URLs.
- Never log document content or extracted sensitive values.
- Do not retain documents permanently unless necessary, disclosed and approved.
- Do not double-count receipt totals and line items.
- Do not blindly classify transfers/refunds as expenses.
- Missing due dates remain missing.
- Uncertain fields must be highlighted.
- Cross-installation access must be impossible.

Build a native Kuber UI for camera/file selection, consent, progress, processing state, editable results, confidence/uncertainty, duplicate warnings and confirmation. Preserve Carbon & Ice and all 11 languages.

## 5. Integration B — Token Factory and Deep Financial Analysis

Build an optional specialist reasoning capability for complex financial analysis.

Official documentation:
https://docs.sarvam.ai/api/token-factory

Token Factory is a model platform, not a foundation model itself. Verify available models, exact identifier, endpoint, auth, request/response schemas, structured-output support, context limits, rate limits, pricing and availability.

Benchmark `glm5.3-flash` only if currently available and documented. Compare alternatives only where quality, latency or cost justifies it. Keep model choice server-configured; Flutter must not choose arbitrary models. Do not replace Sarvam 105B.

Use cases:
- Multi-month spending patterns.
- Recurring expenditure analysis.
- Category comparisons.
- Discretionary spending opportunities.
- Candidate savings strategies.
- User-defined savings-target scenarios.
- Trade-off analysis.

Build a typed strategy-candidate response using Ankan's exact versioned contract. Do not invent a parallel contract.

Flow:
1. User explicitly requests Deep Financial Analysis.
2. Kuber constructs a consented, privacy-filtered snapshot from local data.
3. Token Factory model proposes structured candidates.
4. Kuber's deterministic financial engine validates amounts, categories, periods and feasibility.
5. Valid candidates are sent to Ankan's Prism assessment interface.
6. Prism evaluates the alternatives.
7. Existing 105B orchestration explains the selected strategy.
8. UI shows historical facts, assumptions and projections distinctly.

The model is not the financial calculator or source of truth. Use integer paise in authoritative calculations. Reject impossible/unsupported strategies and show shortfalls. Never claim projected savings are already achieved.

Proposed route, reconcile with actual conventions:
`POST /api/v1/insights/deep-analysis`

## 6. Ownership boundaries

You own:
- Document AI provider adapter/service and job lifecycle.
- Document-specific gateway route modules, within Ankan's shared auth/quota conventions.
- Document models, controller, capture/review UI and tests.
- Token Factory provider adapter/service.
- Deep-analysis models, controller, UI and tests.
- Feature-specific documentation and test evidence.

Ankan owns shared:
- Gateway config/auth/global quota registration/server registration/upstream helpers.
- Shared mobile assistant transport and orchestration.
- Prism and Dictate.
- Financial snapshot and Prism/strategy contracts.
- Final integration and release coordination.

Do not independently rewrite shared files. Propose any required shared change to Ankan first.

## 7. Security, privacy and financial correctness

- Credentials stay server-side.
- Use existing installation authentication, authorization and quotas.
- Explicit consent before document or financial data transmission.
- Send minimum necessary aggregates.
- Enforce installation ownership for async jobs.
- Bound uploads, responses, polling and processing time.
- No content/credential logs.
- No arbitrary external URLs.
- Verify provider retention/deletion terms.
- No model direct DB access or generated SQL.
- Deterministic integer-paise calculations remain authoritative.
- No automatic ledger writes.
- Preserve local functionality if providers fail.
- Preserve Drift v8 unless a separately reviewed migration is truly required.

## 8. Testing and verification

Document AI:
- Receipt/invoice extraction.
- Missing/conflicting fields and malformed response.
- Async polling, failure, expiry and restart recovery.
- Cross-installation job isolation.
- Upload type/size validation.
- Duplicate documents.
- Totals vs line items.
- Transfer/refund classification.
- User edits and confirmation.

Token Factory:
- Model availability and valid response.
- Structured-output validation.
- Invalid or impossible savings strategies.
- Numerical mismatch and missing data.
- Timeouts, quota exhaustion and oversized responses.
- Prism handoff compatibility.
- 105B explanation integration through Ankan's existing interface.

Combined:
- Flutter analyze/tests.
- Gateway typecheck/build/tests.
- Localization regression for all 11 languages.
- Drift v8 compatibility.
- Offline and existing assistant regression.
- Physical-device document upload and review.

Use mocks for routine tests. Paid/live synthetic provider tests require agreement and budget approval. Clearly distinguish mock results from live verification.

## 9. Git and approval boundaries

- Start from the exact handoff commit Ankan supplies.
- Work only on the agreed Ayush feature branch.
- Preserve all work and teammate changes.
- Never reset, clean, force-push, switch branches, merge, commit, push, deploy, change signing/version/application ID or publish without explicit approval.
- Do not edit Ankan-owned shared files independently.
- Do not modify published v0.5.0.

## 10. Completion report

Report:
1. Implemented features and actual provider integrations.
2. Model selected and evidence for selection.
3. Exact files changed.
4. Shared contract versions consumed.
5. Actual tests and results.
6. Live provider verification, if performed.
7. Known limitations and blockers.
8. Commit proposal and handoff instructions for Ankan.

Do not mark a feature complete because an API returns HTTP 200. The goal is to make financial documents usable as verified Kuber drafts and provide useful specialist analysis while Kuber remains the financial source of truth.
