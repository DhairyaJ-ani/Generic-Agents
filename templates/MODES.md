# Operating Modes

Operating modes control resource and tool usage. They do not change engineering authority, safety restrictions, risk classification or quality gates.

## Full

Purpose: highest available engineering capability.

- Planner and reviewer use the strongest approved reasoning model available for the task.
- Use approved documentation and tools when relevant.
- Use independent review and deterministic verification.
- Use specialist agents only where their role adds value.
- High-risk design remains planner-owned.

## Budget

Purpose: reduce expensive model usage without reducing engineering quality.

- Prefer local Qwen for bounded repository exploration and implementation.
- Use Claude planner for architecture, work orders, authorization and acceptance.
- Use Claude reviewer for independent review, especially for Medium, High and Critical work.
- Avoid redundant agent calls and duplicate investigations.
- Reuse verified repository evidence and documentation.
- Do not replace a required review or test with a model's confidence statement.

Implementation ownership by risk in Budget mode:
- Low and Medium: Qwen implements from an approved work order.
- High: Qwen may implement only after the planner has written the governing
  invariants as executable acceptance tests in PLAN.md. If the invariant
  cannot be expressed as a test, the planner implements it or escalates.
- Critical: the planner implements, or the task waits for Full mode. Qwen
  does not implement Critical changes.

For Low-risk work, the planner may explicitly define a proportionate review approach. High and Critical work retain independent architecture and review controls.

## Implementer model selection within Budget mode

Two Ollama lanes of the same underlying model are available: `qwen4-64k`
(main lane, think=medium) and `qwen4-64k-fastlane` (fast lane, think=low).
qwen36-64k was removed from use and deleted entirely (2026-12-20/21) after
being marked NOT RECOMMENDED — do not reference or dispatch it.

Default to `qwen4-64k` (main) whenever the task requires the implementer
to make any design decision, infer an undocumented convention, or
exercise judgment you have not already fully specified in the work
order.

Use `qwen4-64k-fastlane` only when you have already fully specified the
exact approach in the work order, with no remaining decisions for the
implementer to make — this is the same condition as the Low-risk fast
lane in RISK_CLASSIFICATION.md, and in practice the two should usually
coincide.

Real evidence so far (2026-12-20/21, see MODEL_NOTES.md for full data):
- A 5-trial-per-mode controlled batch test on a well-specified but
  non-trivial task (interval merging with real edge cases) showed
  fastlane (think=low) had the lowest mean reasoning time of any tested
  setting, with zero quality regressions across all 10 verified trials
  (500 random test cases each).
- On a genuinely harder, open-ended task (adding new operators/builtins
  to poyon's compiler/VM, touching 4+ files with real design decisions),
  qwen4-64k (main) completed the work correctly, caught and fixed a real
  self-introduced bug, and passed independent review with ACCEPT — in
  52m38s. qwen4-64k-fastlane has NOT yet been run on an equivalently
  hard task — that comparison is still an open item, not yet concluded.

Until that harder-task comparison exists, default to qwen4-64k (main)
for anything with real design latitude, and treat qwen4-64k-fastlane as
proven only for well-specified, mechanical work.

Record which model was used and why in AGENT_PERFORMANCE.md for every task,
so this policy can be revised based on real evidence over time.

## Hackathon

Purpose: maximum speed under a hard time and token budget (e.g. a 6-hour
hackathon, especially after multiple hackathons already consumed most of
your Claude usage for the period).

Prerequisites, prepared before the hackathon starts, not during it:
- A written SRS (requirements), STS (technical/system spec), and System
  Architecture document for the project, detailed enough that an
  implementer does not need to investigate the codebase to discover basic
  conventions (data shapes, coordinate/rotation conventions, naming,
  module boundaries, etc.) — that discovery work should already be
  answered in these documents, not re-derived live under time pressure.
- These documents are worth spending real Claude budget on, written before
  the clock starts, since they are reused across the whole project and
  directly reduce how much thinking every later dispatch has to do.

During the hackathon:
- Claude runs on its cheapest/free tier, used only for: the initial
  architecture decision (if not already fully fixed by the prepared
  documents) and any moment where the implementer is about to make a
  decision the SRS/STS/architecture docs do not cover and getting it wrong
  would derail the demo. Otherwise, Claude is not consulted.
- All implementation runs on local models (qwen4-64k by default; qwen36-64k
  for clearly mechanical, fully-specified pieces, per the existing
  implementer model-selection rule).
- No PLAN.md, no preflight-then-wait round-trip, no per-piece commit/smoke-
  test cycle, no baseline deep-equal snapshots. The implementer reads the
  SRS/STS/architecture docs and builds directly against them.
- Verification standard: does it run, and does it match what the
  SRS/STS/architecture documents actually specified — not independent
  re-derivation of correctness from first principles. One end-to-end check
  before presenting, not a check per feature.
- Frontend/visual polish is explicitly a legitimate priority in this mode,
  not an afterthought — a hackathon demo is judged substantially on how it
  looks and presents, so time spent there is well spent, not scope creep.
- git discipline (no push/merge/rebase/reset --hard/reflog/filter-branch/
  clean) and forbidden-files boundaries still apply — speed does not
  remove these.
- If something the implementer is about to do would be hard to undo and
  could plausibly derail the whole demo (not just a minor bug), stop and
  flag it rather than pushing through — this is the one place Hackathon
  mode still asks for a pause.

Hackathon mode trades away: independent verification depth, design-
decision review, and the full evidence trail other modes require. This is
a deliberate, accepted tradeoff for this specific context, not a general
relaxation of standards — do not default to Hackathon mode outside an
actual time/token-constrained event.

## Offline

Purpose: operate without network access or external services.

- Use only repository content, locally available documentation, installed dependencies and available local tools.
- State when current external documentation or dependency information cannot be checked.
- Only implement a design that has already been approved and is sufficiently specific.
- Do not invent missing architecture, APIs, schemas, security rules or compatibility assumptions.
- Raise a pending decision when a required fact or design is unavailable.
- Do not claim external documentation, remote services or integrations were verified.

Offline mode does not authorize Qwen to make high-impact architecture decisions. It does not waive preflight, authorization, review, testing or evidence requirements.

## Mode selection record

For each task, record:
- Selected mode.
- Reason for selection.
- Available and unavailable models/tools.
- Verification limitations caused by the mode.
- Any required capability that is unavailable.

## Non-negotiable invariants

All modes retain:
- Planner architecture authority.
- Explicit work orders and implementation authorization.
- Bounded file ownership.
- Independent review appropriate to risk.
- No unauthorized destructive or external side effects.
- Honest evidence and NOT VERIFIED status where appropriate.
- Maximum three active agent sessions including planner.
