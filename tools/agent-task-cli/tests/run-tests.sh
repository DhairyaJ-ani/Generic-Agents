#!/usr/bin/env bash
# run-tests.sh — acceptance-criteria tests for agent-task.
# Creates disposable repos under /tmp/opencode and exercises every subcommand.
set -u

TOOL="$(cd "$(dirname "$0")/.." && pwd)/agent-task"
PASS=0; FAIL=0
RESULTS=()

check() { # $1=name $2=0/1 (0=pass) $3=optional detail
  if [[ "$2" == "0" ]]; then
    RESULTS+=("PASS: $1"); PASS=$((PASS + 1))
  else
    RESULTS+=("FAIL: $1${3:+ — $3}"); FAIL=$((FAIL + 1))
  fi
}

BASE="$(mktemp -d /tmp/opencode/agent-task-tests.XXXXXX)" || { echo "cannot create $BASE"; exit 1; }
trap 'rm -rf "$BASE"' EXIT

# new_repo <dir> — fresh repo with one commit on branch main
new_repo() {
  local dir="$1"
  mkdir -p "$dir"
  git -C "$dir" init -q -b main .
  git -C "$dir" config user.email "test@example.com"
  git -C "$dir" config user.name "Test"
  echo init > "$dir/file.txt"
  git -C "$dir" add file.txt
  git -C "$dir" commit -qm "initial commit"
}

R="$BASE/repo1"
new_repo "$R"
cd "$R"

# ---- AC1: start creates correctly-named worktree and branch ----
out="$("$TOOL" start foo 2>&1)"; rc=$?
wt="$BASE/repo1-foo"
[[ $rc -eq 0 && -e "$wt/.git" ]] && \
  git -C "$R" show-ref --verify --quiet refs/heads/agent/foo && \
  git -C "$wt" symbolic-ref --quiet HEAD | grep -q 'refs/heads/agent/foo' && \
  grep -q "$wt" <<< "$(git -C "$R" worktree list)" && \
  grep -q "$wt" <<< "$out"
check "AC1 start creates worktree+branch" $? "rc=$rc out=$out"

# ---- AC2: start twice fails clearly ----
out="$("$TOOL" start foo 2>&1)"; rc=$?
[[ $rc -ne 0 && "$out" == *"already exists"* ]]
check "AC2 start twice fails" $? "rc=$rc out=$out"

# invalid task-id
out="$("$TOOL" start 'bad/id' 2>&1)"; rc=$?
[[ $rc -ne 0 && "$out" == *"bare name"* ]]
check "AC2b start rejects path-like task-id" $? "rc=$rc out=$out"

# ---- AC6: list with 1 worktree ----
out="$("$TOOL" list 2>&1)"; rc=$?
[[ $rc -eq 0 && "$out" == *"foo"*"$wt"*"(clean)"* ]]
check "AC6a list shows one agent worktree" $? "out=$out"

# ---- AC3/AC8: finish shows review, rejects with n, main repo stays dirty ----
echo "work on foo" > "$wt/task.txt"
git -C "$wt" add task.txt
git -C "$wt" commit -qm "feat: foo work"
echo "user's own dirty change" >> "$R/file.txt"
before_status="$(git -C "$R" status --porcelain)"

out="$(printf 'n\n' | "$TOOL" finish foo 2>&1)"; rc=$?
[[ $rc -eq 0 && "$out" == *"feat: foo work"* && "$out" == *"rejected"* ]] && \
  git -C "$R" show-ref --verify --quiet refs/heads/agent/foo
check "AC3a finish shows log and rejects on n" $? "out=$out"

after_status="$(git -C "$R" status --porcelain)"
[[ "$before_status" == "$after_status" ]]
check "AC8a finish(reject) preserves dirty main repo" $? "before=[$before_status] after=[$after_status]"

# ---- AC5: rejected finish leaves worktree untouched ----
[[ -f "$wt/task.txt" ]] && git -C "$R" worktree list | grep -q "$wt"
check "AC5 rejected finish leaves worktree" $?

# ---- AC4 + AC3b: finish on y merges into active base branch (not main) ----
git -C "$R" switch -qc other-base
out="$(printf 'y\n' | "$TOOL" finish foo 2>&1)"; rc=$?
merged_sha="$(git -C "$R" rev-parse other-base)"
git -C "$R" merge-base --is-ancestor "$merged_sha" other-base && \
  ! git -C "$R" merge-base --is-ancestor "$merged_sha" main && \
  ! git -C "$R" show-ref --verify --quiet refs/heads/agent/foo && \
  ! git -C "$R" worktree list | grep -q "repo1-foo" && \
  [[ ! -d "$wt" ]]
