import os
import sys
import tempfile
from pathlib import Path
from unittest.mock import patch
sys.path.insert(0, "lib")
import performance
import palette
import wallpapers

m = dict(width=3840,height=2160,refreshRate=59.94,
         availableModes=["3840x2160@120.00Hz","1920x1080@240.00Hz"])
assert performance.maximum(m)==120
displays = [dict(name=f"DP-{i}",refreshRate=r) for i,r in enumerate([59.94,120.003,360])]
with patch.object(performance,"monitors",return_value=displays), patch.object(wallpapers.subprocess,"run") as run:
    run.return_value.returncode=0
    wallpapers.desktop(Path("test.jpg"))
    args=[call.args[0] for call in run.call_args_list]
    assert sorted((a[a.index("--outputs")+1],a[a.index("--transition-fps")+1]) for a in args)==[
        ("DP-0","60"),("DP-1","120"),("DP-2","255")]
with patch.object(performance,"option",side_effect=[False, True]), patch.object(performance.sp,"run") as run, patch.object(performance.time,"sleep",side_effect=KeyboardInterrupt):
    performance.run_overlay()
    assert "overlay=true,vfr=false" in run.call_args_list[0].args[0][-1]
    assert "overlay=false,vfr=true" in run.call_args_list[-1].args[0][-1]

start=dict(base="#000000",ink="#ffffff")
end=dict(base="#ffffff",ink="#000000")
for speed in (60,120,144,165,240):
    clock=[0]
    frames=[]
    def sleep(dt):
        clock[0]+=dt+.00001
    with patch.object(palette.time,"monotonic",side_effect=lambda:clock[0]),patch.object(palette.time,"sleep",sleep):
        palette.fade(start,end,speed,frames.append)
    assert frames[-1]==b"000000ffffff\n"
    assert .80<=clock[0]<.81 and speed*.5<len(frames)<=speed*.8+2
with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ,XDG_RUNTIME_DIR=tmp,WAYLAND_DISPLAY="wayland-test",HYPRLAND_INSTANCE_SIGNATURE="fixture"):
    folder=Path(tmp)/"hybrid-colors-wayland-test"
    folder.mkdir()
    (folder/"1").touch()
    os.mkfifo(folder/"2")
    reader=os.open(folder/"2",os.O_RDONLY|os.O_NONBLOCK)
    fds=list(palette.receivers())
    assert len(fds)==1
    palette.broadcast(fds,b"reset\n")
    assert os.read(reader,32)==b"reset\n"
    os.close(reader)
    os.close(fds[0])

# Run the real command through the launcher, without contacting a live session.
import subprocess
with tempfile.TemporaryDirectory() as tmp:
    folder=Path(tmp)
    env=dict(os.environ,HOME=tmp,PATH=tmp+":"+os.environ["PATH"],XDG_RUNTIME_DIR=tmp,
             HYPRLAND_INSTANCE_SIGNATURE="fixture",WAYLAND_DISPLAY="wayland-test",ALACRITTY_SOCKET="fixture")
    def stub(name, script):
        path=folder/name
        path.write_text("#!/bin/bash\n"+script)
        path.chmod(0o755)
    stub("powerprofilesctl",'echo "$PROFILE"')
    stub("hyprctl",'''case "$*" in
"-j monitors") echo '[{"name":"eDP-1","width":1920,"height":1080,"refreshRate":120.003,"availableModes":["1920x1080@120.00Hz"]}]' ;;
"-j getoption animations.enabled") echo '{"int":1}' ;;
"-j getoption debug.vfr") echo '{"value":true}' ;;
"-j getoption decoration.blur.enabled") echo '{"bool":true}' ;;
systeminfo) echo 'VGA compatible controller: test' ;;
rollinglog) echo '[DEBUG] Renderer: llvmpipe' ;;
*) exit 1 ;;
esac''')
    for mode in ("performance","balanced","power-saver"):
        output=subprocess.check_output(["scripts/desk","performance"],env=dict(env,PROFILE=mode),text=True)
        for expected in (mode,"120.003 Hz","8.33 ms/frame","software rendering detected",
                         "animations.enabled on","debug.vfr on","decoration.blur.enabled on"):
            assert expected in output,output

    import shutil
    if shutil.which("zsh"):
        shutil.copy("config/hybrid/zsh/.zshrc",folder)
        env["ZDOTDIR"]=tmp
        out=subprocess.check_output(["zsh","-ic",'''
            print -r 123456abcdef > "$_hybrid_pipe"
            _hybrid_colors "$_hybrid_fd"
            print -r reset > "$_hybrid_pipe"
            _hybrid_colors "$_hybrid_fd"
        '''],env=env,timeout=4)
        assert b"\x1b]10;#123456\x07\x1b]11;#abcdef\x07" in out and b"\x1b]110\x07" in out
        assert not list((folder/"hybrid-colors-wayland-test").glob("*"))
