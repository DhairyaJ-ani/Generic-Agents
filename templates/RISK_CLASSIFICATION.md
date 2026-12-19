# Risk Classification

Classify the task before implementation. Use the highest-risk component, operation or failure consequence involved. Small code changes can be High or Critical risk.

## Low

Examples:
- Documentation and copy changes.
- Isolated styling or presentational changes.
- Local refactoring with no behavior, persistence or security impact.

Controls:
- Bounded work order and preflight.
- Relevant tests or documented reason tests are unnecessary.
- Scope and output verification.
- Review proportionate to the change.

## Low-risk fast lane (default for Low risk unless the user asks for full process)

For Low-risk tasks, skip the full PLAN.md/preflight/authorize round-trip by
default. Use this lighter procedure instead:

1. User describes the task conversationally. No PLAN.md is written first.
2. Planner does a quick risk check only: confirm it's genuinely Low (no
   shared/load-bearing code, no data layer, no auth, small diff, easily
   reversible). If genuinely Low, proceed directly to step 3. If there's
   real doubt, say so and escalate to the full process rather than
   guessing.
3. Planner states, in one or two lines: what will be touched, and which
   model will implement it. No separate preflight-then-wait round-trip —
   state it and dispatch in the same turn.
4. Implementer builds the whole thing in one pass, reports back when
   actually done — not a staged "preflight, wait, implement piece 1, wait,
   implement piece 2" cycle. One commit is fine unless the work genuinely
   has independent sub-parts worth separating.
5. One verification pass at the end (does it build, does it run, a quick
   look if there's a UI) — not a smoke-test-and-deep-equal-snapshot
   machinery per sub-feature. Skip baseline deep-equal snapshots unless the
   change touches genuinely shared/load-bearing logic other code depends
   on.
6. A short final report: what changed, what was verified, what wasn't.
   No per-criterion PASS/FAIL table required for small conversational asks
   — that level of ceremony is for Medium+ risk or when the user asks for
   the full process.

This fast lane does NOT remove: the forbidden-files list, the git
restrictions (no push/merge/rebase/reset --hard/reflog/filter-branch/
clean), or honest reporting (never claim something works without checking
it). It only removes ceremony that doesn't change the outcome for small,
genuinely low-stakes changes.

If, partway through, the task turns out to be bigger or riskier than it
looked (touches shared code, has a non-obvious design decision, affects
more files than expected), stop and say so — escalate to the full process
rather than quietly pushing through with the fast lane anyway.

## Medium

Examples:
- Ordinary API or UI behavior changes.
- Non-sensitive persistence changes.
- Multi-file feature work without security-boundary or critical data-integrity implications.

Controls:
- Explicit design and work order.
- Read-only preflight and authorization.
- Independent review.
- Relevant automated tests and regression checks.
- Compatibility and error-path assessment.

## High

Examples:
- Authentication and authorization.
- Tenant isolation and access control.
- Database schema, transaction or migration changes.
- Concurrency, locking, leases, fencing, retries and idempotency.
- File upload, sensitive data handling and external integrations.
- RAG ingestion, retrieval access control or correctness.
- Production AI/ML data pipelines.
- Physical, mathematical or regulatory invariants whose violation would not
  raise an error (e.g. conservation laws, numerical solver stability,
  compliance threshold values, attribution or liability calculations).

Controls:
- Planner-approved architecture grounded in repository evidence and technical documentation.
- Explicit invariants, trust boundaries and failure scenarios.
- Read-only preflight and exact file authorization.
- Independent security and correctness review.
- Deterministic tests for normal, boundary, failure and concurrency cases as applicable.
- Migration, rollback or recovery analysis where relevant.
- No unresolved Critical or High findings at acceptance.

## Critical

Examples:
- Payments and financial settlement.
- Encryption or key-management design.
- Irreversible or high-impact production data operations.
- Safety-critical or legally consequential data integrity.
- Changes where a failure could cause severe financial, privacy, security or operational harm.

Controls:
- All High controls.
- Explicit user approval for the critical operation and its scope.
- Documented threat/failure analysis and recovery strategy.
- Independent architecture challenge and security review.
- Strong deterministic verification and operational safeguards.
- Rollback, recovery or containment plan.
- No execution against production without explicit authorization.
- No acceptance while material uncertainty or critical findings remain.

## Classification rules

1. Record the chosen level and concrete reasons in the work order.
2. If multiple levels apply, choose the highest.
3. Reclassify when investigation reveals a more sensitive boundary or when scope changes.
4. If risk cannot be assessed due to missing evidence, stop and investigate; do not default to Low.
5. Risk classification is not a substitute for user approval.
6. Planner owns classification. Qwen may identify risks but cannot downgrade the planner's classification.
7. Critical and High findings block acceptance until fixed and re-reviewed. Medium findings require explicit disposition; Low findings must be recorded when relevant.
8. A task is at least High risk if a subtly incorrect implementation would
   still compile, run and pass a shallow test. If no acceptance test can be
   written that would catch a plausible-but-wrong result, that absence is
   itself evidence the task is High or Critical.
