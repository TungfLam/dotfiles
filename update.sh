#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
[[ $(git rev-parse --show-toplevel) == "$PWD" ]]
git pull --ff-only
./tests/check.sh
./install.sh --apply
if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
  hyprctl reload
  hyprctl configerrors
  swaync-client -R || :
  swaync-client -rs || :
fi
