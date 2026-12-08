"""Build locales/{de,fr,es}/cards.cdb from TDOANE's MultiLanguage card databases.

Usage: python3 import_tdoane.py <TDOANE YGOPRO folder>
Only effect texts that TDOANE actually translated (differ from its English text) and that belong to
cards in our cards.cdb are kept. Card names stay English, as in the other locales.
"""
import os
import sqlite3
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
LANGS = {"de": "German", "fr": "French", "es": "Spanish"}


def texts(path):
    db = sqlite3.connect(path)
    rows = dict(db.execute("SELECT id, desc FROM texts"))
    db.close()
    return rows


def main():
    src = os.path.join(sys.argv[1], "MultiLanguage")
    english = texts(os.path.join(src, "English", "cards.cdb"))
    ours = sqlite3.connect(os.path.join(ROOT, "cards.cdb"))
    names = dict(ours.execute("SELECT id, name FROM texts"))
    ours.close()
    for code, folder in LANGS.items():
        tr = texts(os.path.join(src, folder, "cards.cdb"))
        rows = sorted((cid, names[cid], d) for cid, d in tr.items()
                      if d and d.strip() and d != english.get(cid) and cid in names)
        out_dir = os.path.join(ROOT, "locales", code)
        os.makedirs(out_dir, exist_ok=True)
        path = os.path.join(out_dir, "cards.cdb")
        if os.path.exists(path):
            os.remove(path)
        db = sqlite3.connect(path)
        db.execute("CREATE TABLE texts (id INTEGER PRIMARY KEY, name TEXT, desc TEXT)")
        db.executemany("INSERT INTO texts VALUES (?, ?, ?)", rows)
        db.commit()
        db.execute("VACUUM")
        db.close()
        print(f"{code}: {len(rows)}/{len(names)} cards -> {os.path.relpath(path, ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
