#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for file in *.sh scripts/* tests/*.sh; do bash -n "$file"; done
for file in config/hypr/*.lua config/hypr/hosts/*.lua; do luac -p "$file"; done
jq empty config/waybar/config.jsonc
if command -v qmlformat >/dev/null; then
  for file in config/quickshell/*.qml; do qmlformat "$file" >/dev/null; done
fi
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp"
unset HYPRLAND_INSTANCE_SIGNATURE
mkdir -p "$tmp/bin" "$HOME/.config/hypr"
export PATH="$tmp/bin:$PATH"
echo original > "$HOME/.config/hypr/hyprland.lua"
./install.sh >/dev/null
[[ ! -e $HOME/.local ]]
./install.sh --apply >/dev/null
./install.sh --apply >/dev/null
grep -qx original "$HOME"/.local/state/hybrid/backup-*/.config/hypr/hyprland.lua
[[ -L $HOME/.config/hypr/hyprland.lua && ! -L $HOME/.config/fcitx5/profile ]]
grep -q cba6f7 "$HOME/.cache/hybrid/current"
printf '#!/bin/bash\necho image > "$3"\n' > "$tmp/bin/grim"
printf '#!/bin/bash\ncat > "$HOME/copied"\n' > "$tmp/bin/wl-copy"
ln -s /usr/bin/true "$tmp/bin/notify-send"
chmod +x "$tmp"/bin/{grim,wl-copy}
scripts/desk shot '-30,42 100x200'
grep -qx image "$HOME/copied"
if scripts/desk shot 'bad geometry'; then exit 1; fi
if command -v python3 >/dev/null; then
  cat > "$tmp/bin/wf-recorder" <<'PY'
#!/usr/bin/python3
import signal, sys, pathlib, time
signal.signal(signal.SIGINT, lambda *_: sys.exit(0))
pathlib.Path(sys.argv[-1]).touch()
time.sleep(5)
sys.exit(1)
PY
  chmod +x "$tmp/bin/wf-recorder"
  scripts/desk record '0,0 640x360' &
  job=$!
  for i in {1..40}; do
    if compgen -G "$HOME/Videos/Recordings/*.mp4" >/dev/null; then break; fi
    sleep 0.05
  done
  scripts/desk status | grep -q REC
  scripts/desk stop
  wait "$job"
  [[ ! -e $tmp/hybrid-rec ]]
fi
echo OK
