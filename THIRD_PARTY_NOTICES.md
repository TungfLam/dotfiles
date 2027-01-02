# Third-party notices

## HyprExpo

[HyprExpo](https://github.com/sandwichfarm/hyprexpo) by sandwich.farm and contributors
continues the original Hypr Development plugin. This distribution includes the
C++ sources in [third_party/hyprexpo/src](third_party/hyprexpo/src) from
[revision 02eae16f85e1cbd6d37617f2bf84bdf1d19d3742](https://github.com/sandwichfarm/hyprexpo/tree/02eae16f85e1cbd6d37617f2bf84bdf1d19d3742)
(version v0.57.2+1).

The local build rules are adapted from the upstream Makefile. The grid tracks
the last hovered workspace for keyboard confirmation and uses Hyprland's
zoomFactor animation for grid transitions. The Lua bindings use
the plugin's documented keyboard and gesture interfaces.

The bundled code and its modifications retain the
[BSD 3-Clause license](third_party/hyprexpo/LICENSE). Include the following
notice with distributions of the plugin in source or binary form.

```text
BSD 3-Clause License

Copyright (c) 2023, Hypr Development

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice, this
   list of conditions and the following disclaimer.

2. Redistributions in binary form must reproduce the above copyright notice,
   this list of conditions and the following disclaimer in the documentation
   and/or other materials provided with the distribution.

3. Neither the name of the copyright holder nor the names of its
   contributors may be used to endorse or promote products derived from
   this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

```

## Hardware and session design references

The hardware and session integrations are original implementations. The
following projects informed their behavior and API usage.

- [Fastfetch](https://github.com/fastfetch-cli/fastfetch/blob/dev/src/detection/gpu/gpu_linux.c)
  (MIT) for DRM discovery and AMD APU telemetry.
- [Omarchy](https://github.com/basecamp/omarchy/blob/master/install/preflight/guard.sh)
  (MIT) for installer checks and automatic display scaling.
- [UWSM](https://github.com/Vladimir-csp/uwsm) (MIT) for session lifetimes.
- [Waybar](https://github.com/Alexays/Waybar) (MIT) for network and device
  events, output-specific custom modules and continuous JSON streams.
- [brightnessctl](https://github.com/Hummer12007/brightnessctl) for
  device-class selection and [ddcutil](https://www.ddcutil.com/command_getvcp/)
  for optional external display controls. These are invoked as commands.

## Wallpaper provenance

The five JPEGs in `assets/wallpapers` have no source or redistribution
license recorded in this checkout. Their embedded comments identify the JPEG
encoder only. The project's MIT license covers original code. Verify permission
or replace the images with cleared assets before redistributing them.
