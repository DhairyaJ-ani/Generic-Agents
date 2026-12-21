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

## opencode bug: --project . is unreliable for git repos across sessions (2026-12-20)

`opencode stats --project .` silently returns "no usage" for a git
repository if the repo's HEAD commit has changed since the session that
generated the usage data. Root cause, confirmed via direct sqlite query
on ~/.local/share/opencode/opencode.db: OpenCode mints a NEW internal
project_id for a git repo (apparently tied to repo state, in some cases
matching a specific commit hash) rather than keyed stably by directory
path. The `project_directory` table that should provide a path->id
fallback mapping is completely empty in this installation.

Practical effect: any retrospective stats query days/commits after a
project's real work happened will undercount or show zero, even though
the data exists under a different, no-longer-matched project_id.

Workaround: query the project table directly by directory
(`SELECT id FROM project WHERE directory = ?`) to find ALL project_ids
ever created for that path, then sum usage across each one — don't trust
a single `--project .` call for historical/cross-session totals on git
repos.

## Re-test after implementer.md rule changes (2026-12-20) — capability held, no regression

After adding four new rules to implementer.md (clarification: ask about
intent not technical difficulty; compute-don't-reason; scaffolding;
image-safety), re-ran the exact Round 3 transformer task verbatim —
same prompt text, same tinyshakespeare corpus, same sandbox image and
resource limits as the 2026-12-17 baseline, with implementer.md injected
into the sandbox config (the original baseline never loaded a custom
agent persona at all — this re-run is the first time this specific task
has been tested WITH our agent rules active).

### Result: no capability regression, several improvements over baseline
- 5/5 tests passed (causal-mask invariant + 4 smoke tests).
- Loss: 4.2211 -> 1.5787 (train), val loss down to 1.7564 — sits between
  the two baseline runs (4.2715->1.4462 and 4.21->2.03/1.98 val), better
  val loss than either recorded baseline run.
- Zero unauthorized files (baseline Run 1 created an unauthorized
  REPORT.md). Zero doc/code mismatches (baseline Run 1 had one: a
  docstring claimed an unimplemented weight-init trick).
- Found and transparently disclosed two real bugs mid-task (an undefined
  variable crash, and a genuinely subtle dict-inversion bug — writing
  `{i: c for i, c in d.items()}` doesn't invert a dict, since i,c are
  already the (key,value) pair; needs `{v: k for k, v in d.items()}`).
  Diagnosed via real investigation (hypothesis after hypothesis, minimal
  reproductions, even reading bytecode) rather than guessing or asking —
  exactly the behavior the new clarification rule was meant to encourage.
- Retrained end-to-end after the fix even after correctly reasoning the
  original checkpoint was still valid (training only used the
  always-correct stoi map) — the more rigorous choice.
- Hit a real git/shell permission split (bare `git` denied, `/usr/bin/git`
  allowed), self-diagnosed and routed around it, then genuinely committed
  per the mandatory-commit rule: 2 commits, clean working tree, verified
  every committed file's hash matched the worktree before reporting done.

### Honest limitation
The sandbox's own run-data (including the Dec 17 baseline's granular
session timing) was deleted during a disk-cleanup pass earlier the same
day as this re-test, before anyone thought to preserve it for exactly
this kind of before/after comparison. Only the aggregate numbers already
recorded above (loss curves, pass/fail, wall-clock training time) could
be compared — a true reasoning/text/tool time breakdown comparison
against the original baseline run is not possible with the data
currently available. Lesson: before deleting any run/session data,
check whether a planned future comparison would need it.

### Speed/timing data for the 2026-12-20 re-test (see entry above)
Session breakdown from the sandbox's own opencode.db: tool-call time
12.21min (96% of active time, includes the 340.8s/5.68min training run
itself as pure compute wait — not deliberation), text 0.48min, reasoning
0min. Total session span: 17.79min end-to-end (investigation through
final report).

