# agent-task

A small Bash CLI that automates a git-worktree-based isolation workflow for
delegating tasks. It replaces manually running `git worktree add` /
`git worktree remove` / `git merge` by hand.

State is derived directly from `git worktree list` and the branch naming
convention `agent/<task-id>` — there is no separate state file.

Requires: bash >= 4, git >= 2.30. No other dependencies.

## Commands

### `agent-task start <task-id>`

Run from the **main** repository (not a linked worktree, which must be
non-bare and have at least one commit).

- Creates a sibling worktree at `../<repo-name>-<task-id>`.
- Creates and checks out a new branch `agent/<task-id>` in it.
- Fails with a clear error (no overwrite, no silent reuse) if the worktree
  directory or the branch already exists.
- On success prints the absolute path to the new worktree.

```
$ agent-task start my-task
created worktree /home/me/code/my-project-my-task on branch agent/my-task
```

### `agent-task finish <task-id>`

Run from the **main** repository.

- Shows `git log --oneline <base>..agent/<task-id>` and
  `git diff <base>..agent/<task-id> --stat` for review, where `<base>` is
  the branch currently checked out in the main repo.
- Prompts `y/N`. On `y`: merges `agent/<task-id>` into that branch, then
  removes the worktree and deletes the local branch.
- On `n`: everything is left untouched.
- If the merge fails (conflict, or it would overwrite your own uncommitted
  changes), the repository is left in whatever state `git merge` left it —
  nothing is removed or deleted; resolve manually.

Your own uncommitted changes in the main repo are never stashed, discarded,
or otherwise touched.

### `agent-task list`

Lists every worktree whose branch matches `agent/*`:

```
task-id                 path                              (status)
my-task                 /home/me/code/my-project-my-task (clean)
other-task              /home/me/code/my-project-other    (dirty)
```

Prints `no active agent worktrees` when there are none.

### `agent-task abandon <task-id>`

- Removes the worktree and deletes the branch **without merging**.
- Requires explicit `y/N` confirmation; warns if the worktree has
  uncommitted changes (they will be lost).
- On `n`: everything is left untouched.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | success |
| 1 | error (missing repo/branch/worktree, merge failure, etc.) |
| 2 | usage error (bad arguments, unknown command) |

## Limitations

- No merge-conflict auto-resolution: on conflict, the repo is left in
  `git merge`'s state for you to resolve (or abort) manually.
- No remote/network operations, no task-id characters beyond
  `[A-Za-z0-9._-]` (no `/`, `..`, leading `.` or `-`).
- Not tested against very large repos or submodules.

## Tests

```
tools/agent-task-cli/tests/run-tests.sh
```

Runs the full acceptance-criteria suite against disposable repos under
`/tmp` and prints per-criterion PASS/FAIL.