# adacache

A cache for building and testing Ada: compiles, as ccache's, and test commands
that passed.  `PLAN.md` holds the safety rules, the stages and
their exit checks; read it before changing what is stored or served.

**When in doubt, run.**  A needless run costs seconds; a wrong object or a
false pass hides a bug.  Every new branch, failure path and default falls on the side of running.

## Commands

- `make build`      the tool, `bin/adacache`
- `make test`       the AUnit suite in both modes (debug -O0, release -O3).
  It runs real sandboxes and fails without `bwrap`; it never skips
- `make prove`      SPARK proof of `src/`, level 2, checks as errors; must
  exit 0.  It holds `proof/obj/.prove.lock`; a manual `gnatprove -u` takes the
  same lock
- `make format`     `gnatformat --check` over the committed Ada sources
- `make validation` warnings are errors
- `make check`      all of the above, as CI runs them

## Layout

- `src/`        the core: pure SPARK.  A unit withs only other core units and
  the language: no files, no clock, no processes.  Every unit is named in
  `proof/src/core_closure_proof.ads`
- `src/shell/`  files, hashing, the sandbox, the clock, the command line.  It
  decides nothing: every decision is a call into the core
- `tests/`      one `<unit>_tests` pair per unit, registered in
  `adacache_suite.adb`
- `docs/tdd-log.md`  git-ignored TDD log, newest on top

The tool withs nothing but GNAT's runtime.  AUnit is for the suite.

## TDD (strict)

- Red, green, refactor.  The failing test first (a compile error or a failed
  assertion), then the least code that passes it, then a refactor under green.
- Every line of the plan's "Must miss" list is a test.
- Log each cycle in `docs/tdd-log.md`: the date, what changed, the RED output,
  the GREEN counts, what the refactor changed.
- No sleeps in tests: time is a parameter or a fake.
- A test's files go under a fresh directory it makes, never in the user's
  cache.

## Code

- Types over checks; contracts over exceptions; `Ok : out Boolean` over
  raising.  Short subprograms with one job.  No package state.
- Fix warnings; never suppress one without a comment saying why.
- Formatting is gnatformat's.

## Commits

gitmoji `:code:` prefix, then a capitalized subject of at most 72 columns with
no trailing period.  One change per commit.  No test, proof or format counts.
