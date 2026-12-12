#!/usr/bin/env python3
"""Check locales/<lang>/strings.conf against the English strings.conf.

Each translated line must use an id that exists in English and keep the same
format codes (%ls, %d, %X ...) in the same order, or the game can crash.
The game reads at most 240 bytes of text per line.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FMT = re.compile(r"%[-+ #0]*\d*(?:\.\d+)?(?:ls|l?[dxXus]|%)")
LINE = re.compile(r"^!(system|victory|counter|setname) (\S+) (.*)$")


def load(path):
    out = {}
    for n, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        m = LINE.match(raw)
        if m:
            key = (m.group(1), m.group(2).lower())
            out[key] = (m.group(3), n)
    return out


def main():
    english = load(ROOT / "strings.conf")
    errors = 0
    for path in sorted((ROOT / "locales").glob("*/strings.conf")):
        lang = path.parent.name
        tr = load(path)
        for key, (text, n) in tr.items():
            where = f"{path.relative_to(ROOT)}:{n}"
            if key not in english:
                print(f"{where}: {key[0]} {key[1]} is not in strings.conf")
                errors += 1
                continue
            if FMT.findall(text) != FMT.findall(english[key][0]):
                print(f"{where}: format codes differ from English: {text!r}")
                errors += 1
            if len(text.encode("utf-8")) > 240:
                print(f"{where}: longer than 240 bytes")
                errors += 1
        print(f"{lang}: {len(tr)} lines")
    if errors:
        print(f"{errors} problem(s)")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
