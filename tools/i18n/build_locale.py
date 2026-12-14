"""Build locales/<lang>/cards.cdb from tools/i18n/<lang>/*.jsonl and check every translation.

Usage: python3 build_locale.py <lang>
Refuses to build if check_translations finds a problem.
"""
import glob
import json
import os
import sqlite3
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, HERE)
from check_translations import problems  # noqa: E402


def main():
    lang = sys.argv[1]
    src = {}
    for f in sorted(glob.glob(os.path.join(HERE, "source_*.jsonl"))):
        src.update((r["id"], r) for r in map(json.loads, open(f, encoding="utf-8")))
    rows = {}
    for f in sorted(glob.glob(os.path.join(HERE, lang, "*.jsonl"))):
        for line in open(f, encoding="utf-8"):
            if line.strip():
                r = json.loads(line)
                rows[r["id"]] = r["desc"]
    bad = [(cid, p) for cid, d in rows.items() for p in (problems(src[cid]["desc"], d) if cid in src else ["not in source"])]
    for cid, p in bad:
        print(f"{cid}: {p}")
    if bad:
        print(f"{len(bad)} problems, nothing built")
        return 1
    out_dir = os.path.join(ROOT, "locales", lang)
    os.makedirs(out_dir, exist_ok=True)
    path = os.path.join(out_dir, "cards.cdb")
    if os.path.exists(path):
        os.remove(path)
    db = sqlite3.connect(path)
    db.execute("CREATE TABLE texts (id INTEGER PRIMARY KEY, name TEXT, desc TEXT)")
    out = {cid: (src[cid]["name"], d) for cid, d in rows.items()}
    # alternate artworks share their original card's text
    for name in ("cards.cdb", "expansions/anime.cdb", "expansions/rush.cdb"):
        cdb = sqlite3.connect(os.path.join(ROOT, name))
        for cid, alias in cdb.execute("SELECT id, alias FROM datas WHERE alias != 0"):
            if alias in rows and cid not in out:
                out[cid] = (src[alias]["name"], rows[alias])
        cdb.close()
    db.executemany("INSERT INTO texts VALUES (?, ?, ?)", [(cid, n, d) for cid, (n, d) in sorted(out.items())])
    db.commit()
    db.close()
    print(f"{lang}: {len(rows)}/{len(src)} cards (+{len(out) - len(rows)} alternate artworks) -> {os.path.relpath(path, ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
