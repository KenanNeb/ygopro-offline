#!/usr/bin/env python3
"""Exports what the XR front end and the phone apps need from the game's own files into xr/public/:

- data/game.json: the interface strings (strings.conf of each language, with the character
  editor's avatar.conf), the two decks of the first duel and their cards, the story mode
  (story/story.conf, its texts and decks) and the banlist (lflist.conf, the first list).
- data/cards.json: every card of the game's databases (cards.cdb and expansions/*.cdb) with its
  numbers and its name in each language, for the deck editor's search.
- data/text/<n>.json: the cards' texts (English and each translated locale), card code % 1024.
- data/core.json: what the duel rules engine (ocgcore, built to WebAssembly) reads while it
  runs: the engine's data of every card, and the shared Lua scripts.
- data/script/<n>.json: the card scripts, card code % 2048. A duel loads the parts its decks need
  (src/cards.js), so a phone does not read every script for every duel.
- data/decks.json: the decks that come with the game (deck/ and its folders).
- avatar/: the character editor's part pictures and parts.conf, so the figure beside the
  table looks like the one in the desktop client, and the companion stands (pedestal_<n>.png).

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


def is_pre_errata(name):
    return bool(name) and name.lower().endswith("(pre-errata)")


def renames(dbs):
    """Cards that had a temporary ID before Konami gave them their own ({old: new}): saved decks still have the old one."""
    out = {}
    for db in dbs:
        con = sqlite3.connect(db)
        try:
            if con.execute("select 1 from sqlite_master where name='renames'").fetchone():
                out.update(con.execute("select old, new from renames"))
        finally:
            con.close()
    return out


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
        for code, alias, setcode, type_, atk, def_, level, race, attr, name in con.execute(
                f"select d.id, d.alias, d.setcode, d.type, d.atk, d.def, d.level, d.race, d.attribute, t.name "
                f"from datas d left join texts t on t.id = d.id where d.id in ({marks})", list(codes)):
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
            # A Pre-Errata card (the card as first printed) is not an artwork: it keeps its own
            # script and counts as the card it names (gframe/data_manager.cpp is_pre_errata).
            if alternative and is_pre_errata(name):
                alternative = False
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


TEXT_SHARDS = 1024
SCRIPT_SHARDS = 2048
CARD_FIELDS = ["code", "alias", "type", "atk", "def", "level", "race", "attribute", "ot"]


def all_codes(dbs):
    """Every card code of the databases, first database first."""
    out = {}
    for db in dbs:
        if not os.path.exists(db):
            continue
        con = sqlite3.connect(db)
        try:
            for row in con.execute("select d.id, d.alias, d.type, d.atk, d.def, d.level, d.race, d.attribute, d.ot, t.name, t.desc "
                                   "from datas d join texts t on t.id = d.id"):
                out.setdefault(row[0], row)
        finally:
            con.close()
    return out


def all_scripts():
    """Every card script by file name: script/ first, then expansions/script/."""
    out = {}
    for folder in (os.path.join(ROOT, "expansions", "script"), os.path.join(ROOT, "script")):
        if not os.path.isdir(folder):
            continue
        for name in os.listdir(folder):
            if re.fullmatch(r"c\d+\.lua", name):
                out[name] = os.path.join(folder, name)
    return out


def read_text(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read()


def banlist(path):
    """The first list of lflist.conf: its name and the limit of each card in it."""
    name, limits = None, {}
    if not os.path.exists(path):
        return {"name": None, "limits": {}}
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if line.startswith("!"):
                if name is not None:
                    break
                name = line[1:].strip()
            elif name is not None and line and not line.startswith("#"):
                parts = line.split()
                if len(parts) >= 2 and parts[0].isdigit() and parts[1].lstrip("-").isdigit():
                    limits[parts[0]] = int(parts[1])
    return {"name": name, "limits": limits}


def write_json(path, value):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(value, f, ensure_ascii=False, separators=(",", ":"))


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
        strings[lang] = system_strings(os.path.join(ROOT, "locales", lang, "avatar.conf"))
        strings[lang].update(system_strings(os.path.join(ROOT, "locales", lang, "strings.conf")))

    for d in decks:
        d["main"] = [c for c in d["main"] if str(c) in cards]
        d["extra"] = [c for c in d["extra"] if str(c) in cards]

    # Every card, for the deck editor and for any deck a player builds.
    rows = all_codes(dbs)
    known = set(rows)
    catalog = {"fields": CARD_FIELDS, "rows": [], "names": {"en": []}}
    for lang in LANGS:
        catalog["names"][lang] = []
    local = {}
    for lang in LANGS:
        db = os.path.join(ROOT, "locales", lang, "cards.cdb")
        local[lang] = {r[0]: r for r in card_rows(db, sorted(known)).values()} if os.path.exists(db) else {}
    texts = [dict() for _ in range(TEXT_SHARDS)]
    all_strs = {}
    for db in dbs:
        for code, strs in card_strs(db, sorted(known)).items():
            all_strs.setdefault(code, strs)
    local_strs = {lang: card_strs(os.path.join(ROOT, "locales", lang, "cards.cdb"), sorted(known)) for lang in LANGS}
    for code in sorted(rows):
        _, alias, type_, atk, def_, level, race, attr, ot, name, desc = rows[code]
        catalog["rows"].append([code, int(alias or 0), int(type_ or 0), int(atk or 0), int(def_ or 0),
                                int(level or 0), int(race or 0), int(attr or 0), int(ot or 0)])
        catalog["names"]["en"].append(name or "")
        entry = {"desc": desc or ""}
        if code in all_strs:
            entry["strs"] = all_strs[code]
        for lang in LANGS:
            row = local[lang].get(code)
            lname = row[7] if row and row[7] else ""
            catalog["names"][lang].append(lname if lname != name else "")
            if row and row[7]:
                t = {"name": row[7], "desc": row[8] or ""}
                if code in local_strs[lang]:
                    t["strs"] = local_strs[lang][code]
                entry.setdefault("texts", {})[lang] = t
        texts[code % TEXT_SHARDS][str(code)] = entry

    # The engine's data of every card, and every script in parts.
    engine = {}
    for db in dbs:
        for code, row in core_rows(db, sorted(known - set(engine))).items():
            engine.setdefault(code, row)
    for row in engine.values():
        alias, type_, rule = row[1], row[18], row[27]
        if alias and not rule and not type_ & TYPE_TOKEN and alias in engine:
            row[27] = engine[alias][27]
    scripts = [dict() for _ in range(SCRIPT_SHARDS)]
    for name, path in all_scripts().items():
        code = int(name[1:-4])
        scripts[code % SCRIPT_SHARDS][name] = read_text(path)
    shared = {name: read_script(name) for name in SHARED_SCRIPTS}

    # The decks that come with the game, by folder.
    deck_root = os.path.join(ROOT, "deck")
    folders, bundled = [], []
    if os.path.isdir(deck_root):
        for folder in sorted(os.listdir(deck_root)):
            path = os.path.join(deck_root, folder)
            if not os.path.isdir(path):
                continue
            files = sorted(f for f in os.listdir(path) if f.endswith(".ydk"))
            if not files:
                continue
            folders.append(folder)
            for f in files:
                d = read_deck(os.path.join(path, f))
                main_cards = [c for c in d["main"] if c in known]
                if not main_cards:
                    continue
                bundled.append({"f": len(folders) - 1, "n": d["name"], "m": main_cards,
                                "x": [c for c in d["extra"] if c in known]})

    # Story mode: the same files the desktop client reads (story/).
    story_root = os.path.join(ROOT, "story")
    story = None
    if os.path.exists(os.path.join(story_root, "story.conf")):
        book = read_text(os.path.join(story_root, "story.conf"))
        story = {"book": book, "texts": {}, "decks": {}}
        for lang in ["en"] + LANGS:
            path = os.path.join(story_root, "text", f"{lang}.conf")
            if os.path.exists(path):
                story["texts"][lang] = read_text(path)
        for f in sorted(os.listdir(os.path.join(story_root, "decks"))):
            if f.endswith(".ydk"):
                d = read_deck(os.path.join(story_root, "decks", f))
                story["decks"][f] = {"main": [c for c in d["main"] if c in known], "extra": [c for c in d["extra"] if c in known]}

    data_dir = os.path.join(OUT, "data")
    for sub in ("text", "script"):
        path = os.path.join(data_dir, sub)
        if os.path.isdir(path):
            shutil.rmtree(path)
    write_json(os.path.join(data_dir, "game.json"), {
        "decks": decks, "cards": cards, "strings": strings, "story": story,
        "banlist": banlist(os.path.join(ROOT, "lflist.conf")),
        "renames": {str(old): new for old, new in sorted(renames(dbs).items()) if old not in known},
        "shards": {"text": TEXT_SHARDS, "script": SCRIPT_SHARDS},
    })
    write_json(os.path.join(data_dir, "cards.json"), catalog)
    for i, part in enumerate(texts):
        write_json(os.path.join(data_dir, "text", f"{i}.json"), part)
    for i, part in enumerate(scripts):
        write_json(os.path.join(data_dir, "script", f"{i}.json"), part)
    write_json(os.path.join(data_dir, "decks.json"), {"folders": folders, "decks": bundled})
    # The first duel's scripts stay in core.json, so it starts without waiting for more.
    core_all = {"cards": {str(c): r for c, r in sorted(engine.items())}, "scripts": dict(core["scripts"], **shared)}
    write_json(os.path.join(data_dir, "core.json"), core_all)

    src = os.path.join(ROOT, "textures", "avatar")
    dst = os.path.join(OUT, "avatar")
    if os.path.isdir(dst):
        shutil.rmtree(dst)
    shutil.copytree(src, dst, ignore=shutil.ignore_patterns("check.png"))
    stands = os.path.join(ROOT, "textures", "companion")
    for n in range(16):
        path = os.path.join(stands, f"pedestal_{n}.png")
        if os.path.exists(path):
            shutil.copy(path, os.path.join(dst, f"pedestal_{n}.png"))

    print(f"exported {len(rows)} cards, {sum(len(p) for p in scripts)} scripts, {len(bundled)} decks; first duel: "
          f"{len(cards)} cards ({len(core['cards'])} for the rules engine, {len(core['scripts'])} scripts), decks: "
          + ", ".join(f"{d['name']} ({len(d['main'])}+{len(d['extra'])})" for d in decks))


if __name__ == "__main__":
    main()
