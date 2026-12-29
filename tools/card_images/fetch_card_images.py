"""Download card pictures (artwork) for the cards of one or more databases.

Usage:
  python3 fetch_card_images.py <out dir> <cards.cdb>... [--cache DIR] [--base-url URL] [--workers N]

For every card ID in the databases, gets <base-url>/<id>.jpg (default: the picture server
EDOPro uses), scales it to 268x391 and writes <out dir>/<id>.jpg.
--cache keeps the scaled pictures, and a "<id>.missing" mark for IDs the server does not have,
so a later run downloads only what is new (CI keeps this folder between builds).
A card that has moved from a temporary ID to its official one (table "renames" of a database) gets the
picture of the temporary ID as long as the server has none under the official ID.
Cards with no picture are left out: make_card_images.py draws those afterwards.
"""
import argparse
import io
import os
import shutil
import sqlite3
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor

from PIL import Image

BASE_URL = "https://pics.projectignis.org:2096/pics"
UA = "ygopro-offline-card-images/1.0 (personal project)"
SIZE = (268, 391)  # bigger than the 177x254 the field uses, a third of the full picture's bytes


def card_ids(paths):
    ids = set()
    for path in paths:
        db = sqlite3.connect(path)
        ids.update(code for (code,) in db.execute("select id from datas"))
        db.close()
    return sorted(ids)


def old_ids(paths):
    """{official ID: [temporary IDs the card had before]}"""
    old = {}
    for path in paths:
        db = sqlite3.connect(path)
        if db.execute("select 1 from sqlite_master where name='renames'").fetchone():
            for before, now in db.execute("select old, new from renames order by old"):
                old.setdefault(now, []).append(before)
        db.close()
    return old


def download(url):
    """Picture bytes, None when the server has no picture; raises on other failures."""
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                return r.read()
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return None
            if attempt == 3:
                raise
        except (urllib.error.URLError, TimeoutError, ConnectionError):
            if attempt == 3:
                raise
        time.sleep(2 * (attempt + 1))


def fetch_one(code, base_url, cache):
    jpg = os.path.join(cache, f"{code}.jpg")
    missing = os.path.join(cache, f"{code}.missing")
    if os.path.exists(jpg):
        return "cached"
    if os.path.exists(missing):
        return "missing"
    try:
        data = download(f"{base_url}/{code}.jpg")
    except Exception as e:  # a failed download is retried on the next run: no mark is written
        print(f"{code}: {e}", file=sys.stderr)
        return "failed"
    if data is None:
        open(missing, "w").close()
        return "missing"
    try:
        img = Image.open(io.BytesIO(data)).convert("RGB")
    except Exception:
        open(missing, "w").close()
        return "missing"
    img = img.resize(SIZE, Image.LANCZOS)
    tmp = jpg + ".tmp"
    img.save(tmp, "JPEG", quality=85, optimize=True)
    os.replace(tmp, jpg)
    return "downloaded"


def fetch_card(code, old, base_url, cache):
    """Picture of a card; a card that has none yet under its official ID keeps the one of its temporary ID."""
    result = fetch_one(code, base_url, cache)
    if result != "missing":
        return result
    for before in old.get(code, ()):
        if fetch_one(before, base_url, cache) in ("cached", "downloaded"):
            return "old_id"
    return result


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("cdb", nargs="+")
    ap.add_argument("--cache")
    ap.add_argument("--base-url", default=BASE_URL)
    ap.add_argument("--workers", type=int, default=16)
    args = ap.parse_args()
    cache = args.cache or args.out
    os.makedirs(cache, exist_ok=True)
    os.makedirs(args.out, exist_ok=True)
    ids = card_ids(args.cdb)
    old = old_ids(args.cdb)
    counts = {}
    with ThreadPoolExecutor(args.workers) as pool:
        for result in pool.map(lambda c: fetch_card(c, old, args.base_url.rstrip("/"), cache), ids):
            counts[result] = counts.get(result, 0) + 1
    copied = 0
    for code in ids:
        for source in [code] + old.get(code, []):
            src, dst = os.path.join(cache, f"{source}.jpg"), os.path.join(args.out, f"{code}.jpg")
            if os.path.exists(src):
                if os.path.abspath(src) != os.path.abspath(dst):
                    shutil.copyfile(src, dst)
                    copied += 1
                break
    print(f"cards={len(ids)} " + " ".join(f"{k}={v}" for k, v in sorted(counts.items())) + f" copied={copied}")
    # most of the cards must have a picture: otherwise the server is down or has moved
    have = counts.get("cached", 0) + counts.get("downloaded", 0) + counts.get("old_id", 0)
    if ids and have < len(ids) // 2:
        print("fewer than half of the cards got a picture", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
