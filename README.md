# omarchy-dots

Public pack of **portable** Omarchy desktop config. Another machine clones this repo and applies it.

This file is the apply playbook. An AI on the destination machine should read **this README** and run `./apply.sh`. Do not invent a different copy. Do not rsync `$HOME`.

Appearance, shortcuts, and bar layout. Plugins and the tablet driver stay on the machine that owns them. The driver is **agentic-OpenTabletDriver** (`~/Projects/agentic-OpenTabletDriver`, `FirstIntegral/agentic-OpenTabletDriver`), not the stock OpenTabletDriver package.

## For the applying AI

You are on the **destination** Omarchy box. This is a config pack, not a software project to extend. There is no `session_compact.md`. Do not invent session state. Do not run `create_project` here.

### Hard rules

- Do **not** copy `hypr/monitors.lua` onto this machine. It is not in the pack. Layout, scale, and named outputs stay local (`Super+Space` → Setup → Monitors, or edit `~/.config/hypr/monitors.lua` for **this** hardware). The one exception: apply and sync set the **catch-all** rule's `mode` (`output = ""`) to `source.json` `monitor_mode` (currently `highrr`, each monitor's highest refresh rate).
- Do **not** write `/usr/share/omarchy/` (package-owned; next `omarchy update` wipes it).
- Do **not** rsync or copy all of `~/.config` or `$HOME`.
- Do **not** copy `~/.config/opencode/opencode.jsonc`, `cli.json`, `tui.json`, `service.json`, or `plugins/`. The pack installs `opencode/themes/system-glass.json` and pins the theme name. It also sets the shared background service to `disabled` true. `service.json` stays on the machine because it holds a password. Other OpenCode keys stay on the machine.
- Do **not** run `omarchy refresh`, `omarchy refresh hyprland`, `omarchy refresh shell`, or `omarchy reinstall configs`. Those reset to stock.
- Do **not** invent a copy. `./apply.sh` is the only mutation path.
- Do **not** hand-write `~/.config/omarchy/shell.json`. The bar layout ships in the pack (`omarchy/shell.json`) and lands only via `./apply.sh`.
- Do **not** write `~/.config/omarchy/plugins/`. Plugins (Vigil, tray, …) are not this pack.
- Do **not** write `~/.config/OpenTabletDriver/` and do **not** install or enable the stock `opentabletdriver` package. The pen is `~/Projects/agentic-OpenTabletDriver`. The fork still uses that XDG config dir and the `opentabletdriver` user unit. This pack does not install either.
- Do **not** `omarchy plugin add` / `enable` / `remove`.
- Do **not** force-push `main`.
- Do **not** `curl | sh`.
- Do **not** skip the dry-run unless the human said to apply immediately.

### Prerequisites

1. This machine is Omarchy. Prefer **4.6.0-1** `stable` (see `source.json`). Run `omarchy update` first if behind. Cross-major (3.x onto 4.x or the reverse) is unsupported — stop and say so.
2. Network. Theme/font set talks to the local omarchy CLI only.
3. Companion that is **not** this pack: agents brain is `git@github.com:FirstIntegral/1config.git` → clone to `~/.agents` → `bash ~/.agents/setup.sh`. Do that only if the human wants agents on this box too.

### Apply

```bash
gh repo clone FirstIntegral/omarchy-dots ~/Projects/omarchy-dots
cd ~/Projects/omarchy-dots

./apply.sh --dry-run
./apply.sh
```

`apply.sh` will:

1. Refuse root, refuse missing `omarchy`, refuse if `hypr/monitors.lua` is in the pack.
2. Warn on Omarchy version mismatch vs `source.json`. Same major 4.x continues; other majors abort.
3. Copy overwritten files to `~/.config/omarchy-dots-backup.<timestamp>/`.
4. Install the files in the table below. Never touches plugins or agentic-OpenTabletDriver (including `~/.config/OpenTabletDriver/`).
5. Back up `~/.config/hypr/monitors.lua`, then set the `mode` of each active catch-all rule (`hl.monitor({ output = "", … })`) to `source.json` `monitor_mode` (currently `highrr`). Nothing else in that file changes. Rules for a named output (`DP-1`, `eDP-1`, …) are left alone, so one display can still be pinned by hand. No catch-all rule, or no file: a note, no write.
6. `OMARCHY_THEME_SKIP_BACKGROUND=1 omarchy theme set` of the theme named in `source.json` (currently **Starship**) and `omarchy font set` of the font named there (currently JetBrainsMono Nerd Font). Theme set normally **rotates** the wallpaper; the skip stops that. If the live background's filename is not the one in `source.json`, apply then runs `omarchy theme bg set` on the resolved file. A missing custom theme is copied from `~/Projects/starship-theme` when that checkout exists. Apply does not clone it, and it does not fall back to another theme.
7. `hyprctl reload` (if Hyprland is running) then `hyprctl configerrors`.

