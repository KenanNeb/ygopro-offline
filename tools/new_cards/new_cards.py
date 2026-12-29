"""Find the cards Konami has printed that the game does not have, and add them.

Usage (<work> is a folder outside the repository; it needs about 700 MB):
  python3 tools/new_cards/new_cards.py fetch <work>           get the newest sources (git, a minute)
  python3 tools/new_cards/new_cards.py report <work>          what is missing, by set; what is announced only
  python3 tools/new_cards/new_cards.py add <work> all         add every missing card that has a script
  python3 tools/new_cards/new_cards.py add <work> <set|ID>... add the missing cards of these sets (IMPH, 27PP) or IDs
  python3 tools/new_cards/new_cards.py refresh <work>         cards already there: newest pool flags, archetypes, and our
                                                              engine's own script where only a converted one was
                                                              there before

A card counts as printed when Konami's card database lists it and it has its passcode (yaml-yugi), so
announced cards wait until their set is out. Sources:
  DawnbrandBots/yaml-yugi        every card's sets, passcode, Konami ID and official text
  moecube/ygopro-database        the game's data of each card (en-US), pool flags, button texts
  Fluorohydride/ygopro-scripts   scripts for our engine
  ProjectIgnis/CardScripts, BabelCDB   scripts (converted like the anime cards') for cards too new for the above

New cards go to expansions/konami.cdb, their scripts to expansions/script/, and their English texts to
tools/i18n/source_konami.jsonl, so tools/i18n/next_batch.py lists what is left to translate.
See tools/new_cards/README.md for the whole routine.
"""
import collections
import glob
import json
import os
import re
import sqlite3
import subprocess
import sys
import unicodedata

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "tools", "edopro_compat"))
from build_bundle import card_constants, convert_card, resolve_alias  # noqa: E402

SOURCES = {
    "yaml-yugi": "https://github.com/DawnbrandBots/yaml-yugi",
    "ygopro-database": "https://github.com/moecube/ygopro-database",
    "ygopro-scripts": "https://github.com/Fluorohydride/ygopro-scripts",
    "CardScripts": "https://github.com/ProjectIgnis/CardScripts",
    "BabelCDB": "https://github.com/ProjectIgnis/BabelCDB",
}
KONAMI = os.path.join(ROOT, "expansions", "konami.cdb")
SCRIPTS = os.path.join(ROOT, "expansions", "script")
SOURCE = os.path.join(ROOT, "tools", "i18n", "source_konami.jsonl")
DATA = ["id", "ot", "alias", "setcode", "type", "atk", "def", "level", "race", "attribute", "category"]
STRS = ["str%d" % i for i in range(1, 17)]
OCG, TCG, ANIME = 1, 2, 4
SETS, MEMBERS = {}, [collections.defaultdict(set), collections.defaultdict(set)]
NORMAL, PENDULUM, TOKEN = 0x10, 0x1000000, 0x4000
OVERRIDES = json.load(open(os.path.join(HERE, "overrides.json"), encoding="utf-8"))
TEMPORARY = {int(k): v for k, v in OVERRIDES["temporary"].items()}


def plain(name):
    """A name without accents, spaces and signs, to compare names of different sources."""
    name = "".join(c for c in unicodedata.normalize("NFKD", name or "") if not unicodedata.combining(c))
    return re.sub(r"[^a-z0-9]", "", name.lower())


def rows(path, tables="datas JOIN texts USING(id)", cols=None):
    db = sqlite3.connect(path)
    db.row_factory = sqlite3.Row
    out = {r["id"]: dict(r) for r in db.execute("SELECT * FROM " + tables)}
    db.close()
    return out


