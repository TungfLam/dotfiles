"""Open local files in one viewer of each kind per Hyprland workspace."""
import fcntl
import os
from pathlib import Path
import socket
import sys
import time
import subprocess

import windows

TYPES = {
    "image": ("Photos", "image-x-generic", "image/jpeg image/png image/gif image/webp image/bmp image/tiff"),
    "video": ("Video", "video-x-generic", "video/mp4 video/webm video/x-matroska video/quicktime video/x-msvideo"),
    "audio": ("Music", "audio-x-generic", "audio/mpeg audio/flac audio/ogg audio/x-vorbis+ogg audio/mp4 audio/x-wav audio/x-flac audio/opus audio/x-opus+ogg"),
    "text": ("Text", "text-x-generic", "text/plain"),
}


def install():
    import gi
    try:
        gi.require_version("GioUnix", "2.0")
        from gi.repository.GioUnix import DesktopAppInfo
    except (ValueError, ImportError):
        from gi.repository.Gio import DesktopAppInfo
    import shutil
    home = Path.home()
    apps = home/".local/share/applications"
    apps.mkdir(parents=True, exist_ok=True)
    previous = home/".config/mimeapps.list"
    backup = home/".local/state/hybrid/mimeapps.before-viewers"
    if previous.is_file() and not backup.exists() and "hybrid-image.desktop" not in previous.read_text():
        backup.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(previous,backup)
    for kind, (name, icon, types) in TYPES.items():
        path = apps/f"hybrid-{kind}.desktop"
        exe = str(home/".local/bin/desk").replace("%","%%")
        path.write_text(f"""[Desktop Entry]
Type=Application
Name=Hybrid {name}
Icon={icon}
Exec="{exe}" view {kind} %f
NoDisplay=true
MimeType={types.replace(' ', ';')};
""")
        app = DesktopAppInfo.new_from_filename(str(path))
        if app is None:
            raise RuntimeError(f"Cannot load {path}")
        for mime in types.split():
            app.set_as_default_for_type(mime)


def route(kind, path, directory, ws):
    for client in windows.query("clients"):
        if windows.origin(client)!=ws or not client.get("mapped",True):
            continue
        endpoint = directory/f"{kind}-{int(client['pid'])}"
        if not endpoint.is_socket():
            continue
        with socket.socket(socket.AF_UNIX,socket.SOCK_DGRAM) as sender:
            try:
                sender.settimeout(.5)
                sender.sendto(os.fsencode(path), str(endpoint))
            except (ConnectionRefusedError, FileNotFoundError):
                continue
        windows.main("focus", client["address"], str(ws))
        return True
    return False


def main(kind, filename):
    from gi.repository import GLib
    path = Path(filename).absolute()
    if kind not in TYPES or not path.is_file():
        raise ValueError("Expected a local file")
    runtime = os.environ.get("XDG_RUNTIME_DIR")
    server = lock = None
    ws = 0
    if runtime and os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        ws = windows.workspace_id(windows.query("activeworkspace"))
    if ws > 0:
        directory = Path(runtime)/"hybrid-view"
        directory.mkdir(mode=0o700, exist_ok=True)
        lock = (directory/f"{kind}-{ws}.lock").open("a")
        fcntl.flock(lock,fcntl.LOCK_EX)
        if route(kind,path,directory,ws):
            lock.close()
            return
        endpoint = directory/f"{kind}-{os.getpid()}"
        endpoint.unlink(missing_ok=True)
        server = socket.socket(socket.AF_UNIX,socket.SOCK_DGRAM)
        server.bind(str(endpoint))
    try:
        GLib.set_prgname("hybrid-"+kind)
        GLib.set_application_name("Hybrid "+TYPES[kind][0])
        from viewer_ui import Viewer, Gtk
        viewer = Viewer(kind)
        if server:
            def receive(*args):
                viewer.load(Path(os.fsdecode(server.recv(8192))))
                return True
            GLib.io_add_watch(server.fileno(),GLib.IO_IN,receive)
            # Serialize cold launches until the compositor can see this window.
            deadline = time.monotonic()+2
            def mapped():
                if time.monotonic()<deadline:
                    try:
                        clients = windows.query("clients")
                    except (OSError, ValueError, subprocess.SubprocessError):
                        clients = []
                    if not any(c["pid"]==os.getpid() and c.get("mapped",True) for c in clients):
                        return True
                lock.close()
                return False
            GLib.timeout_add(50,mapped)
        viewer.load(path)
        Gtk.main()
    finally:
        if server:
            server.close()
            endpoint.unlink(missing_ok=True)
            lock.close()


if __name__=="__main__":
    if sys.argv[1:]==["install"]:
        install()
    else:
        main(*sys.argv[1:])
