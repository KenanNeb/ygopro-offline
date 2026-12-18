#!/usr/bin/env python3
"""Exports what the XR front end needs from the game's own files into xr/public/:

- data/game.json: two sample decks and the data of every card in them (name and text in
  English and in each translated locale).
- data/core.json: what the duel rules engine (ocgcore, built to WebAssembly) reads while it
  runs: the engine's data of every card in the decks and of the cards their scripts name
  (tokens, for example), and the Lua scripts of those cards plus the shared ones.
- avatar/: the character editor's part pictures and parts.conf, so the figure beside the
  table looks like the one in the desktop client.

Run from anywhere: python3 xr/tools/export_data.py [deck1.ydk deck2.ydk]
"""
import json
import os
import re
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


def card_strs(db, codes):
    """The effect texts (str1..str16) of each card, the words a choice or a yes/no question shows."""
    if not codes or not os.path.exists(db):
        return {}
    con = sqlite3.connect(db)
    try:
        cols = {r[1] for r in con.execute("pragma table_info(texts)")}
        if "str1" not in cols:
            return {}
        marks = ",".join("?" * len(codes))
        names = ", ".join(f"str{i}" for i in range(1, 17))
        out = {}
        for row in con.execute(f"select id, {names} from texts where id in ({marks})", codes):
            strs = [s or "" for s in row[1:]]
            while strs and not strs[-1]:
                strs.pop()
            if strs:
                out[row[0]] = strs
        return out
    finally:
        con.close()


def system_strings(path):
    """The !system lines of a strings.conf: prompts, hints, race and attribute names."""
    out = {}
    if not os.path.exists(path):
        return out
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            if line.startswith("!system "):
                parts = line.rstrip("\n").split(" ", 2)
                if len(parts) == 3 and parts[1].isdigit():
                    out[parts[1]] = parts[2]
    return out


TYPE_TOKEN = 0x4000
TYPE_LINK = 0x4000000
ARTWORK_OFFSET = 20
SHARED_SCRIPTS = ["constant.lua", "utility.lua", "procedure.lua"]