class Sources:
    def __init__(self, work):
        self.work = work
        self.data = rows(self.path("ygopro-database", "locales", "en-US", "cards.cdb"))
        self.source_id = {ours: int(theirs) for theirs, ours in OVERRIDES["our_id"].items()}
        for ours, theirs in self.source_id.items():
            self.data[ours] = dict(self.data.pop(theirs), id=ours, alias=0)
        self.cards = []
        for f in glob.glob(self.path("yaml-yugi", "data", "cards", "*.json")):
            self.cards.append(json.load(open(f, encoding="utf-8")))
        self.babel = {}
        for f in sorted(glob.glob(self.path("BabelCDB", "*.cdb"))):
            if not re.search("rush|goat|skills|unofficial", os.path.basename(f)):
                self.babel.update(rows(f))
        self.babel_names = collections.defaultdict(list)
        for code, r in self.babel.items():
            self.babel_names[plain(r["name"])].append(code)

    def path(self, *parts):
        return os.path.join(self.work, *parts)

    def native(self, code):
        p = self.path("ygopro-scripts", "c%d.lua" % self.source_id.get(code, code))
        return p if os.path.exists(p) else None

    def ignis(self, code, name):
        """(card's ID there, script path) in Project Ignis's scripts; new cards have a temporary ID there."""
        for c in [code] + sorted(self.babel_names.get(plain(name), [])):
            for folder in ("official", "pre-release"):
                p = self.path("CardScripts", folder, "c%d.lua" % c)
                if c in self.babel and os.path.exists(p):
                    return c, p
        return None, None


def sets_of(card, lang):
    return [s["set_number"].split("-")[0] for s in (card.get("sets") or {}).get(lang) or []]


def code_of(card):
    if card.get("password"):
        return int(card["password"])
    named = [c for c in OVERRIDES["printed"] if c in NAMES and plain(NAMES[c]) == plain(card["name"].get("en"))]
    return named[0] if named else None


NAMES = {}
# Mistakes in the sources' scripts, found by tools/tests/new_cards_test.cpp: {card: [(line, our line)]}
SCRIPT_FIXES = {
    # "Dragon Card" is 0x1ee in the card data
    25799717: [("IsSetCard(0x2ee)", "IsSetCard(0x1ee)")],
    88300002: [("IsSetCard(0x2ee)", "IsSetCard(0x1ee)")],
    # While no Chain resolves there is no column to compare
    81965543: [("if (te:GetActivateLocation()&LOCATION_ONFIELD)==0 then", "if not seq or (te:GetActivateLocation()&LOCATION_ONFIELD)==0 then")],
    # Sent to the GY by a battle or a rule there is no effect to look at
    95136979: [("not re:GetHandler():IsCode(id)", "not (re and re:GetHandler():IsCode(id))")],
    # Group.GetClass (the different values in a Group) is only in EDOPro's engine
    21606108: [("local levels=g:GetClass(Card.GetLevel)",
                "local levels={}\n\tfor tc in g:Iter() do levels[tc:GetLevel()]=true end"),
               ("c:IsLevel(levels)", "levels[c:GetLevel()]")],
    # EDOPro keeps a list of the counters a card mentions or places in its scripts, our cards do not
    35848331: [("c:PlacesCounter(COUNTER_CUBIC)", "(c:PlacesCounter(COUNTER_CUBIC) or c:IsCode(%s))" %
                "8837932,15610297,35058588,38606913,68272637,71442223")],
    83977964: [("c:ListsCounter(COUNTER_SPELL)", "s.mentions_spell_counter[c:GetOriginalCode()]"),
               ("function s.thfilter(c)", "s.mentions_spell_counter={{texts with Spell Counter}}\nfunction s.thfilter(c)")],
}


# Our own cards that look for "a card that mentions ..." read card_code_list, EDOPro's scripts have listed_names
LISTED_NAMES = """
if s.listed_names then
	s.card_code_list=s.card_code_list or {}
	for _,code in ipairs(s.listed_names) do s.card_code_list[code]=true end
end
"""


def is_printed(card):
    return code_of(card) in OVERRIDES["printed"] or bool(card.get("password") and card.get("konami_id"))


