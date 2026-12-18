# Work Order

## Identity
Task: agent-task-cli-001
Date: 2026-12-18
Planner: Claude Sonnet 5 (low)
Operating mode: Budget
Risk level: Low
Status: DRAFT

## Objective
Build a Bash CLI tool, `agent-task`, that automates the git-worktree-based
isolation workflow for delegating work to a local implementer model. It
replaces manually running `git worktree add`/`git worktree remove`/`git merge`
by hand before and after each delegated task.

## Requirements

### Functional
- `agent-task start <task-id>`
  - Must be run from inside a git repository.
  - Creates a sibling worktree at `../<repo-name>-<task-id>`.
  - Creates and checks out a new branch `agent/<task-id>` in that worktree.
  - Fails with a clear error if the worktree directory or branch already
    exists, rather than overwriting or silently reusing it.
  - On success, prints the absolute path to the new worktree.

- `agent-task finish <task-id>`
  - Must be run from the main repository (not from inside a worktree).
  - Looks up the worktree for `<task-id>`; fails clearly if it doesn't exist.
  - Shows `git log --oneline <base-branch>..agent/<task-id>` and
    `git diff <base-branch>..agent/<task-id> --stat` for review.
  - Prompts for explicit y/n confirmation before merging.
  - On confirmation: merges `agent/<task-id>` into the branch that was
    checked out in the main repo at the time `finish` was run, then removes
    the worktree and deletes the local branch.
  - On rejection (n): leaves the worktree and branch untouched and exits
    without merging.

- `agent-task list`
  - Lists every worktree whose branch matches `agent/*`, showing task-id,
    path, and whether it has uncommitted changes.

- `agent-task abandon <task-id>`
  - Removes the worktree and deletes the branch without merging.
  - Requires explicit y/n confirmation before deleting anything.

### Non-functional
- Pure Bash, no external dependencies beyond git itself and coreutils.
- Must work correctly when the main repo has uncommitted changes of its own
  (must not stash, discard, or otherwise touch the user's own working tree
  state).
- Clear, actionable error messages — never a bare git error dump with no
  explanation of what the user should do next.

### Explicit exclusions
- Does not handle merge conflicts beyond reporting that one occurred and
  leaving the repository in whatever state `git merge` leaves it (no
  auto-resolution, no `--abort` automation).
- Does not integrate with OpenCode directly (no API calls, no reading
  OpenCode config) — purely a git-worktree manager, callable by a human or
  by an agent via its shell tool.
- Does not support remote branches, pushing, or any networked git
  operations.

