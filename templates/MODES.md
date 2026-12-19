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

Two local implementers are available: `qwen4-64k` (slower, stronger
independent judgment — verified on multi-step tasks requiring real design
decisions, e.g. inferring conventions from existing code, catching
Suspense/async requirements, flagging architecture choices for sign-off)
and `qwen36-64k` (faster, reliable on fully-specified, mechanical work, but
weaker at catching its own subtle errors on open-ended tasks per
MODEL_NOTES.md).

qwen36-64k is currently NOT RECOMMENDED as a default implementer choice
(2026-12-19): on its one real test (PhotoScene frontend, a task explicitly
pre-scoped as fully-specified/Low risk), it hand-wrote a broken scaffold
and self-reported 4 of 5 acceptance criteria incorrectly, including a real
functional bug. Do not dispatch it by default going forward without the
user explicitly opting in for a specific task — see MODEL_NOTES.md for the
full finding.

Default to `qwen4-64k` for any task where the planner has not already fully
specified the approach — i.e. where the implementer itself needs to design
part of the solution, infer conventions, or make a judgment call the
planner hasn't pre-decided.

Switch to `qwen36-64k` only when ALL of the following hold:
- The planner (or a prior qwen4-64k preflight) has already fully specified
  the exact approach — no remaining design decisions, just execution.
- The task is small and mechanical (e.g. applying an already-decided
  pattern to several similar files, writing tests for already-specified
  behavior, straightforward refactors with a clear before/after).
- The task does not require inferring undocumented conventions from
  existing code or catching subtle framework-specific requirements.

When in doubt, stay on `qwen4-64k` — the cost of a slower but more careful
implementer is lower than the cost of a fast implementer missing a subtle
correctness issue that then requires rework.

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