def ours():
    """IDs of the official cards the game has, whatever database they are in."""
    have = {}
    for name in ("cards.cdb", "expansions/anime.cdb", "expansions/konami.cdb"):
        path = os.path.join(ROOT, name)
        if os.path.exists(path):
            have.update((c, r) for c, r in rows(path).items() if r["ot"] & (OCG | TCG) or name == "cards.cdb")
    return have


def missing(src):
    """(printed cards the game does not have, announced cards it does not have) as {ID or name: card}"""
    NAMES.update((c, r["name"]) for c, r in src.data.items())
    have = ours()
    names = {plain(r["name"]) for c, r in have.items() if c not in TEMPORARY}
    out, waiting = {}, {}
    for card in src.cards:
        code = code_of(card)
        if code in have or not (card.get("sets") or {}):
            continue
        if is_printed(card) and code in src.data:
            out[code] = card
        elif plain(card["name"].get("en")) not in names:
            waiting[card["name"].get("en")] = card
    return out, waiting


def pool(src, code, card):
    ot = src.data[code]["ot"] & (OCG | TCG)
    if set(sets_of(card, "en")) & set(OVERRIDES["tcg_out"]):
        ot |= TCG
    return ot | (ANIME if code in OVERRIDES["anime"] else 0)


def text_of(src, code, card):
    """Name and text as the game writes them."""
    r = src.data[code]
    tidy = lambda s: "\n".join(l.strip() for l in s.replace("\r\n", "\n").split("\n")).strip()
    name, desc = r["name"], tidy(r["desc"])
    official = card.get("sets", {}).get("en") and card["text"].get("en")
    if r["type"] & PENDULUM:
        scales = (r["level"] >> 24 & 0xff, r["level"] >> 16 & 0xff)
        m = re.match(r"Pendulum Scale = .*?\n(?:\[ ?Pendulum Effect ?\]\n(.*?)\n)?-+\n\[ ?(Monster Effect|Flavor Text) ?\]\n(.*)$",
                     desc, re.S)
        upper, lower = (m[1], m[3]) if m else (None, None)
        if official or not m:
            upper, lower = (card.get("pendulum_effect") or {}).get("en"), card["text"].get("en")
        if not lower:
            raise SystemExit("%d %s: unknown Pendulum text: %r" % (code, name, desc))
        desc = "←%d 【Pendulum Effect】 %d→\n%s【%s】\n%s" % (
            scales[0], scales[1], tidy(upper) + "\n" if upper else "",
            "Flavor Text" if r["type"] & NORMAL else "Monster Effect", tidy(lower))
    elif official:
        name = card["name"]["en"] if plain(card["name"]["en"]) != plain(name) else name
        squeeze = lambda s: re.sub(r"\s+", " ", s)
        if squeeze(tidy(official)) != squeeze(desc):
            desc = tidy(official)
    return name, desc


def install(src, code, card, db, consts):
    """Script and database rows of one card. Returns where the script came from, or None if there is none."""
    r = dict(src.data[code])
    r["name"], r["desc"] = text_of(src, code, card)
    r["ot"] = pool(src, code, card)
    script, native = None, src.native(code)
    if native:
        origin, script = "native", open(native, encoding="utf-8", errors="replace").read().replace("\r\n", "\n")
    elif r["type"] & NORMAL and not r["type"] & PENDULUM:
        origin = "no script needed"
    else:
        there, path = src.ignis(code, card["name"].get("en"))
        if not path:
            return None
        origin = "converted"
        script = resolve_alias(open(path, encoding="utf-8").read(), os.path.dirname(path), consts)
        script = convert_card(native_archetypes(src, official_ids(src, script), code)) + LISTED_NAMES
        for s in STRS:  # the script counts on the button texts of its own database
            r[s] = src.babel[there][s]
    if script is not None:
        for old, new in SCRIPT_FIXES.get(code, ()):
            if old not in script:
                raise SystemExit("%d %s: the script changed, SCRIPT_FIXES has nothing to replace" % (code, r["name"]))
            script = script.replace(old, new)
        script = re.sub(r"\{texts with (.+?)\}", lambda m: codes_that_mention(src, m[1]), script)
        with open(os.path.join(SCRIPTS, "c%d.lua" % code), "w", encoding="utf-8") as f:
            f.write(script if script.endswith("\n") else script + "\n")
    put(db, r)
    return origin


