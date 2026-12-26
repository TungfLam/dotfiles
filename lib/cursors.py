"""Build HybridMist from one set of vector shapes for Wayland and X11."""
import hashlib
import io
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import zipfile

from PIL import Image

NAME = "HybridMist"
CREAM, LILAC, EDGE, ACCENT = "#f1edf7", "#d8c7f0", "#686078", "#bba3e3"
SIZES = (24, 32, 40, 48, 64)


def path(d, color=CREAM, weight=1.55):
    return f'<path d="{d}" fill="{color}" stroke="{EDGE}" stroke-width="{weight}"/>'


def turn(art, angle):
    return f'<g transform="rotate({angle} 16 16)">{art}</g>'


def badge(symbol):
    return ('<circle cx="23" cy="23" r="7" fill="'+LILAC+'" stroke="'+EDGE+'" stroke-width="1.4"/>'
            +path(symbol, "none", 1.8))


def shapes():
    arrow = path("M5 4Q5 2 7 3L25 17Q27 19 24 19L17 19L21 27Q22 29 20 30L18 30Q17 30 16 28L12 21L7 26Q5 28 5 25Z")
    arrow += f'<path fill="{LILAC}" d="M7 7L22 17L14 17L7 23Z"/>'
    yield "left_ptr default arrow top_left_arrow left-arrow", (5,3), [arrow]
    yield "pointer hand1 hand2 pointing_hand link", (12,3), [path(
        "M10 17V5C10 2 14 2 14 5V13C14 10 18 10 18 13V14C18 11 22 12 22 15C23 13 26 14 26 17V20Q26 25 22 29H12L5 19C3 16 6 14 8 16Z")]
    hand = path("M7 17V9C7 6 11 6 11 9V6C11 3 15 3 15 6V8C15 4 19 4 19 8V10C19 6 23 6 23 10V16C25 11 29 13 28 16L22 28H11L4 17C2 14 5 13 7 17Z")
    yield "grab openhand open_hand", (16,16), [hand]
    yield "grabbing closedhand closed_hand dnd-move", (16,16), [path(
        "M6 17V13C6 10 10 9 11 12C11 8 15 7 16 11C16 8 20 9 21 12C22 10 26 11 26 14V21L22 27H11L5 20Q3 16 6 17Z", LILAC)]
    beam = path("M10 4H22V7H18V25H22V28H10V25H14V7H10Z")
    yield "text xterm ibeam IBeam", (16,16), [beam]
    yield "vertical-text vertical_text", (16,16), [turn(beam,90)]
    yield "crosshair cross cross_reverse diamond_cross tcross cell", (16,16), [
        path("M14 4H18V14H28V18H18V28H14V18H4V14H14Z")]
    yield "move all-scroll fleur size_all size-all", (16,16), [
        path("M16 2L21 8H18V14H24V11L30 16L24 21V18H18V24H21L16 30L11 24H14V18H8V21L2 16L8 11V14H14V8H11Z")]
    resize = path("M3 16L10 9Q11 8 11 10V14H21V10Q21 8 22 9L29 16L22 23Q21 24 21 22V18H11V22Q11 24 10 23Z")
    for angle, names in enumerate((
        "ew-resize e-resize w-resize left_side right_side h_double_arrow sb_h_double_arrow size_hor col-resize split_h",
        "nwse-resize nw-resize se-resize top_left_corner bottom_right_corner bd_double_arrow size_fdiag",
        "ns-resize n-resize s-resize top_side bottom_side double_arrow v_double_arrow sb_v_double_arrow size_ver row-resize split_v",
        "nesw-resize ne-resize sw-resize top_right_corner bottom_left_corner fd_double_arrow size_bdiag")):
        yield names, (16,16), [turn(resize,45*angle)]
    for name, glyph in (("copy dnd-copy","M20 23H26M23 20V26"), ("alias dnd-link","M20 26L26 20H21M26 20V25"),
                        ("context-menu","M20 20H26M20 23H26M20 26H26"),
                        ("help question_arrow left_ptr_help dnd-ask","M21 21C21 18 26 18 25 21Q25 22 23 23V24M23 26V26.3")):
        yield name, (5,3), [arrow+badge(glyph)]
    ring = '<circle cx="16" cy="16" r="10" fill="none" stroke="{}" stroke-width="{}"/>'
    yield "not-allowed no-drop forbidden crossed_circle circle dnd-none dnd_no_drop X_cursor", (16,16), [
        ring.format(EDGE,6)+path("M9 9L23 23","none",6)+ring.format(LILAC,3)+
        f'<path d="M9 9L23 23" stroke="{LILAC}" stroke-width="3"/>']
    for name in ("zoom-in","zoom-out"):
        yield name, (13,13), [path("M19 22L26 29Q29 30 29 26L22 19Z",LILAC)+
            f'<circle cx="13" cy="13" r="10" fill="{CREAM}" stroke="{EDGE}" stroke-width="1.7"/>'+
            path("M9 13H17"+("M13 9V17" if name=="zoom-in" else ""),"none",2)]
    spinner = ring.format(EDGE,6)+ring.format(CREAM,3)+f'<path d="M16 6A10 10 0 0 1 26 16" fill="none" stroke="{ACCENT}" stroke-width="3.4"/>'
    frames = [turn(spinner,30*i) for i in range(12)]
    yield "wait watch", (16,16), frames
    yield "progress left_ptr_watch half-busy", (5,3), [
        arrow+'<g transform="translate(14 14) scale(.55)">'+f+'</g>' for f in frames]


