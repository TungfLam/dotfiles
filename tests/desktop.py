"""Run after tests/check.sh installs the dotfiles into its isolated HOME."""
import sys
import json
import os
from pathlib import Path
import shutil
import subprocess as sp
import tempfile
import tomllib

home = Path.home()
matugen = tomllib.loads((home/".config/matugen/config.toml").read_text())
assert isinstance(matugen["config"], dict)
template = matugen["templates"]["hybrid"]
assert Path(template["input_path"]).expanduser().is_file()
assert Path(template["output_path"]).expanduser() == home/".cache/hybrid/palette"
assert (home/".config/hybrid/zsh/.zshrc").resolve() == Path("config/hybrid/zsh/.zshrc").resolve()
cfg=json.loads((home/".config/fastfetch/config.jsonc").read_text())
assert cfg["logo"]["source"]=="arch"
assert any(isinstance(m,dict) and m.get("type")=="os" and "" in m["key"] for m in cfg["modules"])
sys.path.insert(0,"lib")
import lockscreen, palette
config = tomllib.loads((home/".config/alacritty/alacritty.toml").read_text())
assert config["keyboard"]["bindings"][0]["chars"] == "\x1b\r"
assert config["window"]["opacity"] == .85
if shutil.which("zsh"):
    sp.run(["zsh","-n","config/hybrid/zsh/.zshrc"],check=True)
    result=sp.check_output(["zsh","-ic","print -r -- $PROMPT"],text=True,
                           env=dict(os.environ,ZDOTDIR=str(home/".config/hybrid/zsh")))
    assert "╭─%n@%m" in result and "╰$" in result

with tempfile.TemporaryDirectory() as folder:
    root = Path(folder)
    env=dict(os.environ, HOME=folder, PATH=folder+":"+os.environ["PATH"])
    def stub(name, body):
        path = root/name
        path.write_text("#!/bin/bash\n"+body)
        path.chmod(0o755)
    stub("awww",'echo "$*" >> "$HOME/actions"')
    stub("matugen",'[[ $5 == --source-color-index && $6 == 0 ]] || exit 1; printf "#111121 #fefefe #aabbcc" > palette')
    def walls(*args):
        output=sp.check_output(["scripts/desk","walls",*args],env=env)
        return json.loads(output) if output else None

    walls("init")
    assert (root/".cache/hybrid/palette").read_text()=="#111121 #fefefe #aabbcc"
    rows=walls("list")["items"]
    assert len(rows)==5 and all(i["thumb"].startswith("file:") for i in rows)
    assert any(i["desktop"] and i["lock"] and "gargantua" in i["path"] for i in rows)
    colors=tomllib.loads((root/".cache/hybrid/colors.toml").read_text())["colors"]
    assert colors["primary"]["background"]!="#111121" and len(colors["indexed_colors"])==2
    store=root/".local/share/hybrid/wallpapers"
    lock,desktop=store/"lock",store/"desktop"
    walls("set","lock",rows[0]["path"])
    assert lock.resolve()!=desktop.resolve() and not (root/"actions").exists()
    walls("set","desktop",rows[1]["path"])
    assert str(lock.resolve())==rows[0]["path"] and str(desktop.resolve())==rows[1]["path"]
    walls("set","both",rows[3]["path"])
    effects=[line.split("--transition-type ")[1].split()[0] for line in (root/"actions").read_text().splitlines()]
    assert effects==["wave","wave"]
    public=root/"public"
    public.mkdir()
    assert lockscreen.publish(lock,public)
    assert (public/"background.jpg").stat().st_size>0
    assert (public/"colors.ini").stat().st_mode & 0o777 == 0o640
    assert (public/"background.jpg").read_bytes()==(lockscreen.STATE/"veil.jpg").read_bytes()
    body=Path("config/hypr/hyprlock.conf").read_text().split("# Reference layout")[1].split("\n",1)[1]
    for width,height,scale in [(1366,768,1),(1920,1080,1),(2560,1440,1.5)]:
        monitor=dict(width=width,height=height,scale=scale,name="eDP-1")
        cfg=lockscreen.widgets(body,monitor,None)
        assert cfg.count("monitor = eDP-1")==6
        assert f"position = 0, {-round(316*height/768/scale)}" in cfg
        assert "date +%-H:%M" in cfg and "placeholder_text =" in cfg
        assert "image {" in lockscreen.widgets(body,monitor,lock)
    assert (lockscreen.STATE/"accent").read_text() in (public/"colors.ini").read_text()
    walls("restore")
    assert lock.resolve()==desktop.resolve() and rows[3]["path"] in (root/"actions").read_text()
    import wallpapers
    from unittest.mock import patch
    with patch.dict(os.environ,env):
        for i in range(20):
            wallpapers.desktop(Path(rows[i%4]["path"]))
    assert (root/"actions").read_text().count("--transition-type wave")==22
    assert "hyprctl reload" not in Path("scripts/theme").read_text()
    assert "pkill -USR2" not in Path("scripts/theme").read_text()
    stub("awww","exit 1")
    assert sp.run(["scripts/desk","walls","set","both",rows[0]["path"]],env=env,capture_output=True).returncode
    assert lock.resolve()==desktop.resolve()==Path(rows[3]["path"])
    src=root/"ảnh #1 & $test.jpg"
    src.write_bytes(b"not an image")
    assert walls("import",src.as_uri())["errors"]==1
    for index in (0,1):
        src.write_bytes(Path(rows[index]["path"]).read_bytes()+b"test")
        result=walls("import",src.as_uri(),src.as_uri())
        assert len(result["items"])==6+index and not result["errors"]
    assert len(list((root/"Pictures/Wallpapers").iterdir()))==2
    desktop.unlink()
    (root/".cache/hybrid/wallpaper").write_text(rows[2]["path"])
    walls("init")
    assert str(desktop.resolve())==rows[2]["path"]
