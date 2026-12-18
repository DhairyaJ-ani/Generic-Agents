# Project Instructions

Read `WORKFLOW.md`, `WORKFLOW_STATE.md` and `workflow/START_HERE.md` before starting substantial work. Follow the task-start procedure and keep task records under `workflow/tasks/<task-id>/`.

Treat the repository's actual architecture, dependency versions, security boundaries, project instructions and tests as authoritative. Inspect before changing.

Do not invent files, APIs, schemas, endpoints, behavior, command results or test outcomes. Separate observed facts, assumptions, unknowns and recommendations.

Keep changes within an explicitly authorized work order. A task description is not implementation authorization. Stop when the approved scope or design is insufficient.

Preserve framework-generated or tool-generated instruction blocks in nested `AGENTS.md` files. Add project instructions without replacing generated content.

Claude planner owns architecture decisions, risk classification, work authorization and final acceptance. Qwen implementer may only execute bounded work from an explicit approved design. Qwen must not independently decide high-impact architecture.

No Git history changes, destructive filesystem or database operations, production data changes, deployments, dependency installations, process restarts, secret inspection or system configuration changes without explicit user approval.

Never claim a test, review, security assessment or verification passed unless the relevant procedure was actually performed and evidence recorded.