def native_archetypes(src, script, code):
    """Project Ignis numbers many archetypes since 2020 in its own way (Magistus is 0x152 there, 0x150 in our
    databases): each SET_... name of the script becomes the number that the same cards have in ours."""
    if not SETS:
        for name, value in re.findall(r"^(SET_\w+)\s*=\s*(0x[0-9a-fA-F]+|\d+)",
                                      open(src.path("CardScripts", "archetype_setcode_constants.lua")).read(), re.M):
            SETS[name] = int(value, 0)
        for table, index in ((src.babel, 0), (src.data, 1)):
            for c, r in table.items():
                if c in src.babel and c in src.data:
                    extra = OVERRIDES["archetypes"].get(str(c), []) if index else []
                    for a in archetypes(r["setcode"]) + extra:
                        MEMBERS[index][a].add(c)

    def change(m):
        there = MEMBERS[0][SETS[m[0]]]
        alike = sorted((len(there & c) / len(there | c), a) for a, c in MEMBERS[1].items() if there & c)
        if not alike or alike[-1][0] < 0.5:
            raise SystemExit("%d: which number has %s in our databases? closest: %s" % (code, m[0], alike[-2:]))
        return "0x%x" % alike[-1][1]
    return re.sub(r"\bSET_[A-Z]\w*", change, script)


def codes_that_mention(src, words):
    """The cards with these words in their text, as the keys of a Lua table: [code]=true,..."""
    return ",".join("[%d]=true" % c for c, r in sorted(src.data.items()) if words in r["desc"] and not r["type"] & TOKEN)


def official_ids(src, script):
    """Project Ignis's temporary IDs of new cards, changed to the official ones where they have one."""
    def change(m):
        code = int(m[0])
        if code in src.babel:
            name = plain(src.babel[code]["name"])
            for c in BY_NAME.get(name, []):
                return str(c)
        return m[0]
    if not BY_NAME:
        for c, r in src.data.items():
            if not r["alias"]:
                BY_NAME.setdefault(plain(r["name"]), []).append(c)
    return re.sub(r"\b10[01]\d{6}\b", change, script)


BY_NAME = {}


def fill_buttons(db):
    """Texts, mostly of buttons, that are empty in the card data (see overrides.json)."""
    for code, texts in OVERRIDES["buttons"].items():
        for col, text in texts.items():
            db.execute("UPDATE texts SET %s=? WHERE id=?" % (["desc"] + STRS)[(["desc"] + STRS).index(col)], (text, int(code)))


def put(db, r):
    for s in STRS:
        r[s] = (r[s] or "").replace("\r\n", "\n").strip()
    db.execute("INSERT OR REPLACE INTO datas VALUES (%s)" % ",".join("?" * len(DATA)), [r[c] for c in DATA])
    cols = ["id", "name", "desc"] + STRS
    db.execute("INSERT OR REPLACE INTO texts VALUES (%s)" % ",".join("?" * len(cols)), [r[c] for c in cols])


def open_konami():
    db = sqlite3.connect(KONAMI)
    db.execute("CREATE TABLE IF NOT EXISTS datas (%s, PRIMARY KEY(id))" % ", ".join(c + " integer" for c in DATA))
    db.execute("CREATE TABLE IF NOT EXISTS texts (id integer, name text, desc text, %s, PRIMARY KEY(id))"
               % ", ".join(s + " text" for s in STRS))
    # decks saved while a card had a temporary ID: the game reads the official one instead
    db.execute("CREATE TABLE IF NOT EXISTS renames (old integer, new integer, PRIMARY KEY(old))")
    return db


