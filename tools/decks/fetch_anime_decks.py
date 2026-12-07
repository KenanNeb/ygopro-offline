"""Download the Decks characters used in the anime from Yugipedia and write .ydk files.

Usage:
  python3 fetch_anime_decks.py <characters.json> <repo dir> [--only SERIES]

characters.json: {"<Series folder name>": [{"name": "Yugi Muto", "role": "Hero"}, ...], ...}
For each character, reads the page "<name>'s Decks" (or the character page when there is none),
takes every {{Decklist|...}} block and writes
  deck/Anime - <Series>/<name> - <deck title>.ydk
plus decks/anime_index.json (series, character, role, deck, file, counts),
decks/anime_index.tsv (the same, read by the game's Anime Games window) and
decks/anime_missing.txt (cards that could not be matched).

Card matching: a link to "X (anime)" uses the anime card "X (Anime)" when the anime
database has it, otherwise the real card "X". Same for "(manga)".
Anime decks in the series are only the cards shown on screen, so most are under 40 cards:
the Anime Games mode hosts without the deck size check.
"""
import argparse
import json
import os
import re
import sqlite3
import time
import urllib.parse
import urllib.request

API = "https://yugipedia.com/api.php"
UA = "ygopro-offline-deck-importer/1.0 (personal project)"
EXTRA_TYPES = 0x40 | 0x2000 | 0x800000 | 0x4000000  # fusion, synchro, xyz, link
LINK = re.compile(r"\[\[([^\]|#]+)(?:#[^\]|]*)?(?:\|([^\]]+))?\]\]")


def api(**params):
    params.update(format="json", formatversion="2")
    url = API + "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                return json.load(r)
        except Exception:
            if attempt == 3:
                raise
            time.sleep(3 * (attempt + 1))


def wikitext(page):
    data = api(action="parse", page=page, prop="wikitext", redirects=1)
    if "error" in data:
        return None
    return data["parse"]["wikitext"]


class Cards:
    def __init__(self, repo):
        self.by_name = {}
        self.types = {}
        for path in (os.path.join(repo, "cards.cdb"), os.path.join(repo, "expansions", "anime.cdb")):
            db = sqlite3.connect(path)
            for code, name, ctype, alias in db.execute(
                    "select d.id, t.name, d.type, d.alias from datas d join texts t on t.id = d.id"):
                self.types[code] = ctype
                key = name.strip().lower()
                # keep the lowest real code for a name (alternative artworks have aliases)
                if key not in self.by_name or (alias == 0 and code < self.by_name[key]):
                    self.by_name[key] = code

    def find(self, target, shown):
        """target: link page, e.g. 'Dark Magician (anime)'; shown: link text."""
        target = target.replace("_", " ").strip()
        m = re.match(r"^(.*?)\s*\((anime|manga|toei|card|fusion|ritual|[^)]*)\)$", target, re.I)
        base, kind = (m.group(1), m.group(2).lower()) if m else (target, "")
        candidates = []
        if kind in ("anime", "toei"):
            candidates.append(base + " (Anime)")
        if kind == "manga":
            candidates += [base + " (Manga)", base + " (Anime)"]
        candidates += [base, shown or base, target]
        for c in candidates:
            code = self.by_name.get(c.strip().lower())
            if code:
                return code
        return None


HEADING = re.compile(r"^(={2,4})\s*(.*?)\s*\1\s*$", re.M)
# lists on the pages that are not Decks someone played with
NOT_A_DECK = re.compile(r"shares|briefcase|dropped|display case|binder|collection|cards seen|unused", re.I)


def category(heading):
    h = re.sub(r"<[^>]+>|''+|\[\[|\]\]", "", heading).lower()
    if "video game" in h:
        return "Video game"
    if "manga" in h or "novel" in h:
        return "Manga"
    if "movie" in h or "film" in h:
        return "Movie"
    if re.search(r"\bevents?\b|world championship|championship series|qualifier|festa", h):
        return "Event"
    return "Anime"