IMPORTANT CAVEAT: zero reasoning time here is NOT evidence the new rules
reduced reasoning — the sandbox's generated opencode.json sets
reasoning_effort: "none" for every model (same in the original 2026-12-17
baseline config), so reasoning-block generation was disabled in BOTH the
baseline and this re-test. This metric is not comparable to PhotoScene's
66%-reasoning finding (host/production config, reasoning enabled).

No genuine before/after speed comparison is possible for this specific
task: the original Dec 17 baseline's total session time was never
recorded (only training-step wall-clock: 196s for Run 2), and its
granular session data was deleted in today's cleanup before this
limitation was noticed. Total span (17.79min) is recorded here as a
reference point for any FUTURE re-test of this same task, not as
evidence of a speed change from today's rule edits.

## Open question: reasoning_effort "off"/"none" does not appear to suppress reasoning for Qwen4

Discovered 2026-12-20 while investigating why the sandbox re-test showed
zero reasoning-type session parts. The host's qwen4-64k config has
"reasoning_effort": "off" (confirmed in ~/.config/opencode/opencode.json)
— the same setting, functionally, as the sandbox's "none". Yet
PhotoScene's real measured data (2026-12-19, same model, same config)
showed 198 minutes of genuine `reasoning`-type session_part rows — 66%
of all active generation time that session.

This means reasoning_effort "off"/"none" does NOT appear to actually
suppress reasoning generation for this baked Qwen4 Modelfile, at least
on the host. Possible explanations, none confirmed:
1. The setting may be silently ignored for this model/Modelfile, the
   same category of bug as the 2026-12-18 finding that Ollama's /v1
   endpoint ignores num_ctx/num_predict for some configurations.
2. OpenCode's `reasoning` part-type classification may capture broader
   inline reasoning-style output than a strict thinking-block toggle.
3. Behavior may differ between the host's native Ollama provider and the
   sandbox's openai-compatible proxy provider, even with an identical
   body parameter name/value.

Not yet root-caused. Given 66% of PhotoScene's implementer time was
reasoning, and this setting was supposed to turn that off, this is worth
investigating directly next time there's room for it — e.g. a short
controlled test: one dispatch with reasoning_effort "off" vs one without
it set at all, on the host (not sandbox), checking session_part output
for each. If the setting is confirmed broken, consider filing it as a
real operational finding, since it affects every qwen4-64k dispatch made
so far under the assumption that reasoning was being limited.

### Update: reasoning_effort vs. "thinking blocks" are different layers (confirmed via OpenCode's own issue tracker)

Correction to the entry above. `reasoning_effort` is a request parameter
forwarded to the model's own chat template — whether it does anything at
all depends entirely on whether that model's template implements a code
path for it. Some models' templates have no such path at all and always
fall back to a hardcoded default, silently ignoring the parameter.
"Thinking blocks" (OpenCode's --thinking flag, session.toggle.thinking
keybind) appear to be a separate, display-layer concept — whether
reasoning content is shown in the TUI — not whether the model generates
it. The session_part "reasoning" rows we measured (198min on PhotoScene)
reflect genuinely generated content regardless of display settings.

Found direct confirmation this exact failure mode is real and known, not
specific to our setup: OpenCode GitHub issue #40777 reports
reasoning_effort "low" producing MORE visible reasoning than "max" on an
unrelated model — confirming this parameter is unreliable/inconsistent
across models in practice. Given Qwen4 is an abliterated community merge
(not a mainstream model with guaranteed first-class template support),
it's entirely plausible its chat template has no reasoning_effort code
path at all, meaning "off"/"none" is silently a no-op and the model
always reasons at whatever level is baked into its own template/weights.
Not yet definitively confirmed — would need to inspect the actual GGUF's
chat template to know for certain.

## Controlled test: reasoning_effort "off" vs "high" on host, same task (2026-12-20)

Identical prompt (is_balanced bracket-checker task), same model
(ollama/qwen4-64k), same --auto dispatch, two isolated throwaway
directories, only reasoning_effort changed between runs.

| | "off" | "high" |
|---|---|---|
| Reasoning | 143.97s | 73.47s |
| Text | 55.46s | 38.05s |
| Tool | 1.62s | 7.20s |
| Total active | 201.05s | 118.71s |
| Reasoning % | 71.6% | 61.9% |

