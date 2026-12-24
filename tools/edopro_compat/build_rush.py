"""Add Project Ignis' Rush Duel cards to the game.

Usage:
  python3 build_rush.py <CardScripts dir> <BabelCDB cards-rush.cdb> <repo dir>

- expansions/rush.cdb: the Rush cards (IDs 160 000 000+, no collision with other databases).
  ot keeps Project Ignis' values: 0x200 Rush, 0x400 Legend (the card pool "Rush" allows only them).
- expansions/script/cNNN.lua: their scripts, converted like the anime scripts (build_bundle.convert_card),
  alternative artwork aliases resolved.
Run build_bundle.py first: the Rush libraries (proc_rush.lua, proc_maximum.lua) are in its bundle.
"""
import glob
import os
import sqlite3
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import prompt_texts  # noqa: E402
from build_bundle import card_constants, convert_card, resolve_alias  # noqa: E402


def main():
    src, cdb, repo = sys.argv[1], sys.argv[2], sys.argv[3]
    out_db = os.path.join(repo, "expansions", "rush.cdb")
    if os.path.exists(out_db):
        os.remove(out_db)
    s = sqlite3.connect(cdb)
    d = sqlite3.connect(out_db)
    for (sql,) in s.execute("SELECT sql FROM sqlite_master WHERE type='table' AND name IN ('datas','texts')"):
        d.execute(sql)
    for table in ("datas", "texts"):
        rows = s.execute(f"SELECT * FROM {table}").fetchall()
        d.executemany(f"INSERT INTO {table} VALUES ({','.join('?' * len(rows[0]))})", rows)
    d.commit()
    cards = d.execute("SELECT count(*) FROM datas").fetchone()[0]
    d.execute("VACUUM")
    d.close()
    s.close()

    rush_src = os.path.join(src, "rush")
    out_dir = os.path.join(repo, "expansions", "script")
    os.makedirs(out_dir, exist_ok=True)
    consts = card_constants(src)
    scripts = 0
    for path in sorted(glob.glob(os.path.join(rush_src, "c*.lua"))):
        text = open(path, encoding="utf-8", errors="replace").read()
        with open(os.path.join(out_dir, os.path.basename(path)), "w", encoding="utf-8") as f:
            f.write(convert_card(resolve_alias(text, rush_src, consts)))
        scripts += 1
    prompts = prompt_texts.apply(repo)
    print(f"rush_cards={cards} rush_scripts={scripts} prompt_references={prompts[0]} prompt_texts={prompts[1]}")


if __name__ == "__main__":
    sys.exit(main())
