#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for file in *.sh scripts/* tests/*.sh; do bash -n "$file"; done
for file in config/hypr/*.lua config/hypr/hosts/*.lua; do luac -p "$file"; done
jq empty config/swaync/config.json config/waybar/config.jsonc
formatter=/usr/lib/qt6/bin/qmlformat
if [[ -x $formatter ]]; then
  for file in sddm/Main.qml config/quickshell/*.qml config/quickshell/*/*.qml; do "$formatter" "$file" >/dev/null; done
fi
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp" XDG_DATA_HOME="$tmp/data"
export XDG_CACHE_HOME="$HOME/.cache"
unset HYPRLAND_INSTANCE_SIGNATURE
mkdir -p "$tmp/bin" "$HOME/.config/hypr"
export PATH="$tmp/bin:$PATH"
ln -s /usr/bin/false "$tmp/bin/matugen"
# Exercise the fallback without compiling a native plugin for each fixture.
ln -s /usr/bin/false "$tmp/bin/pkg-config"
echo unrelated > "$HOME/.zshrc"
mkdir -p "$HOME/.config/quickshell"
ln -s "$PWD/config/quickshell/Overview.qml" "$HOME/.config/quickshell/Overview.qml"
echo custom > "$HOME/.config/quickshell/Control.qml"
echo original > "$HOME/.config/hypr/hyprland.lua"
./install.sh >/dev/null
[[ ! -e $HOME/.local && -L $HOME/.config/quickshell/Overview.qml ]]
./install.sh --apply >/dev/null
./install.sh --apply >/dev/null
[[ ! -L $HOME/.config/quickshell/Overview.qml ]]
grep -qx custom "$HOME/.config/quickshell/Control.qml"
grep -qx original "$HOME"/.local/state/hybrid/backup-*/.config/hypr/hyprland.lua
[[ -L $HOME/.config/hypr/hyprland.lua && ! -L $HOME/.config/fcitx5/profile ]]
grep -Eq '^#[[:xdigit:]]{6}( #[[:xdigit:]]{6}){2}$' "$HOME/.cache/hybrid/current"
printf '#!/bin/bash\ncp "$HOME/pixel.png" "$3"\n' > "$tmp/bin/grim"
(cd "$HOME"; python3 -c 'from PIL import Image;Image.new("RGB",(4,4)).save("pixel.png")' )
printf '#!/bin/bash\ncat > "$HOME/copied"\n' > "$tmp/bin/wl-copy"
printf '#!/bin/bash\n[[ $* == *Capture* ]] && echo default || :\n' > "$tmp/bin/notify-send"
printf '#!/bin/bash\necho "$*" > "$HOME/reveal"\n' > "$tmp/bin/gdbus"
chmod +x "$tmp/bin/notify-send" "$tmp/bin/gdbus"
chmod +x "$tmp"/bin/{grim,wl-copy}
scripts/desk shot '-30,42 100x200'
cmp "$HOME/pixel.png" "$HOME/copied"
for i in {1..50}; do [[ -s $HOME/reveal ]] && break; sleep .02; done
grep -q 'ShowItems.*Pictures/Screenshots/.*png' "$HOME/reveal"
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
grep -qx 'gtk-theme-name=adw-gtk3-dark' "$HOME/.config/gtk-3.0/settings.ini"
grep -qx 'gtk-icon-theme-name=Papirus-Dark' "$HOME/.config/gtk-3.0/settings.ini"
check_launcher() {
  local theme="$HOME/.config/rofi/launcher.rasi"
  [[ -L $theme ]]
  grep -q 'focus: #' "$HOME/.cache/hybrid/colors.rasi"
  if command -v rofi >/dev/null; then
    env -u DISPLAY -u WAYLAND_DISPLAY XDG_CONFIG_HOME="$HOME/.config" \
      rofi -theme "$theme" -dump-theme > "$tmp/launcher.dump"
    grep -q 'Search apps' "$tmp/launcher.dump"
    grep -q 'button-open' "$tmp/launcher.dump"
  fi
}
check_launcher
scripts/desk dark
check_launcher
grep -qx 'gtk-icon-theme-name=Papirus-Light' "$HOME/.config/gtk-3.0/settings.ini"
grep -qx 'gtk-theme-name=adw-gtk3' "$HOME/.config/gtk-3.0/settings.ini"
scripts/desk dark
cat > "$tmp/bin/wpctl" <<'STUB'
#!/bin/bash
echo "$*" >> "$HOME/actions"
if [[ $1 == get-volume ]]; then echo 'Volume: 0.43 [MUTED]'; fi
STUB
chmod +x "$tmp/bin/wpctl"
printf '#!/bin/bash\necho "$*" >> "$HOME/osd"\n' > "$tmp/bin/qs"
chmod +x "$tmp/bin/qs"
for action in up down mute 72%; do scripts/desk volume "$action"; done
grep -Fxq 'set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+' "$HOME/actions"
grep -Fxq 'set-volume @DEFAULT_AUDIO_SINK@ 5%-' "$HOME/actions"
grep -Fxq 'set-mute @DEFAULT_AUDIO_SINK@ toggle' "$HOME/actions"
grep -Fxq 'set-volume @DEFAULT_AUDIO_SINK@ 72%' "$HOME/actions"
printf '#!/bin/bash\necho "BAT,backlight,20,40%%,50"\n' > "$tmp/bin/brightnessctl"
printf '#!/bin/bash\necho "*:Home:Test"\n' > "$tmp/bin/nmcli"
printf '#!/bin/bash\necho "Powered: yes"\n' > "$tmp/bin/bluetoothctl"
chmod +x "$tmp"/bin/{bluetoothctl,nmcli,brightnessctl}
scripts/desk brightness raise
scripts/desk brightness lower
[[ $(grep -c "call hybrid osd Brightness 40$" "$HOME/osd") == 2 ]]
[[ $(grep -c "call hybrid osd Muted 43$" "$HOME/osd") == 3 ]]
for cmd in powerprofilesctl swaync-client; do ln -s /usr/bin/false "$tmp/bin/$cmd"; done
scripts/desk state | jq -e '.volume==43 and .muted and .level==40 and .bt and .dark' >/dev/null
scripts/desk devices wifi | jq -e '.[0].name=="Home:Test" and .[0].active' >/dev/null
mkdir -p "$tmp/incomplete"
cp install.sh "$tmp/incomplete/"
if "$tmp/incomplete/install.sh" --apply >"$tmp/log" 2>&1; then exit 1; fi
grep -q 'config/hypr/hyprland.lua' "$tmp/log"
ln -sfn "$tmp/missing" "$HOME/.config/hypr/hyprland.lua"
./install.sh --apply >/dev/null
[[ $HOME/.config/hypr/hyprland.lua -ef config/hypr/hyprland.lua ]]
python3 tests/windows.py
lua tests/gestures.lua
lua tests/monitors.lua
python3 tests/timing.py
lua tests/expo.lua
./tests/hyprexpo.sh
if command -v g++ >/dev/null; then
  g++ -std=c++20 -Wall -Wextra -Ithird_party/hyprexpo/src tests/preview.cpp -o "$tmp/preview"
  "$tmp/preview"
