"""One Waybar stream for dynamically numbered hwmon and DRM devices."""
import json
from pathlib import Path
import re
import time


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


def sample(root=Path("/sys/class"),cpu="—",ram="—",colors=None):
    values=[]
    tips=[]
    def add(text,name):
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
    add(f"  {cpu} | {heat}","blue")
    add(f"  {ram}","accent")
    tips.extend([f"CPU  {cpu} · {heat}", f"RAM  {ram}"])
    cards = sorted({(card/"device").resolve() for card in (root/"drm").glob("card*")
                    if re.fullmatch(r"card\d+", card.name) and (card/"device").exists()})
    for device in sorted(cards,key=lambda d:{"dGPU":0,"iGPU":1,"GPU":2}[gpu_kind(d)]):
        label=gpu_kind(device)
        if read(device/"power/runtime_status") in {"suspending","suspended","resuming"}:
            tips.append(f"{label}  {device.name} · asleep")
            continue
        busy=read(device/"gpu_busy_percent")
        usage=f"{busy}%" if busy.isdigit() else "—"
        heat="—"
        for hw in sorted((device/"hwmon").glob("hwmon*")):
            value=temp(hw, ["edge","gpu","junction"])
            if value:
                heat=value
                break
        add(f"{label} {usage} | {heat}", "gold" if label=="dGPU" else "green")
        tips.append(f"{label}  {device.name} · {usage} · {heat}")
    if any("—" in line for line in tips):
        tips.append("—  Driver reading unavailable")
    return {"text":"   ".join(values),"tooltip":"\n".join(tips)}


if __name__ == "__main__":
    proc=Path("/proc")
    previous=cpu_ticks(proc)
    try:
        while True:
            start=time.monotonic()
            current=cpu_ticks(proc)
            try:
                colors=json.loads(read(Path.home()/".cache/hybrid/theme.json"))
            except ValueError:
                colors=None
            print(json.dumps(sample(cpu=percent(current,previous),ram=memory(proc),colors=colors)),flush=True)
            previous=current
            time.sleep(max(0,1-time.monotonic()+start))
    except BrokenPipeError:
        pass
