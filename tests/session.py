"""Exercise Caffeine lifetime with a synthetic socket and fake service manager."""
import json
import os
from pathlib import Path
from unittest.mock import patch
import sys
import subprocess as sp
import tempfile

with tempfile.TemporaryDirectory() as tmp:
    folder=Path(tmp)
    env=dict(os.environ, HYPRLAND_INSTANCE_SIGNATURE="fixture",XDG_RUNTIME_DIR=tmp,
             PATH=tmp+":"+os.environ["PATH"])
    def stub(name, content):
        exe=folder/name
        exe.write_text("#!/bin/bash\nset -eu\n"+content)
        exe.chmod(0o755)
    stub("systemctl",'''
case "$2" in
  is-active) [[ -f "$XDG_RUNTIME_DIR/awake" ]] ;;
  stop) rm "$XDG_RUNTIME_DIR/awake" ;;
  *) exit 1 ;;
esac''')
    stub("systemd-run",'''echo "$*" > "$XDG_RUNTIME_DIR/args"
while [[ $1 != python3 ]]; do shift; done
printf '%s' "$3" > "$XDG_RUNTIME_DIR/helper"
touch "$XDG_RUNTIME_DIR/awake"''')
    def run(*args):
        return sp.check_output(["scripts/desk",*args],env=env)
    path=folder/"hypr/fixture/.socket2.sock"
    path.parent.mkdir(parents=True)
    run("caffeine")
    assert json.loads(run("settings"))["caffeine"]
    args=(folder/"args").read_text()
    assert "--what=idle" in args and "--mode=block" in args and "--what=sleep" not in args
    with patch("socket.socket") as factory, patch.object(sys,"argv",["helper",str(path)]):
        stream=factory.return_value.__enter__.return_value
        stream.recv.side_effect=[b"workspace>>2\n",b""]
        exec((folder/"helper").read_text(),{})
        stream.connect.assert_called_once_with(str(path))
        assert stream.recv.call_count==2
        factory.return_value.__exit__.assert_called_once()
    run("caffeine")
    assert not json.loads(run("settings"))["caffeine"]
    stub("qs",'echo "$*" > "$XDG_RUNTIME_DIR/ipc"')
    for mode in ("power","shutdown"):
        run(mode)
        assert (folder/"ipc").read_text().strip().endswith("call hybrid power "+mode)
