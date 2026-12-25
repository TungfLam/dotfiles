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


def sample(root=Path("/sys/class")):
    sections, tips = [], []
    for hw in sorted((root/"hwmon").glob("hwmon*")):
        if read(hw/"name") in {"k10temp","zenpower","coretemp","cpu_thermal"}:
            value = temp(hw, ["package id 0","tdie","tctl"])
            if value:
                sections.append(" " + value)
                tips.append("CPU  " + value + "C")
                break
    cards = sorted({(card/"device").resolve() for card in (root/"drm").glob("card*")
                    if re.fullmatch(r"card\d+", card.name)})
    for i, device in enumerate(cards):
        label = f"GPU{i+1}" if len(cards)>1 else "GPU"
        if read(device/"power/runtime_status") in {"suspending","suspended","resuming"}:
            tips.append(f"{label}  {device.name} · asleep")
            continue
        for hw in sorted((device/"hwmon").glob("hwmon*")):
            value = temp(hw, ["edge","gpu","junction"])
            if not value:
                continue
            busy = read(device/"gpu_busy_percent")
            load = f" · {busy}%" if busy.isdigit() else ""
            sections.append(f"{label} {value}")
            tips.append(f"{label}  {device.name} · {read(hw/'name')} · {value}C{load}")
            break
    return {"text":"   ".join(sections),"tooltip":"\n".join(tips)}


if __name__ == "__main__":
    try:
        while True:
            print(json.dumps(sample()),flush=True)
            time.sleep(1)
    except BrokenPipeError:
        pass
