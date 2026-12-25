# Thin wrapper around Alire + gprbuild so the common flows are one word.  Every
# target runs through `alr`, so the aunit and gnatprove dependencies resolve.

.PHONY: all build test prove format validation check clean help

all: build

## build       Build the tool, bin/adacache
build:
	alr build

## test        Build and run the AUnit suite in both modes (per-test output)
test: build
	alr exec -- gprbuild -p -j0 -XMODE=debug -P tests/test_adacache.gpr
	alr exec -- tests/bin/debug/test_runner
	alr exec -- gprbuild -p -j0 -XMODE=release -P tests/test_adacache.gpr
	alr exec -- tests/bin/release/test_runner

## prove       Run the SPARK proof (same flags as CI), bounded in time
#  PROVE_TIMEOUT only stops a wedged run.  phase1_guard.py first drops
#  gnatprove's phase-1 ALIs when a `gnatprove -u` left two of them
#  disagreeing on a source's checksum: from there gnatprove's own
#  gprbuild re-reads an ALI its compiler is rewriting and spins until
#  killed.  Its selftest runs first.  The lock holds the guard and
#  gnatprove together, because two gnatprove runs on one tree corrupt
#  each other's output.
PROVE_TIMEOUT ?= 30m
PROVE_OBJ := proof/obj
prove:
	python3 tools/phase1_guard.py --selftest
	@mkdir -p $(PROVE_OBJ)
	flock $(PROVE_OBJ)/.prove.lock sh -c '\
	  python3 tools/phase1_guard.py --obj $(PROVE_OBJ) proof/src src && \
	  timeout $(PROVE_TIMEOUT) alr exec -- gnatprove -P proof/proof.gpr \
	    -j0 --level=2 --checks-as-errors=on --warnings=error'

## format      Check formatting (no warnings)
format:
	alr exec -- gnatformat --no-project --check $$(git ls-files '*.ad[sb]')

## validation  Build with the validation profile (warnings are errors)
validation:
	alr --non-interactive build --validation

## check       Everything CI runs
check: validation test prove format

## clean       Remove all build artifacts
clean:
	alr clean
	-alr exec -- gprclean -q -XMODE=debug -P tests/test_adacache.gpr
	-alr exec -- gprclean -q -XMODE=release -P tests/test_adacache.gpr

## help        List targets
help:
	@grep -E '^## ' $(MAKEFILE_LIST) | sed 's/^## /  /'
