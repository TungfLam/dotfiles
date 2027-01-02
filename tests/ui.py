import io
import re
from pathlib import Path
from tempfile import TemporaryDirectory
import base64
import runpy
import subprocess
from unittest.mock import patch

colors = runpy.run_path('lib/palette.py')
for params in [('dark','#1e2029','#cdd6f4','#cba6f7'), ('light','#eff1f5','#4c4f69','#8839ef'),
               ('dark','#454545','#464646','#494949'),('light','#eeeeee','#dddddd','#ffffff')]:
    theme = colors['palette'](*params)
    rasi = dict(re.findall(r"([a-z-]+): (#[a-f0-9]+);", colors["rofi"](theme)))
    assert rasi["panel"] == theme["base"]+"fa"
    assert rasi["selected-normal-background"] == theme["accent"]
    assert colors["contrast"](rasi["foreground"],rasi["focus"]) >= 4.5
    for fg in ('pink','blue','gold','muted','ink','accent','green','red'):
        for bg in ('base','surface','bar','hover'):
            assert colors['contrast'](theme[fg], theme[bg]) >= 4.5, (fg,bg,theme)

api = runpy.run_path('lib/clipboard.py')
operate = api['operate']
preview = 'Xin chào <b> & $(false)\t123'
lines = [f'{i}\t{preview}' for i in range(1,999)]
lines += ['999\thttps://example.com/', '1000\t[[ binary data 107 KiB png 860x894 ]]']
data = '\n'.join(lines).encode()
with TemporaryDirectory() as empty, patch.dict("os.environ",XDG_DATA_HOME=empty), patch('subprocess.run') as cmd:
    cmd.return_value.stdout = data
    items = operate('list')
    assert len(items)==1000 and cmd.call_count==1
    assert items[0]['title']==preview and items[-2]['kind']=='link'
    assert items[-1]['kind']=='image' and items[-1]['key']=='1000'
    assert list(api['entries'](b'')) == []
    for content in (b'\x89PNG\x00\xff', (preview+'\nDòng hai\n').encode()):
        cmd.return_value.stdout=content
        operate('copy','999')
        assert cmd.call_args.args[0]==['wl-copy'] and cmd.call_args.kwargs['input']==content
    operate('delete','1000')
    assert cmd.call_args.args[0]==['cliphist','delete']
    assert cmd.call_args.kwargs['input'].strip()==b'1000'
    cmd.reset_mock()
    try:
        operate('delete','1\n2')
        raise AssertionError('accepted multiple IDs')
    except ValueError:
        assert not cmd.called
    cmd.side_effect=subprocess.CalledProcessError(1,'cliphist')
    try:
        operate('copy','10')
        raise AssertionError('missing clip was copied')
    except subprocess.CalledProcessError:
        assert cmd.call_count==1

try:
    from PIL import Image
except ImportError:
    print('Skipping thumbnail test until python-pillow is installed')
else:
    with patch('subprocess.run') as cmd:
        buf=io.BytesIO()
        Image.new('RGB',(860,894),'purple').save(buf,'PNG')
        cmd.return_value.stdout=buf.getvalue()
        png=base64.b64decode(operate('thumb','1000').split(',')[1])
        with Image.open(io.BytesIO(png)) as thumb:
            assert thumb.width<=144 and thumb.height<=96

