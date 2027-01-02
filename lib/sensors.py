"""Waybar streams for dynamically numbered hwmon and DRM devices."""
import json
import sys
from pathlib import Path
import re
import time
import shutil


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
    vendor = read(device/"vendor")
    if vendor == "0x1002":
        # AMD northbridge telemetry is an APU hint (Fastfetch gpu_linux.c).
        if any((device/"hwmon").glob("hwmon*/in1_input")):
            return "iGPU"
        # PCIe slot information is positive evidence, absence alone is not.
        if (device/"physical_slot").exists() or (device/"mem_info_vram_vendor").exists():
            return "dGPU"
    if vendor == "0x10de":
        return "dGPU"
    if vendor == "0x8086":
        if device.name.endswith(":00:02.0"):
            return "iGPU"
        if (device/"current_link_width").exists():
            return "dGPU"
    return "GPU"


def inventory(root):
    cards = {(card/"device").resolve() for card in (root/"drm").glob("card*")
             if re.fullmatch(r"card[0-9]+", card.name) and (card/"device").exists()}
    return sorted(((gpu_kind(card), card) for card in cards),
                  key=lambda item: ({"dGPU":0,"iGPU":1,"GPU":2}[item[0]], item[1]))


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


def sample(root=Path("/sys/class"),cpu="—",ram="—",disk=None,compact=False,part=None, devices=None):
    values=[]
    tips=[]
    def field(value):
        return value.rjust(4,"\u2007")
    def reading_json():
        if any("—" in line for line in tips):
            tips.append("—  Driver reading unavailable")
        return {"text":(" " if compact else "  ").join(values),"tooltip":"\n".join(tips)}
    if part=="disk":
        used, lines = disk or storage()
        return {"text":f" {field(used)}","tooltip":"\n".join(lines)}
    if part=="ram":
        return {"text":f" {field(ram)}","tooltip":f"RAM  {ram}"}
    if part in (None,"cpu"):
        heat="—"
        for hw in sorted((root/"hwmon").glob("hwmon*")):
            if read(hw/"name") in {"k10temp","zenpower","coretemp","cpu_thermal","x86_pkg_temp"}:
                result=temp(hw, ["package id 0","tdie","tctl"])
                if result:
                    heat=result
                    break
        values.append(f" {field(cpu)}|{field(heat)}")
        tips.append(f"CPU  {cpu} · {heat}")
        if part=="cpu":
            return reading_json()
        used, lines = disk or storage()
        values.extend([f" {field(used)}",f" {field(ram)}"])
        tips.extend([f"RAM  {ram}",*lines])
    for label, device in inventory(root) if devices is None else devices:
        if part and (part=="dgpu") != (label=="dGPU"):
            continue
        if read(device/"power/runtime_status") in {"suspending","suspended","resuming"}:
            tips.append(f"{label}  {device.name} · asleep")
            values.append(f"{label} {field('—')}|{field('—')}")
            continue
        busy=read(device/"gpu_busy_percent")
        usage=f"{busy}%" if busy.isdigit() and int(busy)<=100 else "—"
        heat="—"
        for hw in sorted((device/"hwmon").glob("hwmon*")):
            value=temp(hw, ["edge","gpu","junction"])
            if value:
                heat=value
                break
        values.append(f"{label} {field(usage)}|{field(heat)}")
        tips.append(f"{label}  {device.name} · {usage} · {heat}")
    return reading_json()


if __name__ == "__main__":
    part=sys.argv[1] if len(sys.argv)>1 else None
    proc=Path("/proc")
    previous=cpu_ticks(proc) if part in ("cpu",None) else None
    refresh_disk=0
    disk=None
    try:
        while True:
            start=time.monotonic()
            if part in ("disk",None) and start>=refresh_disk:
                disk=storage()
                refresh_disk=start+10
            current=cpu_ticks(proc) if previous else None
            reading=sample(cpu=percent(current,previous) if previous else "—",
                           ram=memory(proc) if part in ("ram",None) else "—",disk=disk,part=part)
            print(json.dumps(reading),flush=True)
            previous=current
            time.sleep(max(0,1-time.monotonic()+start))
    except BrokenPipeError:
        pass
