#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$(realpath "$0")")"
mode=${1:---dry-run}
case $mode in
  --sddm) exec scripts/sddm-theme install ;;
  --remove-sddm) exec scripts/sddm-theme remove ;;
  --packages)
    mapfile -t packages < <(tr -s '[:space:]' '\n' < packages.txt)
    exec sudo pacman -Syu --needed "${packages[@]}" ;;
  --clock)
    if command -v tty-clock >/dev/null; then exit 0; fi
    helper=$(command -v yay || command -v paru || :)
    [[ -n $helper ]] || { echo 'Install yay or paru for tty-clock' >&2; exit 1; }
    exec "$helper" -S --needed tty-clock ;;
  --extras)
    helper=$(command -v yay || command -v paru || :)
    if [[ -z $helper ]]; then echo 'Cần yay hoặc paru cho tty-clock' >&2; exit 1; fi
    mapfile -t aur < packages-aur.txt
    "$helper" -S --needed "${aur[@]}"
    while read -r pkg; do pipx install "$pkg"; done < packages-pipx.txt
    exit ;;
  --dry-run|--apply) ;;
  *) echo 'install.sh [--dry-run|--packages|--clock|--extras|--sddm|--remove-sddm|--apply]' >&2; exit 2 ;;
esac
required=(config/hypr/{hyprland.lua,keys.lua,hosts/default.lua})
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
  mkdir -p "$HOME/Pictures/Wallpapers"
  if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    "$PWD/scripts/desk" walls restore || "$PWD/scripts/desk" walls init
  else
    "$PWD/scripts/desk" walls init
  fi
  if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    "$PWD/scripts/desk" shell >/dev/null 2>&1 &
    hyprctl reload
    errors=$(hyprctl configerrors)
    if [[ -n $errors ]]; then
      printf '%s\n' "$errors" >&2
      exit 1
    fi
  fi
fi
