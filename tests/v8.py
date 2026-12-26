"""Synthetic displays, independent crops and terminal transition frames."""
from pathlib import Path
import io
import json
import os
import runpy
import sys
import tempfile
import tomllib
from contextlib import redirect_stdout
from unittest.mock import patch
from PIL import Image

sys.path.insert(0, "lib")
import freeze
import palette
from sensors import sample

monitors=[
    dict(name="left",x=-80,y=0,width=100,height=75,scale=1.25,activeWorkspace={"id":2}),
    dict(name="right",x=0,y=0,width=90,height=120,scale=1.5,transform=1,activeWorkspace={"id":1})]
client=dict(at=[5,5],size=[50,35],mapped=True,hidden=False,floating=False,workspace={"id":1})
def fake_grim(args,**kwargs):
    size=(100,75) if "left" in args else (120,90)
    image=Image.new("RGB",size)
    image.putdata([(x,y,10) for y in range(size[1]) for x in range(size[0])])
    image.save(args[-1])

with tempfile.TemporaryDirectory() as tmp:
    folder=Path(tmp)
    with patch.object(freeze,"query",side_effect=[monitors,[client,dict(client,hidden=True),
            dict(client,floating=True,at=[8,9])]]),patch.object(freeze.sp,"run",fake_grim),redirect_stdout(io.StringIO()):
        freeze.freeze(folder)
    data=json.loads((folder/"frames.json").read_text())
    assert data["windows"]==[[8,9,50,35],[5,5,50,35]]
    for geometry,expected in [("-72,8 16x16",(10,10,30,30)),("8,8 16x16",(12,12,36,36))]:
        freeze.crop(folder,geometry,folder/"out.png")
        original="0.png" if geometry.startswith("-") else "1.png"
        with Image.open(folder/"out.png") as crop,Image.open(folder/original) as source:
            assert crop.tobytes()==source.crop(expected).tobytes()
    try:
        freeze.crop(folder,"-1,0 5x5",folder/"bad.png")
        raise AssertionError("cross-display crop accepted")
    except ValueError:
        pass
    lengths={len(sample(folder,v,v,disk=(v,[]))["text"]) for v in ["0%","9%","10%","100%","—"]}
    assert len(lengths)==1
    old=palette.palette("dark","#171821","#ffffff","#eebbaa")
    (folder/"theme.json").write_text(json.dumps(old))
    args=["dark","#121222","#fefefe","#aabbff","#447755"]
    frames=[]
    script=Path("lib/palette.py").resolve()
    real=Path.replace
    def capture(path,dst):
        if dst=="colors.toml":
            frames.append(tomllib.loads(path.read_text())["colors"])
        return real(path,dst)
    with patch.object(Path,"replace",capture),patch.dict(os.environ,HYPRLAND_INSTANCE_SIGNATURE="fixture"),patch.object(sys,"argv",[str(script),*args]):
        os.chdir(folder)
        try:
            runpy.run_path(str(script),run_name="__main__")
        finally:
            os.chdir(script.parents[1])
    assert len(frames)==16 and len({f["primary"]["background"] for f in frames})>=8
    assert frames[-1]==tomllib.loads(palette.terminal(palette.palette(*args)))["colors"]
