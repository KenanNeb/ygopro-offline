"""Checks the rendered character sprite sheets in characters/<id>/.

Run: pytest tools/characters/test_sheets.py -v
"""
import glob
import os

import pytest
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
CONFS = sorted(glob.glob(os.path.join(ROOT, "characters", "*", "character.conf")))
EXPECTED_IDS = {"kai", "nyra"}


def read_conf(path):
    conf = {}
    for line in open(path, encoding="utf-8"):
        if "=" in line and not line.lstrip().startswith("#"):
            k, v = line.split("=", 1)
            conf[k.strip()] = v.strip()
    return conf


def test_both_characters_exist():
    assert {os.path.basename(os.path.dirname(p)) for p in CONFS} == EXPECTED_IDS


@pytest.mark.parametrize("conf_path", CONFS, ids=lambda p: os.path.basename(os.path.dirname(p)))
@pytest.mark.parametrize("anim", ["idle", "attack"])
def test_sheet_matches_conf(conf_path, anim):
    conf = read_conf(conf_path)
    assert conf.get("name")
    fw, fh, fps = int(conf["frame_width"]), int(conf["frame_height"]), int(conf["fps"])
    assert (fw, fh, fps) == (320, 400, 24)
    frames = int(conf[f"{anim}_frames"])
    assert frames > 1
    sheet = Image.open(os.path.join(os.path.dirname(conf_path), f"{anim}.png"))
    assert sheet.mode == "RGBA"
    cols = int(conf["columns"])
    assert cols == 8
    rows = (frames + cols - 1) // cols
    assert sheet.size == (fw * min(cols, frames), fh * rows)
    # transparent background, visible character in the first, middle and last frame
    assert sheet.getpixel((0, 0))[3] == 0
    for i in (0, frames // 2, frames - 1):
        x, y = (i % cols) * fw, (i // cols) * fh
        frame = sheet.crop((x, y, x + fw, y + fh))
        assert frame.getbbox() is not None, f"frame {i} is empty"
