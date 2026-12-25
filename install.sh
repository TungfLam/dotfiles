#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$(realpath "$0")")"
mode=${1:---dry-run}
case $mode in
  --packages)
    mapfile -t packages < <(tr -s '[:space:]' '\n' < packages.txt)
    exec sudo pacman -Syu --needed "${packages[@]}" ;;
  --dry-run|--apply) ;;
  *) echo 'install.sh [--dry-run|--packages|--apply]' >&2; exit 2 ;;
esac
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
  mkdir -p "$HOME/Pictures/Wallpapers"
  "$PWD/scripts/desk" theme
fi
