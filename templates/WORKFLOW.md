# Engineering Workflow

## Quality standard

Correctness, security, maintainability and reproducible evidence take priority over speed, token use and code volume. Do not optimize for superficial completion.

## Authority

- Planner (Claude): owns requirements clarification, architecture, risk classification, work orders, authorization, delegation and acceptance.
- The planner does not perform implementation edits on application code,
  even when technically able to. Implementation is delegated to the
  implementer, except where MODES.md assigns implementation to the planner.
- Implementer (Qwen): performs only explicitly authorized, bounded implementation.
- Reviewer (Claude): independently reviews the original requirements, approved design and actual implementation.
- Explorer (Qwen): read-only repository investigation; no architecture authority.
- Browser QA (Qwen): read-only visible UI verification through approved local browser tools.

Qwen must not independently select or revise high-impact architecture. This restriction applies in every operating mode.

## Required lifecycle

1. Intake: read project instructions, `WORKFLOW_STATE.md`, relevant design documents and existing tests.
2. Investigate: inspect actual code, callers, data flow, dependencies, schemas and installed documentation.
3. Classify: determine risk using `workflow/templates/RISK_CLASSIFICATION.md`.
4. Design: define invariants, failure scenarios, compatibility and recovery behavior proportionate to risk.
5. Work order: create `workflow/tasks/<task-id>/` from the templates and record the work order in that task's `PLAN.md`.
6. Preflight: implementer inspects without editing and reports files, approach, risks and verification plan.
7. Authorize: planner explicitly authorizes exact files and behavior. User approval is additionally required for operations reserved to the user.
8. Implement: implementer changes only authorized scope and records evidence.
9. Review: reviewer independently inspects actual code against original requirements and approved design.
10. Correct: findings are addressed within scope; scope or design changes return to planning and authorization.
11. Verify: execute deterministic, relevant checks and record exact commands, exit codes and output.
12. UI QA: use browser QA when UI behavior is in scope; distinguish visible behavior from persistence and backend correctness.
13. Accept: planner independently checks scope, findings, tests and evidence.
14. Report: classify each acceptance criterion and disclose unresolved risks and limitations.

## Mandatory performance-recording checkpoints

AGENT_PERFORMANCE.md is not optional and is not deferred to "later." The
planner records it at these points without being asked:

1. Immediately after every implementer dispatch completes (success, failure,
   or stuck/interrupted) — before moving to the next step of the task.
2. Immediately after every reviewer dispatch completes.
3. At task acceptance (step 13 of the lifecycle), as a final summary even if
   each dispatch was already logged individually.
4. Before ending a session, if any dispatch since the last checkpoint has not
   yet been recorded.

A model getting stuck in a reasoning loop, producing no output, or
fabricating a result is itself a recordable event — record it the same way
a successful dispatch is recorded, not as an afterthought once a "real"
result exists. An unfinished task is still worth a record: it tells you
whether the model or the work order was the problem.

## Mandatory gates

- No implementation before a written work order, read-only preflight and explicit authorization.
- No implementation when a high-impact design decision is unresolved.
- No self-approval: implementer does not approve its own work.
- No acceptance with unresolved Critical or High findings.
- Medium findings require explicit disposition and must not be silently ignored.
- Every correction receives appropriate re-review and regression testing.
- A dispatch is not completion. A command being proposed is not a test result.
- If evidence is unavailable, mark the criterion NOT VERIFIED.

## Operating modes

Follow `workflow/templates/MODES.md`. Mode selection may change model/tool usage, but never removes risk controls, architecture authority, authorization gates or acceptance requirements.

## Risk

Follow `workflow/templates/RISK_CLASSIFICATION.md`. The highest-risk affected component determines the task's risk level. Reclassify if scope or implementation changes.

## Verification

Inspect package scripts and test configuration before choosing commands. Distinguish source inspection, static analysis, type checking, build, unit tests, integration tests, end-to-end tests, browser observations and production verification.

Record exact commands or procedures, exit codes, relevant output, environment and limitations. Do not treat a successful build as proof of runtime correctness or security.

## Scope and safety

Stop and request authorization if work requires additional files, dependencies, architectural changes, data migration, external side effects or operations outside the work order.

No Git history changes, destructive filesystem/database operations, production data changes, deployments, dependency installations, process termination/restarts, secret inspection or system configuration changes without explicit user approval.

Do not weaken tests, type checks, lint rules, validation, authorization or security controls to obtain a passing result.

## Session discipline

Maximum three active agent sessions including planner. Work sequentially by default. Avoid overlapping file ownership. Track child sessions and wait for actual completion.

## Completion definition

A task is complete only when:
- Approved scope is implemented.
- Actual changed files are accounted for.
- Independent review is complete.
- Required findings are resolved or explicitly accepted by the appropriate authority.
- Required verification has actual evidence.
- Acceptance criteria are individually classified.
- Remaining limitations and risks are disclosed.
- Workflow state is updated.
