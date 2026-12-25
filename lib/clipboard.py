"""Read cliphist previews. Only decode a selected item or visible image."""
import base64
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
        meta = 'Liên kết' if kind == 'link' else 'Văn bản'
        if image:
            size, fmt, w, h = image.groups()
            text = 'Ảnh ' + fmt.upper()
            meta = (f'{w} × {h}   ·   ' if w else '') + size
        yield dict(key=key.decode(), kind=kind, title=text, detail=meta)


def clip(cmd, data=None):
    return sp.run(['cliphist',cmd],input=data,stdout=sp.PIPE,stderr=sp.DEVNULL,check=True,timeout=8).stdout


def operate(action, key=''):
    if action == 'list':
        return list(entries(clip('list')))
    if not re.fullmatch('[0-9]+', key):
        raise ValueError()
    # cliphist accepts ID followed by a tab. No user text in process arguments.
    token = (key+'\t\n').encode()
    if action == 'delete':
        clip('delete', token)
        return True
    data = clip('decode', token)
    if not data:
        raise ValueError()
    if action == 'copy':
        sp.run(['wl-copy'],input=data,check=True,stdout=sp.DEVNULL,stderr=sp.DEVNULL,timeout=8)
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
    except (sp.SubprocessError, ImportError, OSError, ValueError, RuntimeError):
        print('{"ok":false}')
