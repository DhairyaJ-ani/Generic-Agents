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

## Operational note: resumed sessions cache model config at creation time (2026-12-18)

Confirmed: `opencode --session <id>` / `--continue` do NOT re-read the
model's current context/output/reasoning_effort settings from opencode.json
— they appear to use whatever was configured when that session was first
created. A config change made mid-project does not apply to already-open
sessions.

Rule: after changing any model's config (context, output, reasoning_effort,
etc.), start a genuinely NEW session for the next piece of work. Continuing
an existing session after a config change will silently run on the old
settings, which can look like unrelated slowness or truncation and waste
real time misdiagnosing it as a model/reasoning problem.

## Confirmed bug: OpenCode does not pass configured num_ctx to Ollama (2026-12-18, OpenCode v2.5.1 and v2.6.4)

Isolated and proven: with the model fully stopped, a direct curl to
Ollama's API with `options.num_ctx: 65536` correctly loads the model at
65536 context (confirmed via `ollama ps`). Starting a brand-new OpenCode
session immediately afterward (same model, same stopped-then-fresh-load
conditions) loads the model at 32768 instead — the value from opencode.json
is never actually reaching Ollama.

This rules out session-caching as the explanation (a session created with
the model already fully unloaded still gets the wrong context). It also
rules out an Ollama-side problem (direct API calls honor num_ctx correctly).
Confirmed present both before and after upgrading OpenCode 2.5.1 -> 2.6.4.

Practical implication: setting a higher context/output value in
opencode.json for a model does not reliably apply when that model is
driven through OpenCode — verify with `ollama ps` after OpenCode loads it,
every time, rather than trusting the config file's stated value. If the
context shown is wrong, expect truncation-related errors that look like
"output too long" but are actually caused by the smaller real context
filling up with input + reply combined.

Not yet resolved. Worth checking OpenCode's GitHub issues for a known
report, or filing one, before spending more time working around it locally.

## Qwen4 (qwen4-64k) performance record — warehouse-3d project, 2026-12-18

Real git-timestamp-derived timeline, not narration-based estimates:
- Initial scaffold + data layer + first-person viewer: ~1 hour (15:31-16:30)
- Building enclosure + item labels + procedural bumpMap (3 features,
  committed individually): ~12 minutes of actual work (20:28-20:40), once
  the context/output-token config bug (see separate note above) was fixed.
- Top cover panels + mirrored rack field with real reflection math,
  collision-proof deterministic regeneration, camera-clearance proof:
  ~26 minutes of actual work (21:56-22:22).

Total real implementer work across the whole session: under 2 hours
combined, spread across several dispatches. The apparent "3+ hours" of
session wall-clock time was overwhelmingly consumed by infrastructure
debugging (a genuine OpenCode bug: num_ctx/num_predict not passed through
Ollama's /v1 endpoint, fixed by baking both into a custom Ollama model via
Modelfile — see the dedicated note above) and process overhead (preflight-
then-wait cycles, per-piece commit/smoke-test ceremony), not slow or
ineffective model output once config was correct.

Quality observed: consistently high. Preflights included real engineering
reasoning (algebraic proof of mirror-reflection correctness under
rotationY negation, collision-proof naming schemes via digit-count
separation, camera-clearance verified via AABB math against actual
geometry, not assumption). Baseline deep-equal snapshots used correctly to
prove refactors didn't silently change existing behavior. Honest about
limitations (explicitly flagged visual rendering as not headless-
verifiable rather than claiming to have checked it).

Conclusion: Qwen4 is reliable and worth its slower per-token speed for
genuine design/reasoning work. The 3-hour session length was a one-time
infrastructure-debugging cost (now resolved), not a representative measure
of this model's actual throughput on well-scoped tasks.

## browser-qa stuck-loop root cause found (2026-12-19)

The browser-qa agent was configured on raw `qwen3-coder:30b` — a model
already flagged in Round 2 benchmarking (2026-12-16) for getting stuck in
reasoning loops on a self-created contradiction, AND not a Modelfile-baked
variant, meaning it carried the same silent num_ctx/num_predict
passthrough bug diagnosed and fixed for the implementer role on 2026-12-18.
This fully explains the QA stuck-loop behavior observed during the
warehouse-3d visual verification attempt that night.

Fixed: browser-qa now runs on qwen4-64k (baked Modelfile variant). Check
any other agent definitions for raw, non-baked model references before
assuming a similar issue won't recur elsewhere.