### Boot sync

`sync.sh` runs at every login from the 1config boot dashboard (also safe to run by hand):

```bash
bash ~/Projects/omarchy-dots/sync.sh
```

It fetches `origin/main` (validated remote, BatchMode, ff-only), pulls if behind, then re-execs itself and drift-checks pack files against live targets. The re-exec matters: bash keeps reading the script file it already opened, so a pull that changes `sync.sh` would otherwise finish the login on the old drift list. Drift is classified per file, using a machine-local state file at `~/.local/state/omarchy-dots/sync-state`:

- **missing / incoming** (pack moved, live untouched, or first run) → runs `./apply.sh`
- **local edit** (pack unchanged, live edited) or **both changed** → the pack still wins. `./apply.sh` replaces those live files. Each overwritten file is backed up under `~/.config/omarchy-dots-backup.<timestamp>/` first.

The default agent (`omarchy/defaults/agent`) counts only where that agent is installed (`omarchy-default-agent --installed`). Elsewhere apply and sync print a note, leave `~/.config/omarchy/defaults/agent` as it is, and do not call it drift. Once the agent is installed, the next login sets it.

Wallpaper-only drift does **not** run apply (that would theme-set); it re-pins with `omarchy theme bg set`. The OpenCode theme name, the OpenCode shared-service flag, the catch-all monitor mode, region formats, and power profiles are pins too: sync fixes them without apply. A monitor pin first copies `monitors.lua` to `~/.config/omarchy-dots-backup.<timestamp>/hypr/`. A live file that also differs does not take that shortcut. The pack repo itself is never pulled over local commits, a dirty tree, or a divergence.

Login also runs `repin-wallpaper` from `post-boot` (about two seconds after Hyprland starts) and again after every `theme set` of the packed theme. That re-pin does not need GitHub. It no-ops when the pinned file cannot be resolved, and when the live background already has that filename.

Login also runs `heal-keyring` from `post-boot`: if the Secret Service default keyring is broken (unreadable files squatting the `Default` name — the "Choose password for new keyring" loop in Electron apps), it parks the unreadable files, writes a fresh unencrypted default keyring, and restarts the keyring daemon in place. No-op when healthy.

Exit codes: `0` in sync / applied · `1` fetch failed · `2` local commits ahead (nothing applied) · `3` dirty repo (nothing pulled, and nothing applied over live files) · `4` divergence/apply failed. Exit `5` is retired: a drifted live file is replaced by the pack.

### After apply

1. Monitors already run at their highest refresh rate (`highrr`). Set layout or scale on **this** machine if needed. Do not copy another box's `monitors.lua`. `highrr` ranks refresh rate first: a dual-mode display (say 4K@240 and 1080p@480) drops to the lower resolution. Pin that output by name in `monitors.lua` to keep the higher one.
2. Fingerprint reader? `omarchy setup security fingerprint` — do not copy PAM files.
3. Confirm: `omarchy theme current`, `hyprctl configerrors`. Plugins are unchanged.

## What lands

