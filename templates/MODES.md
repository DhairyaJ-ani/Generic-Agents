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
