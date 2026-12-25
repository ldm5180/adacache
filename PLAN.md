# adacache: remember a test's pass, and only when it is safe to

**Abandoned, 2026-12-25**; the README says why.  What follows is as it stood.

Status, 2026-12-25: stages 0 to 2 are done.  Stage 3 is built and its watch has
begun: no test is skipped yet.  Stage 6, the compile cache, is built, has met its
exit check, and serves.  The repository is public; the rest of stage 7 is still to
come.

adacache runs a test command and remembers that it passed.  Asked to run it
again with nothing changed, it replays the stored output and does not run it.
It is for Ada first: AUnit suites and Gherkin feature runners, which are both
one executable reading some files.  It also caches GNAT's compiles, as ccache does
C's (stage 6).

**The rule everything else serves: when in doubt, run.**  A needless run costs
seconds.  A false pass hides a bug.  No feature or speed-up may trade the
second for the first.

## What was measured

On the first adopter, a private tree of 27 Ada crates with 41 test runners,
each runner was run in a `bwrap` sandbox with no network, a cleared
environment, and only its fixtures, the toolchain, `/usr` and the time zone
visible.

| | release build | coverage build |
|---|---|---|
| passed in the sandbox | 38 of 41 | 38 of 41 |
| run time, all runners added up | 134 s | 559 s |
| wall time | 33 s, six at once | 121 s, seven at once |

- Two of the three that failed use the network and stay uncached.  The third
  asks for a file under `/sys`.
- Those two take 89 s of the 693 s, so about 600 s is the most a perfect
  cache could save on a full run.  The real saving will be less.
- Reading and hashing about 0.5 GB of runners and fixtures took 0.3 s with the
  files already in memory.
- The coverage runs wrote 5,751 counter files, 41 MB.
- **Not known:** how often a runner is asked for again unchanged.  Stage 3
  measures it before anything is skipped.

## The first users