| Pack path | Lands at |
|-----------|----------|
| `hypr/bindings.lua` | `~/.config/hypr/bindings.lua` (SUPER+L lock, SUPER+F files, SUPER+S screenshot, SUPER+T terminal, Ctrl+C/Ctrl+V terminal-aware copy/paste) |
| `hypr/hyprland.lua` | `~/.config/hypr/hyprland.lua` (puts `~/.local/bin` first in PATH and drops `/usr/share/omarchy/bin` so local shadows win in login shells too; workspaces tile (dwindle) by default; `pcall` loads `hypr.phone` when that file exists) |
| `hypr/input.lua` | `~/.config/hypr/input.lua` (pointer sensitivity; Hyprland ignores the G930L kernel HID so agentic-OpenTabletDriver can own the pen) |
| `chromium/chromium-flags.conf` | `~/.config/chromium-flags.conf` (pins `--password-store=basic` and `--no-default-browser-check`) |
| `omarchy/defaults/agent` | `~/.config/omarchy/defaults/agent` (`claude`; only where Claude Code is installed, otherwise the machine keeps its own agent) |
| `omarchy/shell.json` | `~/.config/omarchy/shell.json` (bar layout, idle: screensaver after 15 min / lock effectively never, dock turned off; left section is workspaces only, no `omarchy.menu` logo; right side starts with `firstintegral.phone`) |
| `local-bin/omarchy-launch-screensaver` | `~/.local/bin/omarchy-launch-screensaver` (shadows the stock launcher; pins the matrix effect on the 4.6 native screensaver) |
| `omarchy/hooks/repin-wallpaper` | `~/.config/omarchy/hooks/theme-set.d/repin-wallpaper` and `post-boot.d/repin-wallpaper` |
| `omarchy/hooks/heal-keyring` | `~/.config/omarchy/hooks/post-boot.d/heal-keyring` (fixes a broken Secret Service default keyring at every login; also runs once during apply) |
| `opencode/themes/system-glass.json` | `~/.config/opencode/themes/system-glass.json` (OpenCode glass theme; `source.json` `opencode_theme`) |

Also: the theme and font named in `source.json` (currently **Starship** + JetBrainsMono Nerd Font), and the **default wallpaper** pinned by filename (`wallpaper`, currently `sc-photo-13-orbital-liftoff-1.jpg`). The image files are **not** in this pack. Omarchy theme files are **not** in this pack either. They belong to `FirstIntegral/starship-theme` (`~/Projects/starship-theme`, private).

OpenCode's shared background service is pinned off. Apply and sync run `opencode service set disabled true` when `opencode` is installed and that flag is not already true. Closing the window then stops that run. `opencode pair` needs the shared service, so pairing stays off. A machine without `opencode` skips the pin. `service.json` is not a pack file.

Date and time formats are pinned to English (Denmark) (`source.json` `region_formats`, currently `en-DK`). Apply and sync run `omarchy region formats en-DK` when `~/.config/uwsm/env.d/51-omarchy-region` does not already export `en_DK.UTF-8` for time, numbers, money, measurement, and paper. That is `YYYY-MM-DD`, a 24-hour clock, and a decimal comma. The display language stays whatever `omarchy language` set (`LANG`). The timezone stays on the machine. A match does nothing. The first apply on a machine without `en_DK.UTF-8` generates it through Omarchy's passwordless locale helper. Apps already open keep their old formats until they restart. The bar clock string in `shell.json` is separate and was already `dddd HH:mm`.

Power profiles are pinned per power source: `performance` when plugged in, `balanced` on battery (`source.json` `power_profile_ac` and `power_profile_battery`). Apply and sync save both with `omarchy powerprofiles set`. Omarchy itself switches on every plug, unplug, and login, so the pack adds no udev rule and no service. What each machine gets:

- **Laptop:** both values.
- **Desktop, or any machine without a battery:** only the plugged-in value. It always runs `performance`. A wireless mouse or keyboard battery does not count.
- **Hardware without a `performance` profile:** that value is skipped with a note, and Omarchy uses `balanced`.
- **No power-profiles-daemon:** nothing is pinned.

A profile picked in the power panel holds until the next login, then the pack's value returns. To keep another choice, change the two `source.json` keys. An empty or missing key leaves that power source alone.

