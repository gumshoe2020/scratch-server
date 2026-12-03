You are fixing scratch-server's Nix coverage receipt after a bertie-tls pin move. This prompt is
authoritative. Read it fully, then the tails of dev/PROGRESS.md and dev/NOTES.md for background.

Working directory: ~/src/scratch-bertie-1362c09 (a git worktree of ~/src/scratch-server),
branch `deps/bertie-1362c09`. HEAD d111a48 moves bertie-tls from 380c23f to 1362c09 (Cargo.toml,
Cargo.lock, nix/coverage.nix cargoHash, one-line API fix in src/tls.rs: `TLSkeyscheduler::new()`).
The Rust build and the server work: 600 handshakes passed on a test container.

## The problem
`nix build .#coverage` reruns bertie-tls's F* proofs inside the build (nix/coverage.nix,
`verify = "python3 scripts/verify-fstar.py"`, log at target/ci-logs/fstar/fstar.log inside the
bertie source). In this setup 21 of 22 F* modules pass and `Tls13formats.Rfc8446_spec` fails
(exit 1) on every run. Bertie's own CI passes all 22 at 1362c09. That module was added in bertie's
RFC 8446 plan phase P3 and this is its first time through scratch-server's Nix check. Leading guess
(unverified): a toolchain or option difference between bertie's CI and scratch-server's Nix
(F*/Z3/hax versions, rlimit or z3 options, flags, module order, environment). The F* error text has
never been captured.

Separately: with parallel F* jobs a second module was killed by signal 9. The Docker VM has 8 GB,
so that was memory. One F* job at a time fixed it. Keep F* single-job for every run, and record in
NOTES.md exactly how you enforce it.

## How to run Nix
Nix runs in Docker, not on the host. Use:
  sh ~/.openclaw/workspace/tmp/b1362/nixrun.sh ~/src/scratch-bertie-1362c09 build .#coverage -L
(the same container and store volume as nix-build.sh). Each F* run takes about 20-40 minutes. Don't
start runs you don't need, and never run two at once.

## Milestones (update dev/PROGRESS.md as each completes; log decisions and evidence, timestamped, in dev/NOTES.md)
M1. Capture the actual F* error for Tls13formats.Rfc8446_spec, verbatim, plus the exact F* command
    line and options used. Save it to dev/logs/bertie1362-rfc8446-fstar.txt. Acceptance: that file
    contains the F* error message(s) with file:line locations.
M2. Find the cause. Compare what bertie's CI uses at 1362c09 (bertie's CI workflow and toolchain
    pins; read-only references: ~/src/bertie-rfc-p5, ~/src/bertie-toolchain, or the bertie-tls source
    in the Nix store) with what scratch-server's Nix uses. Acceptance: NOTES.md names the specific
    difference, with evidence (versions or options on both sides) showing it explains the failure.
M3. Fix it in scratch-server's Nix setup so the module verifies there exactly as in bertie's CI.
    Acceptance: a clean `nix build .#coverage` exits 0. The receipt shows all 22 F* modules verified,
    and NOTES.md records bertie-tls's proven / tested / trusted / unverified line totals from the
    receipt. (Andrew has seen an unconfirmed 84.0%, 4,286 of 5,104 lines; report what you measure,
    not that number.)
M4. Regression. `cargo test` passes, and `nix flake check` passes or any failure is shown to
    predate this branch (compare with ~/src/scratch-server main). Commit on `deps/bertie-1362c09`
    with a clear message. Acceptance: `git status` clean, commits on top of d111a48.

## Non-negotiables
- Never weaken a proof to get green: no admit/assume/lax, no skipping or excluding the module, no
  raising rlimits or changing options beyond what bertie's own CI uses for that module, no editing
  bertie's F* or Rust. A failing proof must keep failing the receipt.
- If the only fix is a change to bertie itself, or to matching bertie CI that you can't reproduce,
  STOP after M2. Write it up in NOTES.md under "ESCALATION" and finish. Don't improvise.
- Work only in ~/src/scratch-bertie-1362c09. Everything else (other repos, the Nix store) is
  read-only.
- Don't touch Docker containers, images or tags: no `docker build`, `docker tag`, `docker rm/stop`.
  Containers on ports 8099 and 8199 are live. nixrun.sh's `docker run --rm` is the only Docker use
  allowed.
- No git push, no PRs, no remote changes.
- Resolve small ambiguities by choosing sensibly and logging the choice in NOTES.md. Don't stop
  for them.

## Out of scope
Rebuilding or deploying the server image, README/COVERAGE.md/EVOLUTION.md updates, the Nix sandbox
question, Linux builds.

When finished, the last lines of dev/PROGRESS.md must say DONE (M1-M4) or ESCALATED (after M2),
with a one-paragraph summary.