def core_rows(db, codes):
    """The engine's card_data for each code, as the desktop client's DataManager builds it."""
    if not codes or not os.path.exists(db):
        return {}
    con = sqlite3.connect(db)
    try:
        tables = {r[0] for r in con.execute("select name from sqlite_master where type='table'")}
        if "datas" not in tables:
            return {}
        marks = ",".join("?" * len(codes))
        out = {}
        for code, alias, setcode, type_, atk, def_, level, race, attr in con.execute(
                f"select id, alias, setcode, type, atk, def, level, race, attribute "
                f"from datas where id in ({marks})", list(codes)):
            sets = []
            if isinstance(setcode, bytes):
                sets = [setcode[2 * i] | (setcode[2 * i + 1] << 8) for i in range(len(setcode) // 2)]
            else:
                v = int(setcode or 0) & 0xFFFFFFFFFFFFFFFF
                while v:
                    if v & 0xFFFF:
                        sets.append(v & 0xFFFF)
                    v >>= 16
            sets = (sets + [0] * 16)[:16]
            type_ = int(type_ or 0)
            level = int(level or 0) & 0xFFFFFFFF
            link = 0
            if type_ & TYPE_LINK:
                link, def_ = int(def_ or 0), 0
            alias = int(alias or 0)
            rule = 0
            alternative = alias and alias < code + ARTWORK_OFFSET and code < alias + ARTWORK_OFFSET
            if code == 5405695 or (alias and not type_ & TYPE_TOKEN and not alternative):
                rule, alias = alias, 0
            out[code] = [code, alias] + sets + [
                type_, level & 0xFF, int(attr or 0), int(race or 0), int(atk or 0), int(def_ or 0),
                (level >> 24) & 0xFF, (level >> 16) & 0xFF, link, rule]
        return out
    finally:
        con.close()


def read_script(name):
    """A script as the desktop client finds it: script/ first, then expansions/script/."""
    for folder in (os.path.join(ROOT, "script"), os.path.join(ROOT, "expansions", "script")):
        path = os.path.join(folder, name)
        if os.path.exists(path):
            with open(path, encoding="utf-8", errors="replace") as f:
                return f.read()
    return None


def export_core(dbs, deck_codes):
    """Card data and scripts for the rules engine: the deck cards, then every card code their
    scripts mention that is in the databases (tokens and the like), one level deep."""
    codes = set(deck_codes)
    scripts = {}
    for code in sorted(deck_codes):
        text = read_script(f"c{code}.lua")
        if text is None:
            continue
        scripts[f"c{code}.lua"] = text
        codes.update(int(m) for m in re.findall(r"(?<![\w.])(\d{4,9})(?![\w.])", text))
    data = {}
    for db in dbs:
        for code, row in core_rows(db, sorted(codes - set(data))).items():
            data.setdefault(code, row)
    for code in sorted(data):
        if code not in deck_codes:
            text = read_script(f"c{code}.lua")
            if text is not None:
                scripts[f"c{code}.lua"] = text
    for row in data.values():
        alias, type_, rule = row[1], row[18], row[27]
        if alias and not rule and not type_ & TYPE_TOKEN and alias in data:
            row[27] = data[alias][27]
    for name in SHARED_SCRIPTS:
        scripts[name] = read_script(name)
    return {"cards": {str(c): r for c, r in sorted(data.items())}, "scripts": scripts}


def main():
    deck_paths = sys.argv[1:3] if len(sys.argv) >= 3 else DEFAULT_DECKS
    decks = [read_deck(p) for p in deck_paths]
    codes = sorted({c for d in decks for c in d["main"] + d["extra"]})

    dbs = [os.path.join(ROOT, "cards.cdb")]
    exp = os.path.join(ROOT, "expansions")
    if os.path.isdir(exp):
        dbs += [os.path.join(exp, n) for n in sorted(os.listdir(exp)) if n.endswith(".cdb")]
    # The rules engine's cards first: they add the tokens and other cards the scripts name,
    # which the table has to be able to draw too.
    core = export_core(dbs, set(codes))
    deck_codes = set(codes)
    codes = sorted(deck_codes | {int(c) for c in core["cards"]})
    base = {}
    for db in dbs:
        for code, row in card_rows(db, codes).items():
            base.setdefault(code, row)

    cards = {}
    for code in codes:
        row = base.get(code)
        if not row:
            if code in deck_codes:
                print(f"warning: card {code} not found", file=sys.stderr)
            continue
        _, type_, atk, def_, level, race, attr, name, desc = row
        cards[str(code)] = {
            "code": code, "type": type_, "atk": atk, "def": def_, "level": level,
            "race": race, "attribute": attr, "name": name, "desc": desc, "texts": {},
        }
    for lang in LANGS:
        db = os.path.join(ROOT, "locales", lang, "cards.cdb")
        for code, row in card_rows(db, codes).items():
            if str(code) in cards and row[7]:
                cards[str(code)]["texts"][lang] = {"name": row[7], "desc": row[8]}
        for code, strs in card_strs(db, codes).items():
            if str(code) in cards and lang in cards[str(code)]["texts"]:
                cards[str(code)]["texts"][lang]["strs"] = strs
    found = {}
    for db in dbs:
        for code, strs in card_strs(db, [c for c in codes if c not in found]).items():
            found.setdefault(code, strs)
    for code, strs in found.items():
        if str(code) in cards:
            cards[str(code)]["strs"] = strs
    strings = {"en": system_strings(os.path.join(ROOT, "strings.conf"))}
    for lang in LANGS:
        strings[lang] = system_strings(os.path.join(ROOT, "locales", lang, "strings.conf"))

    for d in decks:
        d["main"] = [c for c in d["main"] if str(c) in cards]
        d["extra"] = [c for c in d["extra"] if str(c) in cards]

    os.makedirs(os.path.join(OUT, "data"), exist_ok=True)
    with open(os.path.join(OUT, "data", "game.json"), "w", encoding="utf-8") as f:
        json.dump({"decks": decks, "cards": cards, "strings": strings}, f, ensure_ascii=False, separators=(",", ":"))

    with open(os.path.join(OUT, "data", "core.json"), "w", encoding="utf-8") as f:
        json.dump(core, f, ensure_ascii=False, separators=(",", ":"))

    src = os.path.join(ROOT, "textures", "avatar")
    dst = os.path.join(OUT, "avatar")
    if os.path.isdir(dst):
        shutil.rmtree(dst)
    shutil.copytree(src, dst, ignore=shutil.ignore_patterns("check.png"))

    print(f"exported {len(cards)} cards ({len(core['cards'])} for the rules engine, "
          f"{len(core['scripts'])} scripts), decks: " + ", ".join(f"{d['name']} ({len(d['main'])}+{len(d['extra'])})" for d in decks))


if __name__ == "__main__":
    main()
