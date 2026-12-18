# Work Order

## Identity
Task:
Date:
Planner:
Operating mode: Full / Budget / Offline
Risk level: Low / Medium / High / Critical
Status: DRAFT / PREFLIGHT / AUTHORIZED / BLOCKED / COMPLETE

## Objective
What outcome is required, and why?

## Requirements
### Functional
### Non-functional
### Explicit exclusions

## Repository evidence
List inspected files, symbols, tests, schemas, configuration and documentation. Distinguish observed facts from assumptions.

## Existing architecture
Describe relevant execution paths, data flow, persistence, trust boundaries and dependencies.

## Approved design
State the selected approach and why. Include invariants, transaction/consistency assumptions, concurrency behavior, failure handling and recovery where applicable.

## Risk assessment
Risk level:
Affected components:
Failure consequences:
Security/privacy implications:
Reason this level was selected:

## Constraints
Compatibility:
Performance:
Security:
Data integrity:
Framework/version-specific requirements:
Operational restrictions:

## File ownership
### Authorized files
Exact paths and intended changes.

### Forbidden files
Files or areas that must not be changed.

### Potential additional files
Any additional file requires a revised work order and authorization before editing.

## Acceptance criteria
Use individually testable statements. Each criterion must define expected behavior and how it will be verified.

| ID | Criterion | Verification method | Required evidence |
|---|---|---|---|

## Verification plan
Exact proposed commands or procedures:
Expected results:
Required environments:
Failure and boundary cases:
Limitations:

## Permitted actions
Explicitly permitted commands, tools and side effects:

## Prohibited actions
Git operations, destructive operations, installs, deployments, production access, process restarts, external side effects and other restrictions.

## Assumptions and pending decisions
List each assumption and unresolved question. High-impact unresolved decisions block authorization.

## Stop conditions
Examples: scope expansion, unexpected schema, missing invariant, failing baseline, security boundary change, destructive operation requirement or unavailable dependency.

## Implementer preflight
Files inspected:
Files proposed:
Implementation outline:
Risks and edge cases:
Assumptions:
Verification plan:
Out-of-scope needs:

## Authorization
Preflight reviewed by:
Authorized by planner:
Exact authorized files:
Exact authorized behavior:
Permitted commands:
Authorization timestamp:
Status: NOT AUTHORIZED / AUTHORIZED / REVOKED

Implementation must not begin while status is NOT AUTHORIZED. Any material scope or design change requires renewed authorization.
