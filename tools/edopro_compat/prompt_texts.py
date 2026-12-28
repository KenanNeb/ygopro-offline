"""Words for the questions and buttons of the anime and Rush cards.

Usage (build_bundle.py and build_rush.py do the same at their end):
  python3 prompt_texts.py <repo dir>

A card script names a prompt text as aux.Stringid(card code, n): line n of that card in the texts
table (str1..str16). Some of Project Ignis' scripts name a line that is empty, or a card code that no
database has any more. Three repairs, all safe to run again:
  1. A reference to a code that is in no database becomes a reference to the card itself: these are
     the codes the cards had before they were renumbered. "references" in prompt_texts.json holds the
     ones that need another line than the same one.
  2. Questions where the player has to decide something and that have no text get the text in
     prompt_texts.json ("texts": card code -> line -> words), written from the card's own text and
     from what its script does with the answer.
  3. Placeholders in the database (spaces, "", a lone "a") become empty lines.
Effect names that are still empty are shown by the game as the card's name and a number.
"""
import glob
import json
import os
import re
import sqlite3
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
STRINGID = re.compile(r"aux\.Stringid\((\d+),\s*(\d+)\)")


def is_blank(text):
    """No text, or a placeholder Project Ignis leaves in the database: spaces, "", --, a lone "a"."""
    return not re.sub(r'[\s"-]', "", text or "") or text == "a"


def known_codes(repo):
    codes = set()
    for db in [os.path.join(repo, "cards.cdb")] + sorted(glob.glob(os.path.join(repo, "expansions", "*.cdb"))):
        con = sqlite3.connect(db)
        codes |= {r[0] for r in con.execute("select id from texts")}
        con.close()
    return codes


def fix_references(text, known, special):
    """The script with every aux.Stringid(<unknown code>, n) pointing at the card itself."""
    def sub(m):
        code, line = m.group(1), m.group(2)
        to = special.get(f"{code},{line}")
        if to:
            return f"aux.Stringid({to})"
        if int(code) in known:
            return m.group(0)
        return f"aux.Stringid(id,{line})"
    return STRINGID.sub(sub, text)


def apply(repo):
    with open(os.path.join(HERE, "prompt_texts.json"), encoding="utf-8") as f:
        data = json.load(f)
    known = known_codes(repo)
    scripts = 0
    for path in sorted(glob.glob(os.path.join(repo, "expansions", "script", "c*.lua"))):
        code = os.path.basename(path)[1:-4]
        if not code.isdigit() or int(code) not in known:
            continue
        with open(path, encoding="utf-8", errors="surrogateescape", newline="") as f:
            text = f.read()
        if "EDO_BOOT()" not in text or not re.search(r"\blocal s,\s*id\b", text):
            continue
        fixed = fix_references(text, known, data["references"].get(code, {}))
        if fixed != text:
            with open(path, "w", encoding="utf-8", errors="surrogateescape", newline="") as f:
                f.write(fixed)
            scripts += 1
    texts = blanks = 0
    for name in ("anime.cdb", "rush.cdb", "konami.cdb"):
        path = os.path.join(repo, "expansions", name)
        if not os.path.exists(path):
            continue
        con = sqlite3.connect(path)
        columns = [f"str{i}" for i in range(1, 17)]
        for row in con.execute(f"select id, {', '.join(columns)} from texts").fetchall():
            for column, words in zip(columns, row[1:]):
                if words and is_blank(words):
                    con.execute(f"update texts set {column}='' where id=?", (row[0],))
                    blanks += 1
        for code, lines in data["texts"].items():
            for line, words in lines.items():
                column = f"str{int(line) + 1}"
                row = con.execute(f"select {column} from texts where id=?", (int(code),)).fetchone()
                if row and row[0] != words:
                    con.execute(f"update texts set {column}=? where id=?", (words, int(code)))
                    texts += 1
        con.commit()
        con.close()
    return scripts, texts, blanks


if __name__ == "__main__":
    print("prompt references fixed in %d scripts, %d texts written, %d placeholders cleared" % apply(sys.argv[1]))
