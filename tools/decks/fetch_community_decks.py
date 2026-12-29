"""Download popular community Decks from YGOPRODeck and write .ydk files.

Usage:
  python3 fetch_community_decks.py <repo dir> [--per-format N]

Writes deck/Community - <format>/<deck name> (by <author>).ydk for the most popular Decks of each
format, plus decks/community_index.tsv and decks/community_missing.txt.
Cards our databases do not have (usually cards newer than the TDOANE data) are left out of the
file and listed in community_missing.txt; Decks missing more than MAX_MISSING cards are skipped.
"""
import argparse
import json
import os
import re
import sqlite3
import time
import urllib.parse
import urllib.request

API = "https://ygoprodeck.com/api/decks/getDecks.php"
UA = "ygopro-offline-deck-importer/1.0 (personal project)"
PAGE = 20  # the API returns at most 20 Decks per request
FORMATS = {  # API format name -> folder name
    "Anime Decks": "Anime",
    "Tournament Meta Decks": "Tournament Meta",
    "Meta Decks": "Meta",
    "Non-Meta Decks": "Non-Meta",
    "Fun/Casual Decks": "Fun and Casual",
}
MAX_MISSING = 5


def get(params):
    url = API + "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                data = json.load(r)
            return data if isinstance(data, list) else []
        except Exception:
            if attempt == 3:
                raise
            time.sleep(3 * (attempt + 1))


def known_codes(repo):
    codes = {}
    for path in ("cards.cdb", os.path.join("expansions", "anime.cdb"), os.path.join("expansions", "fan.cdb"),
                 os.path.join("expansions", "konami.cdb")):
        for code, alias in sqlite3.connect(os.path.join(repo, path)).execute("select id, alias from datas"):
            codes[code] = alias
    return codes


def safe(name):
    name = re.sub(r"<[^>]+>", "", name)
    return re.sub(r'[\\/:*?"<>|\t\r\n]', "", name).strip()[:100] or "Deck"


def card_list(raw):
    try:
        return [int(x) for x in json.loads(raw or "[]")]
    except (ValueError, TypeError):
        return []


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("repo")
    ap.add_argument("--per-format", type=int, default=100)
    args = ap.parse_args()
    codes = known_codes(args.repo)
    index, missing_log = [], []
    for fmt, folder in FORMATS.items():
        out_dir = os.path.join(args.repo, "deck", "Community - " + folder)
        os.makedirs(out_dir, exist_ok=True)
        written, offset, names = 0, 0, set()
        while written < args.per_format:
            decks = get({"format": fmt, "sort": "popular", "limit": PAGE, "offset": offset})
            if not decks:
                break
            offset += PAGE
            for d in decks:
                if written >= args.per_format:
                    break
                main_deck, extra_deck = card_list(d.get("main_deck")), card_list(d.get("extra_deck"))
                if len(main_deck) < 20:
                    continue
                miss = [c for c in main_deck + extra_deck if c not in codes]
                if len(miss) > MAX_MISSING:
                    missing_log.append(f"[{folder}] SKIPPED {d.get('deck_name')}: {len(miss)} unknown cards")
                    continue
                author = safe(d.get("username") or "unknown")
                base = safe(f"{d.get('deck_name', 'Deck')} (by {author})")
                name, n = base, 2
                while name.lower() in names:
                    name, n = f"{base} {n}", n + 1
                names.add(name.lower())
                path = os.path.join(out_dir, name + ".ydk")
                with open(path, "w", encoding="utf-8") as f:
                    f.write(f"#created by {author} on YGOPRODeck: https://ygoprodeck.com/deck/{d.get('pretty_url', '')}\n")
                    f.write("#main\n" + "".join(f"{c}\n" for c in main_deck if c in codes))
                    f.write("#extra\n" + "".join(f"{c}\n" for c in extra_deck if c in codes))
                    f.write("!side\n")
                index.append("\t".join([folder, name, author, str(d.get("deck_views", "")), str(len(miss))]))
                missing_log += [f"[{folder}] {name}: {c}" for c in miss]
                written += 1
            time.sleep(1)  # be polite to the site
        print(f"{folder}: {written} decks")
    with open(os.path.join(args.repo, "decks", "community_index.tsv"), "w", encoding="utf-8", newline="\n") as f:
        f.write("# folder <TAB> deck <TAB> author <TAB> views <TAB> cards left out\n" + "\n".join(index) + "\n")
    with open(os.path.join(args.repo, "decks", "community_missing.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(missing_log) + "\n")
    print(f"decks={len(index)} missing_lines={len(missing_log)}")


if __name__ == "__main__":
    main()
