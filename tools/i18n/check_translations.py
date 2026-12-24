"""Check card translations against the English source.

Usage: python3 check_translations.py <source.jsonl> <translation.jsonl>
Each translation line: {"id": 123, "desc": "..."}. Prints one line per problem; exit 1 if any.

Rules (they keep the effect the same, not the wording):
- every number in the source appears the same number of times (ATK, Level, counts, LP)
- every "quoted" card name stays exactly as in the source (names are not translated);
  a quoted sentence (ends with . ! or ?, or 10+ words) is another card's text and is translated
- effect markers (①②..., ●) are kept
- the text is not empty and not left in English
"""
import collections
import json
import re
import sys

NUM = re.compile(r"\d+")
# a name may hold a quoted name of its own, as in "World Legacy - "World Wand""
QUOTED = re.compile(r'"([^"]*?- "[^"]+"|[^"]+)"')
MARKERS = re.compile(r"[①②③④⑤⑥⑦⑧⑨⑩●]")


def is_sentence(q):
    # a quoted sentence, or a long quoted effect text (10+ words), is translated, not kept as a name;
    # a piece that starts or ends with a space is part of a quoted rule that holds a name of its own,
    # as in "There can only be 1 face-up "Malefic" monster on the field"
    return q.rstrip().endswith((".", "!", "?")) or len(q.split()) >= 10 or q != q.strip()


def problems(src, dst):
    out = []
    if not dst.strip():
        return ["empty translation"]
    # a text made only of quoted card names (Fusion Materials) has nothing to translate
    if dst.strip() == src.strip() and re.search(r"[A-Za-z]{4}", QUOTED.sub("", src)):
        return ["untranslated (same as the English text)"]
    if collections.Counter(NUM.findall(src)) != collections.Counter(NUM.findall(dst)):
        out.append(f"numbers differ: {sorted(NUM.findall(src))} vs {sorted(NUM.findall(dst))}")
    names = lambda t: collections.Counter(q for q in QUOTED.findall(t) if not is_sentence(q))
    if names(src) != names(dst):
        missing = set(names(src)) - set(names(dst))
        out.append(f"quoted names differ: missing {sorted(missing)}")
    if collections.Counter(MARKERS.findall(src)) != collections.Counter(MARKERS.findall(dst)):
        out.append("effect markers differ")
    return out


def prompt_problems(src, dst):
    """The rules above for a button or a question (str1..str16 of a card).

    These may say "1 card" where the English says "a card", and drop a phrase the English repeats."""
    src = re.sub("[“”]", '"', src)
    src = re.sub(r"\b(\w.{8,}?\w) \1\b", r"\1", src)
    out = [p for p in problems(src, dst) if not p.startswith("numbers differ")]
    if out and out[0].startswith(("empty", "untranslated")):
        return out
    a, b = collections.Counter(NUM.findall(src)), collections.Counter(NUM.findall(dst))
    articles = len(re.findall(r"\b(?:an?|one)\b", src, re.I))
    if not a["1"] <= b.pop("1", 0) <= a.pop("1", 0) + articles or +a != +b:
        out.append(f"numbers differ: {sorted(NUM.findall(src))} vs {sorted(NUM.findall(dst))}")
    return out


def main():
    src = {r["id"]: r["desc"] for r in map(json.loads, open(sys.argv[1], encoding="utf-8"))}
    dst = {r["id"]: r["desc"] for r in map(json.loads, open(sys.argv[2], encoding="utf-8"))}
    bad = 0
    for cid, text in dst.items():
        if cid not in src:
            print(f"{cid}: not in source")
            bad += 1
            continue
        for p in problems(src[cid], text):
            print(f"{cid}: {p}")
            bad += 1
    print(f"translated {len(dst)}/{len(src)}, problems {bad}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
