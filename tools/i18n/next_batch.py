"""Print the next cards that have no translation yet for a language.

Usage: python3 next_batch.py <lang> [count]
Sources are tools/i18n/source_*.jsonl (anime set first, then source_main.jsonl).
Translations live in tools/i18n/<lang>/*.jsonl ({"id":..., "desc":...} per line).
"""
import glob
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def done_ids(lang):
    ids = set()
    for f in glob.glob(os.path.join(HERE, lang, "*.jsonl")):
        for line in open(f, encoding="utf-8"):
            if line.strip():
                ids.add(json.loads(line)["id"])
    return ids


def main():
    lang, count = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 40
    done = done_ids(lang)
    rows = [json.loads(l) for f in sorted(glob.glob(os.path.join(HERE, "source_*.jsonl")))
            for l in open(f, encoding="utf-8")]
    todo = [r for r in rows if r["id"] not in done]
    print(f"# {lang}: {len(done)} done, {len(todo)} left")
    for r in todo[:count]:
        print(json.dumps({"id": r["id"], "desc": r["desc"]}, ensure_ascii=False))


if __name__ == "__main__":
    main()
