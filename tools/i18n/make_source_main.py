"""Write tools/i18n/source_main.jsonl: every card text not in source_anime.jsonl.

Usage: python3 make_source_main.py
Reads cards.cdb, expansions/anime.cdb and expansions/rush.cdb. expansions/konami.cdb has
its own source_konami.jsonl (tools/new_cards writes it). Alternate artworks (alias) are left
out, because build_locale.py gives them their original card's translation. Cards used most in the
bundled decks come first, so the cards players meet most get translated first.
"""
import collections
import glob
import json
import os
import sqlite3

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
DBS = ["cards.cdb", "expansions/anime.cdb", "expansions/rush.cdb"]


def main():
    anime = {json.loads(l)["id"] for l in open(os.path.join(HERE, "source_anime.jsonl"), encoding="utf-8")}
    uses = collections.Counter()
    for f in glob.glob(os.path.join(ROOT, "deck", "**", "*.ydk"), recursive=True):
        for line in open(f, encoding="utf-8", errors="ignore"):
            if line.strip().isdigit():
                uses[int(line)] += 1
    cards = {}
    for name in DBS:
        db = sqlite3.connect(os.path.join(ROOT, name))
        alias = dict(db.execute("SELECT id, alias FROM datas"))
        for cid, cname, desc in db.execute("SELECT id, name, desc FROM texts"):
            if cid in cards or cid in anime or not (desc or "").strip():
                continue
            if alias.get(cid):
                continue
            cards[cid] = {"id": cid, "name": cname, "desc": desc.replace("\r\n", "\n")}
        db.close()
    order = sorted(cards, key=lambda c: (-uses[c], c))
    with open(os.path.join(HERE, "source_main.jsonl"), "w", encoding="utf-8") as out:
        for cid in order:
            out.write(json.dumps(cards[cid], ensure_ascii=False) + "\n")
    print(f"source_main.jsonl: {len(order)} cards, {sum(1 for c in order if uses[c])} used in bundled decks")


if __name__ == "__main__":
    main()