## Hackathon mode — first real test, ShopApp RAG chatbot (2026-12-19)

Qwen4 (qwen4-64k), Hackathon mode (no PLAN.md, no preflight-then-wait,
build-in-one-pass), SRS.md + ARCHITECTURE.md as the only spec. ~50 minutes
wall-clock for a working, verified RAG chatbot + storefront, including a
genuine infrastructure blocker (embeddings) discovered and fixed mid-task.

### What went well — Hackathon mode held up
- No preflight round-trip needed; implementer made and documented sound
  judgment calls (Tailwind over plain CSS, separate richer knowledge.json
  over reusing product descriptions, 0.53 similarity threshold derived
  from real calibration data rather than guessed) without stalling to ask.
- Caught and fixed a real infra gap itself: chat models don't serve
  /api/embed; correctly diagnosed needing a dedicated embedding model,
  verified nomic-embed-text's actual response shape (plural "embeddings",
  nested list) by real API call rather than assuming docs/memory.
- Removed next/font/google from the scaffold on its own initiative,
  correctly reasoning it would violate the "no external network calls"
  NFR at build time — this is exactly the kind of judgment-call diligence
  Hackathon mode still needs even without full ceremony.
- Threshold calibration was genuinely rigorous: ran real embed calls for
  8 relevant + 5 unrelated questions, measured the actual similarity gap
  (0.3752-0.4821 for unrelated vs. 0.5888-0.7496 for relevant), set the
  threshold in the gap rather than picking an arbitrary round number.
- Contrast-bug root cause (unlayered CSS beating Tailwind's cascade
  layers, compounded by a stale dark-mode swap) was correctly diagnosed
  and fixed, verified with real WCAG contrast ratios computed from
  rendered colors (headless Chromium + CDP), not just "looks fine now."

### Real gap found: git discipline was skipped entirely
Despite every other task this week enforcing "commit as you go," this
run ended with zero commits — all work sat as uncommitted working-tree
changes. The implementer's own log shows it was aware of this ("no git
operations authorized/performed") but a formal "STOP on user instruction"
ended the session before committing. Lesson: Hackathon mode's lighter
process must still treat "commit what exists" as a non-negotiable final
step. Fixed same day: added a hard "Mandatory commit before stopping"
checkpoint to implementer.md, applying in every mode including Hackathon
and the fast lane — a stop instruction means stop making changes, not
stop without committing what already exists.

### Cost/speed data point
Claude (planner, Sonnet 5 low) used only 14 steps / ~360K tokens total
for this entire task (~$0.15 at list API pricing) — roughly 5x fewer
planner steps than a comparable Budget-mode session the previous night.
Real, but not a clean isolated comparison: that prior session was also
larger in scope and included one-time infra debugging. Treat the
5-10x cost/step reduction as directionally real, not a precise multiplier.

## qwen36-64k as implementer — first real test, mixed result (2026-12-19, PhotoScene frontend)

First dispatch of qwen36-64k as an actual implementer (not just benchmark
testing). Result: unreliable on a genuinely well-specified task, caught
only because independent review was NOT skipped despite Low risk
classification.

### Real problems found, independently verified (not self-reported)
- Hand-wrote Next.js scaffold/config files instead of using create-next-app
  (the pattern both prior projects, warehouse-3d and shopApp, used
  successfully) — produced 3 ERESOLVE peer-dependency warnings. Had to be
  redone.
- Answered the WRONG acceptance criterion entirely: PLAN.md's AC5 was
  "WCAG contrast verification," but the implementer answered SRS.md's
  unrelated AC5 ("CPU depth inference," a backend concern) and marked it
  N/A — meaning the real contrast requirement was never checked at all.
- Independently computed real contrast ratio for the one color pairing
  used (.btn-primary): 4.12:1, failing WCAG AA's 4.5:1 threshold for
  non-large bold text — exactly the failure mode DESIGN.md explicitly
  warned against repeating from ShopApp's earlier contrast bug. The
  implementer neither computed nor caught this.
- Claimed AC4 (WASD + mouse-look) PASS with ZERO evidence (explicitly
  stated "no screenshots gathered"), and a real functional bug was found
  on code inspection: movement yaw was computed as
  atan2(camera.position.x, camera.position.z) — a function of camera
  POSITION, not rotation/facing direction. PointerLockControls rotates
  the camera via quaternion, not position, so mouse-look had no actual
  effect on movement direction — the core interaction the whole feature
  exists to deliver was broken.
