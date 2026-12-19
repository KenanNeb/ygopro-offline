"""The character editor's pictures and texts are complete and consistent.

Run from the repository root: pytest tools/tests/test_avatar.py -v
"""
import os
import re
import struct

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AVATAR = os.path.join(ROOT, "textures", "avatar")
CATEGORIES = ["outfit", "head", "face", "eyes", "glasses", "extras", "disk", "skin"]
OPTIONAL = {"glasses", "extras", "disk"}  # option 0 = none, no picture
IDS = [1560, 1561, 1562, 1563, 1564, 1565, 1566, 1567, 1568, 1570, 1571, 1572, 1573, 1574, 1575, 1576, 1577, 1578, 1579, 1580, 1581, 1582,
       1583, 1584, 1585, 1586, 1587, 1588, 1589, 1814]


def parts_conf():
    values = {}
    with open(os.path.join(AVATAR, "parts.conf"), encoding="utf-8") as f:
        for line in f:
            if "=" in line and not line.startswith("#"):
                key, value = line.split("=", 1)
                values[key.strip()] = value.strip()
    return values


def png_size(path):
    with open(path, "rb") as f:
        head = f.read(26)
    assert head[:8] == b"\x89PNG\r\n\x1a\n", path
    width, height = struct.unpack(">II", head[16:24])
    color_type = head[25]
    return width, height, color_type


def test_every_listed_option_has_a_picture_of_canvas_size():
    conf = parts_conf()
    width, height = (int(v) for v in conf["canvas"].split())
    for category in CATEGORIES:
        count = int(conf[category])
        assert 2 <= count <= 15, category  # 4 bits per part on the network
        for option in range(count):
            path = os.path.join(AVATAR, category, "%d.png" % option)
            if category in OPTIONAL and option == 0:
                assert not os.path.exists(path), path
                continue
            w, h, color_type = png_size(path)
            assert (w, h) == (width, height), path
            assert color_type == 6, path  # RGBA, the layers are see-through
        assert not os.path.exists(os.path.join(AVATAR, category, "%d.png" % count)), category


def test_back_pictures_belong_to_an_option():
    conf = parts_conf()
    for category in CATEGORIES:
        for name in os.listdir(os.path.join(AVATAR, category)):
            m = re.fullmatch(r"(\d+)(_back)?\.png", name)
            assert m, os.path.join(category, name)
            assert int(m.group(1)) < int(conf[category]), os.path.join(category, name)


def strings(path):
    out = {}
    with open(path, encoding="utf-8") as f:
        for line in f:
            m = re.match(r"!system (\d+) (.*)", line.rstrip("\n"))
            if m:
                out.setdefault(int(m.group(1)), []).append(m.group(2))
    return out


def test_english_texts_exist_once():
    english = strings(os.path.join(ROOT, "strings.conf"))
    for i in IDS:
        assert len(english.get(i, [])) == 1, i


def test_translations_match_english():
    english = strings(os.path.join(ROOT, "strings.conf"))
    for lang in ("az", "ru", "tr"):
        path = os.path.join(ROOT, "locales", lang, "avatar.conf")
        translated = strings(path)
        assert sorted(translated) == IDS, lang
        for i, values in translated.items():
            assert len(values) == 1, (lang, i)
            text = values[0]
            assert text.strip(), (lang, i)
            assert re.findall(r"%\w", text) == re.findall(r"%\w", english[i][0]), (lang, i)
            assert len(text.encode("utf-8")) < 240, (lang, i)
