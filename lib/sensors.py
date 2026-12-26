"""One Waybar stream for dynamically numbered hwmon and DRM devices."""
import json
from pathlib import Path
import re
import time
import shutil
import subprocess


def read(path):
    try:
        return path.read_text().strip()
    except OSError:
        return ""


def temp(hw, labels):
    candidates = []
    for path in sorted(hw.glob("temp*_input")):
        label = read(path.with_name(path.name.replace("input", "label"))).lower()
        value = read(path)
        if value.isdigit() and 0 < int(value) < 160000:
            rank = labels.index(label) if label in labels else len(labels)
            candidates.append((rank, int(value)))
    if candidates:
        return f"{min(candidates)[1]/1000:.0f}°"


def cpu_ticks(proc):
    fields = read(proc/"stat").splitlines()[0].split()[1:9]
    ticks = list(map(int,fields))
    return sum(ticks),sum(ticks[3:5])


def percent(current, previous):
    elapsed = current[0]-previous[0]
    if elapsed<=0:
        return "—"
    return f"{max(0,min(100,100*(1-(current[1]-previous[1])/elapsed))):.0f}%"


def memory(proc):
    values={line.split(':')[0]:int(line.split()[1]) for line in read(proc/"meminfo").splitlines()
            if line.startswith(("MemTotal:", "MemAvailable:"))}
    return f"{100*(1-values['MemAvailable']/values['MemTotal']):.0f}%"


def gpu_kind(device):
    # PCI identities for the two laptops. DRM card numbering changes across boots.
    vendor, chip = read(device/"vendor"), read(device/"device")
    if vendor=="0x1002":
        if chip in {"0x1638","0x1636","0x15dd","0x15d8","0x15e7","0x164c"}:
            return "iGPU"
        if chip in {"0x7340","0x7341","0x7347"}:
            return "dGPU"
    if vendor=="0x10de":
        return "dGPU"
    if vendor=="0x8086" and device.name.endswith(":00:02.0"):
        return "iGPU"
    return "GPU"


def storage():
    lines = []
    ratio = "—"
    for mount in ("/", "/home"):
        try:
            if mount == "/home" and Path(mount).stat().st_dev == Path("/").stat().st_dev:
                continue
            total, used, free = shutil.disk_usage(mount)
            percent = f"{100*used/max(1,total):.0f}%"
            if mount == "/":
                ratio = percent
            lines.append(f"{mount}  {percent} · {used/2**30:.1f} / {total/2**30:.1f} GiB")
        except OSError:
            continue
    return ratio, lines


def narrow_bar():
    try:
        monitors = json.loads(subprocess.check_output(["hyprctl","-j","monitors"],timeout=1))
        return any(m["width"]/m["scale"] <= 1450 for m in monitors)
    except (OSError, ValueError, KeyError, subprocess.SubprocessError):
        return False


def sample(root=Path("/sys/class"),cpu="—",ram="—",colors=None,disk=None,compact=False):
    values=[]
    tips=[]
    def field(value):
        return value.rjust(4,"\u2007")
    def add(text,name):
        if compact:
            text=text.replace("  "," ").replace(" | ","|")
        if colors:
            text=f"<span foreground='{colors[name]}'>{text}</span>"
        values.append(text)
    heat="—"
    for hw in sorted((root/"hwmon").glob("hwmon*")):
        if read(hw/"name") in {"k10temp","zenpower","coretemp","cpu_thermal","x86_pkg_temp"}:
            result=temp(hw, ["package id 0","tdie","tctl"])
            if result:
                heat=result
                break
    add(f"  {field(cpu)} | {field(heat)}","blue")
    used, lines = disk or storage()
    add(f"  {field(used)}","pink")
    add(f"  {field(ram)}","accent")
    tips.extend([f"CPU  {cpu} · {heat}", f"RAM  {ram}"])
    tips.extend(lines)
    cards = sorted({(card/"device").resolve() for card in (root/"drm").glob("card*")
                    if re.fullmatch(r"card\d+", card.name) and (card/"device").exists()})
    for device in sorted(cards,key=lambda d:{"dGPU":0,"iGPU":1,"GPU":2}[gpu_kind(d)]):
        label=gpu_kind(device)
        if read(device/"power/runtime_status") in {"suspending","suspended","resuming"}:
            tips.append(f"{label}  {device.name} · asleep")
            add(f"{label} {field('—')} | {field('—')}", "gold" if label=="dGPU" else "green")
            continue
        busy=read(device/"gpu_busy_percent")
        usage=f"{busy}%" if busy.isdigit() else "—"
        heat="—"
        for hw in sorted((device/"hwmon").glob("hwmon*")):
            value=temp(hw, ["edge","gpu","junction"])
            if value:
                heat=value
                break
        add(f"{label} {field(usage)} | {field(heat)}", "gold" if label=="dGPU" else "green")
        tips.append(f"{label}  {device.name} · {usage} · {heat}")
    if any("—" in line for line in tips):
        tips.append("—  Driver reading unavailable")
    return {"text":("  " if compact else "   ").join(values),"tooltip":"\n".join(tips)}


if __name__ == "__main__":
    proc=Path("/proc")
    previous=cpu_ticks(proc)
    compact=narrow_bar()
    refresh_disk=0
    previous_colors=None
    from palette import blend
    try:
        while True:
            start=time.monotonic()
            if start>=refresh_disk:
                disk=storage()
                refresh_disk=start+10
            current=cpu_ticks(proc)
            try:
                colors=json.loads(read(Path.home()/".cache/hybrid/theme.json"))
            except ValueError:
                colors=None
            reading = sample(cpu=percent(current,previous),ram=memory(proc),colors=colors,disk=disk,compact=compact)
            # Pango markup overrides CSS. Reuse this sample for the whole fade.
            if colors and previous_colors and colors != previous_colors:
                for i in range(12):
                    values = {colors[k]:blend(previous_colors.get(k,v),v,i/12) for k,v in colors.items()}
                    text = re.sub(r"#[a-fA-F0-9]{6}",lambda m:values.get(m[0],m[0]),reading["text"])
                    print(json.dumps(dict(reading,text=text)),flush=True)
                    time.sleep(max(0,start+.8*(i+1)/12-time.monotonic()))
            print(json.dumps(reading),flush=True)
            previous_colors=colors
            previous=current
            time.sleep(max(0,1-time.monotonic()+start))
    except BrokenPipeError:
        pass