Result: "high" produced ROUGHLY HALF the reasoning time of "off", and a
faster overall run — the opposite of what the parameter name implies.
This matches a real, independently-confirmed OpenCode GitHub issue
(#40777: reasoning_effort "low" produced MORE visible reasoning than
"max" on an unrelated model) — strong evidence this parameter's behavior
is genuinely inverted or inconsistent for non-mainstream model templates,
not specific to our setup.

CAVEAT: n=1 per condition. Both runs produced correct, fully-verified
working code (7/8 tests respectively, both committed cleanly), but took
different internal paths (B used a more direct approach, A ran an
additional exhaustive cross-check sub-investigation) — some of the time
difference could be ordinary run-to-run variance rather than purely the
setting's effect. Treat this as a real, suggestive data point, not yet a
statistically confident conclusion. More trials (3-5 per condition)
would be needed to be fully confident, but the direction (high <
off) is now corroborated by independent evidence elsewhere.

Tentative action: given "high" showed less reasoning time, a faster
run, and equally correct output in this trial, consider switching
qwen4-64k's host config from "off" to "high" — it's at worst neutral
and at best actively better on the one axis that matters (time), with
zero evidence it's worse. Revert the active ~/.config/opencode/opencode.json
back to "off" was NOT done yet as of this entry — the config currently
sitting live is "high" from this test. Decide and update before next
real work session.

## CORRECTION: reasoning_effort "off" vs "high" — no real effect, earlier single-trial result was noise

Full 5-trial-per-condition batch (10 total dispatches), same task, same
model, host config, --auto, each independently verified against an
exhaustive brute-force oracle (87,381 strings per trial, length 0-8).

Quality: 10/10 trials produced fully correct code — 0 mismatches in
every single trial, both conditions. No quality difference whatsoever.

Speed: MEAN reasoning time off=101.3s vs high=100.7s — statistically
indistinguishable (0.6s difference). Within-condition variance was far
larger than the between-condition difference (off trials ranged
50.0s-196.8s, nearly 4x spread on the SAME setting). 

This corrects the earlier single-trial finding (143.97s off vs 73.47s
high, looking like high roughly halved reasoning time) — that was
ordinary run-to-run noise, not a real effect of the setting. CONCLUSION:
reasoning_effort appears to be a genuine no-op for qwen4-64k on this
host/native-Ollama-provider configuration — it neither helps nor hurts,
in either direction, on either speed or quality. Config has been left at
"off" (the safe, already-established default) since there is no
measured benefit to changing it. The earlier GitHub issue (#40777)
showing inverted behavior on a different model was a red herring for
THIS specific model/provider combination — a real phenomenon elsewhere,
just not applicable here.

Practical implication: the 60-70%+ reasoning-time share observed on
every qwen4-64k dispatch this week (PhotoScene 66%, these trials
~75-80%) is NOT something fixable via reasoning_effort — it reflects
the model's own default deliberation tendency, unaffected by this
parameter. The behavioral rules added to implementer.md tonight
(clarification, compute-don't-reason) remain the correct lever for this,
since the config-level lever does not work.

## ROOT CAUSE FOUND: reasoning_effort was the wrong parameter name for the native ollama provider

Confirmed via Ollama's own documentation: the native /api/chat and
/api/generate endpoints use a TOP-LEVEL field called `think` (boolean or
"low"/"medium"/"high" string), NOT `reasoning_effort`. The
`reasoning_effort` field is recognized only via Ollama's separate
OpenAI-compatibility layer (/v1/chat/completions), which internally maps
it to the same `think` value. OpenCode's "ollama" provider (used for all
qwen4-64k/qwen36-64k host dispatches) talks to the native API, not the
compat layer — so "reasoning_effort" in our opencode.json body has been
an unrecognized, silently-ignored field this entire time, for every
model, since this config was first set up.

This fully explains the 5-trial batch result: "off" and "high" produced
statistically identical reasoning time because NEITHER value was ever
reaching a real control — both were equally no-ops.

Good news: Ollama's own source confirms real template-level thinking
support for the Qwen family (Qwen35Renderer, toggles based on the
`think` parameter) — this was never a model-capability problem, purely
a wrong-config-key problem.

THE FIX (not yet applied/tested as of this entry): change
~/.config/opencode/opencode.json's qwen4-64k (and other Ollama models')
body from {"reasoning_effort": "..."} to {"think": false} (or
true/"low"/"medium"/"high"). This is untested — needs the same rigorous
batch-verification approach (5+ trials, independent correctness checks)
before trusting it actually suppresses reasoning, since we've now been
wrong about this parameter's behavior twice tonight.