def svg(art):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><g stroke-linecap="round" stroke-linejoin="round">{art}</g></svg>'


def xcursor(frames, hotspot):
    # Xcursor image chunks store premultiplied ARGB in little-endian order.
    kind = 0xfffd0002
    count = len(SIZES)*len(frames)
    header = bytearray(struct.pack("<4sIII", b"Xcur", 16, 0x10000, count))
    data = bytearray()
    for size in SIZES:
        x, y = (round(size*v/32) for v in hotspot)
        for image in frames:
            header.extend(struct.pack("<3I", kind,size,16+12*count+len(data)))
            data.extend(struct.pack("<9I",36,kind,size,1,size,size,x,y,65 if len(frames)>1 else 0))
            data.extend(image.resize((size,size),Image.Resampling.LANCZOS).convert("RGBa").tobytes("raw","BGRa"))
    return header+data


def build(root, preview=None):
    xc, hc = root/"cursors", root/"hyprcursors"
    xc.mkdir(parents=True)
    hc.mkdir()
    (root/"index.theme").write_text(f"[Icon Theme]\nName={NAME}\nInherits=Adwaita\n")
    (root/"manifest.hl").write_text(f"name = {NAME}\ndescription = Cream and lavender\nversion = 1\ncursors_directory = hyprcursors\n")
    # Rasterize the entire atlas in one process, then downsample for Xcursor.
    icons = list(shapes())
    arts = [art for _,_,frames in icons for art in frames]
    height = 32*((len(arts)+7)//8)
    body = "".join(f'<g transform="translate({i%8*32} {i//8*32})">{art}</g>' for i,art in enumerate(arts))
    document = svg(body).replace('width="32" height="32" viewBox="0 0 32 32"',
                                 f'width="1024" height="{height*4}" viewBox="0 0 256 {height}"')
    png = subprocess.check_output(["rsvg-convert"], input=document.encode())
    atlas = Image.open(io.BytesIO(png)).convert("RGBA")
    cursor = 0
    sheet = Image.new("RGB",(7*76,3*76),"#252533")
    for i,(names,hot,arts) in enumerate(icons):
        name, *aliases = names.split()
        meta = ["resize_algorithm = none",f"hotspot_x = {hot[0]/32}",f"hotspot_y = {hot[1]/32}"]
        frames = []
        with zipfile.ZipFile(hc/(name+".hlc"),"w",zipfile.ZIP_DEFLATED) as archive:
            for j,art in enumerate(arts):
                content = svg(art).encode()
                archive.writestr(f"{j}.svg",content)
                meta.append(f"define_size = 0, {j}.svg, 65")
                x,y = cursor%8*128, cursor//8*128
                frames.append(atlas.crop((x,y,x+128,y+128)))
                cursor += 1
            meta.extend("define_override = "+alias for alias in aliases)
            archive.writestr("meta.hl","\n".join(meta)+"\n")
        (xc/name).write_bytes(xcursor(frames,hot))
        for alias in aliases:
            (xc/alias).symlink_to(name)
        icon = frames[0].resize((48,48), Image.Resampling.LANCZOS)
        sheet.paste(icon,(14+i%7*76,14+i//7*76),icon)
    if preview:
        sheet.save(preview)


if __name__ == "__main__":
    # Build in private storage, then point the installer at a complete version.
    folder = Path.home()/".local/share/hybrid/cursors"
    folder.mkdir(parents=True,exist_ok=True)
    stamp = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()[:16]
    dest = folder/stamp
    if not dest.exists() or len(sys.argv)>1:
        with tempfile.TemporaryDirectory(dir=folder) as tmp:
            stage = Path(tmp)/NAME
            build(stage,sys.argv[1] if len(sys.argv)>1 else None)
            if not dest.exists():
                stage.rename(dest)
    print(dest)