OpenCode's glass theme **is** in this pack (`opencode_theme`, currently `system-glass`). Apply copies that JSON and sets `cli.json` `theme.name` plus `tui.json` `theme` to the same name. It does not rewrite the rest of either file. The JSON is a snapshot of the `#070B14` terminal glass: main background stays clear, and the raised fills (`background.raised.base` / `.high`) are the same navies at alpha `0` (`#111b3200` / `#16234100`). A nonzero alpha is flattened onto `#070B14` before the cell is drawn, so it still reads as solid navy and hides the wallpaper. `raised.max` stays opaque. It does not follow a later terminal palette change. Regenerate it when that background changes. Restart OpenCode to see it. `omarchy theme install` is the wrong install: a clone keeps `.git`, and Omarchy then drops the theme's `hyprland.lua` and terminal configs. Copy the checkout into `~/.config/omarchy/themes/starship` without `.git`. Apply does that copy when the checkout exists and the theme directory does not.

The resolver tries, in order: the installed theme's `backgrounds/`, `~/Projects/starship-theme/backgrounds/`, the stock theme's `backgrounds/`, then `~/Projects/omarchy-wallpapers/backgrounds/`. A theme-owned photo is already in the picker, so the hook does not add a second symlink. A catalog hit still leaves one symlink under `~/.config/omarchy/backgrounds/<slug>/` and removes the other catalog links. The live selection is the same filename, including Omarchy's staged copy under `~/.local/state/omarchy/current/theme/`. On a machine where none of those paths have the file, apply and sync skip the pin with a note.

**Plugins** are never installed by this pack (hard rule). `source.json` lists which plugins belong on this setup (`plugins`); apply prints a note with the exact `omarchy plugin add` command for any that are missing. Install by hand, on your own confirmation. The packed bar layout references `firstintegral.phone`, `brwsk.tray`, `brwsk.vigil`, and `firstintegral.1config`. On a machine without those plugins the widgets simply do not render until installed. Vigil comes from its own repo. `firstintegral.1config` is installed by `bash ~/.agents/setup.sh` (the 1config brain), not by this pack. `firstintegral.phone` and `~/.config/hypr/phone.lua` come from `bash ~/Projects/omarchy-phone/install.sh`. The packed `hyprland.lua` loads `hypr.phone` inside `pcall`, so a machine without that file still reloads clean.

Chromium pins `--password-store=basic` because a corrupted gnome-keyring (this box gets `invalid or unrecognized format` after some updates) makes Chromium mint a fresh storage key and silently log out of every site. It also carries `--no-default-browser-check`, which Omarchy migration `1791935188` appends to a live flags file. The pack keeps that line so the next update is not a drift.

## Machine map (source box only)

`MACHINE.md` + `packages/` document **what is installed on the source machine and why**:
app map with install quirks, and regenerated package lists. Per-machine like
`monitors.lua` layout. `apply.sh` and `sync.sh` never touch these files — they are
documentation, not pack content.

## What stays out

- `hypr/monitors.lua` — per machine (only the catch-all `mode` is pinned)
- Timezone — per machine. English (Denmark) is the format pin, not the zone.
- `~/.config/omarchy/plugins/` — Vigil, tray, anything else
- agentic-OpenTabletDriver — fork daemon, settings in `~/.config/OpenTabletDriver/`, systemd drop-in on the `opentabletdriver` user unit. Do not install stock OpenTabletDriver.
- Chromium profiles, tokens, fcitx (the one Chromium file in the pack is `chromium-flags.conf`)
- Omarchy theme bytes (`FirstIntegral/starship-theme`) and wallpaper JPEGs. This pack stores the names only. The OpenCode glass theme is the exception above.
- OpenCode permissions, providers, and plugins (`opencode.jsonc`, `plugins/`). `cli.json` and `tui.json` are not copied; apply only pins the theme name. `service.json` is not copied; apply only sets `disabled` true.
- Stock Omarchy files (looknfeel, autostart, branding, menu jsonc, invitation hooks)
- Agents brain (`FirstIntegral/1config`)

## Updating the pack (source machine)

When portable config changes on the source box, copy the changed files into this repo (still no `monitors.lua` / plugins / agentic-OpenTabletDriver), commit, push. Destination: `git pull && ./apply.sh`.

## Repo

- Remote: `git@github.com:FirstIntegral/omarchy-dots.git` (public; HTTPS `https://github.com/FirstIntegral/omarchy-dots.git` works read-only)
- Brain / agents: `git@github.com:FirstIntegral/1config.git` → `~/.agents` + `bash ~/.agents/setup.sh`
