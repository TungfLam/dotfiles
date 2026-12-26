"""Low-resolution audio envelope, independent from the playback pipeline."""
import subprocess
import threading
from gi.repository import GLib

# Eight-bit PCM at 8 kHz, one peak per 100 ms.
def envelope(stream):
    levels = bytearray()
    while chunk := stream.read(800):
        levels.append(max(max(chunk)-128,128-min(chunk)))
    return levels


def scan(path, callback):
    process = subprocess.Popen(
        ["nice","-n","10","ffmpeg","-nostdin","-v","error","-protocol_whitelist","file,pipe",
         "-threads","1","-i",str(path),"-map","0:a:0","-ac","1","-ar","8000","-f","u8","pipe:1"],
        stdout=subprocess.PIPE,stderr=subprocess.DEVNULL)
    def worker():
        with process.stdout:
            levels = envelope(process.stdout)
        if process.wait()==0 and levels:
            GLib.idle_add(callback,process,levels)
    threading.Thread(target=worker,daemon=True).start()
    return process


def bars(levels, count):
    # RMS of local peaks preserves quiet passages when several seconds share a bar.
    size = len(levels)
    for index in range(count):
        start = index*size//count
        part = levels[start:max(start+1,(index+1)*size//count)]
        yield (sum(x*x for x in part)/len(part))**.5/128 if part else 0