fi
python3 tests/cursors.py
python3 tests/session.py
python3 tests/hardware.py
python3 tests/ui.py
python3 tests/viewers.py
python3 tests/media.py
python3 tests/v8.py
cat > "$tmp/bin/hyprlock" <<'STUB'
#!/bin/bash
[[ $1 == -c ]] && grep -q 'input-field {' "$2" || exit 1
echo "$2" > "$HOME/lock-path"
STUB
chmod +x "$tmp/bin/hyprlock"
scripts/desk lock
[[ -s $HOME/lock-path && ! -e $(cat "$HOME/lock-path") ]]
for app in alacritty firefox code thunar qs rofi; do
  printf '#!/bin/bash\necho "${0##*/} $*" >> "$HOME/launches"\n' > "$tmp/bin/$app"
  chmod +x "$tmp/bin/$app"
done
for app in terminal browser editor files; do
  scripts/desk open "$app"
  scripts/desk open "$app"
done
scripts/desk launcher
grep -Fq "rofi -show drun -theme $HOME/.config/rofi/launcher.rasi -show-icons -icon-theme Papirus-Dark" "$HOME/launches"
[[ $(grep -c '^alacritty ' "$HOME/launches") == 2 ]]
[[ $(grep -c '^firefox --new-window ' "$HOME/launches") == 2 ]]
[[ $(grep -c '^code --new-window' "$HOME/launches") == 2 ]]
[[ $(grep -c "^thunar $HOME" "$HOME/launches") == 2 ]]
for i in {1..30}; do scripts/desk clipboard; done
[[ $(grep -c 'call hybrid clipboard$' "$HOME/launches") == 30 ]]
scripts/desk control
scripts/desk control
cat > "$tmp/bin/qs" <<'STUB'
#!/bin/bash
case "${6:-}" in
  capture) echo opening ;;
  captureState) echo "$TEST_STATE" ;;
esac
STUB
printf '#!/bin/bash\necho called >> "$HOME/slurp"\necho "10,20 60x80"\n' > "$tmp/bin/slurp"
chmod +x "$tmp/bin/slurp"
cat > "$tmp/bin/hyprctl" <<'STUB'
#!/bin/bash
if [[ $2 == monitors ]]; then
  echo '[{"name":"test","width":120,"height":100,"x":0,"y":0,"scale":1,"activeWorkspace":{"id":1}}]'
else echo '[]'; fi
STUB
python3 -c 'from PIL import Image;import os;Image.new("RGB",(120,100),"pink").save(os.environ["HOME"]+"/frame.png")'
printf '#!/bin/bash\ncp "$HOME/frame.png" "${!#}"\n' > "$tmp/bin/grim"
chmod +x "$tmp/bin/hyprctl"
for state in ready cancelled; do TEST_STATE=$state scripts/desk capture; done
[[ ! -f $HOME/slurp ]]
TEST_STATE=opening scripts/desk capture
grep -qx called "$HOME/slurp"
TEST_STATE=failed scripts/desk capture
grep -qx called "$HOME/slurp"
python3 -c 'from PIL import Image;import os;assert Image.open(os.environ["HOME"]+"/copied").size==(60,80)'
rm "$tmp/bin/hyprctl"
printf '#!/bin/bash\nexit 1\n' > "$tmp/bin/wl-copy"
scripts/desk shot '0,0 10x10'
grep -q 'clipboard 1' "$tmp/hybrid-capture.last"
printf '#!/bin/bash\necho invalid > "$3"\n' > "$tmp/bin/grim"
if scripts/desk shot '0,0 10x10'; then exit 1; fi
grep -q 'grim 1' "$tmp/hybrid-capture.last"
[[ $(find "$HOME/Pictures/Screenshots" -type f | wc -l) == 4 ]]
[[ $(grep -c 'call hybrid control$' "$HOME/launches") == 2 ]]
[[ -L $HOME/.config/quickshell/shell.qml && -L $HOME/.config/quickshell/overview/WindowPreview.qml ]]
[[ -L $HOME/.config/quickshell/overview/ExpoTile.qml ]]
scripts/desk clock | grep -E "^[0-9]{1,2}:[0-9]{2}$" >/dev/null
grep -qx unrelated "$HOME/.zshrc"
python3 tests/desktop.py
echo OK
