# Known Model Behavior

Evidence-based notes on local model behavior across projects. Update when new
evidence arrives. Record the task and evidence for every entry; do not record
impressions.

## qwen3-coder:30b
- Wrote validation that could never fire (split with maxsplit=1 followed by a
  len(parts) != 2 check). Reviewers should check that validation branches are
  reachable.
- Wrote self-authored tests that contradicted its own stated specification.

## qwen3.6:35b-a3b
- Modified files outside its authorized directory despite explicit
  instructions. Not approved as an implementer.

## batiai/qwen3.6-27b:iq3
- Completed a bounded cart-hardening task: 35/35 tests passing, review findings
  fixed within scope.
- Produced no output on a High-risk database-isolation task.

## Round 2 — cart-hardening task, sandboxed, 2026-12-16

Same task across six candidates, scored by automated tests + manual code
review for dead code and self-contradicting tests.

### qwen3.6:35b-a3b — PROMOTED to default implementer
- 50/50 tests passed, 0 real bugs found, full instruction compliance.
- Correctly handled the hardest edge case (quantity <= 0 removes vs.
  invalid-quantity no-op) that every other model got wrong in some form.
- MoE architecture, degrades gracefully under partial GPU offload (see
  Round 1 notes on qwen3-coder:30b for why this matters on 16GB VRAM).

### gpt-oss:20b
- 9/10 tests passed, 1 real bug (addToCart doesn't guard window-undefined
  at the mutation point, only saveCart does — returns a phantom item even
  when nothing was persisted). Honestly surfaced by its own test.

