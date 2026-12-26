"""Check isolated MIME defaults and workspace routing with fake clients."""
from pathlib import Path
from unittest.mock import patch
import sys

sys.path.insert(0, "lib")
import viewer

defaults = (Path.home()/".config/mimeapps.list").read_text()
for kind, (_, _, types) in viewer.TYPES.items():
    for mime in types.split():
        assert f"{mime}=hybrid-{kind}.desktop" in defaults

def client(pid, ws, name):
    return dict(pid=pid, workspace=dict(id=ws,name=name), address=f"0x{pid}")

clients = [client(10,2,"2"),client(20,-1,"special:hidden-1"),client(30,1,"1")]
directory = Path("/fixture")
file = Path("/fixture/a & b 'œ'.png")
with patch.object(viewer.windows,"query",return_value=clients), \
     patch.object(viewer.windows,"main") as focus, \
     patch.object(Path,"is_socket",lambda p:p.name in ("image-10","image-20","audio-30")), \
     patch.object(viewer.socket,"socket") as create:
    send = create.return_value.__enter__.return_value.sendto
    assert viewer.route("image",file,directory,1)
    send.assert_called_with(bytes(file),"/fixture/image-20")
    focus.assert_called_with("focus","0x20","1")
    assert viewer.route("audio",file,directory,1)
    focus.assert_called_with("focus","0x30","1")
    assert not viewer.route("video",file,directory,1)
    assert not viewer.route("image",file,directory,3)
    send.side_effect = ConnectionRefusedError
    assert not viewer.route("image",file,directory,1)
