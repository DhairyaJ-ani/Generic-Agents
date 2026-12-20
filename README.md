# Generic OpenCode Agents

A disciplined, evidence-driven multi-agent engineering workflow for [OpenCode](https://opencode.ai) — pairing Claude as architect/reviewer with a local model as a bounded implementer.

> Correctness, security, and evidence over speed and code volume. No agent marks its own work complete.

## Why this exists

Local models are cheap and fast, but unsupervised they can silently reduce scope, fabricate test results, or get stuck in reasoning loops. This framework assumes that, and builds verification in at every step rather than trusting self-reports.

Example project made using this setup [Photoscene](https://github.com/DhairyaJ-ani/PhotoScene) - Made as a proof of concept/ workflow testing of the setup
Example project made using this setup [poyon](https://github.com/DhairyaJ-ani/poyon) - Interpretor made in rust for a toy language "poyon"

## Agents

| Agent | Model | Role |
|---|---|---|
| **planner** | Claude | Architecture authority, work orders, delegation, final acceptance |
| **implementer** | Local (Qwen-class) | Bounded implementation from an approved design only |
| **reviewer** | Claude | Independent, read-only review — never the author of the code it reviews |
| **explorer** | Local | Read-only repository investigation |
| **browser-qa** | Local | Read-only local UI verification via Playwright |

Agent definitions live in [`agents/`](agents/).

## Setup

Copy-paste, in order. Needs [OpenCode](https://opencode.ai), `git`, and [Ollama](https://ollama.com) for the local models.

### 1. Install the agents (once per machine)

```bash
git clone <this-repo-url> Generic-Agents && cd Generic-Agents
mkdir -p ~/.config/opencode/agents
cp agents/*.md ~/.config/opencode/agents/
```

### 2. Configure OpenCode (once per machine)

Merge this into `~/.config/opencode/opencode.json` (create it if missing). It makes `planner` the default agent, disables OpenCode's built-in agents, and sets context limits for the local model.

```json
{
  "$schema": "https://opencode.ai/config.json",
  "default_agent": "planner",
  "model": "claude-agent/claude-sonnet-5",
  "agents": {
    "build":   { "disabled": true },
    "plan":    { "disabled": true },
    "general": { "disabled": true },
    "explore": { "disabled": true }
  },
  "providers": {
    "ollama": {
      "models": {
        "orcarouter/Qwen4-35B-A3B-abliterated:mix-33g": {
          "name": "Qwen4 35B-A3B (implementer)",
          "limit": { "context": 32768, "output": 16384 },
          "body": { "reasoning_effort": "off" }
        }
      }
    }
  }
}
```

Then adjust to your own setup:

- **Claude models** — `claude-agent/claude-sonnet-5` (used by `planner` and `reviewer`) is a provider/model ID. Replace it with whichever Claude provider you have connected (`opencode auth login`), and update the `model:` line in `agents/planner.md` and `agents/reviewer.md` to match.
- **Local models** — `implementer` uses the Ollama model above; `explorer` and `browser-qa` use `ollama/qwen3-coder:30b`. Pull what you use (`ollama pull <model>`) or change the `model:` line in the agent files, and keep the `providers.ollama.models` entry in sync.
- **Never commit API keys or tokens.** Credentials stay in OpenCode's own auth store, not in this repo.

### 3. Add the workflow to a project

From the target project's root:

```bash
G=/path/to/Generic-Agents
cp $G/templates/{AGENTS,WORKFLOW,WORKFLOW_STATE}.md .
mkdir -p workflow/tasks
cp -r $G/templates/{START_HERE,MODES,RISK_CLASSIFICATION,MODEL_NOTES}.md workflow/
mkdir -p workflow/templates && cp -r $G/templates/workflow/* workflow/templates/
mkdir -p tools && cp -r $G/tools/agent-task-cli $G/tools/project_map.py tools/   # optional
```

Then edit `AGENTS.md`, `WORKFLOW_STATE.md` and `MODEL_NOTES.md` for the project (stack, test commands, risk areas) and run `opencode` in the project root. Check that the file paths referenced inside the templates match where you placed them.

### Optional: sandbox

[`generic-sandbox/`](generic-sandbox/) runs OpenCode with a local Ollama model in rootless Podman (no network, read-only root). See its README: `./setup.sh`, then `./run-sandbox.sh <project-dir> [model]`.

## Workflow

```
Understand → Investigate → Design → Work order → Preflight → Authorize
  → Implement → Independent review → Correct → Test → Verify → Report
```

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
