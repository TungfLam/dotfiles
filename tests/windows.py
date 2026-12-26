import runpy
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
    main("hide")
    assert "special:hidden-2" in calls[-1] and "follow=false" in calls[-1]
    client["workspace"]=dict(id=-99,name="special:hidden-2")
    out=io.StringIO()
    with redirect_stdout(out):
        main("overview-data")
    item=json.loads(out.getvalue())["windows"][0]
    assert item["hidden"] and item["ws"]==2
    main("focus","0xabc")
    assert "workspace=2" in calls[-2] and "focus(" in calls[-1]
    assert json.loads(out.getvalue())["nextId"] == 5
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
    assert state["nextId"] == 6 and state["current"] == 2
    try:
        main("move-to","0xabc","3")
        raise AssertionError("ignored failed dispatch")
    except RuntimeError:
        pass

    # Duplicate titles and hidden windows stay distinct. Exclude other workspaces.
    from unittest.mock import patch
    client.update(at=[12,54], size=[600,540],monitor=0,focusHistoryID=0)
    client["workspace"]=dict(id=2,name="2")
    peer = dict(client,address="0xbbb",at=[626,54],focusHistoryID=3)
    hidden = dict(client,address="0xccc",workspace=dict(id=-4,name="special:hidden-2"),focusHistoryID=1)
    elsewhere = dict(peer,address="0xddd",workspace=dict(id=3,name="3"))
    data["clients"] = [peer,elsewhere,hidden,client]
    with redirect_stdout(io.StringIO()) as output:
        main("switch-data")
    items=json.loads(output.getvalue())["windows"]
    assert [w["id"] for w in items]==["0xabc","0xccc","0xbbb"] and items[1]["hidden"]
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
    client.update(floating=True)
    data["monitors"]=[dict(id=0,x=0,y=0,width=1280,height=720,reserved=[0,42,0,0],scale=1)]
    main("nudge","up")
    assert "x=12,y=54" in calls[-1]
    main("nudge","right")
    assert "x=60,y=54" in calls[-1]
    client["at"]=[650,54]
    main("nudge","right")
    assert "x=668,y=54" in calls[-1]
    count=len(calls)
    client["fullscreen"]=1
    main("nudge","left")
    assert len(calls)==count