## think parameter test (5 modes x 3 trials) — inconclusive, needs more trials with fresh energy

Tested think: false/true/low/medium/high on a harder task (interval
merging with contained-interval edge case), 3 trials each, 500-case
random verification per trial.

Quality: 14/15 verified clean (0 mismatches each). low-2 produced no
implementation file — NOT a failure: it correctly followed the
mandatory-preflight-then-wait rule and stopped awaiting authorization,
but the batch script's one-shot --auto dispatch never sent a follow-up
approval. This is a batch-script limitation, not a model defect; one
trial out of 15 took the "ask/wait" path unprompted while the other 14
proceeded straight through on the same task/config — real,
unexplained run-to-run behavioral variance worth remembering on its own.

Timing (mean reasoning time): false=169.8s, true=124.3s, low=86.5s,
medium=137.7s, high=367.2s (driven almost entirely by one 688.6s
outlier, the other two high trials were 181.4s/231.5s, in line with
other modes).

Honest read: NOT a confirmed fix. false did not suppress reasoning
anywhere near zero (actually 2nd-highest mean) — undercutting the
"wrong-parameter-name was the whole story" theory, or indicating
OpenCode's "reasoning" session_part classification captures broader
deliberative text than a strict model-level thinking toggle. low shows
a directional hint of being genuinely lower, but n=3 per condition with
this much variance (45s-688s range across the whole dataset) is not
enough to be confident. 

NEXT SESSION: either run a larger batch (8-10+ trials per condition) to
get past the noise, or find a way to directly inspect the literal HTTP
request body OpenCode sends to Ollama (e.g. intercepting/logging it)
to confirm with certainty whether "think" is even being forwarded
correctly, rather than continuing to infer purely from output timing.
Config has been restored to the original (reasoning_effort: "off")
after this test — no live changes left in place.

### high-2's 688.6s outlier, root-caused
Read the full transcript: this was NOT a reasoning loop or stuck
deliberation. It was a clean, efficient, well-justified session
(explicit fast-lane reasoning, real test execution, a genuine extra
sanity-check step citing "per compute, don't reason", real commit,
honest report) that hit repeated `Permission denied: shell` rejections
on compound git-verification commands, forcing several retry cycles —
the same harness-level permission friction seen elsewhere this week, not
a think-setting effect. This means the outlier is very likely
environmental noise, not evidence that think:high causes worse/longer
reasoning. Reinforces: the dataset needs more trials before concluding
anything about think's real effect, but there's no evidence here that
high is actually harmful to work quality or pacing.

## Decision (2026-12-20): split think settings by risk tier

- qwen4-64k (main/Budget-mode implementer): think="medium" — real fix
  applied (was the non-functional reasoning_effort:"off"). Chosen over
  "high" because the real-data gap between them was small/overlapping
  once high-2's shell-permission-noise outlier is excluded; medium is
  the more conservative default pending more evidence either way.
- qwen4-64k-fastlane (new, fast-lane dispatches only): think="low" —
  lowest measured mean reasoning time in testing, 0 quality
  regressions across all verified trials.

STANDING PLAN: once enough real fast-lane dispatches on
qwen4-64k-fastlane accumulate with zero quality regressions (matching
what medium/high achieve), consider switching the main implementer to
"low" too. Do not do this switch based on tonight's data alone — n was
too small per condition to be fully confident; this is a "watch and
confirm with real production use" decision, not a settled one yet.

