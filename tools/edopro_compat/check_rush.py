"""Measure how many Rush Duel card scripts load with our EDOPro compatibility layer.

Usage:
  python3 check_rush.py <CardScripts dir> <BabelCDB cards-rush.cdb> <work dir>

Converts CardScripts/rush/*.lua the same way as the anime scripts (build_bundle.convert_card,
alternative artwork aliases resolved) into <work dir>/rush and runs script_check on them.
Loading is not playing: the engine has no Rush rules yet (docs/2026-12-08-sevens-rush-evaluation.md).
"""
import glob
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, HERE)
from build_bundle import card_constants, convert_card, resolve_alias  # noqa: E402


def main():
    src, cdb, work = sys.argv[1], sys.argv[2], sys.argv[3]
    rush_src = os.path.join(src, "rush")
    out = os.path.join(work, "rush")
    os.makedirs(out, exist_ok=True)
    consts = card_constants(src)
    for path in glob.glob(os.path.join(rush_src, "c*.lua")):
        text = open(path, encoding="utf-8", errors="replace").read()
        with open(os.path.join(out, os.path.basename(path)), "w", encoding="utf-8") as f:
            f.write(convert_card(resolve_alias(text, rush_src, consts)))
    checker = os.path.join(ROOT, "tools", "script_check", "script_check")
    res = subprocess.run([checker, "--rush", cdb, out, os.path.join(ROOT, "script"),
                          os.path.join(ROOT, "expansions", "script")], cwd=work,
                         capture_output=True, text=True)
    lines = res.stdout.splitlines()
    for line in lines:
        if line.startswith("FAIL"):
            print(line[:160])
    print(lines[-1] if lines else res.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
