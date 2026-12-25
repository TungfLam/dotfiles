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
    assert "special:hidden-2" in calls[-1] and "silent=true" in calls[-1]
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
    assert calls[-1] == "window.move({window='address:0xabc',workspace=5,silent=true})"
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