## External evidence supporting medium (not high) as the better default

Found independent, external support for preferring medium over high for
Qwen-family reasoning effort, beyond our own small sample:

1. Simon Willison (simonwillison.net, Aug 2026) on Qwen3.8 27B — same
   reasoning-effort family: "Qwen 3.8 27B is excellent, but it defaults
   to wildly overthinking things... My strong recommendation: ignore
   that default. Run Qwen 3.8 27B on low or even no reasoning levels
   at first." Independent confirmation of the exact overthinking
   pattern we measured ourselves (60-80% reasoning share).

2. Kaitchup/Benjamin Marie benchmark series on Qwen3.8 reasoning effort,
   tested across MMLU/GPQA/IFBench/IFEval/LiveCodeBench/HumanEval:
   "Low turns out to be surprisingly competitive with medium, while
   xhigh produces much larger improvements on some workloads than on
   others." Real accuracy data, not anecdote, including coding-specific
   benchmarks.

3. Argo-Bench (arXiv 2610.02122): "Past medium, ... Qwen 3.8 Max...
   score[s] lower than at medium" — though noted as within confidence
   intervals, not treated as a confirmed regression. Matches our own
   honest treatment of the high-2 outlier.

Recalculated our own high vs medium data excluding the root-caused
high-2 outlier (shell-permission noise, not a real effect): high mean
206.5s (181.4, 231.5) vs medium mean 137.7s (101.5, 127.6, 184.1) — a
real, meaningful separation, not the small/overlapping gap initially
described. Medium is the better-supported choice on both our own
corrected data and external evidence.

This strengthens (not just maintains) the case for eventually testing
"low" as the main implementer default too, per the standing plan above
— external evidence suggests low may hold up fine for this model
family, not just as a fast-lane-specific compromise.

## CORRECTION: qwen4-64k-fastlane needed a real Ollama tag, not just a JSON config entry

Earlier tonight's setup (the think="low" fast-lane variant) added a JSON
entry to opencode.json's ollama provider block, but never actually ran
`ollama create qwen4-64k-fastlane -f <Modelfile>`. The JSON key under
an Ollama provider's "models" block is sent literally as the model tag
in requests to Ollama — it must correspond to a real, created Ollama
model, not an arbitrary alias OpenCode resolves internally. This caused
"model not found" failures when actually dispatching to it, confirmed
via `ollama list` showing no such tag existed.

Fixed by creating the real tag: `ollama create qwen4-64k-fastlane -f
Modelfile` (same base/num_ctx/num_predict as qwen4-64k's Modelfile — the
tag just needs to exist as a resolvable name; the think="low" behavior
comes from opencode.json's per-request body override, which works
correctly once the tag itself resolves).

LESSON: any new named model variant in opencode.json's ollama provider
block needs BOTH a real `ollama create <tag> -f Modelfile` AND the
opencode.json entry — the JSON entry alone is not sufficient. This
applies to any future fast-lane/tier variant we add.

## Compaction tax measured directly on poyon's compiler-vm-001 (2026-12-20)

The highest-risk, most context-heavy dispatch of the poyon project hit
THREE separate compactions in one session (compiler-vm-001: 4 new files,
full unit+e2e test suite, long Q1-Q11 preflight dialogue preserved
across each). Compaction points observed: ~34K in/6.1K out, then
~50.1K in/5.5K out (a third, not yet resolved as of this entry).

Applied the compaction.buffer: "5%" fix mid-session (default is ~15%),
but confirmed this does NOT help an already-running session — same
stale-config-at-session-start pattern as every other mid-session config
change tonight (browser-qa's model, the planner's provider list, the
fast-lane model tag). The fix is real (the gap between the first two
compaction points, ~34K then ~50.1K, suggests the threshold is moving in
the right direction as other sessions picked up the change), but this
specific long-running dispatch never benefited from it.

