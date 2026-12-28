import runpy
from unittest.mock import patch
from pathlib import Path
from tempfile import TemporaryDirectory
from contextlib import redirect_stdout
import io
import json

main = runpy.run_path("lib/windows.py")["main"]
calls = []
client = dict(address="0xabc", workspace=dict(id=2,name="2"), title="Test", floating=False)
client["class"] = "Test"
data = {"monitors":[],"activeworkspace":{"id":2},"workspaces":[{"id":2}],"activewindow":client,"clients":[client]}
with TemporaryDirectory() as tmp:
    main.__globals__.update(root=Path(tmp),query=data.__getitem__,dispatch=calls.append)
    main("right")
    main("left")
    assert calls == ["focus({workspace=3})","focus({workspace=1})"]
    main("float")
    assert "action='set'" in calls[-1]
    data["activeworkspace"]["id"]=3
    main("tile")
    assert (Path(tmp)/"floating-2").exists()
    data["activeworkspace"]["id"]=2
    client["workspace"]=dict(id=-99,name="special:hidden-2")
    data["clients"].append(dict(client,address="0xdef",workspace=dict(id=-88,name="special:other")))
    calls.clear()
    main("restore-hidden")
    assert calls==["window.move({window='address:0xabc',workspace=2,follow=false})"]
    data["clients"].pop()
    # 0.57.2 sends no id for special workspaces, including the old hide target.
    special = dict(type="special", address="special:hidden-2", name="hidden-2")
    named = dict(type="normal", address="name:dev", name="dev")
    mixed = [dict(client, workspace=w) for w in (None, {}, named, special)]
    with patch.dict(data, clients=mixed, workspaces=[named,special,{"id":2}]):
        calls.clear()
        main("restore-hidden")
        assert calls==["window.move({window='address:0xabc',workspace=2,follow=false})"]
        with redirect_stdout(io.StringIO()) as output:
            main("overview-data")
        items = json.loads(output.getvalue())["windows"]
        assert len(items)==1 and items[0]["hidden"]
        with redirect_stdout(io.StringIO()) as output:
            main("switch-data")
        assert json.loads(output.getvalue())["windows"]==[]
    # Restoring the last hidden window must leave a target for Super+arrows.
    data["activewindow"]={}
    restored=dict(client,workspace=dict(id=2,name="2"),floating=True)
    with patch.dict(main.__globals__,dispatch=lambda cmd: data.update(clients=[restored])), patch("subprocess.run") as execute:
        main("restore-hidden")
        assert "focus({window='address:0xabc'})" in execute.call_args.args[0][2]
    data.update(clients=[client],activewindow=client)
    out=io.StringIO()
    with redirect_stdout(out):
        main("overview-data")
    item=json.loads(out.getvalue())["windows"][0]
    assert item["hidden"] and item["ws"]==2
    with patch("subprocess.run") as execute:
        main("focus","0xabc")
        assert "workspace=2" in calls[-1] and "alter_zorder" in execute.call_args.args[0][2]
    assert json.loads(out.getvalue())["workspaces"] == list(range(1,10))
    assert json.loads(out.getvalue())["nextId"] == 10
    for invalid in [("0xab'c", "3"), ("0xabc", "-1"), ("0xabc", "4;exit")]:
        try:
            main("move-to", *invalid)
            raise AssertionError("invalid drag accepted")
        except ValueError:
            pass
    def dispatch(expr):
        calls.append(expr)
        if "workspace=5" in expr:
            client["workspace"] = dict(id=5, name="5")
    main.__globals__["dispatch"] = dispatch
    main("move-to", "0xabc", "5")
    assert calls[-1] == "window.move({window='address:0xabc',workspace=5,follow=false})"
    with redirect_stdout(io.StringIO()) as output:
        main("overview-data")
    state = json.loads(output.getvalue())
    assert not state["windows"][0]["hidden"] and state["windows"][0]["ws"] == 5
    assert state["nextId"] == 10 and state["current"] == 2
    data["workspaces"].append({"id":10})
    with redirect_stdout(io.StringIO()) as output:
        main("overview-data")
    assert json.loads(output.getvalue())["nextId"] == 11
    data["workspaces"].pop()
    try:
        main("move-to","0xabc","3")
        raise AssertionError("ignored failed dispatch")
    except RuntimeError:
        pass

    # Duplicate titles and hidden windows stay distinct. Exclude other workspaces.
    client.update(at=[12,54], size=[600,540],monitor=0,focusHistoryID=0)
    client["workspace"]=dict(id=2,name="2")
    peer = dict(client,address="0xbbb",at=[626,54],focusHistoryID=3)
    hidden = dict(client,address="0xccc",workspace=dict(id=-4,name="special:hidden-2"),focusHistoryID=1)
    elsewhere = dict(peer,address="0xddd",workspace=dict(id=3,name="3"))
    data["clients"] = [peer,elsewhere,hidden,client]
    with patch("pathlib.Path.home",return_value=Path(tmp)), redirect_stdout(io.StringIO()) as output:
        wallpaper=Path(tmp)/"blue #1.jpg"
        wallpaper.touch()
        link=Path(tmp)/".local/share/hybrid/wallpapers/desktop"
        link.parent.mkdir(parents=True)
        link.symlink_to(wallpaper)
        data["clients"].extend([dict(peer,address="0xeee",floating=True),
            dict(client,address="0xfff",mapped=False),
            dict(client,address="0x123",workspace=dict(id=-3,name="special:other"))])
        main("overview-data")
        state=json.loads(output.getvalue())
        assert state["wallpaper"]==wallpaper.as_uri()
        assert [c["id"] for c in state["windows"] if c["ws"]==2]==["0xbbb","0xccc","0xabc","0xeee"]
        data["clients"] = [peer,elsewhere,hidden,client]
    with redirect_stdout(io.StringIO()) as output:
        main("switch-data")
    items=json.loads(output.getvalue())["windows"]
    assert [w["id"] for w in items]==["0xabc","0xbbb"]
    calls.clear()
    main("focus","0xccc","3")
    main("nudge","left")
    main("drop","0xabc","0xddd","swap")
    main("drop","0xabc","0xccc","swap")
    assert not calls
    main("nudge","right")
    assert calls==["window.swap({window='address:0xabc',target='address:0xbbb'})"]
    with patch("subprocess.run") as execute:
        for zone, direction in zip(("left","right","top","bottom"),"lrud"):
            main("drop","0xabc","0xbbb",zone)
            cmd=execute.call_args.args[0]
            assert cmd[:2]==["hyprctl","eval"]
            assert cmd[2].index("action='set'") < cmd[2].index("preselect "+direction) < cmd[2].index("action='unset'")
    calls.clear()
    client.update(floating=True)
    monitor=dict(id=0,x=0,y=0,width=1280,height=720,reserved=[0,42,0,0],scale=1)
    data["monitors"]=[monitor]
    cells=main.__globals__["grid"](monitor)
    assert cells[-1,0]==(12,54,621,654)
    assert cells[1,1]==(647,388,621,320)
    rotated=main.__globals__["grid"](dict(monitor,x=-1280,width=1080,height=1920,scale=1.5,transform=1))
    assert rotated[-1,0]==(-1268,54,621,654)
    def put(c,key):
        x,y,w,h=cells[key]
        c.update(at=[x,y],size=[w,h],floating=True)
    def plan(axis,sign):
        return [(c["address"],r) for c,r in main.__globals__["snap_plan"](client,data["clients"],cells,axis,sign)]
    assert plan(0,-1)==[("0xabc",cells[-1,0])]
    put(client,(-1,0))
    assert not plan(0,-1)
    assert plan(1,-1)==[("0xabc",cells[-1,-1])]
    put(client,(-1,-1))
    put(peer,(1,0))
    assert plan(0,1)==[("0xbbb",cells[1,1]),("0xabc",cells[1,-1])]
    assert plan(1,-1)==[("0xabc",cells[0,-1])]
    put(peer,(1,-1))
    assert plan(0,1)==[("0xbbb",cells[-1,-1]),("0xabc",cells[1,-1])]
    with patch("subprocess.run") as execute:
        main("nudge","right")
        code=execute.call_args.args[0][2]
        assert code.count("window.resize")==2 and code.count("window.move")==2 and "alter_zorder" in code
        client["fullscreen"]=1
        main("nudge","left")
        assert execute.call_count==1
    client.update(fullscreen=0)
    with patch("subprocess.run") as execute:
        main("focus","0xabc","2")
        code=execute.call_args.args[0][2]
        assert code.index("focus(") < code.index("mode='top'") < code.rindex("focus(")
        assert code.count("address:0xabc")==3 and "0xbbb" not in code
        main("focus","0xccc","2")
        assert execute.call_count==1
    client.update(floating=False,fullscreen=1)
    with patch("subprocess.run") as execute:
        main("focus","0xabc","2")
        code=execute.call_args.args[0][2]
        assert code.index("action='unset'") < code.index("window.float(") < code.index("window.resize(") < code.index("alter_zorder") < code.rindex("focus(")
        assert "0xbbb" not in code
    (Path(tmp)/"floating-2").unlink()
    client.update(fullscreen=0)
    peer.update(floating=False,fullscreen=1)
    with patch("subprocess.run") as execute:
        main("focus","0xabc","2")
        code=execute.call_args.args[0][2]
        assert code.index("action='unset'") < code.index("focus(") < code.index("action='set'")
    # Mirror the corner transitions in every direction.
    dest = main.__globals__["destination"]
    for x in (-1,1):
        for y in (-1,1):
            assert dest((x,0),1,y)==dest((0,y),0,x)==(x,y)
            assert dest((x,y),0,-x)==(-x,y)
            assert dest((x,y),1,-y)==(x,-y)
            assert dest((x,y),1,y)==(0,y)
            assert dest((x,y),0,x)==(x,0)
    peer.update(fullscreen=0)
    put(client,(-1,0))
    put(peer,(1,0))
    assert plan(0,1)==[("0xbbb",cells[-1,0]),("0xabc",cells[1,0])]
    put(peer,(1,-1))
    bottom=dict(peer,address="0xdef")
    put(bottom,(1,1))
    data["clients"].append(bottom)
    assert plan(0,1)==[("0xabc",cells[1,0])]
