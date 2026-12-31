# Demo assets

Recorded dock and top-panel behavior used by the public README. The recordings
show this repository running in a real KDE Plasma Wayland session; they are a
record of the recorded environment, not a compatibility claim for another one.

## PunchiSound presets

The [seven-second WebM](punchisound-presets.webm) shows the preset dropdown
opening, scrolling and closing in the Spanish interface. The list shows up
to five rows at a time. The [animated WebP](punchisound-presets.webp) is the
inline preview used by all four READMEs.

Both files show only the 688 × 246 equalizer area. The VP9 clip runs at
24 fps and the preview at 12 fps. Neither contains audio. The volume shown
is the setting during the recording, not a recommended listening level.

## 2026-12-15 recordings

Two 1920x1080, 60 fps VP9 captures recorded on 2026-12-15 with Spectacle on
Fedora 45 (`plasmashell 6.8.4`, `kwin 6.8.4`, Qt 6.11.2, Quickshell 0.2.1 on
Wayland): a 220.5 s walkthrough of the top panel, Clock Balloon, Control Centre
and updated PunchiMenu (12.1 MB), and a 12.4 s dock sweep showing magnification
with live in-dock window previews (0.91 MB).

Each published clip is encoded straight from the WebM with ffmpeg's
`libwebp_anim`, one pass without audio:

```bash
# Dock wave + live in-dock window previews: pointer sweep along the dock.
ffmpeg -ss 3.5 -to 9.5 -i dock-preview-2026-12-15.webm \
  -vf "fps=20,crop=1280:300:320:780,scale=960:225:flags=lanczos" \
  -c:v libwebp_anim -lossless 0 -q:v 76 -compression_level 5 -loop 0 -an \
  assets/demo/dock-magnification.webp

# Top panel center pill + Clock Balloon Media tab with live PipeWire spectrum.
ffmpeg -ss 172.0 -to 181.0 -i top-panel-2026-12-15.webm \
  -vf "fps=16,crop=960:340:480:0" \
  -c:v libwebp_anim -lossless 0 -q:v 76 -compression_level 5 -loop 0 -an \
  assets/demo/top-panel-media.webp

# Updated fullscreen PunchiMenu: opening, scrolling and live search filtering.
ffmpeg -ss 131.5 -to 141.5 -i top-panel-2026-12-15.webm \
  -vf "fps=12,scale=960:540:flags=lanczos" \
  -c:v libwebp_anim -lossless 0 -q:v 74 -compression_level 5 -loop 0 -an \
  assets/demo/menu-overview.webp
```

The `dock-magnification` and `menu-overview` clips replace the earlier
2026-11-11 and 2026-11-13 takes.

## 2026-11-13 recording

A 1920x1080, 60 fps VP9 recording of 38.3 s and 4.4 MB was captured on
2026-11-13 on Fedora 44 (`plasmashell 6.8.2`, `kwin 6.8.2`, Qt 6.11.2,
KDE Frameworks 6.31.0, Quickshell 0.2.1 on Wayland). It still provides the
PunchiMenu dock-icon balloon clip:

```bash
# PunchiMenu dock-icon balloon: the app list, a scrolled pointer and the actions.
ffmpeg -ss 18.5 -to 26.5 -i recording-2026-11-13.webm \
  -vf "fps=12,crop=720:1000:420:80" \
  -c:v libwebp_anim -lossless 0 -q:v 74 -compression_level 5 -loop 0 -an \
  assets/demo/punchimenu-context.webp
```

## 2026-11-11 recording

A 1920x1080, 60 fps VP9 recording of 92 s and 7.1 MB was captured on 2026-11-11
in the same Fedora 44 / Plasma 6.8.2 / KWin 6.8.2 session. It still provides the
folder container presentation clip (`container-views.webp`).

Keep the source recordings outside the repository: a 7–13 MB WebM would be
downloaded by every clone forever. Publish only the encoded WebP, keep each
clip between roughly 0.3 and 2 MB, and prefer animated WebP over GIF, which is
several times heavier for the same motion. GitHub does not render an image
above 10 MB.

Do not scale a full 1080p frame to 854x480: it saves almost nothing and makes
the application labels unreadable. Use 960 px wide, which is what the README
displays, and crop to the surface the clip is about.

## `dock-magnification.webp`

The pointer moving along the dock, magnifying neighboring icons and expanding
single-window launchers into live in-dock previews with a close button.
960x225, 105 frames, 6.0 s at 20 fps, 0.43 MB. Re-encoded from the 2026-12-15
Fedora 45 capture; the crop keeps the dock strip plus the space its previews
and enlargement need, excluding the recorder's notification and tray indicator.
The dock uses the maintainer's launcher set, not the first-run defaults.

## `top-panel-media.webp`

The top panel's centered clock/weather/CPU/audio pill and the Clock Balloon
**Media** tab with live PipeWire audio spectrum bars, wavy playback progress
and transport controls. 960x340, 137 frames, 9.0 s at 16 fps, 0.55 MB. Encoded
from the 2026-12-15 Fedora 45 capture at native 1:1 pixels, cropped to the
center bar and popup so the recorder's right-edge tray dot stays outside the
frame.

## `menu-overview.webp`

The fullscreen PunchiMenu opening with the Fedora 45 header, scrolling through
application rows and filtering with live search. 960x540, 103 frames, 10.0 s at
12 fps, 1.08 MB. Re-encoded from the 2026-12-15 Fedora 45 capture; the
application set is the maintainer's.

## `punchimenu-context.webp`

The balloon opened by right-clicking the leading PunchiMenu dock icon: the
installed applications sorted by name, then **Remove from Dock**, **Show
PunchiMenu** and **Configure PunchiDock**. 720x1000, 90 frames, 7.5 s at 12 fps,
0.88 MB. From the 2026-11-13 Fedora 44 recording; the crop keeps the balloon
and the left dock, and the application set is the maintainer's.

## `container-views.webp`

The Home container changing presentation: **Detail** with its check mark in the
**View content as** menu, then **Grid**, then **Fan**. A continuous 15.6 s take
from the 2026-11-11 Fedora 44 recording, 960x686, 139 frames at 10 fps, 0.64 MB,
cropped to the balloon and the dock it hangs from.

`List` does not appear for a folder container in this recording; the only list
shown is the recent-applications container. Re-record that step before claiming
all four presentations in one clip.

```bash
ffmpeg -ss 13.0 -to 28.6 -i recording.webm \
  -vf "fps=10,crop=980:700:540:330,scale=960:-1:flags=lanczos" \
  -c:v libwebp_anim -lossless 0 -q:v 74 -compression_level 5 -loop 0 -an \
  assets/demo/container-views.webp
```

The crop is the union of every state in the take, so the balloon never leaves
the frame while it moves between its Grid, Fan and menu positions.
