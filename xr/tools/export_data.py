#!/usr/bin/env python3
"""Exports what the XR front end needs from the game's own files into xr/public/:

- data/game.json: two sample decks and the data of every card in them (name and text in
  English and in each translated locale).
- avatar/: the character editor's part pictures and parts.conf, so the figure beside the
  table looks like the one in the desktop client.

Run from anywhere: python3 xr/tools/export_data.py [deck1.ydk deck2.ydk]
"""
import json
import os
import shutil
import sqlite3
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
XR = os.path.dirname(HERE)
ROOT = os.path.dirname(XR)
OUT = os.path.join(XR, "public")
LANGS = ["az", "ru", "tr"]
DEFAULT_DECKS = [
    os.path.join(ROOT, "deck", "Anime - Duel Monsters", "Joey Wheeler - Battle City - Deck.ydk"),
    os.path.join(ROOT, "deck", "Anime - Duel Monsters", "Seto Kaiba - Battle City - Deck.ydk"),
]


def read_deck(path):
    main, extra, part = [], [], None
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if line.startswith("#main"):
                part = main
            elif line.startswith("#extra"):
                part = extra
            elif line.startswith("!side"):
                part = None
            elif line.isdigit() and part is not None:
                part.append(int(line))
    name = os.path.splitext(os.path.basename(path))[0]
    return {"name": name, "main": main, "extra": extra}


def card_rows(db, codes):
    if not os.path.exists(db):
        return {}
    con = sqlite3.connect(db)
    try:
        tables = {r[0] for r in con.execute("select name from sqlite_master where type='table'")}
        marks = ",".join("?" * len(codes))
        out = {}
        if "datas" in tables:
            for row in con.execute(
                f"select d.id, d.type, d.atk, d.def, d.level, d.race, d.attribute, t.name, t.desc "
                f"from datas d join texts t on t.id = d.id where d.id in ({marks})", codes):
                out[row[0]] = row
        else:
            for row in con.execute(f"select id, name, desc from texts where id in ({marks})", codes):
                out[row[0]] = (row[0], None, None, None, None, None, None, row[1], row[2])
        return out
    finally:
        con.close()


def main():
    deck_paths = sys.argv[1:3] if len(sys.argv) >= 3 else DEFAULT_DECKS
    decks = [read_deck(p) for p in deck_paths]
    codes = sorted({c for d in decks for c in d["main"] + d["extra"]})

    dbs = [os.path.join(ROOT, "cards.cdb")]
    exp = os.path.join(ROOT, "expansions")
    if os.path.isdir(exp):
        dbs += [os.path.join(exp, n) for n in sorted(os.listdir(exp)) if n.endswith(".cdb")]
    base = {}
    for db in dbs:
        for code, row in card_rows(db, codes).items():
            base.setdefault(code, row)

    cards = {}
    for code in codes:
        row = base.get(code)
        if not row:
            print(f"warning: card {code} not found", file=sys.stderr)
            continue
        _, type_, atk, def_, level, race, attr, name, desc = row
        cards[str(code)] = {
            "code": code, "type": type_, "atk": atk, "def": def_, "level": level,
            "race": race, "attribute": attr, "name": name, "desc": desc, "texts": {},
        }
    for lang in LANGS:
        for code, row in card_rows(os.path.join(ROOT, "locales", lang, "cards.cdb"), codes).items():
            if str(code) in cards and row[7]:
                cards[str(code)]["texts"][lang] = {"name": row[7], "desc": row[8]}

    for d in decks:
        d["main"] = [c for c in d["main"] if str(c) in cards]
        d["extra"] = [c for c in d["extra"] if str(c) in cards]

    os.makedirs(os.path.join(OUT, "data"), exist_ok=True)
    with open(os.path.join(OUT, "data", "game.json"), "w", encoding="utf-8") as f:
        json.dump({"decks": decks, "cards": cards}, f, ensure_ascii=False, separators=(",", ":"))

    src = os.path.join(ROOT, "textures", "avatar")
    dst = os.path.join(OUT, "avatar")
    if os.path.isdir(dst):
        shutil.rmtree(dst)
    shutil.copytree(src, dst, ignore=shutil.ignore_patterns("check.png"))

    print(f"exported {len(cards)} cards, decks: " + ", ".join(f"{d['name']} ({len(d['main'])}+{len(d['extra'])})" for d in decks))


if __name__ == "__main__":
    main()
