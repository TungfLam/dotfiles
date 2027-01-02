#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$(realpath "$0")")"
mode=${1:---dry-run}
case $mode in
  --sddm) exec scripts/sddm-theme install ;;
  --remove-sddm) exec scripts/sddm-theme remove ;;
  --packages) exec scripts/packages ;;
  --dry-run|--apply) ;;
  *) echo 'install.sh [--dry-run|--packages|--sddm|--remove-sddm|--apply]' >&2; exit 2 ;;
esac
required=(config/hypr/{hyprland.lua,keys.lua,gestures.lua,animations.lua,hosts/default.lua})
for file in "${required[@]}"; do
  if [[ ! -f $file || ! -r $file || ! -s $file ]]; then
    echo "Thiếu hoặc không đọc được $PWD/$file. Kiểm tra bản dotfiles trước khi áp dụng." >&2
    exit 1
  fi
done
backup="$HOME/.local/state/hybrid/backup-$(date +%Y%m%d-%H%M%S)-$$"
link() {
  local src="$1" dst="$HOME/$2"
  [[ $src == /* ]] || src="$PWD/$1"
  [[ $(readlink "$dst" || :) != "$src" ]] || return 0
  printf '%s -> %s\n' "$dst" "$src"
  [[ $mode == --apply ]] || return 0
  mkdir -p "$(dirname "$dst")"
  if [[ -e $dst || -L $dst ]]; then
    mkdir -p "$(dirname "$backup/$2")"
    mv -- "$dst" "$backup/$2"
    echo "Backup: $backup/$2"
  fi
  ln -sT "$src" "$dst"
}
# Retire only symlinks created by the previous flat Quickshell layout.
for name in Clipboard Capture Control Overview PopupFrame UiButton UiText; do
  old=".config/quickshell/$name.qml"
  if [[ $(readlink "$HOME/$old" || :) == "$PWD/${old#.}" && ! -e ${old#.} ]]; then
    echo "Retire: $old"
    if [[ $mode == --apply ]]; then unlink "$HOME/$old"; fi
  fi
done
if [[ $mode == --apply ]]; then
  if [[ -z ${XDG_RUNTIME_DIR:-} || ! -O $XDG_RUNTIME_DIR ]]; then
    echo 'Missing login runtime. Log in directly through a TTY or display manager before starting Hyprland.' >&2
    [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] || exit 1
  fi
  cursor=$(python3 lib/cursors.py)
  link "$cursor" .local/share/icons/HybridMist
else
  echo "Build HybridMist in ~/.local/share/icons"
fi
link scripts/desk .local/bin/desk
while IFS= read -r -d '' file; do
  case $file in
    config/waypaper/*|config/fcitx5/*)
      if [[ ! -e $HOME/.$file && ! -L $HOME/.$file ]]; then
        echo "Seed: $file"
        if [[ $mode == --apply ]]; then install -Dm644 "$file" "$HOME/.$file"; fi
      fi
      continue ;;
  esac
  link "$file" ".${file}"
done < <(find config -type f -print0)
link "$HOME/.cache/hybrid/gtk.ini" .config/gtk-3.0/settings.ini
if [[ $mode == --apply ]]; then
  for file in "${required[@]}"; do
    dst="$HOME/.$file"
    if [[ ! -r $dst || ! -s $dst || ! $dst -ef $file ]]; then
      echo "Không thể xác minh $dst. Giữ nguyên phiên Hyprland." >&2
      exit 1
    fi
  done
  if ! scripts/hyprexpo build; then
    echo "Bundled HyprExpo unavailable. Super will use the Quickshell grid."
  fi
  mkdir -p "$HOME/Pictures/Wallpapers"
  XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share" python3 lib/viewer.py install
  if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    "$PWD/scripts/desk" walls restore || "$PWD/scripts/desk" walls init
  else
    "$PWD/scripts/desk" walls init
  fi
  if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    "$PWD/scripts/desk" shell >/dev/null 2>&1 &
    hyprctl reload
    "$PWD/scripts/desk" restore-hidden
    hyprctl setcursor HybridMist 24 || echo 'Cursor will update on next login' >&2
    errors=$(hyprctl configerrors)
    if [[ -n $errors ]]; then
      printf '%s\n' "$errors" >&2
      exit 1
    fi
  fi
fi
