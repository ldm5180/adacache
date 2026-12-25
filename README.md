# adacache

> **No longer maintained (December 2026).**  It works and its tests pass, but it
> did not pay for itself.  Rebuilding from nothing was much faster, yet that is
> rare: in day-to-day work a tree's own `obj/` already keeps what did not change,
> and the first 1,192 real compiles through the cache hit nothing.  The code
> stays here to read or fork.

A cache for building and testing Ada, in two parts:

- **Compiles**, as ccache does for C: a unit that was compiled before, from the
  same sources with the same compiler, is not compiled again, in any checkout.
- **Tests**: a test command that passed, asked for again with nothing changed,
  need not run.  For AUnit suites and Gherkin feature runners first.

**When in doubt, it runs.**  A needless run costs seconds; a wrong object or a
false pass hides a bug.  See [PLAN.md](PLAN.md) for the safety rules and the
stages.

`ADACACHE` says what it does: `off`, `watch` (the default) or `on`.  Under `watch`
everything really runs, and adacache reports what it would have skipped and
whether that would have been right.  `on` serves compiles.  **Tests are not
skipped yet**, whatever it says.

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

## Compiles

Once in each checkout, have adacache write a configuration for gprbuild, and
build with it.  The project files do not change, and
neither do the switches gprbuild gives, so a build with the cache and one without
compile nothing again for each other:

```sh
adacache config --root . --output obj/adacache.cgpr
ADACACHE=on gprbuild --config=obj/adacache.cgpr -P my_project.gpr
```

- `--root` is the folder that differs between checkouts.  Objects are then shared
  between them, and their debug information names sources from `.`: start gdb in
  that folder.  Leave it out to share nothing and change nothing.
- `--only FOLDER` caches only what is compiled in an object folder below that one.
  Use it when a build you ship takes libraries that this one compiles too, as
  Alire's dependencies are: name your own object folder, and those are left to the
  compiler.
- A project with C sources too needs `-- --config=c` at the end of `adacache
  config`.
- Under Alire, put `alr exec --` before both, so that both find its compiler.

A unit is compiled as usual, and not stored, when the compiler has anything to
say about it, when a switch is one adacache does not know, or when a source it
reads can put the date or the time in the object.  Linking, binding and other
languages are left alone, and so is the main program the binder writes.

One hit in a hundred is compiled anyway and compared to the byte.  A difference
stops all serving until `adacache clear compiles`.

```sh
adacache stats               # hits, false hits, and the time each part took
adacache why parser.adb      # why a unit's last compile was not stored
```

**Do not build what you ship from it.**  A release is compiled by the compiler.
Sources should be on a local disk: a change made during a compile is noticed by
the clock that stamps files.

## Tests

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

## The store

Everything is kept in `$XDG_CACHE_HOME/adacache` (`~/.cache/adacache`), closed to
other users: up to 1 GiB of passes and about 5 GiB of compiles, those longest
unused going first.  `adacache clear` empties it.  Linux only.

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