def add(src, wanted):
    todo, _ = missing(src)
    if wanted != ["all"]:
        ids = {int(w) for w in wanted if w.isdigit() and int(w) in todo}
        todo = {c: k for c, k in todo.items() if c in ids or set(sets_of(k, "ja") + sets_of(k, "en")) & set(wanted)}
    consts = card_constants(src.path("CardScripts"))
    db = open_konami()
    by, left = collections.Counter(), []
    for code, card in sorted(todo.items()):
        origin = install(src, code, card, db, consts)
        by[origin] += 1
        if origin is None:
            left.append((code, card["name"]["en"]))
    # the Tokens the new cards make: their IDs follow the card's own, or the script names them
    have = ours()
    named = set()
    for code in todo:
        named.update(range(code + 1, code + 20))
        p = os.path.join(SCRIPTS, "c%d.lua" % code)
        if os.path.exists(p):
            named.update(int(n) for n in re.findall(r"\b\d{5,9}\b", open(p, encoding="utf-8").read()))
    for code, r in src.data.items():
        if r["type"] & TOKEN and code not in have and (code in named or r["alias"] in named):
            put(db, dict(r, desc=r["desc"].replace("\r\n", "\n").strip(), ot=r["ot"] & 3))
            by["tokens"] += 1
    fill_buttons(db)
    now = {c for (c,) in db.execute("SELECT id FROM datas")}
    db.executemany("INSERT OR REPLACE INTO renames VALUES (?,?)", [(o, n) for o, n in TEMPORARY.items() if n in now])
    db.commit()
    db.execute("vacuum")
    db.close()
    drop_temporary(now)
    write_source()
    move_translations(now)
    print("added:", dict(by))
    for code, name in left:
        print("NOT ADDED, no script anywhere yet: %d %s" % (code, name))


def drop_temporary(now):
    """The old copy of a card that now has its official ID."""
    for name in ("cards.cdb", "expansions/anime.cdb"):
        db = sqlite3.connect(os.path.join(ROOT, name))
        old = [o for o, n in TEMPORARY.items() if n in now
               and db.execute("SELECT 1 FROM datas WHERE id=?", (o,)).fetchone()]
        for o in old:
            db.execute("DELETE FROM datas WHERE id=?", (o,))
            db.execute("DELETE FROM texts WHERE id=?", (o,))
            for folder in ("script", "expansions/script"):
                p = os.path.join(ROOT, folder, "c%d.lua" % o)
                if os.path.exists(p):
                    os.remove(p)
        db.commit()
        if old:
            db.execute("vacuum")
            print("%s: %d cards moved to their official ID" % (name, len(old)))
        db.close()
    # the decks that come with the game, and the names EDOPro's library gives to single cards
    here = {o: n for o, n in TEMPORARY.items() if n in now}
    files = [os.path.join(ROOT, "script", "procedure.lua")]
    for folder in ("deck", os.path.join("story", "decks")):
        files += glob.glob(os.path.join(glob.escape(os.path.join(ROOT, folder)), "**", "*.ydk"), recursive=True)
    for path in files:
        with open(path, encoding="utf-8", newline="") as f:
            text = f.read()
        line = r"^(CARD_\w+\s*=\s*)(\d+)\b" if path.endswith(".lua") else r"^()(\d+)\b"
        new = re.sub(line, lambda m: m[1] + str(here.get(int(m[2]), m[2])), text, flags=re.M)
        if new != text:
            with open(path, "w", encoding="utf-8", newline="") as f:
                f.write(new)
            print("%s: official IDs" % os.path.relpath(path, ROOT))