def decklists(text):
    """Yield (category, section, title, [(target, shown, count)]) for each {{Decklist ...}} block."""
    heads = [(m.start(), len(m.group(1)), re.sub(r"<[^>]+>|''+", "", m.group(2))) for m in HEADING.finditer(text)]
    pos = 0
    while True:
        start = text.find("{{Decklist", pos)
        if start < 0:
            return
        depth, i = 0, start
        while i < len(text):
            if text.startswith("{{", i):
                depth += 1
                i += 2
            elif text.startswith("}}", i):
                depth -= 1
                i += 2
                if depth == 0:
                    break
            else:
                i += 1
        block = text[start:i]
        pos = i
        first = block[len("{{Decklist"):].split("\n", 1)[0].strip()
        title = first.lstrip("|").strip() or "Deck"
        cards = []
        for line in block.splitlines():
            if not line.lstrip().startswith("*"):
                continue
            line = re.sub(r"<ref[^>]*/>|<ref[^>]*>.*?</ref>", "", line)
            m = LINK.search(line)
            if not m:
                continue
            count = re.search(r"[x×]\s*(\d)\b", line[m.end():])
            cards.append((m.group(1), m.group(2), int(count.group(1)) if count else 1))
        level2 = [h for h in heads if h[0] < start and h[1] == 2]
        level3 = [h for h in heads if h[0] < start and h[1] >= 3 and (not level2 or h[0] > level2[-1][0])]
        cat = category(level2[-1][2]) if level2 else "Anime"
        section = level3[-1][2] if level3 else (level2[-1][2] if level2 else "")
        if re.search(r"world championship|championship series|qualifier|festa", section, re.I):
            cat = "Event"
        if cards and not NOT_A_DECK.search(title) and not NOT_A_DECK.search(section):
            yield cat, section, title, cards


def safe(name):
    return re.sub(r'[\\/:*?"<>|]', "", name).strip()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("characters")
    ap.add_argument("repo")
    ap.add_argument("--only")
    args = ap.parse_args()
    cards = Cards(args.repo)
    config = json.load(open(args.characters, encoding="utf-8"))
    index, missing = [], []
    index_path = os.path.join(args.repo, "decks", "anime_index.json")
    if args.only and os.path.exists(index_path):
        index = [e for e in json.load(open(index_path, encoding="utf-8")) if e["series"] != args.only]
    for series, people in config.items():
        if args.only and series != args.only:
            continue
        folder = os.path.join(args.repo, "deck", "Anime - " + series)
        os.makedirs(folder, exist_ok=True)
        for person in people:
            name = person["name"]
            page = person.get("page")
            text = wikitext(page) if page else (wikitext(f"{name}'s Decks") or wikitext(name))
            if text is None:
                missing.append(f"[{series}] {name}: page not found")
                continue
            seen = set()
            for cat, section, title, entries in decklists(text):
                label = title if not section or section.lower() in title.lower() else f"{section} - {title}"
                prefix = "" if cat == "Anime" else f"[{cat}] "
                deck_name = safe(f"{prefix}{name} - {label}")[:120]
                if deck_name in seen:
                    continue
                seen.add(deck_name)
                main, extra, miss = [], [], []
                for target, shown, count in entries:
                    code = cards.find(target, shown)
                    if not code:
                        miss.append(shown or target)
                        continue
                    (extra if cards.types.get(code, 0) & EXTRA_TYPES else main).extend([code] * count)
                if not main and not extra:
                    continue
                file = os.path.join(folder, deck_name + ".ydk")
                with open(file, "w", encoding="utf-8") as f:
                    f.write(f"#created by fetch_anime_decks.py from Yugipedia: {name}'s Decks - {title}\n")
                    f.write("#main\n" + "".join(f"{c}\n" for c in main))
                    f.write("#extra\n" + "".join(f"{c}\n" for c in extra))
                    f.write("!side\n")
                index.append({"series": series, "character": name, "role": person.get("role", ""),
                              "source": cat, "deck": label, "file": os.path.relpath(file, args.repo).replace(os.sep, "/"),
                              "main": len(main), "extra": len(extra), "missing": len(miss)})
                missing += [f"[{series}] {deck_name}: {m}" for m in miss]
            time.sleep(1)  # be polite to the wiki
        print(f"{series}: {sum(1 for e in index if e['series'] == series)} decks")
    os.makedirs(os.path.dirname(index_path), exist_ok=True)
    json.dump(index, open(index_path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    # plain index the game reads for the Anime Games window:
    # series <TAB> character <TAB> role <TAB> source <TAB> deck file name without .ydk
    custom = os.path.join(args.repo, "decks", "custom_index.tsv")  # hand-made Decks (fan cards), kept as they are
    with open(os.path.join(args.repo, "decks", "anime_index.tsv"), "w", encoding="utf-8", newline="\n") as f:
        if os.path.exists(custom):
            f.writelines(l for l in open(custom, encoding="utf-8") if l.strip() and not l.startswith("#"))
        for e in index:
            f.write("\t".join([e["series"], e["character"], e["role"], e["source"],
                               os.path.basename(e["file"])[:-4]]) + "\n")
    with open(os.path.join(args.repo, "decks", "anime_missing.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(missing) + "\n")
    total = sum(e["main"] + e["extra"] for e in index)
    print(f"decks={len(index)} cards={total} unmatched={len(missing)}")


if __name__ == "__main__":
    main()