Quality impact: ZERO observed so far — each reconstruction accurately
recovered every approved design decision (Q1-Q11, exact OpCode contract,
VM/compiler design) without drift or loss, confirmed by direct
comparison of the "Decisions" and "Important Context" sections across
reconstructions. The cost is purely TIME (re-reading 6-8 files each
time), not correctness.

LESSON: for genuinely large, context-heavy dispatches (new multi-file
components with long preflight dialogues), consider starting that
dispatch's session freshly AFTER any compaction-related config change,
not mid-flight. Also consider whether very large single dispatches
(this one: 4 files + full test suite + extensive Q&A) should be split
into smaller sequential dispatches specifically to reduce compaction
exposure, even at the cost of more dispatch overhead — this is now a
real, measured tradeoff, not a theoretical one.

## Compaction fix, part 2: doubled context window using real Dec 17 benchmark data

Root cause of repeated premature compaction (4x in one compiler-vm-001
session): num_ctx was baked at 65536, and OpenCode's effective window
for compaction purposes is further reduced by output reservation
(output: 24576) before any buffer percentage is even applied -
leaving an effective usable window well under 65536.

Fix: recreated qwen4-64k and qwen4-64k-fastlane with num_ctx=131072
(double), using parameters ALREADY measured safe on 2026-12-17
(VRAM 14982MiB vs current 15050MiB, gen speed 62 tok/s vs 65 tok/s -
real data, not a guess). Updated opencode.json's limit.context to match.
Combined with the earlier compaction.buffer: "5%" fix, this should
substantially push back the premature-compaction point for future
sessions.

STANDING LESSON (re-confirmed yet again tonight): any model/config
change only affects genuinely fresh sessions started after the change -
never a currently-running one. Always start a new session after a
config fix of this kind, don't expect it to help mid-flight.

## poyon project complete — full capability test under real time pressure (2026-12-20)

Built a complete bytecode-compiled scripting language (lexer, parser,
compiler, stack VM, CLI/REPL) end-to-end using the Budget-mode
planner/implementer/reviewer workflow, under a self-imposed ~3hr target
(actual: ~5hrs, for real, documented reasons below). Final state: 93
passing tests, 220-case independent oracle cross-check (negative-
controlled), zero correctness bugs found at final verification — every
real bug was caught earlier, by review or careful manual checking.

### Real bugs found and fixed during the build (the actual evidence of
### review discipline paying off, not just process theater)
1. Parser: statement/block recursion had no depth guard (expression
   nesting did) — a {{{...}}} bomb could SIGABRT instead of erroring
   cleanly. Found by independent review, fixed with a regression test
   proving the fix works on the default 2 MiB stack.
2. Compiler: the originally-approved local-variable storage design
   ("Design A") was fundamentally broken for top-level block/for-init
   locals — proven by real e2e test failures, root-caused via direct
   trace analysis (not guessing), fixed with "Model B" (value stays on
   stack as its own slot, scope-exit pops it).
3. Compiler: if/while condition values leaked on certain control-flow
   paths — caused silent stack misalignment and unbounded growth in
   loops. Found the same session, same root-cause-analysis rigor.
4. Compiler (self-flagged, same implementer): loop/if bodies weren't
   separately scoped, causing per-iteration stack growth and stale
   reads for loop-body locals. Implementer found this itself as a
   known limitation, then fixed it with a dedicated regression test in
   a follow-up dispatch.
5. CLI/REPL: the single most severe bug of the project — the public
   `run()` function silently discarded ALL program output due to a
   buffer-capture mismatch (`std::mem::take` returned the output, but
   the caller ignored it and flushed the now-empty original buffer).
   85/85 tests were green and never caught this, because the one test
   touching `run()` only checked `is_ok()`, never actual stdout. Found
   by manual smoke-testing, not automated tests — a genuine lesson
   about the limits of "all green" as a correctness signal.

### Infrastructure failures hit and fixed mid-project (real cost, not
### wasted — each is a standing fix for every future session)
- A new model variant (qwen4-64k-fastlane) was added to opencode.json
  but never actually created as a real Ollama tag — "model not found"
  until fixed with a real `ollama create`.
- Confirmed (again) that config/model changes never help an
  already-running session — only fresh ones.