def move_translations(now):
    """Translations of the cards that got their official ID: kept where the text is still the same."""
    folder = os.path.dirname(SOURCE)
    here = {o: n for o, n in TEMPORARY.items() if n in now}
    new_text = {c: re.sub(r"\s+", " ", r["desc"]) for c, r in rows(KONAMI).items()}
    same = {}
    for name in ("source_main.jsonl", "source_anime.jsonl"):
        path, keep = os.path.join(folder, name), []
        for line in open(path, encoding="utf-8"):
            r = json.loads(line)
            if r["id"] in here:
                same[r["id"]] = re.sub(r"\s+", " ", r["desc"]) == new_text[here[r["id"]]]
            else:
                keep.append(line)
        with open(path, "w", encoding="utf-8") as f:
            f.writelines(keep)
    kept = lost = 0
    for path in sorted(glob.glob(os.path.join(folder, "*", "*.jsonl"))):
        if os.path.basename(os.path.dirname(path)) == "prompts":
            continue
        out, changed = [], False
        for line in open(path, encoding="utf-8"):
            r = json.loads(line) if line.strip() else {}
            if r.get("id") in here:
                changed = True
                if not same.get(r["id"]):
                    lost += 1
                    continue
                line = json.dumps(dict(r, id=here[r["id"]]), ensure_ascii=False) + "\n"
                kept += 1
            out.append(line)
        if changed:
            with open(path, "w", encoding="utf-8") as f:
                f.writelines(out)
    # button texts that no card has any more
    known = set()
    for name in ["cards.cdb"] + sorted(glob.glob(os.path.join(ROOT, "expansions", "*.cdb"))):
        db = sqlite3.connect(os.path.join(ROOT, name))
        for row in db.execute("SELECT %s FROM texts" % ", ".join(STRS)):
            known.update(row)
        db.close()
    for path in glob.glob(os.path.join(folder, "prompts", "*.jsonl")):
        lines = open(path, encoding="utf-8").readlines()
        keep = [line for line in lines if json.loads(line)["en"] in known]
        if len(keep) != len(lines):
            with open(path, "w", encoding="utf-8") as f:
                f.writelines(keep)
    if kept or lost:
        print("translations of the cards with a new ID: %d kept, %d to write again" % (kept, lost))


def write_source():
    with open(SOURCE, "w", encoding="utf-8") as f:
        for code, r in sorted(rows(KONAMI).items()):
            if r["desc"] and not r["alias"]:
                f.write(json.dumps({"id": code, "name": r["name"], "desc": r["desc"]}, ensure_ascii=False) + "\n")


def archetypes(value):
    """The set codes of a card: cards.cdb keeps a list of 16-bit numbers, other databases one 64-bit number."""
    if isinstance(value, bytes):
        return [int.from_bytes(value[i:i + 2], "little") for i in range(0, len(value), 2)]
    return [c for c in ((value or 0) >> 16 * i & 0xffff for i in range(4)) if c]


def add_archetypes(src):
    """Archetypes that newer cards made out of cards the game already had ("Magnet", "Koala", ...)."""
    db = sqlite3.connect(os.path.join(ROOT, "cards.cdb"))
    n = 0
    for code, kind, value in db.execute("SELECT id, type, setcode FROM datas").fetchall():
        if code not in src.data or src.data[code]["type"] != kind:
            continue
        old = archetypes(value)
        new = [c for c in archetypes(src.data[code]["setcode"]) + OVERRIDES["archetypes"].get(str(code), []) if c not in old]
        if new:
            db.execute("UPDATE datas SET setcode=? WHERE id=?",
                       (b"".join(c.to_bytes(2, "little") for c in old + new), code))
            n += 1
    db.commit()
    db.close()
    print("cards.cdb: %d cards belong to one more archetype" % n)


