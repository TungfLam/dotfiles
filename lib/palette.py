"""One palette for GTK CSS, Quickshell and existing theme consumers."""
import json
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


def palette(mode, base, ink, accent):
    dark = mode == 'dark'
    end = '#ffffff' if dark else '#000000'
    if (dark and luminance(base) > .08) or (not dark and luminance(base) < .65):
        base = '#1e2029' if dark else '#eff1f5'
    static = base == '#1e2029'
    surface = '#242730' if static else blend(base, end, .045)
    hover = '#323543' if static else blend(base, end, .10)
    def readable(value):
        for i in range(21):
            c = blend(value, end, i/20)
            if contrast(c, hover) >= 4.5 and contrast(c, base) >= 4.5:
                return c
        return end
    colors = dict(base=base, bar='#1c1d25' if static else blend(base,'#000000',.035),
                  surface=surface, hover=hover, line=blend(base,ink,.19),
                  ink=readable(ink), muted=readable(blend(ink,base,.25)), accent=readable(accent))
    for name, tone in zip(('pink','blue','gold','green','red'),
                          ('#f9b1c5','#8eb5cd','#f0cf7a','#a6e3a1','#f38ba8') if dark else
                          ('#a53664','#20558a','#875200','#22653a','#af2444')):
        colors[name] = readable(tone if static else blend(tone,accent,.17))
    return colors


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


if __name__ == '__main__':
    colors = palette(*sys.argv[1:])
    def save(name, content):
        temp = Path(name+'.tmp')
        temp.write_text(content)
        temp.replace(name)
    save('colors.toml', terminal(colors))
    save('theme.json', json.dumps(colors))
    save('colors.css', ''.join(f'@define-color {k} {v};\n' for k,v in colors.items()))
    save('current', '{base} {ink} {accent}\n'.format(**colors))
