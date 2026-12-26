---
name: hyprland-desktop-design
description: Design, implement and verify the Hyprland Lua, Quickshell, Waybar and Hyprlock desktop in this dotfiles repo. Use for changes to workspace interaction, Quick Settings, Clipboard, visual hierarchy, motion or laptop telemetry.
---

# Hybrid desktop design

## Identify the interaction

Trace the key in `config/hypr/keys.lua` through `scripts/desk` to the owning QML surface or script. Read the current files and check the target Quickshell version. The development laptop and target Arch session may differ. Leave the host locale and Fcitx5 profile alone when changing interface text. Use English labels and short error messages.

Before adding a new interaction, inspect a matching upstream implementation. Record which behavior is relevant and check the runtime API before adapting it. Read external configs as examples. Keep any cloned references in a temporary directory and avoid running their installers.

- For spatial organization, inspect [GNOME window previews](https://gitlab.gnome.org/GNOME/gnome-shell/-/blob/main/js/ui/windowPreview.js), [workspace thumbnails](https://gitlab.gnome.org/GNOME/gnome-shell/-/blob/main/js/ui/workspaceThumbnail.js) and [Quickshell Overview](https://github.com/Shanu-Kumawat/quickshell-overview). Match surfaces through [HyprlandToplevel](https://quickshell.org/docs/v0.3.2/types/Quickshell.Hyprland/HyprlandToplevel/).
- For inline menus, compare [GNOME Quick Settings](https://gitlab.gnome.org/GNOME/gnome-shell/-/blob/main/js/ui/quickSettings.js) with the [Quickshell networking API](https://quickshell.org/docs/v0.3.2/types/Quickshell.Networking/Network/).
- For bar rhythm and updates, review [shine-muscatt](https://github.com/shine-muscatt/dotfiles) and the Waybar [clock](https://github.com/Alexays/Waybar/blob/master/src/modules/clock.cpp) and [network](https://github.com/Alexays/Waybar/blob/master/src/modules/network.cpp) modules.
- For history and favorites, review [Clipboard Indicator](https://github.com/Tudmotu/gnome-shell-extension-clipboard-indicator/blob/master/registry.js). Use synthetic clipboard data for every test.

## Preserve behavior while polishing

- Use Inter for UI and the Nerd Font for glyphs. Get adaptive colors from the existing palette. Keep readable text above 4.5 to 1 contrast on normal and hover surfaces.
- Prefer a visible selected state, restrained hover and 100–180 ms transitions. Keep hover targets stationary. Update values in place. Avoid rebuilding entire button grids during polling.
- Separate highlighted, active and drop-target workspaces. Retain the mouse grab on the source during a drag. Commit only after a valid hit. Use addresses for window identity, even with identical titles. Let the watcher apply the destination layout.
- Keep settings state warm. Toggle directly and disclose details adjacent to the source. Use the native network API for secrets. Keep expensive scans scoped to visible sections.
- Avoid waking sleeping GPUs. Keep CPU, memory, sensor and network updates at one second on the bar. Test both missing sensors and multiple devices.
- Treat pins as sensitive local copies. Compare full payloads when previews collide. Keep pin data out of Git, fixtures, command arguments and logs.

## Validate

1. Run `./tests/check.sh` with its isolated HOME. Exercise each new state transition, including failure and cancellation.
2. Run `python3 tests/render.py /tmp/hybrid-ui` with Qt 6. Inspect the rendered 1366×768 panels and the assertions for 1920×1080. Update repository previews intentionally with `python3 tests/render.py`. Retain tests for expanded menus and small screens.
3. Check `git diff --check`. Describe what used fixtures. On the target session check `hyprctl configerrors`, rapid toggle, keyboard-only navigation, drag to an empty workspace, duplicate windows, lock/unlock and real hardware services. Report any live checks that remain unverified.

## Wallpaper and terminal checks

Use the single-click grid and separate import action from GNOME Settings’ background chooser. Keep the active target visible and review the [Quickshell wallpaper grid](https://github.com/Sofyan77basDev/Wallpaper-Selector-for-Quickshell) for interaction ideas. Bind thumbnails to cached image URLs. Test a duplicate import, an invalid file, missing desktop image, failed Awww request and independent lock changes. Confirm a lock-only change leaves the terminal palette intact.

Use the Qt lock fixture to check clock bounds at both resolutions. Verify the actual lock with Super + L on Arch. Keep Alacritty’s Zsh isolation and test the two indexed Fastfetch colors in the generated TOML. Preserve the original Fastfetch file byte for byte.