def rename_cards(src):
    """Cards that had a translated name before they were printed in English: the printed name, in every text too."""
    by_code = {code_of(c): c for c in src.cards}
    dbs = ("cards.cdb", "expansions/anime.cdb", "expansions/konami.cdb")
    new_name = dict(OVERRIDES["names"])
    for name in dbs:
        for code, r in rows(os.path.join(ROOT, name)).items():
            if r["alias"] or not r["ot"] & (OCG | TCG) or code not in by_code or not sets_of(by_code[code], "en"):
                continue
            printed = OVERRIDES["printed_name"].get(str(code), by_code[code]["name"]["en"])
            if plain(printed) != plain(r["name"]):
                new_name[r["name"]] = printed
    # in texts a name stands in quotes; some names have quotes themselves
    quoted = {('%s' if '"' in o else '"%s"') % o: ('%s' if '"' in o else '"%s"') % n for o, n in new_name.items()}
    pattern = re.compile("|".join(re.escape(o) for o in sorted(quoted, key=len, reverse=True)))

    def change(text):
        return pattern.sub(lambda m: quoted[m[0]], text or "")
    cards = texts = 0
    for name in dbs:
        db = sqlite3.connect(os.path.join(ROOT, name))
        cols = ["desc"] + STRS
        for row in db.execute("SELECT id, name, %s FROM texts" % ", ".join(cols)).fetchall():
            new = [new_name.get(row[1], row[1]) if row[1] not in OVERRIDES["names"] else row[1]] + [change(t) for t in row[2:]]
            if new != [t or "" for t in row[1:]]:
                cards += new[0] != row[1]
                texts += new[1:] != [t or "" for t in row[2:]]
                db.execute("UPDATE texts SET name=?, %s WHERE id=?" % ", ".join(c + "=?" for c in cols), new + [row[0]])
        db.commit()
        db.close()
    folder = os.path.dirname(SOURCE)
    for path in glob.glob(os.path.join(folder, "source_*.jsonl")) + glob.glob(os.path.join(folder, "*", "*.jsonl")):
        lines = open(path, encoding="utf-8").readlines()
        out = []
        for line in lines:
            r = json.loads(line) if line.strip() else {}
            new = {k: change(v) if k in ("desc", "en", "text") else new_name.get(v, v) if k == "name" else v for k, v in r.items()}
            out.append(json.dumps(new, ensure_ascii=False) + "\n" if new != r else line)
        if out != lines:
            with open(path, "w", encoding="utf-8") as f:
                f.writelines(out)
    path = os.path.join(ROOT, "strings.conf")
    with open(path, encoding="utf-8", newline="") as f:
        conf = f.read()
    new = re.sub(r"^(!setname 0x[0-9a-f]+ )([^\t\r\n]+)", lambda m: m[1] + OVERRIDES["names"].get(m[2], m[2]), conf, flags=re.M)
    if new != conf:
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(new)
    print("%d cards got their printed English name, %d texts changed with them" % (cards, texts))


def refresh(src):
    """New pool flags and archetypes for the cards the game has, and native scripts for converted ones."""
    add_archetypes(src)
    rename_cards(src)
    # cards that only Project Ignis has, printed all the same (their mark is in extra_cards.json)
    with open(os.path.join(ROOT, "tools", "edopro_compat", "extra_cards.json"), encoding="utf-8") as f:
        printed = json.load(f)["printed_ot"]
    db = sqlite3.connect(os.path.join(ROOT, "expansions", "anime.cdb"))
    for code, ot in printed.items():
        if code.isdigit():
            db.execute("UPDATE datas SET ot=ot|? WHERE id=?", (ot, int(code)))
    db.commit()
    db.close()
    by_code = {code_of(c): c for c in src.cards}
    for name in ("cards.cdb", "expansions/konami.cdb"):
        db = sqlite3.connect(os.path.join(ROOT, name))
        n = 0
        for code, ot in db.execute("SELECT id, ot FROM datas").fetchall():
            if code not in src.data or not ot & 3 or not src.data[code]["ot"] & 3:
                continue
            new = ot | (pool(src, code, by_code[code]) if code in by_code else src.data[code]["ot"] & 3)
            if new != ot:
                db.execute("UPDATE datas SET ot=? WHERE id=?", (new, code))
                n += 1
        fill_buttons(db)
        db.commit()
        db.close()
        print("%s: %d cards are now printed in the OCG or TCG too" % (name, n))
    db = open_konami()
    for code in sorted(rows(KONAMI)):
        p = os.path.join(SCRIPTS, "c%d.lua" % code)
        if src.native(code) and os.path.exists(p) and "EDO_BOOT" in open(p, encoding="utf-8").readline():
            install(src, code, by_code[code], db, {})
            print("native script now: %d %s" % (code, NAMES.get(code, "")))
    db.commit()
    db.close()
    write_source()