- Found and fixed OpenCode's premature-compaction bug in practice, live:
  one single dispatch (compiler-vm-001) hit FOUR compactions, each
  costing a full context reconstruction (confirmed accurate every time,
  zero drift, but real time lost). Root-caused to num_ctx effectively
  being far smaller than configured once output-reservation and the
  default ~15% buffer are applied. Fixed with compaction.buffer: "5%"
  and doubling num_ctx to 131072 (using REAL benchmark data from
  2026-12-17, not a guess: near-identical VRAM/speed cost).
- A genuine duplicate-dispatch risk (two implementer sessions briefly
  live on the same working directory during a time-pressure handoff)
  was caught and resolved before any file collision occurred.

### On reasoning_effort / think, and tonight's rule changes
compiler-vm-001 specifically showed 82% reasoning share (232 of 284
active minutes) — HIGHER than PhotoScene's 66% and higher than the
controlled batch tests from earlier tonight (70-80%). This is NOT
evidence the clarification/compute-don't-reason rules failed — this
task was genuinely harder and more novel (hand-deriving bytecode stack
semantics for a real VM) than anything the rules were tested against
(bracket-matching, interval-merging). The rules target QUALITY of
reasoning (investigate vs. guess, compute vs. hand-derive) not
quantity, and the real bugs found/fixed above are direct evidence that
reasoning time this session was going toward genuine, productive
investigation, not circular deliberation.

### Time accounting (honest)
~3hr target, ~5hr actual. Real causes, not scope creep: the
qwen4-64k-fastlane Ollama-tag bug, the four-compaction compiler-vm-001
session, and the duplicate-session handoff all cost real, identifiable
time — each is now a standing, fixed, documented lesson for future
sessions rather than a one-off loss.

## Major infrastructure change: Qwen4 moved from Ollama to direct llama-server (2026-12-21)

Separate dedicated session investigated and implemented a direct
llama.cpp server (bypassing Ollama entirely) for Qwen4, with manual
expert-placement tuning (--n-cpu-moe) and MTP speculative decoding —
neither available through Ollama's own API.

### Real measured results (not estimated)
- Fast lane (reasoning_effort=low): 77.4 tok/s mean (min 71.4),
  78% MTP draft-token acceptance — vs Ollama's 55.5-58.5 tok/s for the
  equivalent lane. ~32-39% faster.
- Main lane (reasoning_effort=high): 76.0 tok/s mean, 76% accepted —
  vs Ollama's ~47 tok/s at the same 131072 context. ~60% faster.
- Peak VRAM: ~14.87GB of 16.3GB (~1.4GB headroom). Grew only ~20-70MiB
  under a 32k-token prompt — context growth is cheap on this setup.
- Tuning sweep result: draft-max 1 beats 2/3/4; n-cpu-moe=22 is ~2
  tok/s faster than 23 but leaves less VRAM headroom (~1.2GB) — 23 was
  chosen as the safer setting.
- Tool-calling verified working: structured tool_calls function
  correctly, a real `opencode run --auto` dispatch created and ran a
  file successfully through this server.

### Final server config
Runs as a systemd --user Quadlet unit (not a bare podman run) at
~/.config/containers/systemd/qwen4.container — container name `qwen4`,
port 127.0.0.1:8080, image ghcr.io/ggml-org/llama.cpp:server-cuda13.
Key flags: -c 131072 -ngl 99 --n-cpu-moe 23 -fa on --cache-type-k q8_0
--cache-type-v q8_0 --jinja --spec-type draft-mtp --spec-draft-n-max 1.
Model file: ~/models/qwen4.gguf (33GB, same Q4_K_M quant as the Ollama
blob). NOT set to auto-start (not `systemctl --user enable`d) — must be
manually started with `systemctl --user start qwen4` and stopped with
`systemctl --user stop qwen4` when not in use, to avoid occupying VRAM
24/7.

