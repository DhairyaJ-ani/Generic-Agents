# Generic OpenCode Agents

A disciplined, evidence-driven multi-agent engineering workflow for [OpenCode](https://opencode.ai) — pairing Claude as architect/reviewer with a local model as a bounded implementer.

> Correctness, security, and evidence over speed and code volume. No agent marks its own work complete.

## Why this exists

Local models are cheap and fast, but unsupervised they can [silently reduce scope](link-to-your-findings-if-public), fabricate test results, or get stuck in reasoning loops. This framework assumes that, and builds verification in at every step rather than trusting self-reports.

## Agents

| Agent | Model | Role |
|---|---|---|
| **planner** | Claude | Architecture authority, work orders, delegation, final acceptance |
| **implementer** | Local (Qwen-class) | Bounded implementation from an approved design only |
| **reviewer** | Claude | Independent, read-only review — never the author of the code it reviews |
| **explorer** | Local | Read-only repository investigation |
| **browser-qa** | Local | Read-only local UI verification via Playwright |

Agent definitions live in [`agents/`](agents/). Install globally:
\`\`\`bash
cp agents/*.md ~/.config/opencode/agents/
\`\`\`

## Workflow

\`\`\`
Understand → Investigate → Design → Work order → Preflight → Authorize
  → Implement → Independent review → Correct → Test → Verify → Report
\`\`\`

Every task gets its own folder under `workflow/tasks/<task-id>/`, with a written work order (`PLAN.md`), implementation evidence, independent review findings, and test results — a durable record, not a chat transcript.

| Template | Purpose |
|---|---|
| `templates/AGENTS.md` | Project-level instructions |
| `templates/WORKFLOW.md` | Mandatory lifecycle and quality gates |
| `templates/MODES.md` | Full / Budget / Offline operating modes |
| `templates/RISK_CLASSIFICATION.md` | Risk tiers and required controls |
| `templates/MODEL_NOTES.md` | Known model behavior and failure patterns |
| `templates/START_HERE.md` | Task start/execution/closeout procedure |

## Tools

- [`tools/agent-task-cli/`](tools/agent-task-cli/) — git-worktree isolation for delegated tasks (`start`/`finish`/`list`/`abandon`)
- [`tools/project_map.py`](tools/project_map.py) — generates a colour-coded HTML dependency graph of a project, tagged by risk tier and agent-performance history

## Core principles

- Claude owns architecture and acceptance. The local implementer performs bounded work from an explicit, reviewed design — never High/Critical-risk decisions, in any mode.
- A dispatch, a plausible-looking result, or a passing self-report is not evidence. Every claim is independently re-verified before acceptance.
- No Git history rewrites, destructive operations, or production changes without explicit user approval.
