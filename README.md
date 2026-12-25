# adacache

Remembers that a test command passed and, asked to run it again with nothing
changed, replays its output instead of running it.  For Ada first: AUnit suites
and Gherkin feature runners.

**When in doubt, it runs.**  A needless run costs seconds; a false pass hides a
bug.

**It does not skip anything yet.**  Today it only watches: every command really
runs, and adacache reports which runs it would have skipped, and whether that
would have been right.  See [PLAN.md](PLAN.md) for the safety rules and the
stages.

## Install

From source, on Linux, with [Alire](https://alire.ada.dev) and `bwrap`
(bubblewrap):

```sh
git clone https://github.com/ldm5180/adacache.git
cd adacache && alr build --release    # bin/adacache
```

Or as a pinned dependency of an Alire crate, so that everyone who builds the
crate has the same one:

```toml
[[depends-on]]
adacache = "*"

[[pins]]
adacache = { url = "https://github.com/ldm5180/adacache.git", commit = "<40 hex>" }
```

```sh
alr exec -- gprbuild -p -P adacache.gpr    # builds it, once
alr exec -- adacache version
```

## Use

Put `adacache run`, a name and what the command reads before a test command:

```sh
adacache run --name parser-tests --read tests/data/parser -- \
  bin/release/parser_tests
```

The command runs in a `bwrap` sandbox that holds its own executable, the
libraries that loads, and what is declared.  Nothing else is there, so a file
you forgot makes the test fail instead of making a stale pass:

| option | the command may |
|---|---|
| `--read PATH` | read a file or folder |
| `--write FOLDER` | write in a folder, empty at the start and discarded after |
| `--tool PROGRAM` | run another program, with its libraries |
| `--env VARIABLE` | see an environment variable |
| `--proc` | see its own processes in `/proc` |

It has no network.  A test that needs one, or that depends on the time of day,
should not be run this way.

What it says goes to standard error, each line beginning `adacache: `.  Then:

```sh
adacache stats               # what skipping would have saved, and any false hit
adacache why parser-tests    # which input made the last run a new one
adacache clear parser-tests  # let a name go on after a false hit
ADACACHE=off make test       # run everything as if adacache were not there
```

A pass expires at midnight, and one hit in twenty is run anyway.  `--expire`
and `--recheck`, or `ADACACHE_EXPIRE` and `ADACACHE_RECHECK`, change that; when
both are given the stricter holds.  Neither matters until hits are served.

Passes are kept in `$XDG_CACHE_HOME/adacache` (`~/.cache/adacache`).  Linux
only.

## Develop

```sh
make build    # bin/adacache
make test     # the AUnit suite, both -O modes
make prove    # SPARK proof of the core
make help     # all targets
```

Needs Alire, and `bwrap` (bubblewrap), which the suite runs for real.  Conventions are in
[CLAUDE.md](CLAUDE.md).

## License

MIT, see [LICENSE](LICENSE).
