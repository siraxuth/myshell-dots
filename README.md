![Vela Shell — a curved dock on the laptop and an independent layout on the external display](docs/cover.svg)

# Vela Shell

A desktop shell for **Hyprland on Arch Linux and CachyOS**. Give each monitor its own layout, switch windows without leaving the screen, and keep everyday controls close to the pointer.

[Install](#install) · [Explore layouts, emoji and clipboard](docs/showcase.html) · [Keyboard shortcuts](#keyboard-shortcuts) · [Source and credits](#source-and-credits)

## Two screens, two jobs

Open **Settings → Dock** or run `vela dock`. Select a display to customize it. The first change copies your shared Dock preferences into a profile named after the output connector.

| On the laptop | On the external display |
| --- | --- |
| Curved bottom Dock with a clock and workspace buttons | Left taskbar and a floating Dock on the right |
| Show apps on this workspace | Show apps from all workspaces on this monitor |
| Battery, Wi-Fi, Bluetooth, volume and keyboard layout | Hide battery and media, keep the tray and keyboard layout |

Choose **Dock**, **Taskbar**, **Both** or **Neither**. Use **Shared defaults** for linked displays and **Use shared settings** to reset one profile. Dock blur is shared across outputs.

### A few things to try

- **Point at an app.** Pick a window by title and workspace number. The list stays on this monitor. Individual tabs inside a browser window are outside the window switcher.
- **Click EN or TH.** Switch to the next configured keyboard layout. The badge follows Hyprland layout changes. Hover for the full language name.
- **Hover over artwork.** Skip, pause or resume through MPRIS. Click the cover to raise the player. Browser players without Raise use window matching.
- **Open the tray.** Hover for app menus. Scroll or use the arrow when they overflow. Separate instances can share an app ID.
- **Touch the top edge.** Arrange dashboard cards, inspect resources or manage tasks. Change wallpaper in a separate searchable picker.
- **Capture a region.** A Rust helper prepares the desktop image. Use the editor to annotate it or the recorder to make a clip.

The cover and [interactive layout study](docs/showcase.html) illustrate the design. Open the downloaded HTML file locally to try edge placement, panel combinations and the language badge. It runs offline and does not change your desktop.

## Install

Start in a working Hyprland **Lua** session. Use a normal user account. A current Quickshell build with Hyprland Lua support, Qt 6.9 or later, **libcava** and **aubio** are required. The development machine uses `quickshell-git`. Install those separately if they are not available in your distribution repositories. The optional recorder uses `gpu-screen-recorder`.

```bash
git clone https://github.com/siraxuth/myshell-dots.git
cd myshell-dots
./install.sh --dry-run
./install.sh --packages
~/.local/bin/vela start
~/.local/bin/vela dock
```

- **Already have dependencies?** Run `./install.sh` without flags. Only `--packages` invokes sudo for [pacman packages](packages.txt). Ensure Git, a C++20 compiler, CMake, Ninja, Rust and Python with venv are available. The build downloads locked Cargo dependencies and Material Color Utilities into a private Python environment.
- **Want autostart and shortcuts?** Run `./install.sh --hyprland` to append `require("vela")` to an existing `~/.config/hypr/hyprland.lua`. Review [vela.lua](home/.config/hypr/vela.lua) for shortcut conflicts first. The flag combines with `--packages`. Without it, your main Hyprland file stays untouched.
- **Upgrading from another shell?** Disable its autostart before starting Vela. Keep your existing screen locker until you have verified locking and unlocking. Fresh installs leave boot locking off. The installer preserves an existing Vela service with boot locking enabled. It never changes system PAM or display manager configuration.
- **Already installed before the Updates page was added?** Run `git pull --ff-only` in your clean checkout, then run `./install.sh` once to register the installed revision and install the updater. Back up local code edits before this one-time full install. Future updates run from [Settings → Updates](#shell-updates).

The installer builds the native modules and Rust helper before deploying. It backs up replaced files under `~/.local/state/vela/backups/`, keeps existing preferences under `~/.config/rice/`, and installs the shell, settings and tools under `~/.config/quickshell/` and `~/.local/`. Use a standard home path without spaces. Build with `JOBS=1 ./install.sh` on low-memory machines.

### Shell updates

![Vela Settings showing the Updates page](docs/updates.png)

Open **Settings → Updates** or run `vela settings 25`. Choose **Check for updates** to fetch the public GitHub main branch into a private Git cache. The first check downloads repository history. Later checks reuse that cache. No change is installed by checking.

1. Read the illustrated highlights and commit summaries. **Review files** shows the paths that will change, including removals. Locally edited files appear separately.
2. **Install update → Confirm install** applies the exact revision you reviewed. The updater checks the files again before writing. It preserves existing preferences in `~/.config/rice/`, skips conflicting local files and backs up files it replaces or removes.
3. Reopen Settings after installation. Sign out and back in for new native libraries and compositor bindings. **Open last backup** opens the timestamped directory in `~/.local/state/vela/backups/`. Its manifest lists newly added files. An ordinary write failure restores the previous files automatically.

**Install updates daily** is opt-in. It enables a systemd user timer that installs code from this repository as your user, including build scripts for changed native components. It pauses on conflicts or if Vela cannot confirm the session is unlocked. Keep it off if you prefer to review changes. The updater never installs system packages. Fix missing build dependencies before trying again.

Use `vela-update status` for the cached preview, `vela-update check` to refresh it, or `journalctl --user -u vela-update.service` to diagnose scheduled runs. Your source checkout stays independent of the installed files.

For maintainers, add a dated JSON file under [docs/releases](docs/releases) with a short `title`, a `body` and an optional `image` path to a PNG under `docs/` up to 3 MB. Unannotated commits still appear as summaries.

### Launcher and desktop effects

Open the launcher above a joined Dock or beside a vertical Dock. Type at least two characters to search apps and local names together. Try `file:report` or `folder:Documents` to narrow the results. Enter or click opens the selection with the default app. Search uses `fd` under your home directory, skips hidden and ignored paths, node_modules and target directories, and returns up to 24 local matches.

Enable **Match screen border, Dock and Dashboard** under **Settings → Dock → Appearance and behavior** or **Dashboard → Look** to share the background color, blur and opacity across displays. **Shared opacity** at 70% leaves the desktop visible. Turn shared styling off to restore independent preferences.

With independent settings, **Settings → Dock → Launcher blur** applies per display. **Dashboard → Look → Blur** caps opacity at 82% while active. Lite and gaming overrides can disable effects. The desktop Visualizer uses libcava with the default audio output monitor through PulseAudio or PipeWire-Pulse.

### Vela Picker

![Vela Emoji and Clipboard interactive preview](docs/pickers.png)

Open [the offline showcase](docs/showcase.html) in a browser and scroll to **One picker, two shortcuts**. Try searching for `ยิ้ม` or filtering clipboard samples by color. All examples are built in.

One Rust/GTK4 process handles both floating panels. Search in Thai or English, pick a category and skin tone, or right-click an emoji to star it. **Keep open** copies each choice without changing focus. With it off, **Auto paste** sends Ctrl+V only if the original window regains focus. Shift+Enter copies only. Escape or the same shortcut closes the panel. Use arrows, scrolling or Page Up/Down to browse.

Clipboard history comes from `cliphist`. If your session has no history service, start `wl-paste --type text --watch cliphist store` and `wl-paste --type image --watch cliphist store` at login. This records clipboard contents to disk, including sensitive text. The picker reads history on demand and drops it on close.

Emoji data comes from [Unicode Emoji 17](https://unicode.org/Public/17.0.0/emoji/emoji-test.txt) and [CLDR 48 annotations](https://github.com/unicode-org/cldr/tree/release-48/common/annotations) under the [Unicode license](native/picker/LICENSE-Unicode).

### Keyboard shortcuts

**Super** is the Windows key. The first two tables cover the bindings installed by `./install.sh --hyprland`. The [extended desktop profile](#extended-desktop-profile) lists the additional bindings on the original workstation. Check `hyprctl binds` for the effective map on your machine.

#### Shell and pickers

| Keys | Action | Command |
| --- | --- | --- |
| Alt + Space | Toggle the launcher | `vela launcher` |
| Super + . | Search emoji | `vela-picker emoji` |
| Super + V | Search clipboard history | `vela-picker clipboard` |
| Super + Alt + D | Toggle the dashboard | `vela dashboard` |
| Super + Alt + M | Open Settings | `vela settings` |
| Super + Ctrl + W | Edit widgets on the focused display | `desktop-set edit on` |
| Super + Shift + W | Search wallpapers | `vela wallpaper` |
| Super + Shift + S | Open the capture overlay | `vela capture` |
| Super + Shift + R | Record a region | `vela record` |

Add `~/.local/bin` to your PATH for short commands. Configure languages such as `us,th` in Hyprland. The W and S shortcuts above use physical keycodes so they work with a Thai layout.

#### Workspaces on each display

| Keys | Action on the focused display |
| --- | --- |
| Super + Ctrl + Left / Right | Focus the previous / next workspace. Stop at the edge. |
| Super + Ctrl + Shift + Space | Move the window under the pointer to a new workspace immediately after this one and follow it. |
| Super + Ctrl + Shift + Left / Up | Take the active window to the preceding workspace. At the first slot, create one before it. |
| Super + Ctrl + Shift + Right / Down | Take the active window to the next workspace. At the last slot, create one after it. |

For example, start with **1 Browser · 2 Code · 3 Music · 4 Chat**. With a terminal beside your editor in Code, point at the terminal and press **Super + Ctrl + Shift + Space**. The Dock now shows **1 Browser · 2 Code · 3 Terminal · 4 Music · 5 Chat**. Music and Chat keep their relative order. The other display keeps its own numbering.

- Swipe horizontally with three fingers. The two workspaces track your fingers. Reverse the drag before releasing to cancel. A long swipe moves only one Dock slot. Swiping forward from the last slot creates a new blank workspace on that display.
- Click a Dock number to focus that slot. Scroll over the numbers to step through the same display.
- Shift + arrows move the focused window. The Space shortcut does nothing over empty desktop space. Hyprland normally removes an empty workspace after you leave it, so moving its last window can keep the total count unchanged. Special workspaces are excluded.
- The numbers are local positions. Hyprland uses global IDs internally. Vela keeps the order across configuration reloads during the current login session. Inspect it with `cat "$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/vela-order"` after the first insertion.
- Click a pinned icon to cycle through windows here or launch the app here. Hover to choose a specific window elsewhere on this display. Middle-click requests another launch. Single-instance apps may raise their existing window. Right-click an app with a desktop entry to pin or unpin it.

**Live swipe preview.** The [Vela Swipe helper](home/.local/bin/vela-swipe-start) builds a user-local plugin for the running Hyprland commit at login. It needs matching Hyprland development headers, a C++26 compiler, pkg-config and Lua development files. Tested on Hyprland 0.57.2. Remove any other three-finger horizontal workspace gesture before loading the Vela Lua include. Run `~/.local/bin/vela-swipe-start` to load it in a current session and check `hyprctl plugin list`. If the module is unavailable, the gesture still changes one workspace on release without the live preview.

#### Inside the shell

| Panel | Keys or gesture | Action |
| --- | --- | --- |
| Launcher | Type, then Enter | Search and open the selected result |
| Launcher | Tab, Ctrl + J or Ctrl + N | Next result |
| Launcher | Shift + Tab, Ctrl + K or Ctrl + P | Previous result |
| Emoji and clipboard | Up / Down, Page Up / Down | Move by row or page |
| Emoji and clipboard | Left / Right | Move between items when the search field is empty |
| Emoji and clipboard | Enter / Shift + Enter | Choose / copy without auto-paste |
| Emoji and clipboard | Esc or the opening shortcut | Close the picker |
| Emoji | Right-click | Toggle a favorite |
| Widget editor | Drag body / corner | Move / resize the widget |
| Widget editor | Arrows / Shift + arrows | Move the selected widget by 1 / 10 pixels |
| Widget editor | Delete or Backspace | Remove the selected widget |
| Widget editor | Esc | Deselect, then press again to finish |
| Widget editor | Enter or Done | Finish editing |
| Capture | Esc | Cancel |

In **Settings → Widgets**, choose **Shared** for one layout or **Separate** for independent layouts. Choose the display before changing widgets in Settings. The editor header shows the output name and lets you switch modes. The first separate layout keeps the existing widgets on the first display. Other displays start empty. Switching back restores saved layouts. Notes and tasks share their underlying content.

#### Extended desktop profile

These additional shortcuts belong to the original Hyprland configuration. The installer leaves your existing application choices and window bindings in place. Some actions require external programs or local scripts. In this profile **Super + Shift + R** records the full screen and **Super + Alt + D** is not assigned. Use **Super + K** or **Super + M** for the dashboard.

| Desktop and apps | Action |
| --- | --- |
| Tap Super, Alt + Space or Super + Ctrl + S | Launcher |
| Super + U, Super + Ctrl + I or Super + Alt + M | Settings |
| Super + K / Super + M | Dashboard |
| Ctrl + Alt + Esc / Ctrl + Shift + Esc | Performance dashboard |
| Super + N / Ctrl + Alt + C | Notification center / clear notifications |
| Super + Space | Next keyboard layout |
| Super + T / W / E | Foot terminal / Zen browser / Thunar |
| Super + Alt + E | Nemo |
| Super + G / D / R | GitHub Desktop / Discord / calendar |
| Super + Shift + I / F | Instagram / Facebook web app |
| Ctrl + Alt + V | Audio mixer |
| Super + Alt + T | Map the Veikk tablet to a display |
| Super + Alt + V / Super + Shift + . | Alternate clipboard menu / Smile emoji picker |
| Ctrl + Alt + Delete | Session menu |
| Super + L or Super + Alt + L | Lock |
| Super + Shift + L | Suspend, then hibernate |
| Super + Ctrl + Shift + R / Super + Ctrl + Alt + R | Stop / restart the desktop shell |

| Windows and navigation | Action |
| --- | --- |
| Super + Q / P | Close / pin the active window |
| Super + F / Super + Alt + F | Fullscreen / maximize |
| Super + Alt + Space | Toggle floating |
| Super + J | Toggle split direction |
| Super + comma / Super + Shift + comma | Toggle group / toggle group lock |
| Super + Tab / Shift + Alt + Tab | Overview / cycle backward |
| Ctrl + Alt + Tab / Ctrl + Shift + Alt + Tab | Next / previous group member |
| Super + arrows / Super + Shift + arrows | Focus / move in a direction |
| Super + Alt + arrows | Resize by 10 pixels |
| Super + Shift + minus / equals | Decrease / increase height |
| Super + left drag / right drag | Move / resize a window |
| Super + X with pointer movement | Resize |
| Super + Ctrl + Backslash / Super + Alt + Backslash | Center window / picture-in-picture |
| Super + digit or Super + Ctrl + digit | Focus global workspace ID 1–10. Zero selects 10. |
| Super + Shift + digit or Super + Alt + digit, optionally with Ctrl | Move to the global workspace ID |
| Super + Page Up / Page Down or Super + wheel | Step through Hyprland workspaces in compositor order |
| Super + Alt + Page Up / Page Down or Super + Alt + wheel | Move a window in compositor order |
| Super + Ctrl + N | Move to a new workspace after the highest global ID |
| Super + S / Super + Alt + S | Toggle the magic workspace / send a window there |
| Super + I | Toggle Infinite Desktop |

In **Infinite Desktop**, use **Super + Ctrl + arrows** to center the nearest window, **Super + Alt + arrows** or **Super + Alt + pointer movement** to pan, **Super + wheel** to pan vertically and **Super + Shift + wheel** to pan horizontally. **Ctrl + wheel** zooms and **Super + Alt + 0** resets zoom. A four-finger swipe pans and a pinch zooms. Press **Super + I** again to restore normal navigation.

| Capture, zoom and media | Action |
| --- | --- |
| Print Screen or Super + Print Screen | Screenshot menu |
| Super + Shift + Alt + S / Super + Shift + T | Alternate screenshot tool / OCR |
| Super + Shift + C | Pick and copy a color |
| Super + Shift + R | Full-screen recording in this profile |
| Super + Alt + R, Ctrl + Alt + R or Super + Shift + Alt + R | Alternate recording script |
| Alt + 1 | Zoom and annotate |
| Super + minus / equals, Ctrl + Alt + 0 | Zoom out / in, reset zoom |
| Super + Shift + M or audio mute key | Toggle output mute |
| Volume up / down | Unmute and adjust volume in 10% steps |
| Microphone mute key | Toggle microphone mute |
| Brightness up / down | Adjust display brightness |
| Super + Ctrl + Space or media play / pause | Toggle playback |
| Super + Ctrl + minus / equals or previous / next media key | Previous / next track |
| Media stop | Stop playback |

### App notifications

![Two alerts inside the curved screen frame](docs/notification-stack.png)

In **Settings → Notifications → Popup shape**, choose **Curve** for a shared outer frame. It follows the tint and opacity of the display edge. The frame opens first, then cards fade in. Dismissing one card leaves the remaining alerts attached. Use **Edge** for a straight connection or **Float** for separate popups. Fullscreen switches to floating automatically. Lite mode skips the extra entrance animation.

Open **Settings → Notifications → App notifications**. Select **Pop-up**, **Center** (silent history) or **Off** for Instagram and Liney. Add other applications using the exact name they send to SwayNC. The per-app sound switch controls Vela’s chime. Apps that play their own sounds have separate controls.

**Send test** exercises local desktop delivery. **Refresh** shows the last time SwayNC received a notification from the app separately from tests and backup alerts. Vela stores timestamps only for these diagnostics. The notification center retains its own history.

- Keep Instagram open in Brave for the optional unread backup. An increase in a leading count like `(2)` in the Instagram window title triggers a generic alert after a short delay. A recent native alert suppresses the backup. For native push, check Brave’s site permission, push messaging and Instagram’s notification preferences.
- Liney skips the open conversation while it has focus. Enable desktop notifications in Liney and switch to another window to check for incoming messages.
- If both tests are silent, check Do Not Disturb and the inhibition status at the top of the section.

### Troubleshooting and rollback

Run `vela status` and `journalctl --user -u rice-desktop.service -b -n 60`. For missing imports, rebuild after upgrading Qt and check that the native libraries are installed in `~/.local/share/shadow-shell/native/qml`. For rollback, remove the Lua include, stop the service from an unlocked desktop, restore the matching backup paths under your home directory, then run `systemctl --user daemon-reload`. Backups contain replaced files only.

## Source and credits

Vela ships its own desktop, settings, helpers and [native build](native). Legacy `rice-*` command names and the `Shadow` QML namespace are retained for compatibility. No separate Caelestia shell or CLI is required.

The ported interface and Qt backend derive from [Caelestia Shell](https://github.com/caelestia-dots/shell) v2.5.0 under [GPL-3.0-only](LICENSE). See [native provenance](native/UPSTREAM.md). The desktop also incorporates [DarkShadowShell](https://github.com/shadowww-dev/DarkShadowShell) under its [MIT license](LICENSE.DarkShadowShell). Bundled assets and MacShell components retain their respective notices. Vela's combined shell sources are distributed under GPL-3.0-only.