# Re-open the database on every operation, just like the separate CLI processes.
with TemporaryDirectory() as folder, patch.dict("os.environ",XDG_DATA_HOME=folder):
    clips = {"1":b"Same preview\nfull", "2":b"Same preview\nother", "3":b"https://test.com"}
    def clip(action, data=None):
        if action == "list":
            return b"\n".join(k.encode()+b"\t"+v.split(b"\n")[0] for k,v in clips.items())
        if action=="wipe": return clips.clear()
        key = data.strip().decode()
        if action=="decode":
            return clips[key]
        if action=="delete":
            return clips.pop(key)
        raise AssertionError(action)

    with patch.dict(operate.__globals__,clip=clip):
        for key in ("1","3","1"):
            operate("pin",key)
        assert [i["key"] for i in operate("list")] == ["p2","p1","2"]
        with patch("subprocess.run") as paste:
            for data,target in [(clips["1"],"p1"),(clips["2"],"2"),(b"Same preview",None)]:
                paste.return_value.stdout=data
                assert next((v["key"] for v in operate("open") if v.get("current")),None)==target
        db = Path(folder)/"hybrid/clipboard/pins.sqlite3"
        assert db.stat().st_mode&0o777 == 0o600 and db.parent.stat().st_mode&0o777 == 0o700
        operate("unpin","p2")
        assert "3" in clips
        operate("delete","p1")
        assert set(clips)=={"2","3"}
        operate("pin","2")
        original=clips["2"]
        operate("clear")
        assert [i["key"] for i in operate("list")] == ["p3"]
        with patch("subprocess.run") as cmd:
            operate("copy","p3")
            assert cmd.call_args.kwargs["input"]==original
        operate("unpin","p3")
        assert not operate("list")
        if "Image" in globals():
            clips["4"]=buf.getvalue()
            def pictures(action,data=None):
                return b"4\t[[ binary data 107 KiB png 860x894 ]]" if action=="list" else clip(action,data)
            with patch.dict(operate.__globals__,clip=pictures):
                operate("pin","4")
            clips.clear()
            assert operate("thumb","p4").startswith("data:image/png")
            with patch("subprocess.run") as cmd:
                operate("copy","p4")
                assert cmd.call_args.kwargs["input"]==buf.getvalue()
                assert "image/png" in cmd.call_args.args[0]

sample = runpy.run_path("lib/sensors.py")["sample"]
with TemporaryDirectory() as folder:
    root = Path(folder)
    def sensor(path,name,temp):
        path.mkdir(parents=True)
        (path/"name").write_text(name)
        (path/"temp1_input").write_text(temp)
    assert "GPU" not in sample(root)["text"]
    sensor(root/"hwmon/hwmon9","coretemp","51000")
    gpu=root/"drm/card2/device"
    sensor(gpu/"hwmon/hwmon4","amdgpu","64000")
    (gpu/"gpu_busy_percent").write_text("41")
    sensor(root/"drm/card1/device/hwmon/hwmon7","i915","45000")
    for device,chip in [(gpu,"0x7340"),(root/"drm/card1/device","0x1638")]:
        (device/"vendor").write_text("0x1002")
        (device/"device").write_text(chip)
    (root/"drm/card1/device/hwmon/hwmon7/in1_input").touch()
    (gpu/"physical_slot").write_text("1")
    result=sample(root,"18%","32%")
    assert result["text"].index("dGPU")<result["text"].index("iGPU")
    assert all(i in result["text"].replace("\u2007","") for i in ("18%|51°","32%","iGPU —|45°","dGPU 41%|64°"))
    assert "41%" in result["tooltip"]
    assert "dGPU" in sample(root,part="dgpu")["text"] and "iGPU" not in sample(root,part="dgpu")["text"]
    assert "iGPU" in sample(root,part="gpu")["text"] and "dGPU" not in sample(root,part="gpu")["text"]
    assert "51°" in sample(root,part="cpu")["text"]
    (gpu/"power").mkdir()
    (gpu/"power/runtime_status").write_text("suspended")
    assert "64°" not in sample(root)["text"] and "asleep" in sample(root)["tooltip"]

result=sample(cpu="31%",ram="52%",disk=("61%",["/  61%","/home  8%"]))
assert result["text"].index("31%") < result["text"].index("61%") < result["text"].index("52%")
assert "/home  8%" in result["tooltip"]

for compact in (True, False):
    def width(n):
        return len(sample(cpu=n, ram=n, disk=(n, []), compact=compact)["text"])
    assert width("1%")==width("10%")==width("100%")