## Repository evidence
New project; no existing code to evaluate. Reference: this week's manually-
run worktree workflow (git worktree add/remove, git merge, as used in
Generic-Agents/agents/planner.md's "Git worktree isolation" section) is the
behavior this tool should automate.

## Approved design
A single Bash script, `agent-task`, dispatching on its first argument
(start/finish/list/abandon) to internal functions. State (which task-id maps
to which worktree path) can be derived directly from `git worktree list
--porcelain` and branch naming convention (`agent/<task-id>`) — no separate
state file needed, which avoids a whole class of state-goes-stale bugs.

## Risk assessment
Risk level: Low
Affected components: none (new, standalone tool; operates on throwaway
worktrees, not the user's primary working directory)
Failure consequences: worst case, a confused or failed git operation inside
a disposable worktree; the `finish` confirmation step is the one place a
mistake could affect the main branch, so that step needs the most care.
Reason for this level: explicit per-action confirmation before anything
destructive or branch-merging happens; no production system, no data, no
security boundary involved.

## Constraints
Compatibility: must work with git worktree as implemented in a reasonably
recent git version (assume git >= 2.30).
Performance: not relevant at this scale.
Security: n/a.
Data integrity: must never discard the user's own uncommitted changes in
the main repo.
Framework/version-specific requirements: none.
Operational restrictions: must not use git push, merge (except the one
explicit finish step), rebase, reset --hard, reflog, filter-branch, or
clean — consistent with implementer.md's permission rules.

## File ownership
### Authorized files
- Generic-Agents/tools/agent-task-cli/agent-task (new, the script itself)
- Generic-Agents/tools/agent-task-cli/README.md (new, usage docs)
- Generic-Agents/tools/agent-task-cli/tests/ (new, test scripts)

### Forbidden files
- Anything outside Generic-Agents/tools/agent-task-cli/.
- Generic-Agents/agents/*.md, Generic-Agents/templates/*.md (no touching the
  agent definitions or workflow templates themselves).

### Potential additional files
None anticipated; if the implementer believes it needs to create a file
outside this list, it must stop and report rather than proceeding.

## Acceptance criteria

| ID | Criterion | Verification method | Required evidence |
|---|---|---|---|
| AC1 | `start` creates a correctly-named worktree and branch | Manual test in a throwaway repo | Literal command output showing worktree path and `git worktree list` confirming it |
| AC2 | `start` fails clearly if the worktree/branch already exists | Manual test: run start twice with the same task-id | Literal error message, non-zero exit code |
| AC3 | `finish` shows diff/log and requires confirmation before merging | Manual test | Literal output of a `finish` run, both confirmed and rejected paths |
| AC4 | `finish` correctly merges into whatever branch was active in the main repo | Manual test on two different base branches | `git log` showing the merge commit on the correct branch |
| AC5 | `finish` (rejected) leaves everything untouched | Manual test | `git worktree list` unchanged after rejection |
| AC6 | `list` shows only agent/* worktrees with correct status | Manual test with 0, 1, and 2+ active worktrees | Literal output for each case |
| AC7 | `abandon` removes worktree/branch only after confirmation | Manual test, both confirmed and rejected paths | Literal output, `git worktree list` and `git branch` before/after |
| AC8 | Tool never touches the user's own uncommitted changes in the main repo | Manual test: dirty working tree in main repo, run every subcommand | `git status` identical before and after each subcommand |

## Verification plan
Exact proposed commands or procedures: create a disposable test git repo
under /tmp, exercise every subcommand and every acceptance criterion above
against it, capture literal output for each.
Expected results: as described per acceptance criterion.
Required environments: any machine with git >= 2.30 and bash.
Failure and boundary cases: empty repo (no commits yet), task-id that looks
like a path (contains `/` or `..`), running `finish`/`abandon` for a
task-id that was never started.
Limitations: not tested against very large repos or submodules.

## Permitted actions
Read/write within Generic-Agents/tools/agent-task-cli/. Create and operate
on disposable test repositories under /tmp for verification. git worktree
add/remove, git branch -d, git merge (only as part of implementing and
testing the finish subcommand itself, not as a side effect of other work).

## Prohibited actions
git push, git merge outside of implementing/testing the finish subcommand,
git rebase, git reset --hard, git reflog, git filter-branch, git clean,
any modification outside the authorized file list, any destructive command
against a repository other than the disposable /tmp test repos created for
verification.

## Assumptions and pending decisions
Assumption: git worktree is available and the git version is modern enough
to support it (git >= 2.30). Not verified yet — should be checked as part
of implementation, not assumed silently.
No high-impact unresolved decisions; this is Low risk.

## Stop conditions
- A required file outside the authorized list appears necessary.
- The implementer cannot determine the "base branch" reliably for the
  finish subcommand (e.g. detached HEAD state in the main repo).
- Any acceptance criterion cannot be verified with the planned method.

## Implementer preflight
(To be filled in by the implementer during its preflight, before
authorization.)

## Authorization
Authorized by planner (Claude Sonnet 5) on 2026-12-18 without separate
preflight round-trip, per Low-risk/1-hour-budget fast-track: file list,
stop conditions, and acceptance criteria reviewed and found sound.
Status: AUTHORIZED
