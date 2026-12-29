"""Build locales/<lang>/cards.cdb from tools/i18n/<lang>/*.jsonl and check every translation.

The words on the buttons and questions of the cards (str1..str16) come from tools/i18n/prompts/<lang>.jsonl,
one line for each different English text: {"en": ..., "text": ...}. A text that is not translated stays
empty here, and the game shows the English one.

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
from check_translations import problems, prompt_problems  # noqa: E402


DATABASES = ("cards.cdb", "expansions/anime.cdb", "expansions/fan.cdb", "expansions/rush.cdb",
             "expansions/konami.cdb")
STRS = [f"str{i}" for i in range(1, 17)]


def english_prompts():
    """The English prompt texts of every card that has any: {id: (name, [str1..str16])}."""
    out = {}
    for name in DATABASES:
        cdb = sqlite3.connect(os.path.join(ROOT, name))
        for row in cdb.execute(f"SELECT id, name, {', '.join(STRS)} FROM texts"):
            strs = [s or "" for s in row[2:]]
            if any(s.strip() for s in strs):
                out[row[0]] = (row[1], strs)
        cdb.close()
    return out


def load_prompts(lang):
    """{English text: translation} of tools/i18n/prompts/<lang>.jsonl."""
    path = os.path.join(HERE, "prompts", f"{lang}.jsonl")
    if not os.path.exists(path):
        return {}
    return {r["en"]: r["text"] for r in map(json.loads, open(path, encoding="utf-8"))}


# These are names (of cards, decks and game terms): they read the same in every language.
def is_name(text):
    return len(text.split()) <= 4


def check_prompts(prompts, english):
    known = {s for _, strs in english.values() for s in strs}
    bad = []
    for en, text in prompts.items():
        if en not in known:
            bad.append((en, "not in the card databases"))
        elif not (text.strip() == en.strip() and is_name(en)):
            bad += [(en, p) for p in prompt_problems(en, text)]
    return bad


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
    english, prompts = english_prompts(), load_prompts(lang)
    bad += check_prompts(prompts, english)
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
    db.execute(f"CREATE TABLE texts (id INTEGER PRIMARY KEY, name TEXT, desc TEXT, {', '.join(s + ' TEXT' for s in STRS)})")
    out = {cid: (src[cid]["name"], d) for cid, d in rows.items()}
    # alternate artworks share their original card's text
    for name in ("cards.cdb", "expansions/anime.cdb", "expansions/rush.cdb", "expansions/konami.cdb"):
        cdb = sqlite3.connect(os.path.join(ROOT, name))
        for cid, alias in cdb.execute("SELECT id, alias FROM datas WHERE alias != 0"):
            if alias in rows and cid not in out:
                out[cid] = (src[alias]["name"], rows[alias])
        cdb.close()
    lines = {}
    for cid, (name, strs) in english.items():
        local = [prompts.get(s) for s in strs]
        if any(local):
            lines[cid] = local
            out.setdefault(cid, (name, None))  # a card whose own text is not translated
    db.executemany(f"INSERT INTO texts VALUES ({', '.join('?' * 19)})",
                   [(cid, n, d, *lines.get(cid, [None] * 16)) for cid, (n, d) in sorted(out.items())])
    db.commit()
    db.close()
    print(f"{lang}: {len(rows)}/{len(src)} cards (+{len(out) - len(rows)} alternate artworks) and "
          f"{len(prompts)} prompt texts on {len(lines)} cards -> {os.path.relpath(path, ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