### Thinking-control mechanism change (important, different from Ollama)
This server's chat template reads `reasoning_effort` (values: xhigh,
high, low, off) and/or `enable_thinking` (true/false) via per-request
`chat_template_kwargs` — NOT Ollama's `think` field, which this
template silently ignores. Critically: **"medium" does not exist on
this server** — it would raise a template error. The old Ollama
think=medium (main) / think=low (fastlane) split is replaced with:
main lane = reasoning_effort "high" (the template's own default),
fast lane = reasoning_effort "low". An "xhigh" lane is available as an
optional escalation tier for especially hard tasks.

IMPORTANT OPEN ITEM: tonight's earlier batch-test data favoring "low"
over "medium"/"high" was measured on OLLAMA's think parameter — a
DIFFERENT mechanism than this server's reasoning_effort. That data does
NOT directly transfer; the math-operator comparison task should be
re-run on this actual server (llamacpp/qwen4-64k vs
llamacpp/qwen4-64k-fastlane) before deciding whether low or high should
be the real main lane here.

### Config state
New "llamacpp" provider added to ~/.config/opencode/opencode.json,
pointing at http://127.0.0.1:8080/v1, with model entries qwen4-64k
(reasoning_effort high) and qwen4-64k-fastlane (reasoning_effort low),
both backed by the same modelID "qwen4" (one server, one process,
two lanes via per-request body params — exactly mirroring the earlier
Ollama think-based lane split, just a different field name). The
original "ollama" provider block is UNTOUCHED — Ollama's own
qwen4-64k/qwen4-64k-fastlane tags still exist and work independently.
Dispatch names have NOT yet been migrated anywhere (planner prompts,
dispatcher scripts) — this is still pending, intentionally sequenced
after re-validating output quality (see TODO below).

### Operational rule: mutual exclusion with Ollama
Do NOT run the llama-server qwen4 container at the same time as
Ollama's own big models (qwen4-64k, etc.) — both compete for the same
~15GB VRAM. `systemctl --user stop qwen4` before using Ollama's Qwen4
variants; `systemctl --user start qwen4` to resume the faster server.

### Remaining TODO (in order, from the implementing session)
1. Grep for hard-coded "ollama/qwen4" references in planner prompts/
   dispatcher/agent files and migrate to "llamacpp/qwen4-64k" naming —
   ONLY after step 2 passes.
2. Re-run poyon's math-operator task through llamacpp/qwen4-64k and
   llamacpp/qwen4-64k-fastlane; compare correctness AND speed against
   the existing Ollama-based results. Output quality on this new
   server is the one thing not yet verified.
3. Decide main lane: high vs low, based on step 2's real results, not
   assumed from the old Ollama data.
4. Check concurrency behavior — the server has 4 request slots sharing
   one KV cache and CPU-bound experts; parallel dispatches may slow
   each other down. May need -np 1 or 2 if parallel dispatch is common.
5. Confirm non-interactive opencode run permission behavior holds the
   same way it did on Ollama (same --auto / saved-approval requirements).
6. Confirm opencode correctly handles reasoning_content with no empty
   outputs (not yet seen, but not exhaustively tested either).

### Shelved
- REAP expert pruning: NOT needed, speed goal was met without it via
  this llama-server + MTP approach instead. Notes preserved in case
  revisited later: upstream REAP only lists Qwen3-family models (would
  need a new Qwen4 MODEL_ATTRS entry), and the saliency-collection step
  needs a rented GPU for the full BF16 source weights (~114GB) — not
  feasible on local 48GB combined memory, contrary to earlier hope.
- The earlier Ollama systemd env-var experiment (LLAMA_ARG_N_CPU_MOE)
  caused an immediate OOM crash and was fully reverted before this
  llama-server work began — Ollama itself was never modified long-term.

### Cleanup (same session)
Removed from Ollama: qwen36-64k, batiai/qwen3.6-27b:iq3,
batiai/qwen3.6-27b:iq3-32k, qwen3.6-27b-iq3-8k, qwen3.6:35b-a3b,
glm-4.7-flash, qwen3.8:27b — ~113GB reclaimed. Corresponding stale
entries removed from opencode.json's ollama provider block. Backups
taken before and after.
