"""The anime and Rush cards' questions and buttons have words (tools/edopro_compat/prompt_texts.py).

tools/script_check/prompt_text_test.cpp looks up the texts of the effects in the real engine; the texts
a script only names while it runs (yes/no questions, options, "select a card" hints) are read here.
"""
import glob
import json
import os
import re
import sqlite3
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools", "edopro_compat"))
import prompt_texts  # noqa: E402


def texts():
    out = {}
    for db in ["cards.cdb"] + [f"expansions/{n}" for n in ("anime.cdb", "rush.cdb", "fan.cdb", "konami.cdb")]:
        con = sqlite3.connect(os.path.join(ROOT, db))
        for row in con.execute("select * from texts"):
            out[row[0]] = [s or "" for s in row[3:]]
        con.close()
    return out


def scripts(known):
    for path in sorted(glob.glob(os.path.join(ROOT, "expansions", "script", "c*.lua"))):
        code = os.path.basename(path)[1:-4]
        if not code.isdigit() or int(code) not in known:
            continue
        with open(path, encoding="utf-8", errors="replace") as f:
            text = f.read()
        if "EDO_BOOT()" in text:
            yield int(code), re.sub(r"--.*", "", re.sub(r"--\[\[.*?\]\]", "", text, flags=re.S))


def card_id(own, text):
    """The code the script's `id` holds: an alternative artwork runs the original card's script."""
    m = re.search(r"return t,(\d+) end\)\(\)", text)
    return int(m.group(1)) if m else own


def test_every_text_belongs_to_a_card():
    known = texts()
    lost = []
    for own, text in scripts(known):
        for code, line in re.findall(r"aux\.Stringid\((\d+),\s*(\d+)\)", text):
            if int(code) not in known:
                lost.append((own, code, line))
    assert lost == []


def test_questions_have_words():
    known = texts()
    silent = set()
    for own, text in scripts(known):
        me = card_id(own, text)
        for line in text.splitlines():
            if not re.search(r"SelectYesNo|SelectOption|SelectEffect\(|HINT_SELECTMSG", line):
                continue
            for code, n in re.findall(r"aux\.Stringid\((id|\d+),\s*(\d+)\)", line):
                code = me if code == "id" else int(code)
                if int(n) < 16 and not known[code][int(n)].strip():
                    silent.add((code, int(n)))
    assert silent == set()


def test_system_lines_exist():
    with open(os.path.join(ROOT, "strings.conf"), encoding="utf-8") as f:
        lines = {int(n) for n in re.findall(r"^!system (\d+) ", f.read(), re.M)}
    with open(os.path.join(ROOT, "script", "procedure.lua"), encoding="utf-8", errors="replace") as f:
        bundle = f.read()
    hints = {int(n) for n in re.findall(r"^HINTMSG_\w+\s*=\s*(\d+)", bundle, re.M)}
    hints |= {int(n) for n in re.findall(r":SetDescription\((\d+)\)", bundle)} - {0}
    for _, text in scripts(texts()):
        hints |= {int(n) for n in re.findall(r":SetDescription\((\d+)\)", text)} - {0}
    assert hints and hints - lines == set()


def test_counters_have_names():
    with open(os.path.join(ROOT, "strings.conf"), encoding="utf-8") as f:
        names = {int(n, 16) for n in re.findall(r"^!counter (0x[0-9a-fA-F]+) ", f.read(), re.M)}
    used = set()
    for _, text in scripts(texts()):
        used |= {int(n, 16) for n in re.findall(r"(?:AddCounter|EnableCounterPermit)\((0x[0-9a-fA-F]+)", text)}
    assert used and used - names == set()


def test_no_placeholders_and_nothing_left_to_repair(tmp_path):
    for name in ("anime.cdb", "rush.cdb", "konami.cdb"):
        con = sqlite3.connect(os.path.join(ROOT, "expansions", name))
        for row in con.execute("select * from texts"):
            assert not [s for s in row[3:] if s and prompt_texts.is_blank(s)], row[0]
        con.close()
    with open(os.path.join(ROOT, "tools", "edopro_compat", "prompt_texts.json"), encoding="utf-8") as f:
        data = json.load(f)
    known = texts()
    for code, lines in data["texts"].items():
        for line, words in lines.items():
            assert known[int(code)][int(line)] == words
            assert len(words) < 120


def test_repairs_a_script():
    script = "e1:SetDescription(aux.Stringid(95100034,0)) x(aux.Stringid(id,1),aux.Stringid(2407147,0))"
    fixed = prompt_texts.fix_references(script, {2407147}, {})
    assert fixed == "e1:SetDescription(aux.Stringid(id,0)) x(aux.Stringid(id,1),aux.Stringid(2407147,0))"
    assert prompt_texts.fix_references("aux.Stringid(998999,0)", set(), {"998999,0": "id,1"}) == "aux.Stringid(id,1)"


def test_words_are_translated():
    """Every button and question reads in Azerbaijani, Russian and Turkish too (tools/i18n/prompts)."""
    english = texts()
    for lang in ("az", "ru", "tr"):
        con = sqlite3.connect(os.path.join(ROOT, "locales", lang, "cards.cdb"))
        columns = ", ".join(f"str{i}" for i in range(1, 17))
        local = {r[0]: r[1:] for r in con.execute(f"select id, {columns} from texts")}
        con.close()
        missing = [(code, i) for code, strs in english.items() for i, s in enumerate(strs)
                   if s.strip() and not (code in local and local[code][i])]
        extra = [(code, i) for code, strs in local.items() for i, s in enumerate(strs)
                 if s and not english[code][i].strip()]
        assert (lang, missing, extra) == (lang, [], [])


def test_translated_words_match_the_source_files():
    sys.path.insert(0, os.path.join(ROOT, "tools", "i18n"))
    import build_locale
    english = build_locale.english_prompts()
    for lang in ("az", "ru", "tr"):
        prompts = build_locale.load_prompts(lang)
        assert build_locale.check_prompts(prompts, english) == []
        con = sqlite3.connect(os.path.join(ROOT, "locales", lang, "cards.cdb"))
        columns = ", ".join(build_locale.STRS)
        local = {r[0]: r[1:] for r in con.execute(f"select id, {columns} from texts")}
        con.close()
        stale = [code for code, (_, strs) in english.items()
                 if [prompts.get(s) for s in strs] != list(local[code])]
        assert (lang, stale) == (lang, []), "run tools/i18n/build_locale.py again"
