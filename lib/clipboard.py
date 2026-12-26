"""Use previews for browsing. Decode pin candidates before merging exact duplicates."""
import base64
import sqlite3
import os
from pathlib import Path
from contextlib import closing
import io
import json
import re
import subprocess as sp
import sys

IMAGE = re.compile(r'^\[\[\s*binary data\s+(.+?)\s+(png|jpe?g|gif|webp|bmp|tiff?)(?:\s+(\d+)x(\d+))?\s*\]\]$', re.I)


def entries(data):
    for line in data.split(b'\n'):
        key, sep, raw = line.partition(b'\t')
        if not sep or not key.isdigit():
            continue
        text = raw.decode(errors='replace')
        image = IMAGE.match(text)
        kind = 'image' if image else 'link' if re.match('https?://',text,re.I) else 'text'
        meta = 'Link' if kind == 'link' else 'Text'
        if image:
            size, fmt, w, h = image.groups()
            text = 'Image ' + fmt.upper()
            meta = (f'{w} × {h}   ·   ' if w else '') + size
        yield dict(key=key.decode(), kind=kind, title=text, detail=meta)


def clip(cmd, data=None):
    return sp.run(['cliphist',cmd],input=data,stdout=sp.PIPE,stderr=sp.DEVNULL,check=True,timeout=8).stdout


def database():
    root = Path(os.environ.get("XDG_DATA_HOME") or Path.home()/".local/share") / "hybrid/clipboard"
    root.mkdir(mode=0o700, parents=True, exist_ok=True)
    root.chmod(0o700)
    path = root / "pins.sqlite3"
    db = sqlite3.connect(path)
    path.chmod(0o600)
    db.execute("PRAGMA secure_delete=ON")
    db.execute("""CREATE TABLE IF NOT EXISTS pins(
        id INTEGER PRIMARY KEY AUTOINCREMENT, preview TEXT NOT NULL,
        mime TEXT NOT NULL, data BLOB NOT NULL)""")
    return db


def history():
    return list(entries(clip("list")))


def token(key):
    return (key+"\t\n").encode()


def matches(item, preview):
    # Cliphist previews may truncate text or represent many images of one size.
    return all(item[field] == preview[field] for field in ("kind","title","detail"))


def duplicates(items, preview, data):
    for item in items:
        if matches(item, preview):
            try:
                if clip("decode", token(item["key"])) == data:
                    yield item["key"]
            except sp.CalledProcessError:
                continue  # removed between list and decode


def list_items(db):
    rows = db.execute("SELECT id,preview FROM pins ORDER BY id DESC").fetchall()
    try:
        items = history()
    except sp.CalledProcessError:
        if not rows:
            raise
        items = []
    pins, hidden = [], set()
    for pin_id, encoded in rows:
        preview = json.loads(encoded)
        pins.append(dict(preview, key=f"p{pin_id}", pinned=True))
        candidates = [i for i in items if matches(i, preview)]
        if candidates:
            data, = db.execute("SELECT data FROM pins WHERE id=?", (pin_id,)).fetchone()
            originals = list(duplicates(candidates, preview, data))
            if originals:
                pins[-1]["origin"] = originals[0]
            hidden.update(originals)
    return pins + [dict(i,pinned=False) for i in items if i["key"] not in hidden]


def current(db, items):
    """Never select by truncated preview alone, or expose the clipboard in argv."""
    try:
        data = sp.run(["wl-paste", "--no-newline"], stdout=sp.PIPE, stderr=sp.DEVNULL,
                      check=True, timeout=.35).stdout
        if not data:
            return
        row = db.execute("SELECT id FROM pins WHERE data=? ORDER BY id DESC LIMIT 1", (data,)).fetchone()
        if row:
            return "p"+str(row[0])
        # The most recent entry normally matches. Bound work on stale history.
        text = data.decode(errors="replace")
        checked = 0
        for item in items:
            if item["pinned"]:
                continue
            if checked and item["kind"] != "image" and not text.startswith(item["title"]):
                continue
            if clip("decode", token(item["key"])) == data:
                return item["key"]
            checked += 1
            if checked >= 12:
                break
    except (OSError, sp.SubprocessError):
        return


def operate(action, key=""):
    if action == "clear" and not key:
        clip("wipe")
        return True
    if action in ("list","open"):
        with closing(database()) as db:
            items = list_items(db)
            if action=="open":
                active = current(db, items)
                for item in items:
                    if item["key"] == active:
                        item["current"] = True
            return items
    if not re.fullmatch("p?[0-9]+",key):
        raise ValueError()
    mime = None
    if key.startswith("p"):
        pin_id = int(key[1:])
        with closing(database()) as db, db:
            row = db.execute("SELECT preview,mime,data FROM pins WHERE id=?", (pin_id,)).fetchone()
            if row is None:
                raise ValueError()
            encoded, mime, data = row
            if action in ("unpin","delete"):
                if action=="delete":
                    for original in duplicates(history(), json.loads(encoded), data):
                        clip("delete",token(original))
                db.execute("DELETE FROM pins WHERE id=?", (pin_id,))
                return True
    else:
        if action=="delete":
            clip("delete",token(key))
            return True
        data = clip("decode",token(key))
        if action=="pin" and data:
            preview = next((i for i in history() if i["key"]==key), None)
            if preview is None:
                raise ValueError()
            mime = "text/plain;charset=utf-8"
            if preview["kind"]=="image":
                from PIL import Image
                with Image.open(io.BytesIO(data)) as img:
                    mime = Image.MIME.get(img.format, "application/octet-stream")
            with closing(database()) as db, db:
                db.execute("BEGIN IMMEDIATE")
                db.execute("""INSERT INTO pins(preview,mime,data)
                          SELECT ?,?,? WHERE NOT EXISTS (SELECT 1 FROM pins WHERE data=?)""",
                          (json.dumps(preview),mime,data,data))
            return True
    if not data:
        raise ValueError()
    if action=="copy":
        args = ["wl-copy"] + (["--type",mime] if mime else [])
        sp.run(args,input=data,check=True,stdout=sp.DEVNULL,stderr=sp.DEVNULL,timeout=8)
        return True
    if action == 'thumb':
        from PIL import Image
        with Image.open(io.BytesIO(data)) as img:
            if img.width*img.height > 32000000:
                return ''
            img.thumbnail((144,96))
            output = io.BytesIO()
            img.convert('RGBA').save(output,format='PNG')
            return 'data:image/png;base64,'+base64.b64encode(output.getvalue()).decode()
    raise ValueError()


if __name__ == '__main__':
    try:
        print(json.dumps(dict(ok=True,result=operate(*sys.argv[1:]))))
    except (sqlite3.Error, OverflowError, sp.SubprocessError, ImportError, OSError, ValueError, RuntimeError):
        print('{"ok":false}')
