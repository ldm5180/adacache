"""Plants one small fault at a time in a copy of the tree, and says whether
the suite notices.

Usage: mutants.py [--jobs N] LIST

Each line of LIST is PATH|OLD|NEW: OLD, which is in PATH once, becomes NEW.
"\\n" in either is a new line; a line that begins with # is skipped.  N copies
(default 4) work at once, each built from the tree as it stands.  Exits 1 when
a fault survives, a line does not apply or does not compile, or the suite
fails in a copy with no fault.  Stdlib only.
"""

from __future__ import annotations

import argparse
import queue
import shutil
import subprocess
import sys
import tempfile
import threading
from pathlib import Path

TOP = Path(__file__).resolve().parent.parent
PARTS = ("src", "tests", "config", "alire", "obj", "bin", "adacache.gpr",
         "alire.toml")
BUILD = ["alr", "-n", "exec", "--", "gprbuild", "-q", "-p", "-j2", "-P",
         "tests/test_adacache.gpr"]
SUITE = ["tests/bin/debug/test_runner"]


def ran(command: list[str], tree: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(command, cwd=tree, capture_output=True, text=True,
                          timeout=300, errors="replace")


def judge(tree: Path, line: str) -> tuple[bool, str]:
    """Whether the suite caught the fault, and a line that says so."""
    path, old, new = (part.replace("\\n", "\n") for part in line.split("|"))
    file, name = tree / path, f"{path}: {line.split('|', 1)[1]}"
    text = file.read_text()
    if text.count(old) != 1:
        return False, f"does not apply ({text.count(old)}): {name}"
    file.write_text(text.replace(old, new))
    try:
        built = ran(BUILD, tree)
        if built.returncode:
            return False, f"does not compile: {name}\n{built.stderr[:400]}"
        caught = ran(SUITE, tree).returncode != 0
        return caught, f"{'caught' if caught else 'SURVIVED'}: {name}"
    finally:
        file.write_text(text)


def work(todo: queue.Queue[str], said: list[tuple[bool, str]]) -> None:
    with tempfile.TemporaryDirectory(prefix="mutants.") as top:
        tree = Path(top) / "adacache"
        tree.mkdir()
        for part in PARTS:
            source = TOP / part
            if source.is_dir():
                shutil.copytree(source, tree / part, symlinks=True,
                                ignore=shutil.ignore_patterns("scratch"))
            elif source.exists():
                shutil.copy2(source, tree / part)
        if ran(BUILD, tree).returncode or ran(SUITE, tree).returncode:
            print("the suite fails with no fault planted", flush=True)
            return
        while True:
            try:
                line = todo.get_nowait()
            except queue.Empty:
                return
            said.append(judge(tree, line))
            print(said[-1][1], flush=True)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("list", type=Path)
    parser.add_argument("--jobs", type=int, default=4)
    args = parser.parse_args()
    todo: queue.Queue[str] = queue.Queue()
    lines = [line for line in args.list.read_text().splitlines()
             if line and not line.startswith("#")]
    for line in lines:
        todo.put(line)
    said: list[tuple[bool, str]] = []
    workers = [threading.Thread(target=work, args=(todo, said))
               for _ in range(min(args.jobs, len(lines)))]
    for worker in workers:
        worker.start()
    for worker in workers:
        worker.join()
    caught = sum(ok for ok, _ in said)
    print(f"{caught} of {len(lines)} caught")
    return 0 if caught == len(lines) else 1


if __name__ == "__main__":
    sys.exit(main())
