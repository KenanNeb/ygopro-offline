"""Add extra cards to the Anime card pool (expansions/anime.cdb + expansions/script).

Usage:
  python3 add_cards.py <CardScripts dir> <BabelCDB dir> <repo dir> [card ID ...]
With card IDs, only those cards of extra_cards.json are added; the others stay as they are.

Reads tools/edopro_compat/extra_cards.json:
  "official": Project Ignis card IDs (official/ or pre-release/ scripts, data from any BabelCDB
              database). Their scripts are converted like the anime scripts (build_bundle.convert_card),
              unless tools/edopro_compat/custom/ has the card's script for our own Lua API: then that one
              is copied (e.g. from Fluorohydride/ygopro-scripts, written for the same engine as ours).
  "custom":   our own cards: data in the JSON, scripts in tools/edopro_compat/custom/ (our own Lua API,
              copied as they are).
Cards that the repo's cards.cdb already has are skipped (they stay where they are).
All added cards get ot=4, so they are in the "Anime" card pool. Official cards that Konami has printed
(found in BabelCDB's cards.cdb, not in a pre-release database) also keep their OCG/TCG marks, so they are
legal in the OCG, TCG and OCG/TCG card pools too, as printed (e.g. an OCG-only card stays OCG-only).
"printed_ot" gives those marks for cards that BabelCDB still has in a pre-release or release database, with
the printing Konami has announced (their set and text are official), e.g. {"100457005": 1} = OCG, 3 = OCG and TCG.
Run it after build_bundle.py (which rewrites anime.cdb).
"""
import glob
import json
import os
import shutil
import sqlite3
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from build_bundle import card_constants, convert_card, resolve_alias  # noqa: E402

DATA_COLS = ["id", "ot", "alias", "setcode", "type", "atk", "def", "level", "race", "attribute", "category"]
TEXT_COLS = ["id", "name", "desc"] + ["str%d" % i for i in range(1, 17)]


def find_rows(babel, code):
    for path in sorted(glob.glob(os.path.join(babel, "*.cdb"))):
        db = sqlite3.connect(path)
        try:
            d = db.execute("select %s from datas where id=?" % ",".join(DATA_COLS), (code,)).fetchone()
            t = db.execute("select %s from texts where id=?" % ",".join(TEXT_COLS), (code,)).fetchone()
        except sqlite3.Error:
            d = t = None
        db.close()
        if d and t:
            return list(d), list(t), os.path.basename(path)
    raise SystemExit("card %d not found in %s" % (code, babel))


def main():
    src, babel, repo = sys.argv[1], sys.argv[2], sys.argv[3]
    only = {int(a) for a in sys.argv[4:]}
    spec = json.load(open(os.path.join(HERE, "extra_cards.json"), encoding="utf-8"))
    ours = {r[0] for r in sqlite3.connect(os.path.join(repo, "cards.cdb")).execute("select id from datas")}
    anime = sqlite3.connect(os.path.join(repo, "expansions", "anime.cdb"))
    out_dir = os.path.join(repo, "expansions", "script")
    consts = card_constants(src)
    printed = {int(k): v for k, v in spec.get("printed_ot", {}).items() if not k.startswith("_")}
    added = skipped = 0

    def put(d, t, printed_ot=0):
        d[1] = 4 | printed_ot
        anime.execute("insert or replace into datas values (%s)" % ",".join("?" * len(d)), d)
        anime.execute("insert or replace into texts values (%s)" % ",".join("?" * len(t)), t)

    unknown = only - set(spec["official"]) - {card["id"] for card in spec["custom"]}
    if unknown:
        raise SystemExit("not in extra_cards.json: %s" % sorted(unknown))

    for code in spec["official"]:
        if only and code not in only:
            continue
        if code in ours:
            skipped += 1
            continue
        d, t, db_name = find_rows(babel, code)
        put(d, t, d[1] & 3 if db_name == "cards.cdb" else printed.get(code, 0) & 3)
        own = os.path.join(HERE, "custom", "c%d.lua" % code)
        if os.path.exists(own):
            shutil.copy(own, out_dir)
            added += 1
            continue
        for sub in ("official", "pre-release"):
            path = os.path.join(src, sub, "c%d.lua" % code)
            if os.path.exists(path):
                text = resolve_alias(open(path, encoding="utf-8").read(), os.path.join(src, sub), consts)
                open(os.path.join(out_dir, "c%d.lua" % code), "w", encoding="utf-8").write(convert_card(text))
                break
        else:
            raise SystemExit("no script for %d" % code)
        added += 1

    for card in spec["custom"]:
        if only and card["id"] not in only:
            continue
        d = [card.get(c, 0) for c in DATA_COLS]
        t = [card["id"], card["name"], card["desc"]] + (card.get("strings", []) + [""] * 16)[:16]
        put(d, t)
        script = os.path.join(HERE, "custom", "c%d.lua" % card["id"])
        if os.path.exists(script):  # Tokens have none
            shutil.copy(script, out_dir)
        added += 1

    anime.commit()
    anime.execute("vacuum")
    print(f"added={added} skipped_existing={skipped}")


if __name__ == "__main__":
    main()