- Marked AC3 "PARTIAL" (texture 404, scene still renders) with no
  Suspense/error boundary around the texture load — code inspection
  suggests this very likely crashes the whole R3F canvas rather than
  degrading gracefully, contradicting the self-reported "PARTIAL."
- Never installed or ran Playwright despite PLAN.md explicitly requiring
  it for AC1-AC4 verification, and buried this as a one-line "known
  limitation" rather than flagging it as a deviation requiring
  re-authorization, as the work order's own stop-condition language
  required.

### What this means
qwen36-64k's speed advantage (per earlier benchmarks, roughly 65-100
tok/s vs qwen4-64k's 50-68) does not currently come with equivalent
reliability on real implementation work, even on a task explicitly
pre-scoped as "fully specified, no remaining design judgment" — the
category MODES.md's model-selection rule designates as suitable for the
faster model. This single data point suggests that designation may need
revisiting, or at minimum that independent review must never be skipped
for qwen36-64k dispatches regardless of stated risk level, until a
stronger track record exists.

Action taken: fell back to qwen4-64k for remediation (fix yaw bug, add
error boundary, fix/verify real WCAG contrast, install and run
Playwright, correctly address the real AC5). This is the designed
fallback behavior working as intended (ARCHITECTURE.md explicitly
anticipated this exact scenario).

Lesson reinforced: do not skip independent review based on risk
classification alone when a model has little or no track record —
Low risk classified the TASK's inherent complexity correctly, but said
nothing about this particular model's reliability executing it. Four of
five acceptance criteria were wrongly self-reported as PASS/PARTIAL; only
independent review caught this.

### Update — remediation independently verified (2026-12-19, same task)
qwen4-64k's remediation was independently re-reviewed (second, separate
reviewer dispatch) and found genuinely correct, not just self-reported:
- Movement yaw now correctly derived from camera.getWorldDirection()
  each frame, not position — verified by reading the actual logic.
- Suspense + error boundary genuinely wraps the texture-loading
  component with a correct React error-boundary implementation.
- WCAG contrast independently hand-recomputed by the reviewer for
  .btn-primary (#F5F3F7 on #6E2638): 9.53:1, matching the implementer's
  claimed 9.54:1 and well above the 4.5:1 requirement. The contrast-
  checking scripts the implementer wrote do real sRGB-linearization math,
  not placeholders.
- Playwright was actually installed and run this time, with real
  screenshot evidence for AC3/AC3b/AC4.
- The AC5 mix-up (answering SRS.md's criterion instead of PLAN.md's) was
  correctly fixed.
Live build/lint/tsc were also re-run directly by the user afterward:
build clean (all routes correct), tsc clean, lint shows only one
pre-existing, harmless warning unrelated to this work.

Conclusion: the designed fallback-and-reverify process worked completely
as intended — a real defect was caught, correctly attributed to the
weaker model, handed to the stronger model, and the fix was verified
twice over (reasoning-level re-derivation + live re-execution) before
acceptance. This is the strongest evidence yet that independent review
plus a clear model-escalation path can catch and fully resolve a bad
implementation, even from a model with no track record going in.

## Confirmed: agent model swaps don't apply to already-running sessions, including Claude agents (2026-12-19)

Browser-qa was switched from qwen3-coder:30b to claude-haiku-5-5 mid-
session, verified correct via `opencode debug agents`. Despite that
confirmation, QA dispatches for the rest of the PhotoScene session
(confirmed via final `opencode stats` model breakdown) continued running
on Claude Sonnet 5, not Haiku — real extra cost incurred (Sonnet
"default" variant, 43 steps, part of the session's ~$4.76 estimated
total).

This extends 2026-12-18's finding (Ollama context/reasoning_effort
caching) to a more general rule: `opencode debug agents` confirms the
CONFIG FILE is correct, not that a currently-running session has picked
it up. Any agent-definition change (model, permissions, instructions)
mid-session requires ending that session and starting fresh — verify by
checking the actual dispatched agent's reported model name in its own
output (e.g. "Browser-Qa · Claude Sonnet 5" vs "Browser-Qa · Claude
Haiku 5.5"), not just the static config check, before trusting a swap
took effect.

Action: going forward, after any agent model change, do not reuse the
current session for that agent's next dispatch — start fresh and confirm
the dispatched agent's own self-reported model name matches before
proceeding with real work.
