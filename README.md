# Hyprland for Arch Linux

A Hyprland desktop for Arch Linux with Waybar, Quickshell, wallpaper-based colors and a built-in workspace overview.

[Overview](previews/Overview.png) · [Quick Settings](previews/Control.png) · [Wallpapers](previews/Wallpapers.png)

## Install

Run as a regular user with Git and sudo on Arch Linux. Review the installer first. It upgrades system packages, installs dependencies from Arch, the AUR and pipx, and backs up replaced configuration files under `~/.local/state/hybrid/`.

```sh
git clone https://github.com/TungfLam/dotfiles.git
cd dotfiles
./install.sh --packages && ./install.sh --apply
```

Keep the folder in place and log into Hyprland. Press **Super** for the overview, **Super + Return** for a terminal and **Super + D** for the launcher. Run `./update.sh` to update.

## License

Original code in this project is licensed under MIT.

Some portions are derived from third-party projects
and remain subject to their respective licenses.

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)
for details.
