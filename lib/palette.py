"""One palette for GTK CSS, Quickshell and existing theme consumers."""
import json
import stat
import time
import os
import sys
from pathlib import Path


def rgb(color):
    return tuple(int(color[i:i+2], 16) for i in (1, 3, 5))


def blend(a, b, weight):
    return '#' + ''.join(f'{round(x+(y-x)*weight):02x}' for x,y in zip(rgb(a), rgb(b)))


def luminance(color):
    channels = [v/255 for v in rgb(color)]
    return sum(w * (v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4)
               for w,v in zip((.2126,.7152,.0722), channels))


def contrast(a, b):
    low, high = sorted((luminance(a), luminance(b)))
    return (high+.05)/(low+.05)


def average(path):
    from PIL import Image
    with Image.open(path) as im:
        im.draft("RGB", (256, 256))
        pixel = im.convert("RGB").resize((1,1), Image.Resampling.BOX).getpixel((0,0))
        return "#%02x%02x%02x" % pixel


def palette(mode, base, ink, accent, mean=None):
    dark = mode == 'dark'
    end = '#ffffff' if dark else '#000000'
    if (dark and luminance(base) > .08) or (not dark and luminance(base) < .65):
        base = '#1e2029' if dark else '#eff1f5'
    if not dark:
        base,ink,accent = "#dce1e9","#363d50","#7556a8"
    static = not mean and base == '#1e2029'
    if mean:
        original = base
        base = blend(base,mean,.35)
        ink = blend(ink,mean,.20)
        accent = blend(accent,mean,.60)
    surface = '#242730' if static else blend(base, end, .045)
    hover = '#323543' if static else blend(base, end, .10)
    if mean:
        surface = blend(blend(original,end,.05),mean,.30)
        hover = blend(surface,end,.055)
        # Reserve contrast for translucent overlays over bright and dark images.
        while contrast(hover,end)<5.2 or contrast(base,end)<5.2:
            base,surface,hover = (blend(c,original,.15) for c in (base,surface,hover))
    if not dark:
        tint = mean or "#dce1e9"
        base = blend("#dce1e9",tint,.12)
        surface = blend("#e5e9ef",tint,.12) if mean else "#e5e9ef"
        hover = blend("#cfd6e2",tint,.12) if mean else "#cfd6e2"
    bar = '#1c1d25' if static else blend(base,'#000000',.035)
    def readable(value):
        for i in range(21):
            c = blend(value, end, i/20)
            if min(contrast(c,bg) for bg in (base,bar,surface,hover)) >= 4.5:
                return c
        return end
    colors = dict(base=base, bar=bar,
                  surface=surface, hover=hover, line=blend(blend(base,ink,.32),mean,.45) if mean else blend(base,ink,.19),
                  ink=readable(ink), muted=readable(blend(ink,base,.25)), accent=readable(accent))
    for name, tone in zip(('pink','blue','gold','green','red'),
                          ('#f9b1c5','#8eb5cd','#f0cf7a','#a6e3a1','#f38ba8') if dark else
                          ('#a53664','#20558a','#875200','#22653a','#af2444')):
        colors[name] = readable(blend(tone,mean,.35) if mean else tone if static else blend(tone,accent,.17))
    colors["ivory"]=blend("#faf8f1",mean,.085) if mean else "#faf8f1"
    return colors


def rofi(colors):
    fields = {key: colors[key] for key in ("accent","surface","line","muted")}
    # Keep the row readable even with a very bright wallpaper accent.
    base, accent = colors["base"], colors["accent"]
    for step in range(17, -1, -1):
        focus = blend(base, accent, step/100)
        if contrast(focus, colors["ink"]) >= 4.5:
            break
    fields.update(background=base, foreground=colors["ink"], panel=base+"fa", focus=focus)
    fields["selected-normal-background"] = accent
    fields["selected-normal-foreground"] = base
    return "* {\n" + "".join(f"    {key}: {val};\n" for key,val in fields.items()) + "}\n"


def terminal(c):
    # Map Fastfetch's two explicit 256-color accents without editing its config.
    text = f"""[colors]
indexed_colors = [{{index=213,color="{c['pink']}"}},{{index=216,color="{c['gold']}"}}]
[colors.primary]
background="{c['base']}"
foreground="{c['ink']}"
[colors.cursor]
text="{c['base']}"
cursor="{c['accent']}"
[colors.selection]
text="{c['base']}"
background="{c['accent']}"
"""
    for group in ("normal", "bright"):
        text += f"[colors.{group}]\n"
        for name, key in zip("black red green yellow blue magenta cyan white".split(),
                             "surface red green gold blue accent pink ink".split()):
            value = c[key]
            if group == "bright":
                value = c["muted"] if name == "black" else blend(value, c["ink"], .22)
            text += f'{name}="{value}"\n'
    return text


def receivers():
    runtime, display = os.getenv("XDG_RUNTIME_DIR"), os.getenv("WAYLAND_DISPLAY")
    if not runtime or not display or not os.getenv("HYPRLAND_INSTANCE_SIGNATURE"):
        return
    folder = Path(runtime) / ("hybrid-colors-" + Path(display).name)
    for pipe in folder.glob("[0-9]*"):
        try:
            if pipe.name.isdigit() and stat.S_ISFIFO(pipe.lstat().st_mode):
                yield os.open(pipe, os.O_WRONLY | os.O_NONBLOCK | os.O_NOFOLLOW)
        except OSError:
            continue


def broadcast(fds, data):
    for fd in fds:
        try:
            os.write(fd, data)
        except OSError:
            pass  # Busy or closed terminals receive the final TOML on reload.


def fade(previous, colors, fps, send):
    start = time.monotonic()
    last = None
    while True:
        elapsed = time.monotonic() - start
        t = min(1, elapsed / .8)
        weight = t*t*(3-2*t)
        frame = "".join(blend(previous[k], colors[k], weight)[1:] for k in ("ink","base"))
        if frame != last:
            send((frame+"\n").encode())
            last = frame
        if t >= 1:
            return
        # Schedule against absolute time, never replay missed frames.
        deadline = start + min(.8, (int(elapsed*fps)+1)/fps)
        time.sleep(max(0, deadline-time.monotonic()))


if __name__ == '__main__':
    if sys.argv[1] == "mode":
        try:
            mean = average(Path("wallpaper").read_text())
        except (OSError,ValueError):
            mean = "#303040"
        print(sys.argv[2],mean)
        sys.exit()
    colors = palette(*sys.argv[1:])
    def save(name, content):
        temp = Path(name+'.tmp')
        temp.write_text(content)
        temp.replace(name)
    try:
        previous=json.loads(Path("theme.json").read_text())
    except (OSError,ValueError):
        previous={}
    save('colors.rasi', rofi(colors))
    save('theme.json', json.dumps(colors))
    save('colors.css', ''.join(f'@define-color {k} {v};\n' for k,v in colors.items()))
    save('current', '{base} {ink} {accent}\n'.format(**colors))

    fds = list(receivers()) if previous != colors else []
    try:
        if fds and previous.get("ink") and previous.get("base") and (
                (luminance(previous["base"])>.4)==(luminance(colors["base"])>.4)):
            import performance
            fps = max((m["refreshRate"] for m in performance.monitors()), default=60)
            fade(previous, colors, fps, lambda data: broadcast(fds, data))
        save("colors.toml",terminal(colors))
        if fds:
            time.sleep(.05)  # Let the terminal reload before clearing OSC overrides.
    finally:
        broadcast(fds, b"reset\n")
        for fd in fds:
            os.close(fd)