check "AC4/AC3b finish merges into active branch, cleans up" $? "out=$out"

[[ "$before_status" == "$(git -C "$R" status --porcelain)" ]] || \
  { echo "WARN: main dirty state changed"; }

# ---- AC6: 0 worktrees, 2 worktrees, dirty flag ----
out="$("$TOOL" list 2>&1)"; rc=$?
[[ $rc -eq 0 && "$out" == *"no active agent worktrees"* ]]
check "AC6b list with zero worktrees" $? "out=$out"

"$TOOL" start bar >/dev/null 2>&1
"$TOOL" start baz >/dev/null 2>&1
out="$("$TOOL" list 2>&1)"; rc=$?
[[ $rc -eq 0 && "$out" == *"bar"* && "$out" == *"baz"* && "$(grep -c . <<< "$out")" == "2" ]]
check "AC6c list shows two worktrees" $? "out=$out"

echo junk > "$BASE/repo1-baz/uncommitted.txt"
out="$("$TOOL" list 2>&1)"
grep -q "baz.*dirty" <<< "$out" && grep -q "bar.*clean" <<< "$out"
check "AC6d list dirty flag" $? "out=$out"

# ---- AC8: dirty main repo survives start/list ----
before_status="$(git -C "$R" status --porcelain)"
[[ "$before_status" == *"file.txt"* ]] || { check "AC8b precondition dirty repo" 1 "$before_status"; }
"$TOOL" start qux >/dev/null 2>&1
"$TOOL" list >/dev/null 2>&1
[[ "$before_status" == "$(git -C "$R" status --porcelain)" ]]
check "AC8b start/list preserve dirty main repo" $?

# ---- AC7: abandon both paths ----
git -C "$BASE/repo1-qux" status --porcelain >/dev/null 2>&1
before_wt="$(git -C "$R" worktree list)"
out="$(printf 'n\n' | "$TOOL" abandon qux 2>&1)"; rc=$?
[[ $rc -eq 0 && "$out" == *"kept"* ]] && \
  [[ "$before_wt" == "$(git -C "$R" worktree list)" ]] && \
  git -C "$R" show-ref --verify --quiet refs/heads/agent/qux
check "AC7a abandon rejected keeps everything" $? "out=$out"

out="$(printf 'y\n' | "$TOOL" abandon qux 2>&1)"; rc=$?
[[ $rc -eq 0 && ! -e "$BASE/repo1-qux" ]] && \
  ! git -C "$R" show-ref --verify --quiet refs/heads/agent/qux && \
  ! git -C "$R" worktree list | grep -q "repo1-qux"
check "AC7b abandon confirmed removes worktree+branch" $? "out=$out"

# ---- boundary: finish/abandon unknown task-id, finish from wrong cwd ----
out="$("$TOOL" finish nosuch 2>&1)"; rc=$?
[[ $rc -ne 0 && "$out" == *"error"* ]]
check "B1 finish unknown task fails clearly" $? "rc=$rc out=$out"

out="$("$TOOL" abandon nosuch 2>&1)"; rc=$?
[[ $rc -ne 0 && "$out" == *"error"* ]]
check "B2 abandon unknown task fails clearly" $? "rc=$rc out=$out"

out="$(cd "$BASE/repo1-bar" && "$TOOL" start x 2>&1)"; rc=$?
[[ $rc -ne 0 && "$out" == *"MAIN repository"* ]]
check "B3 start from linked worktree fails clearly" $? "rc=$rc out=$out"

# detached HEAD in main repo: finish must fail clearly (stop condition)
out="$(git checkout -q --detach HEAD && "$TOOL" finish bar 2>&1)"; rc=$?
git checkout -q other-base
[[ $rc -ne 0 && "$out" == *"detached HEAD"* ]]
check "B5 finish in detached HEAD fails clearly" $? "rc=$rc out=$out"

# empty repo (no commits)
E="$BASE/empty"; mkdir -p "$E"; git -C "$E" init -q -b main .
out="$(cd "$E" && "$TOOL" start t 2>&1)"; rc=$?
[[ $rc -ne 0 && "$out" == *"at least one commit"* ]]
check "B4 start in empty repo fails clearly" $? "rc=$rc out=$out"

# ---- report ----
printf '\n%s\n' "----- results -----"
for r in "${RESULTS[@]}"; do printf '%s\n' "$r"; done
printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ $FAIL -eq 0 ]]