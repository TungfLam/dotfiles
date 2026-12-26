"""Shared wallpaper library. Keep user pictures and chosen targets out of Git."""
import configparser
import lockscreen
import fcntl
import hashlib
import json
import os
import random
from pathlib import Path
import shutil
import subprocess
import sys
import time
from PIL import Image
from urllib.parse import urlsplit, unquote

ROOT = Path(__file__).resolve().parents[1]
DEFAULTS = ROOT / "assets/wallpapers"
DEFAULT = DEFAULTS / "gargantua-black-9621.jpg"
HOME = Path.home()
LOCAL = HOME / "Pictures/Wallpapers"
STATE = HOME / ".local/share/hybrid/wallpapers"
CACHE = HOME / ".cache/hybrid"
THUMBS = CACHE / "thumbnails"
EXT = {".png", ".jpg", ".jpeg", ".webp"}


def remember(name, image):
    tmp = STATE / (name + ".next")
    tmp.unlink(missing_ok=True)
    tmp.symlink_to(image)
    tmp.replace(STATE / name)


def legacy():
    old = CACHE / "wallpaper"
    if old.is_file():
        yield old.read_text().strip()
    config = configparser.ConfigParser(interpolation=None)
    try:
        config.read(HOME / ".config/waypaper/config.ini")
        yield config.get("Settings", "wallpaper", fallback="")
    except configparser.Error:
        pass


def selected(name):
    link = STATE / name
    if link.is_file():
        return link.resolve()
    if name == "desktop" and not link.is_symlink():
        for value in legacy():
            image = Path(value).expanduser()
            if image.is_absolute() and image.is_file():
                return image.resolve()
    return DEFAULT


def validate(path):
    if path.suffix.lower() not in EXT or not path.is_file():
        raise ValueError("Unsupported file")
    with Image.open(path, formats=["JPEG", "PNG", "WEBP"]) as img:
        if img.width * img.height > 64000000:
            raise ValueError("Image too large")
        img.load()


def thumbnail(path):
    from PIL import Image, ImageOps
    stat = path.stat()
    key = hashlib.sha256(f"{path}:{stat.st_size}:{stat.st_mtime_ns}".encode()).hexdigest()
    dest = THUMBS / (key + ".jpg")
    if not dest.is_file():
        with Image.open(path, formats=["JPEG", "PNG", "WEBP"]) as img:
            if img.width * img.height > 64000000:
                raise ValueError("Image too large")
            img.thumbnail((480, 480))
            preview = ImageOps.fit(ImageOps.exif_transpose(img).convert("RGB"), (384,216))
            tmp = dest.with_suffix(".tmp")
            preview.save(tmp, "JPEG", quality=87)
            tmp.replace(dest)
    return dest.as_uri()


def library():
    for root in (LOCAL, DEFAULTS):
        for path in sorted(root.iterdir()):
            if path.suffix.lower() in EXT and path.is_file():
                yield path.resolve()


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").digest()


def import_image(url):
    parts = urlsplit(url)
    if parts.scheme != "file" or parts.netloc not in ("", "localhost"):
        raise ValueError("Select a local image")
    src = Path(unquote(parts.path))
    validate(src)
    fingerprint = digest(src)
    for item in library():
        if item.stat().st_size == src.stat().st_size and digest(item) == fingerprint:
            return item
    for i in range(10000):
        path = LOCAL / (src.name if not i else f"{src.stem} ({i}){src.suffix}")
        try:
            with src.open("rb") as source, path.open("xb") as output:
                try:
                    shutil.copyfileobj(source, output)
                except OSError:
                    path.unlink()
                    raise
            return path
        except FileExistsError:
            continue
    raise ValueError("Too many files with this name")


def desktop(image, restore=False):
    if restore:
        for _ in range(40):
            if subprocess.run(["awww","query"],capture_output=True).returncode == 0:
                break
            time.sleep(.1)
    last = CACHE/"transition"
    previous = last.read_text() if last.exists() else ""
    choices = ["grow","outer","wave","wipe","fade","left","right","top","bottom"]
    effect = "none" if restore else random.choice([e for e in choices if e!=previous])
    command = ["awww","img","--resize","crop","--transition-type"]
    opts = ["--transition-fps","60","--transition-duration",str(random.uniform(.65,.95)),
            "--transition-angle",str(random.randrange(360)),
            "--transition-pos",f"{random.uniform(.1,.9):.2f},{random.uniform(.1,.9):.2f}"]
    result = subprocess.run(command+[effect]+([] if restore else opts)+[str(image)],stdout=sys.stderr)
    if result.returncode:
        subprocess.run(command+["none",str(image)],check=True,stdout=sys.stderr)
    elif not restore:
        last.write_text(effect)


def theme(image):
    subprocess.run([ROOT/"scripts/theme", image],check=True,stdout=sys.stderr,
                   env=dict(os.environ,cache=str(CACHE)))


def sync_lock(image):
    try:
        lockscreen.publish(image)
    except OSError as error:
        print(f"Lock wallpaper sync failed: {error}", file=sys.stderr)


def run(action,*args):
    if action=="publish":
        if not lockscreen.publish(selected("lock")):
            raise OSError("SDDM theme directory unavailable")
        return
    if action in ("init","restore"):
        image = selected("desktop")
        if action=="restore":
            desktop(image,True)
        remember("desktop", image)
        remember("lock",selected("lock"))
        sync_lock(selected("lock"))
        theme(image)
        return
    if action=="set":
        target, filename = args
        image = Path(filename)
        if target not in ("desktop","lock","both"):
            raise ValueError("Invalid target")
        validate(image)
        if target != "lock":
            desktop(image)
            remember("desktop",image)
        if target != "desktop":
            remember("lock",image)
            sync_lock(image)
        if target != "lock":
            theme(image)
        return
    if action=="adopt":
        image = Path(args[0]).expanduser().resolve()
        if not image.is_file():
            raise ValueError("Missing wallpaper")
        remember("desktop",image)
        theme(image)
        return
    if action not in ("list","import"):
        raise ValueError("Unknown operation")
    imported, errors = [], 0
    for url in args:
        try:
            imported.append(import_image(url))
        except (ValueError, OSError, Image.DecompressionBombError):
            errors += 1
    main, lock = selected("desktop"), selected("lock")
    items = []
    for image in dict.fromkeys([*imported,*library(),main,lock]):
        try:
            preview = thumbnail(image)
        except (ValueError, OSError, Image.DecompressionBombError):
            continue
        items.append(dict(path=str(image), thumb=preview, desktop=image==main, lock=image==lock))
    return dict(items=items,errors=errors)


if __name__=="__main__":
    for directory in (STATE,LOCAL,THUMBS):
        directory.mkdir(parents=True,exist_ok=True)
    with (STATE/"mutex").open("w") as mutex:
        fcntl.flock(mutex,fcntl.LOCK_EX)
        try:
            result=run(*sys.argv[1:])
            if result is not None:
                print(json.dumps(result))
        except (ValueError,OSError,subprocess.SubprocessError,Image.DecompressionBombError) as error:
            print(error,file=sys.stderr)
            sys.exit(1)