| project | what it is for |
|---|---|
| [sml-ada](https://github.com/ldm5180/sml-ada) (public, MIT) | The worked example.  One AUnit runner, `tests/bin/<mode>/test_runner`, built in debug and release: small enough to follow every step, and anyone can repeat it. |
| the private tree measured above | The load.  41 runners, long suites, coverage builds: it decides whether the time saved is worth it. |

Other public Ada projects are welcome as users.  Until stage 4 serves hits it
saves nobody any time, so no project should require it yet.

## The safety rules

1. **Only a pass is stored.**  Exit status 0, nothing else.  A failure always
   runs again.
2. **Everything visible is in the key, by content.**  Never a time stamp, never
   a name alone.
3. **What is not declared is not visible.**  The sandbox shows the command only
   its declared inputs, so a forgotten input makes the test fail.  It cannot
   make a stale pass.
4. **No sandbox, no cache.**  Where `bwrap` is missing or refused, the command
   runs as it would without adacache, and nothing is stored or served.
5. **Every pass expires, by default at midnight.**  So each command really runs
   at least once on any day it is asked for, and a lucky pass from a flaky test
   cannot live long.  Age counts from the start of the real run, and a hit
   never renews it.  Configurable: see "Settings".
6. **Inputs are hashed before and after the run.**  If they differ, nothing is
   stored.
7. **A command opts in.**  Tests that use the network, or depend on the time of
   day or on timing, stay out.
8. **Any problem is a miss.**  A damaged entry, an unknown format, an unreadable
   file, a full disk or a lost race means: run it.
9. **A skipped test says so.**  The output starts with the time of the real run
   and its key.  It never looks like a fresh run.
10. **Some hits are run anyway, by default one in twenty.**  If a stored pass now
    fails, adacache fails the command, deletes the entry and stops serving that
    command until a person clears it.  The rate is configurable; what happens
    on a failure is not.
11. **One switch turns it off.**  `ADACACHE=off` runs everything.  A release gate
    always uses it.

## What goes in the key

SHA-256 over a list of records, each with its kind and length written first, so
that `"ab" "c"` and `"a" "bc"` can never give the same key:

- adacache's own version, its executable's hash and the key format's number
- the command's executable, arguments and working directory
- every shared library it loads, by content
- every declared file: path, content, mode, and a link's target
- every declared directory: its full listing too, so an added file is a miss
- the declared environment variables and their values; all others are removed
- the time zone files
- the kernel's release and version, the processor's model and flags, which
  processors are online and allowed, the user, and the resource limits
- the sandbox program's hash and the options it is given

The date and the settings are not in the key.  An entry records when its real
run started, and its age is judged when it is looked up, so a stricter setting
applies at once to passes already stored.

The working directory being in the key means one worktree never uses another's
result.  That is deliberate for now: GNAT's debug information names the
directory too.  Mapping it out did give identical executables in a small trial,
so sharing can be considered after stage 5.

## The command

    adacache run --name parser-tests \
      --read tests/data/parser --write obj/scratch/parser \
      -- bin/release/parser_tests

| option | meaning |
|---|---|
| `--read PATH` | visible, read-only, in the key |
| `--write DIR` | an empty directory the command may write in; discarded |
| `--save DIR` | as `--write`, but stored with the pass and restored on a hit |
| `--env NAME` | passed through, its value in the key |
| `--tool PROGRAM` | another program the command runs, shown and hashed with its libraries |
| `--proc` | the command's own processes under `/proc`; everything else there refuses to open |

`ADACACHE` is `off`, `watch` or `on`:

- `off`: run as if adacache were not there: no sandbox, nothing stored.
- `watch`: always run; store passes, and report what would have been skipped
  and whether it still passed.  **This is the default.**
- `on`: serve hits.  Until stage 4 opens it, it watches, and says so.

Also `adacache stats`, `adacache clear` and `adacache why NAME`, which says which
input made the last run a miss.

### Settings

| setting | option | variable | default | values |
|---|---|---|---|---|
| expiry | `--expire` | `ADACACHE_EXPIRE` | `midnight` | `midnight`, or an age such as `8h` or `7d` |
| recheck | `--recheck` | `ADACACHE_RECHECK` | `20` | `N`: one hit in N is run anyway; `1` runs every hit |

- `midnight` is the local or the UTC one, whichever comes first.
- When the option and the variable are both set, the stricter holds: a pass must
  satisfy both expiries, and the smaller N is used.  So a CI job can tighten
  every command at once, and cannot loosen one by accident.
- There is no value for "never expires" or "never recheck".
- A value adacache cannot read is reported, and the command runs.
- A hit prints the settings it was served under.
- An expiry past midnight is only for a command that does not read the date.

Standard output and error are replayed byte for byte, so a script that reads a
runner's totals keeps working.  The order between the two streams is not kept.

## How it is built

- **Ada, with no crate dependencies.**  GNAT's own runtime has SHA-256 and
  process spawning.  A tool that decides whether tests run should be small
  enough to read in one sitting.
- **The decision is a proved SPARK core.**  It does no input or output: the key's
  encoding, the entry's parser, and one function that answers run or serve.
  The contract to prove: *serve* implies that the mode is `on`, a sandbox is
  available, the keys are equal, every stored hash matches, the pass has not
  expired under any setting given, the command is not stopped by rule 10, and
  this is not a recheck.
- **A thin shell around it** does files, hashing, `bwrap` and the clock, each
  behind an interface, so tests use a fake clock and a fake file system.
- **The store** is `$XDG_CACHE_HOME/adacache`, readable by its owner only.  An
  entry is written under a temporary name, then renamed, so a reader never sees
  half of one.  Least recently used entries go when it passes a size limit.
- **One user, one machine.**  A shared store needs an answer to "who may write a
  pass I will trust?", and that is out of scope.

## Stages

Every stage is test first, and ends with its exit check met.

| # | what | done when |
|---|---|---|
| 0 | Crate, CI, test and proof set-up | an empty suite and an empty proof pass in CI |
| 1 | Key encoding, entry format, decision function | proved; every line of "Must miss" that concerns the key, expiry or settings has a test |
| 2 | The sandbox runner | sml-ada's runner in both modes, and the private tree's 38, pass through it with **only** their libraries and declared paths visible, not all of `/usr` |
| 3 | The store, and `watch` | 300 would-be hits over at least two weeks of normal work, with none that then failed |
| 4 | `on`, for sml-ada and for release runs of the private tree's longest suites that qualify | two weeks with no failed recheck |
| 5 | `--save`, for coverage counters | a restored coverage report equals a real one, for every crate |
| 6 | The compile cache; it waits for no other stage | see below |
| 7 | A release: the repository is public already | the README's example is sml-ada, and works from a fresh clone; one project by someone else uses it; then an Alire release |

**What stage 2 found.**  sml-ada's runner passes in both modes with nothing
declared but itself.  Of the private tree's 41 release runners 39 pass, seeing
only their libraries and what is declared; the two left use the network.  Seven
of the 39 look at themselves under `/proc`, or run small programs: that is why
`--proc` and `--tool` exist.  A second run of each of the 39 was a hit, and
passed.  Coverage builds wait for stage 5.

**Stop rules.**

- If stage 3 finds one false would-be hit, the cause is found and closed, and
  the count of 300 starts again.
- If stage 3 shows less than a quarter of suite run time would be saved, stop
  there: the tool is not worth its risk.

Why 300: with no failures in 300, the true failure rate is below 1% with 95%
confidence, if the hits are independent.  They will not be entirely, which is
why rule 10 stays on for good.

## Must miss, or must not store

Each is a test that has to fail first:

- one byte changed in the executable, a library, or any declared file
- a file added to, removed from or renamed in a declared directory
- a mode bit or a link's target changed
- an argument, its order or its boundaries changed
- a declared variable changed, or set to empty instead of unset
- the time zone, kernel or processor count changed
- an input edited while the command runs
- a pass past its expiry, by one second; one whose run began before midnight and
  ended after it; one dated in the future, because the clock was set back
- a stricter expiry or recheck given after the pass was stored
- a setting that cannot be read
- an entry cut short, altered, or written by another version
- two runs storing the same key at once; adacache killed at any point in a store
- a full disk; an unreadable input; a missing `bwrap`

And in the sandbox, each of these must fail the command: reading an undeclared
file, opening a connection, writing outside a `--write` directory.

## Known limits

- **The clock cannot be hidden.**  A test that passes in the morning and fails
  in the afternoon can be served its morning pass that same day, or for longer
  under a longer expiry.  Rules 5, 7 and 10 narrow this; they do not remove it.
- **Races inside a test.**  Same answer: a lucky pass can live until it expires.
- **A test sees some things no key can hold**, such as its process number and
  random numbers.  Rules 5 and 10 are the answer to these too.
- **Trouble with the sandbox can fail a command.**  If the disk fills while it
  runs, or `bwrap` cannot set up what was asked, the command fails where it
  might have passed without adacache.  It never passes where it would have
  failed.
- **Linux only.**  Elsewhere every command simply runs.
- **Whole commands, not single tests.**  Any code change makes a new executable,
  so remembering single tests inside it would save almost nothing.

## Stage 6: the compile cache

**Measured first.**  A trial wrapper timed a cold debug build of the whole first
tree, 3,587 compiles, eight at once, filled by one checkout and served to another
at a different path:

| compiling | plain | served |
|---|---|---|
| wall time | about 370 s | 122 s |
| processor time | about 1,850 s | 472 s |

- All 3,546 source units were hits.  The 41 misses are the main programs the
  binder writes afresh.
- Nearly all of the served build's 472 s is the trial's Python starting up,
  0.13 s a call.  The lookups took 38 s in all, 11 ms each.
- A unit's sources are 740 KB on average, about 3 ms to hash.
- Beyond the sources its `.ali` file lists, a compile that was traced opened only
  the compiler, the assembler, their system libraries and the time zone.

**The commands.**

    adacache config --root . --output obj/adacache.cgpr
    gprbuild --config=obj/adacache.cgpr ...

`config` has gprconfig describe the toolchain, then names a script as its Ada
compiler, which runs `adacache compile` on the real one.  The words are in the script
because gprbuild records every switch it gives, and compiles all again when they
change: a build with the cache and one without now leave each other's objects alone.
Projects need no change, dependencies are cached too,
and linking and other languages are left alone.

`--root` is what makes one checkout's objects another's: the compiler is told to
write that folder as `.` in what it makes (`-ffile-prefix-map`), so gdb has to be
started there or told where it is.  The compiler is also told to leave its own
command line out of the debug information (`-gno-record-gcc-switches`): it names
gprbuild's temporary files, which are others in each build.  The `.ali` has the
switches.  Without `--root` nothing is mapped, and an object is
only found again at the same path.

`--only` keeps the cache to one object folder.  Alire builds a dependency once, and
every mode and product of a project links that one, so without it a cached debug
build would put its objects into a product.  A compile that runs outside the folder
goes straight to the compiler: it is not looked up, stored or counted.

**What a compile must be to be stored.**  Anything else is compiled as if
adacache were not there:

- one Ada unit, with `-c` and `-gnatA`, and no switch adacache does not know
- silent, so there is never a warning to lose
- every file its `.ali` names is found where the compiler found it, which the
  time in the `.ali` confirms, and none was changed since it began
- no source it reads has the name of one of the three functions that put the
  date or the time in the object.  GNAT knows them by name, whoever declares them
- neither its object nor its `.ali` names the root, beyond the pragma files the
  `.ali` lists, which are put right when it is served
- its object is 16 MiB or less

**What is in the key**, always by content:

- the switches, the folder it runs in, and the configuration pragmas
- the names of the Ada files in every source folder, and the whole mapping
  from units to files, so a new file that would be picked first is a miss
- every source the `.ali` lists, with its path.  GNAT's own checksums would not
  do: they ignore comments, and so miss a moved line number
- the compiler, the assembler and their libraries, and adacache's version; not
  its executable, which each checkout builds for itself

The compiler is 50 MB, too much to hash for each unit, so its digest is kept with
its files' inodes, sizes and change times, and made again when one differs.
This is the one place a time is trusted.  The change time cannot be set by hand.

The compiler sees `PATH`, `TMPDIR` and `ADA_PRJ_INCLUDE_FILE`, which gprbuild
sets, and no other variable.  If one is set that GCC or GNAT would obey, nothing
is cached.

**The modes** are those of the tests.  `watch` compiles every unit and compares
the object and the `.ali` with what is stored; `on` serves, and compiles one hit
in N anyway to compare: 100 unless `ADACACHE_RECHECK` says, since a compile that
came out the same is far surer than a test that passed.  A difference stops all
serving until a person clears it.

**Never for a product.**  An object that ships is compiled by the compiler.

**Exit:** under `watch`, the first tree built at each of at least 20 commits in a
row of its history gives 5,000 hits or more and not one that differs.  Then `on`
is opened for compiles, and the cold build is timed again.

**Met.**  Two checkouts went through the last 20 commits, then one was built whole
again: 7,788 hits, each compiled and compared, none that differed.  A cold debug
build of the 3,546 units, eight at once, the two timed one after the other:

| compiling | plain | served |
|---|---|---|
| wall time | 201 s | 25 s |
| processor time | 1,377 s | 103 s |

A lookup takes 1 to 15 ms.  The 1 in 100 that is compiled anyway is part of the 25 s,
and one large unit among them can be 30 s of processor time.  All 3,546 units take
under 1 GB with the variants of 20 commits.

**What it still misses.**  In the last whole build 863 units were compiled that need
not have been: a commit had added sources to a folder they look in.  Tried again with
one empty package added there, 1,604 of the 3,546 units were compiled.  Only the names
the compiler could have looked for matter, and a narrower rule would have to be shown
to be as safe.

## Not in the plan

- **Proof results.**  `gnatprove --memcached-server` already caches them.  Three
  improvements belong upstream: tool versions in its key, not keeping timeouts,
  and removing old entries.
- **Choosing which tests a change reaches.**  That is the build system's job.
- **A shared or remote store.**

## Decisions, settled 2026-12-24

- **Name:** adacache.
- **Licence:** MIT, the same as sml-ada (`LICENSE`).
- **First users:** sml-ada, in public, beside the private tree.
- **Visibility:** public, from the first push.
- **Compiling:** wanted too, as ccache does it, and not left to a later decision.
- **Expiry and recheck:** midnight and one in twenty by default, both
  configurable.