def report(src):
    todo, waiting = missing(src)
    groups = collections.defaultdict(list)
    for code, card in todo.items():
        s = sets_of(card, "ja") or sets_of(card, "en") or ["?"]
        groups[s[0]].append((code, card))
    print("printed, not in the game: %d" % len(todo))
    for s, cards in sorted(groups.items(), key=lambda g: -len(g[1])):
        print("\n%s (%d)" % (s, len(cards)))
        for code, card in sorted(cards, key=lambda c: c[0]):
            origin = "native" if src.native(code) else "Ignis" if src.ignis(code, card["name"]["en"])[1] else \
                "normal monster" if src.data[code]["type"] & NORMAL else "NO SCRIPT"
            print("  %9d  %-6s  %s" % (code, {1: "OCG", 2: "TCG", 3: "both"}.get(pool(src, code, card) & 3, "?"),
                                       card["name"]["en"]) + ("" if origin == "native" else "  [%s]" % origin))
    by_hand = sorted(n for n, c in waiting.items() if c.get("konami_id"))
    if by_hand:  # like the Egyptian Gods: printed with no passcode, so only their ID in the card data tells them apart
        print("\nprinted without a passcode, to add by hand (overrides.json, \"printed\"): %s" % "; ".join(by_hand))
        for n in by_hand:
            print("  IDs with that name in the card data: %s" % [c for c, r in src.data.items() if plain(r["name"]) == plain(n)])
            del waiting[n]
    print("\nannounced, no passcode or Konami ID yet (waiting): %d" % len(waiting))
    groups = collections.defaultdict(list)
    for name, card in waiting.items():
        groups[(sets_of(card, "ja") or sets_of(card, "en") or ["?"])[0]].append(name)
    for s, names in sorted(groups.items(), key=lambda g: -len(g[1])):
        print("  %s (%d): %s" % (s, len(names), ", ".join(sorted(n or "?" for n in names))))
    rush = set(rows(os.path.join(ROOT, "expansions", "rush.cdb")))
    new = [r["name"] for c, r in rows(src.path("BabelCDB", "cards-rush.cdb")).items() if c not in rush]
    print("\nRush Duel, printed and not in the game (only counted): %d %s" % (len(new), new[:40]))


def fetch(work):
    os.makedirs(work, exist_ok=True)
    jobs = []
    for name, url in SOURCES.items():
        path = os.path.join(work, name)
        if os.path.isdir(os.path.join(path, ".git")):
            cmd = "git -C '%s' fetch -q --depth 1 origin HEAD && git -C '%s' reset -q --hard FETCH_HEAD" % (path, path)
        else:
            cmd = "cd / && git clone -q --depth 1 %s '%s'" % (url, os.path.abspath(path))
        jobs.append((name, subprocess.Popen(cmd, shell=True)))
    failed = [name for name, job in jobs if job.wait()]
    if failed:
        raise SystemExit("could not get: %s" % ", ".join(failed))
    for name in SOURCES:
        print(name, subprocess.run(["git", "-C", os.path.join(work, name), "log", "-1", "--format=%cd"],
                                   capture_output=True, text=True).stdout.strip())


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in ("fetch", "report", "add", "refresh"):
        raise SystemExit(__doc__)
    cmd, work = sys.argv[1], sys.argv[2]
    if cmd == "fetch":
        return fetch(work)
    src = Sources(work)
    if cmd == "report":
        report(src)
    elif cmd == "add":
        add(src, sys.argv[3:] or ["all"])
    else:
        missing(src)
        refresh(src)


if __name__ == "__main__":
    main()
