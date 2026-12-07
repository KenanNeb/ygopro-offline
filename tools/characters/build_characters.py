"""Render the characters' GLB animations with Blender and pack them into sprite sheets.

Usage: python3 tools/characters/build_characters.py kai nyra

Reads  assets/characters/<id>/idle.glb and attack.glb
Writes characters/<id>/idle.png, attack.png (grid, 8 frames per row) and character.conf
"""
import glob
import os
import subprocess
import sys
import tempfile

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
NAMES = {"kai": "Kai Valen", "nyra": "Nyra Vex"}
# part of each generated clip that is used: (first frame, number of frames); None = whole clip.
# The attack clips from the animation library are long routines; we keep the strike.
CLIPS = {
    "kai": {"idle": None, "attack": (0, 36)},
    "nyra": {"idle": None, "attack": (0, 56)},
}
# clips whose frames are mirrored so the motion points toward the field (to the right)
MIRROR = {("kai", "attack")}
FRAME_W, FRAME_H, FPS, COLUMNS = 320, 400, 24, 8


def render(glb, out_dir, yaw, clip=None, framing=None):
    """Returns (frame files, framing string used) — pass the framing on to the character's other clips."""
    cmd = ["blender", "-b", "--factory-startup", "-P", os.path.join(HERE, "render_sprites.py"), "--",
           glb, out_dir, "--yaw", str(yaw)]
    if clip:
        cmd += ["--from", str(clip[0]), "--count", str(clip[1])]
    if framing:
        cmd += ["--framing", framing]
    res = subprocess.run(cmd, check=True, capture_output=True, text=True)
    used = next((l.split()[1] for l in res.stdout.splitlines() if l.startswith("FRAMING ")), None)
    frames = sorted(glob.glob(os.path.join(out_dir, "frame_*.png")))
    if not frames:
        raise RuntimeError(f"Blender rendered no frames for {glb}")
    return frames, used


def pack(frames, out_png, mirror=False):
    # grid of COLUMNS frames per row: one long row would exceed the max texture size of many GPUs
    cols = min(COLUMNS, len(frames))
    rows = (len(frames) + COLUMNS - 1) // COLUMNS
    sheet = Image.new("RGBA", (FRAME_W * cols, FRAME_H * rows), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        im = Image.open(f).convert("RGBA").resize((FRAME_W, FRAME_H))
        if mirror:
            im = im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        sheet.paste(im,
                    ((i % COLUMNS) * FRAME_W, (i // COLUMNS) * FRAME_H))
    sheet.save(out_png, optimize=True)


def build(cid, yaw=30.0):
    src = os.path.join(ROOT, "assets", "characters", cid)
    out = os.path.join(ROOT, "characters", cid)
    os.makedirs(out, exist_ok=True)
    counts = {}
    framing = None  # set by the idle clip, reused by the attack clip
    for anim in ("idle", "attack"):
        with tempfile.TemporaryDirectory() as tmp:
            frames, used = render(os.path.join(src, f"{anim}.glb"), tmp, yaw, CLIPS[cid][anim], framing)
            framing = framing or used
            pack(frames, os.path.join(out, f"{anim}.png"), (cid, anim) in MIRROR)
            counts[anim] = len(frames)
    with open(os.path.join(out, "character.conf"), "w", encoding="utf-8", newline="\n") as f:
        f.write(f"name = {NAMES[cid]}\nframe_width = {FRAME_W}\nframe_height = {FRAME_H}\nfps = {FPS}\n"
                f"columns = {COLUMNS}\nidle_frames = {counts['idle']}\nattack_frames = {counts['attack']}\n")
    print(cid, counts)


if __name__ == "__main__":
    for cid in sys.argv[1:]:
        build(cid)