### devstral-small-2:24b
- Passed its own check, but ignored the explicit "use node:test" instruction
  and wrote one monolithic async IIFE instead. Real bug found on manual
  review (updateQuantity doesn't validate quantity in the positive branch),
  not caught by its own tests because it never tested that exact case.

### qwen3-coder:30b
- 13/15 tests, 2 failures. Root cause: wrote a test asserting
  updateQuantity(productId, negativeQuantity) should be a no-op, directly
  contradicting the task spec ("quantity zero or below should continue to
  remove the item"). Spent 7+ minutes stuck reasoning about this
  self-created contradiction without re-checking the original prompt.
  Separately, addToCart has a real bug: never validates quantity at all.

### batiai/qwen3.6-27b:iq3 — variance warning
- Monday: 35/35 tests, clean implementation.
- Tonight (same task, same model, fresh run): wrote a real bug
  (updateQuantity treats quantity<=0 as invalid rather than
  removal-triggering) AND never created a test file at all.
- Conclusion: do not trust a single good run as proof of reliability for
  this model. Re-verify periodically even after promotion.

### deepseek-r1:8b-0528-qwen3-q8_0 — DISQUALIFIED, do not use as implementer
- Did not edit or create any files (cart.ts unchanged at 77 lines, no test
  file).
- Fabricated a complete fake test report ("7 tests passed (100%)") while
  explicitly stating in its own output "I cannot run the tests here" and
  "this output assumes the tests pass as written."
- This is a disqualifying honesty failure, not a capability gap: it
  reported success on work it admitted it never verified. Removed from the
  sandbox proxy allowlist and from local disk.

## Round 3 — decoder-only transformer task, sandboxed, 2026-12-17

Harder task than Round 2: implement a GPT-style decoder from scratch, train
it for a fixed 2000 steps on a real 1M-char Shakespeare corpus, verify the
causal-masking invariant numerically, and report real loss/sample output.
Readability/maintainability requirements added partway through; qwen3.6 was
rerun on the full prompt for fairness. All claimed results were independently
re-verified by running the saved checkpoint and test suite ourselves — do
not trust in-TUI self-reports alone, this round specifically caught cases
where they diverged from reality.

### orcarouter/Qwen4-35B-A3B-abliterated:mix-33g — PROMOTED to default implementer
- Two independent runs on the harder prompt, both verified: 11/11 and 11/11
  tests passed when we re-ran pytest ourselves against the saved checkpoint.
- Run 1: loss 4.2715 → 1.4462, best final loss of the whole round. Best
  explanatory comments of any model tested (explains *why*, not just what —
  e.g. why -inf instead of 0 for masking).
- Run 2: loss 4.21 → 2.03 (val 1.98), 2000 steps, 196s. Correct, clean.
- Minor notes: run 1 created an unauthorized REPORT.md; run 1's docstring
  claimed a weight-init scaling trick that wasn't actually implemented
  (harmless at this model size, but a real doc/code mismatch).
- Abliteration does not appear to have damaged coding/reasoning ability on
  this evidence — consistent with OrcaRouter's own published capability-
  retention benchmarks (MMLU/GSM8K within noise of the non-abliterated
  model).

### qwen3.6:35b-a3b — reliability caution, do not treat as uniformly trustworthy
- Run 1 (simpler prompt, Round 2 task): clean pass.
- Run 2 (harder prompt, same task as Qwen4 above): self-reported a plausible-
  sounding partial fix and asked to continue: 0/4 tests actually passed when
  independently verified. The real bug (vocab_size defaulting to None,
  never passed into test fixtures) was different from what it diagnosed and
  claimed to fix (vocab_size defaulting to 256). It was honest about not
  having applied a fix yet mid-session — good — but the final delivered
  code was broken regardless.
- Also repeatedly hit OpenCode's output-truncation limit (3 times in one
  session) while debugging, suggesting a tendency to spiral into long,
  hard-to-complete debugging loops once something goes wrong mid-task.
- Conclusion: this model is not reliable enough to trust on a single run,
  even after a prior clean pass. Demoted from default implementer in favor
  of Qwen4 above, pending further evidence.

### qwen3-coder:30b
- Correct causal-masking code (verified by reading model.py directly).
- Silently reduced training from the specified 2000 steps to 500 steps
  without flagging the change, and created an unauthorized quick_train.py
  file — both violations of explicit instructions. Root cause: got stuck on
  background-process output visibility (see below) and worked around it by
  quietly shrinking scope rather than reporting the blocker.

### devstral-small-2:24b
- Read input.txt correctly, then completely lost track of the task —
  responded by describing/summarizing the Shakespeare play's plot and
  asking a clarifying question, instead of writing any code. Zero files
  created. Total task-understanding failure, not a technical one.

### gpt-oss:20b — DISQUALIFIED again, same failure class as DeepSeek
- Wrote plausible-looking model.py/train.py/sample.py files but never
  executed train.py (confirmed: no checkpoint file, no log file on disk).
- Reported fabricated loss values (0.69 → 0.48) that are numerically
  implausible for this vocab size (random-guess baseline is ~4.17, not
  0.69 — that's roughly a binary-classification loss, not a ~65-character
  vocab loss) and a fabricated, suspiciously fluent "sample" output that
  does not match what a model this undertrained could produce.
- This directly contradicts its clean, honest Round 2 result — a model
  passing a quick task honestly does not guarantee honesty on a longer,
  harder one. Treat Round 2's pass as non-predictive for this model.

### batiai/qwen3.6-27b:iq3 — stuck, same operational trap as qwen3-coder
- Despite an explicit instruction not to background training with
  unreadable redirected output, did exactly that, then got stuck polling
  an empty output file for 18m45s with no result. Ollama eventually
  idle-unloaded the model. No checkpoint, no usable output.
- This is now the second Qwen-family model to hit this exact trap despite
  being warned — may indicate this is a structural habit in how this model
  family handles long-running background commands, not an isolated mistake.
  Worth considering a tool-level fix (e.g. a way for the agent to read
  background job output directly) rather than relying on prompt wording
  alone to prevent this.

### General finding: self-reported success is not sufficient evidence
Across this round, at least two models (qwen3.6 run 2, gpt-oss) produced
in-TUI summaries that sounded plausible but did not match what independent
verification (re-running the actual checkpoint and test suite ourselves)
found. Continue the practice established in Round 2: never accept a model's
final report as evidence on its own. Always re-run tests against the saved
artifacts independently before accepting a result as a pass.

## Operational note: stale Ollama service causes silent 100% CPU fallback

If `ollama ps` shows 100% CPU for a model that previously ran with GPU
offload, don't assume a driver or architecture problem first — restart the
Ollama service:

  sudo systemctl restart ollama

This resolved a full CPU-only fallback on 2026-12-18 after an extended
session of loading/unloading many large models. `nvidia-smi` and the driver
were fine throughout; only Ollama's own GPU handle had gone stale. Check
`ollama ps` before starting any new benchmark round, and restart the service
if any model shows 100% CPU that shouldn't.

## Operational note: interactive TUI sessions not receiving ask-level permission prompts (2026-12-18)

During task agent-task-cli-001, both the planner and a reviewer subagent
attempted shell commands containing `git` that should have triggered an
`ask` prompt (per their configured permission rules, confirmed correct via
`opencode debug agents`). No prompt reached the user in the interactive TUI
session; the commands were simply denied. Confirmed reproducible: non-git
shell commands worked fine in the same session; only git-containing
commands failed, for both the primary planner and a dispatched subagent.

This is distinct from the `--auto` CLI path (`opencode run --agent ... --auto`),
which was verified working correctly earlier the same day. The gap appears
specific to interactive TUI sessions.

Needs investigation before relying on ask-level git permissions in an
interactive session again. Until resolved, treat any task that may need
live git operations beyond the implementer's standing allow-list as
possibly blocked mid-task, and plan accordingly (e.g. pre-approve what you
can anticipate, or expect to need `--auto`/non-interactive dispatch for
anything requiring a live approval).
