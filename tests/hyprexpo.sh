#!/usr/bin/env bash
# Isolate the loader from the real session, compiler and package database.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export PATH="$tmp:$PATH" XDG_CACHE_HOME="$tmp/cache" HYPRLAND_INSTANCE_SIGNATURE=demo
export FIXTURE="$tmp" COMMIT=11cbc6c577b84ffb1edf4df3fc5b6128c3ae6947
mkdir -p "$tmp/hyprland/src"
printf '#define GIT_COMMIT_HASH "%s"\n' "$COMMIT" > "$tmp/hyprland/src/version.h"
cat > "$tmp/pkg-config" <<'MOCK'
#!/bin/bash
case "$1" in
    --modversion) echo "${VERSION:-0.57.2}" ;;
    --variable=prefix) echo "$FIXTURE" ;;
    --exists) exit 0 ;;
    *) exit 1 ;;
esac
MOCK
cat > "$tmp/make" <<'MOCK'
#!/bin/bash
set -eu
cd "${!#}"
test -s src/main.cpp
mkdir build
echo fixture > build/hyprexpo.so
echo build >> "$FIXTURE/events"
MOCK
cat > "$tmp/hyprctl" <<'MOCK'
#!/bin/bash
case "$*" in
    '-j version') printf '{"commit":"%s"}' "$COMMIT" ;;
    '-j plugin list') echo "${LOADED:-[]}" ;;
    'plugin load '*) test -s "$3" || exit 1; echo load >> "$FIXTURE/events"; echo ok ;;
    *) exit 1 ;;
esac
MOCK
chmod +x "$tmp"/{pkg-config,make,hyprctl}
if scripts/hyprexpo load; then exit 1; fi
HYPRLAND_INSTANCE_SIGNATURE= scripts/hyprexpo build >/dev/null
scripts/hyprexpo load
LOADED='[{"name":"hyprexpo"}]' scripts/hyprexpo build
if COMMIT=mismatch scripts/hyprexpo load; then exit 1; fi
if VERSION=0.58.0 scripts/hyprexpo build; then exit 1; fi
[[ $(cat "$tmp/events") == $'build\nload' ]]
