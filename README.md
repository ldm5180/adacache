# adacache

Remembers that a test command passed and, asked to run it again with nothing
changed, replays its output instead of running it.  For Ada first: AUnit suites
and Gherkin feature runners.

**When in doubt, it runs.**  A needless run costs seconds; a false pass hides a
bug.

Under construction: see [PLAN.md](PLAN.md) for the safety rules and the stages.

## Develop

```sh
make build    # bin/adacache
make test     # the AUnit suite, both -O modes
make prove    # SPARK proof of the core
make help     # all targets
```

Needs Alire, and `bwrap` (bubblewrap) for the sandbox tests.  Conventions are in
[CLAUDE.md](CLAUDE.md).

## License

MIT, see [LICENSE](LICENSE).
