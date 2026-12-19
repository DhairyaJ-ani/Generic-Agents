# Task Start and Operating Procedure

Use this procedure for every substantial engineering task. The planner owns this process.

## 1. Read the project context

Before delegating or editing, read:

1. `AGENTS.md`
2. `WORKFLOW.md`
3. `WORKFLOW_STATE.md`
4. `workflow/START_HERE.md`
5. The applicable operating mode and risk classification documents in `workflow/templates/`.
6. Every relevant nested `AGENTS.md`, such as `frontend/AGENTS.md`.
7. Relevant architecture documents, existing decisions and applicable task history.
8. `workflow/templates/MODEL_NOTES.md` for known local model failure patterns.

Do not assume that prior conversation context describes the current repository state.

## 2. Establish the baseline

Inspect the actual repository before designing the task:

- Identify the relevant application structure, entry points, callers and data flows.
- Inspect dependency manifests and installed versions.
- Inspect relevant schemas, migrations, APIs, authentication and authorization boundaries.
- Inspect existing tests and test commands.
- Read installed framework documentation relevant to the proposed change.
- Identify current failures and distinguish them from regressions.
- Record relevant files and evidence, not an exhaustive unrelated inventory.

Do not install dependencies, change configuration, restart services, mutate data or deploy during investigation without the required approval.

## 3. Define the task

The planner must:

- Clarify the objective and observable acceptance criteria.
- Select Full, Budget or Offline mode.
- Classify risk using `workflow/templates/RISK_CLASSIFICATION.md`.
- Identify invariants, failure scenarios, compatibility requirements and recovery behavior appropriate to the risk.
- Resolve high-impact architecture decisions before implementation.
- Identify unknowns and assumptions explicitly.
- Decide whether exploration is needed and give the explorer a read-only, bounded question.

If the design is unresolved, stop at investigation/design. Do not ask Qwen to invent the missing architecture.

## 4. Create an isolated task record

Choose a short, unique task ID using lowercase letters, numbers and hyphens. Do not reuse an existing task directory.

Create:

`workflow/tasks/<task-id>/`

Copy these templates into that directory:

- `PLAN.md`
- `IMPLEMENTATION.md`
- `REVIEW.md`
- `SECURITY.md`
- `TESTS.md`
- `DECISIONS.md`
- `AGENT_PERFORMANCE.md`

Fill in the task ID, objective, mode, risk and status in `PLAN.md`. Keep the original templates unchanged.

Update `WORKFLOW_STATE.md` with the task ID, task directory, mode, risk, current stage and next action.

Do not overwrite records from another task. If the task directory already exists, stop and choose a different ID or resume that exact task after reviewing its records.

## 5. Write the work order

The planner completes `PLAN.md` with:

- Requirements and repository evidence.
- Approved design and invariants.
- Risk and security considerations.
- Exact authorized files and behavior.
- Explicitly prohibited files and actions.
- Compatibility constraints.
- Acceptance criteria and verification commands.
- Stop conditions and unresolved decisions.

The work order must be specific enough that the implementer does not need to make independent architecture decisions.

## 6. Preflight and authorize

Dispatch the implementer for read-only preflight only.

Require it to report:

- Files it expects to inspect and change.
- Existing behavior and relevant code paths.
- Proposed implementation within the approved design.
- Risks, assumptions and blockers.
- Exact verification plan.

Compare preflight with the work order. Resolve discrepancies before authorization.

The planner then records explicit authorization in `PLAN.md`, including exact files and behavior. Update `WORKFLOW_STATE.md`.

No authorization means no implementation. User approval is still required for operations reserved to the user.

## 7. Implement, review and verify

- Delegate only the authorized work.
- Keep file ownership bounded and sessions sequential by default.
- Record actual changed files, commands, exit codes and results in `IMPLEMENTATION.md`.
- Have the independent reviewer inspect the original requirements, work order and actual changes.
- Record findings in `REVIEW.md` and applicable security findings in `SECURITY.md`.
- Correct findings only within the authorized scope. Material scope or design changes require renewed planning and authorization.
- Execute relevant deterministic checks and record evidence in `TESTS.md`.
- Use browser QA only for visible UI behavior; do not treat it as proof of backend or persistence correctness.
- Mark unsupported or unexecuted checks NOT VERIFIED.

## 8. Track agent performance

Record every meaningful agent dispatch in `AGENT_PERFORMANCE.md`:

- Agent role and model.
- Assigned task and exact scope.
- Start and completion time, when available.
- Whether the result followed instructions and stayed in scope.
- Unsupported claims, fabricated evidence or missing evidence.
- Errors, retries, clarification cycles and rework.
- Independent review findings attributable to the implementation.
- Verification results and remaining limitations.

Distinguish agent mistakes from unclear instructions, missing project context, unavailable tools, environment failures and incorrect architecture supplied by the planner.

Do not reward code volume or speed at the expense of correctness. Do not invent elapsed times or attribute a failure without evidence.

## 9. Accept and close

The planner must independently confirm:

- Actual changes match authorized scope.
- Review is complete and findings are dispositioned.
- Required tests have evidence.
- Acceptance criteria are individually PASS, FAIL, PARTIAL or NOT VERIFIED.
- Remaining risks and limitations are disclosed.
- Task records are complete.
- `WORKFLOW_STATE.md` accurately reflects completion and points to the completed task record.

Do not delete task records. They are the evidence and history used to improve future work.

## Operating rule

A plan, agent dispatch, implementation claim, successful build or browser screenshot alone does not establish completion. Acceptance is evidence-based and remains planner-owned.

## Pre-session sanity check (run once per work session, not per task)

Before dispatching any implementer work, confirm the model's real context
is what you expect — OpenCode does not reliably pass num_ctx/num_predict
through to Ollama's /v1 endpoint (see MODEL_NOTES.md). Baked Modelfile
variants (qwen4-64k, qwen36-64k) fix this permanently, but verify once:

  ollama ps

If a model shows CONTEXT lower than expected, stop and investigate before
proceeding — do not assume the configured value is actually in effect.
