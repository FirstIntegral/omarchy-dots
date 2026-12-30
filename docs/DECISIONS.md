# Decisions & Rationale (ADRs)

## 2026-12-30 Matrix screensaver was bypassed in login shells

- The idle service runs `bash -lc '... || omarchy-launch-screensaver'` (`/usr/share/omarchy/shell/plugins/services/idle/Service.qml`). The login shell re-sources `/usr/share/omarchy/default/bash/env-bootstrap`, which filters `$HOME/.local/bin` out of its old spot and re-inserts it before the system dirs. `/usr/share/omarchy/bin` (added by `default/hypr/envs.lua`) is kept where it sits, so it stays ahead of `~/.local/bin`. `bash -lc` on this box resolved `/usr/share/omarchy/bin/omarchy-launch-screensaver` (the stock random-effect launcher), not the packed matrix shadow in `~/.local/bin`.
- The idle log shows a cycle at 18:25:29 that ran that command. The 2026-12-07 shadow still wins for processes that inherit Hyprland's PATH directly (same session, non-login shells), but not for the idle service or any other login shell.
- Pack `hypr/hyprland.lua` now sets PATH with `~/.local/bin` first and removes `/usr/share/omarchy/bin` when `OMARCHY_PATH` is `/usr/share/omarchy`. Every entry in `/usr/share/omarchy/bin` is a symlink to `/usr/bin`, so no command is lost. `env-bootstrap` then places `~/.local/bin` before `/usr/bin`, and login shells resolve the shadow. Older shells keep the path they started with, so the idle service picks this up on the next login (or shell restart).
- Rejected: editing `env-bootstrap` or the idle `Service.qml` (package-owned; wiped by updates). Rejected: fixing only `~/.bashrc` (the pack does not own shell init, and login and non-login shells would diverge). Rejected: a wrapper in `~/.local/state/omarchy/agent-accounts/bin` (machine state, not config). Rejected: leaving PATH alone (login shells keep launching stock).

## 2026-12-27 Performance when plugged in, balanced on battery

**Policy:** power_profile_ac=performance
**Policy:** power_profile_battery=balanced

- This laptop ran `performance` on battery. The cause was one saved file, `~/.local/state/omarchy/powerprofiles/battery`, set to `performance` on 2026-08-29. Omarchy remembers one profile per power source, and a saved one beats its own default.
- Omarchy already does the switching. Its shell runs `omarchy-powerprofiles-set` when UPower's `OnBattery` changes, and autostart runs it at login. Only the two saved values were missing from the pack.
- `source.json` `power_profile_ac` and `power_profile_battery` hold the values. `omarchy/power-profiles.sh` is the pin. Apply runs it. Login sync treats a mismatch as pin-only drift and does not run a full apply.
- The pin calls `omarchy-powerprofiles-set <source> <profile>`. That command also switches the live profile, whichever source it is given. So the pin ends with `autodetect`, which puts back the profile for the source in use.
- Desktop: `omarchy-battery-present` fails, so only `ac` is pinned. UPower reports `OnBattery` false there, so the machine stays on `performance`. Peripheral batteries (scope `Device`) do not count. A desktop on a UPS during an outage uses Omarchy's battery default, `balanced`.
- Other hardware: a profile that `omarchy-powerprofiles-list` does not offer is skipped with a note and is not drift. Without that guard, a machine with no `performance` profile would fail the pin at every login. No daemon means nothing is offered, so nothing is pinned.
- Cost: a profile picked in the power panel lasts until the next login. The pack wins, as for every other pin.
- Rejected: a udev rule or a systemd unit (needs root, and Omarchy migration `1788102906` removed its own power-profile rule as a security hole). Rejected: copying the two state files as pack files (a desktop would get a battery file, and the live profile would not change until the next plug event). Rejected: deleting the saved `battery` file by hand (the other machine would keep whatever it saved).

## 2026-12-20 Date and time formats are English (Denmark)

**Policy:** region_formats=en-DK

- The user set Setup > Region > Formats to English (Denmark). That is `en_DK.UTF-8` for `LC_TIME`, `LC_NUMERIC`, `LC_MONETARY`, `LC_MEASUREMENT`, and `LC_PAPER`. Dates are `YYYY-MM-DD`, the clock is 24-hour, and the decimal mark is a comma. `LANG` stays `en_US.UTF-8`, so the interface stays English.
- Omarchy writes `~/.config/uwsm/env.d/51-omarchy-region`. `source.json` `region_formats` is `en-DK`. `omarchy/region-formats.sh` is the pin. Apply runs it. Login sync treats a mismatch as pin-only drift and does not run a full apply. The pin calls `omarchy region formats en-DK`, which generates the locale through the passwordless helper before it writes the file. A match does nothing, so login does not restart the shell.
- The bar clock was already `dddd HH:mm` in the packed `shell.json`. This change does not edit that format string.
- Timezone stays on the machine. This box is `Asia/Baghdad`. English (Denmark) is how values are written, not where the clock sits.
- Rejected: copying `51-omarchy-region` as a pack file (the other machine may not have generated `en_DK.UTF-8` yet, and Omarchy refuses to point formats at a missing locale). Rejected: packing `Asia/Baghdad` or `Europe/Copenhagen` (one zone would be wrong on the other box). Rejected: a README step only (the other machine would keep US formats until someone read it).

## 2026-12-19 OpenCode's shared service stays off

- Closing the OpenCode window should stop that run. OpenCode 2 keeps a shared `serve --service` after the window closes, and Vigil then lists OpenCode as open.
- `opencode service set disabled true` is the CLI switch. Each later launch uses a private server that exits with the client. `opencode pair` needs the shared service, so pairing stays off. Undo is `opencode service unset disabled`.
- The pack pins that flag from `omarchy/opencode-service.sh`. Apply runs it. Login sync treats a flag that is not true as pin-only drift and does not run a full apply. No `opencode` binary: a note, no drift.
- `~/.config/opencode/service.json` is not a pack file. It holds a per-machine password. The pin calls the CLI, which keeps that password and writes `disabled: true`.
- Rejected: copying `service.json` into this public repo (the password would ship). Rejected: a README step only (the other machine would keep the leftover server until someone read it). Rejected: editing `cli.json` (that file is the theme pin, and this switch is not a theme key).

## 2026-12-18 Default agent is claude, only where it is installed

- The user wants Claude Code as the Omarchy default agent. `omarchy/defaults/agent` and `source.json` `default_agent` now say `claude`.
- This pack is public, and another user may not have Claude Code. Writing `claude` there would replace a working agent with a missing one: the agent key would open an installer instead.
- `omarchy/default-agent.sh` asks `omarchy-default-agent --installed <agent>`. `apply.sh` and `sync.sh` treat the file as a pack target only when that succeeds. Otherwise both print a note, the live file stays, and sync does not report drift.
- A machine with no agent chosen stays unset, and Omarchy's own invitation asks. Installing Claude Code later makes the next login set it.
- Supersedes 2026-10-22 Default agent is cursor-agent.
- Rejected: installing Claude Code from `apply.sh` (the pack installs no software). Rejected: a fallback list of agents (the machine's own choice is the better fallback). Rejected: a guard in `apply.sh` only (login sync would see drift and run a full apply every time).

## 2026-12-18 omarchy.agents is back on the bar

- The user wants the stock Agents widget back. Pack `omarchy/shell.json` has `omarchy.agents` on `right` again, between `firstintegral.1config` and `omarchy.bluetooth`. That is the slot commit `c7eb181` removed.
- `firstintegral.1config` stays. Both widgets show usage meters, and that overlap is accepted.
- The widget ships with Omarchy, so there is no plugin to install. Login sync carries the slot to the other machine.
- Supersedes 2026-11-08 Drop omarchy.agents from the bar.
- Rejected: `git revert c7eb181` (it would also delete the 2026-11-08 entry, which is the record of why the slot went away). Rejected: editing only `~/.config/omarchy/shell.json` (login sync would replace it with the pack).

## 2026-12-12 Workspaces tile by default

- The user wants tiling as the workspace layout. This box had saved default `dwindle`, but workspace 1 had a saved `floating` layout in `~/.local/state/omarchy/workspace-layouts/1.lua`.
- Pack `hypr/hyprland.lua` now calls `o.workspace_mode({ default = "dwindle" })` after `require("default.hypr.toggles")`. Toggles loads the saved layouts first, so this line wins over a saved default on any machine.
- A per-workspace layout saved with `omarchy hyprland workspace layout toggle` still applies to its own workspace. This box's workspace 1 was set back to `dwindle` by hand. The state dir is not in the pack.
- Cost: the menu's default-layout picker (Appearance > Workspace Layout) stops changing the default. The next reload restores `dwindle`.
- Rejected: packing `~/.local/state/omarchy/workspace-layouts/` (machine state, not config). Rejected: pinning every workspace to `dwindle` in the config (kills the per-workspace toggle). Rejected: `general.layout` in `looknfeel.lua` (a saved default overrides it, and the pack does not own that file).

## 2026-11-22 Every machine runs its monitors at the highest refresh rate

- This box showed 60 Hz on a 300 Hz panel. `monitors.lua` had Omarchy's catch-all rule, `mode = "preferred"`, and the panel's EDID marks 60 Hz as preferred.
- Hyprland's `highrr` mode picks each monitor's highest refresh rate. With it, the catch-all rule ran `2560x1440@300` here, and the same line suits any other panel.
- `source.json` `monitor_mode` is `highrr`. `omarchy/monitor-mode.sh` rewrites only `mode` on active `hl.monitor` rules whose `output` is `""`. `apply.sh` backs `monitors.lua` up and pins it. Login `sync.sh` treats a different catch-all mode as pin-only drift: it backs up, pins, reloads, and does not run apply.
- Narrows 2026-09-05 "Machine-specific files stay off the remote". `monitors.lua` still does not ship. Layout, scale, and named-output rules stay per machine, and a named rule still overrides the catch-all.
- `highrr` ranks refresh rate before resolution. A dual-mode display (for example 4K@240 and 1080p@480) drops to the lower resolution. Fix: pin that output by name.
- Rejected: packing a catch-all rule in `hypr/hyprland.lua` (it would load after `monitors.lua` and overwrite each machine's scale). Rejected: a README step only (the other machine would stay at 60 Hz until someone read it). Rejected: pinning `DP-1@300` (wrong for any other panel or port).

## 2026-11-11 Elsewhen temperatures are Celsius

- The world clock is stock `omarchy.elsewhen` in `centerEnd`. Its `units` key was absent, so the panel followed the system locale and showed °F.
- Pack `omarchy/shell.json` now sets `"units": "C"` on that entry. `C` and `F` are the only explicit values; blank still means follow the system.
- `omarchy.weather` is unchanged. Its own `unit` key still follows the system.
- Rejected: cloning the plugin to hard-code Celsius (the stock setting already does this, and this pack does not vendor Elsewhen). Rejected: editing only `~/.config/omarchy/shell.json` (login sync would replace it with the pack).

## 2026-11-10 Pack wins over a drifted live file
- Login sync is how the other machine becomes this pack. Exit 5 stopped that. On 2026-11-10 the live bar was still commit `2c27290` (Agents icon present). Sync memory was still commit `05ab998`. The pack was commit `c7eb181` (Agents icon gone). Three hashes, so sync called the file changed on both sides and applied nothing.
- `sync.sh` now treats a differing live file the same as incoming drift. Local edit and both-changed both fall through to `./apply.sh`. Apply still backs up overwritten files under `~/.config/omarchy-dots-backup.<timestamp>/`. A wallpaper-only re-pin still skips apply, and it does not run when a packed file also differs.
- The pack repo is unchanged: unpushed commits, a dirty tree, and a divergence still apply nothing and still do not pull.
- An Omarchy migration that rewrites a packed file is put back at the next login. Keep that change by copying it into this repo and pushing. The other machine then receives it.
- Supersedes 2026-09-29 Sync drift gets categories; local edits are never clobbered. The categories stay in the log. The stop does not.
- Rejected: leaving exit 5 (the other machine never receives a pack change once its live file has also moved). Rejected: applying per file (apply.sh installs the whole pack; a partial copy is how the hashes diverged). Rejected: auto-committing the live file into the pack (the pack stays hand-curated).

## 2026-11-08 Drop omarchy.agents from the bar
- Superseded-by 2026-12-18 omarchy.agents is back on the bar.
- The Agents card is stock `omarchy.agents` (`/usr/share/omarchy/shell/plugins/agents/`). Migration `1785344985` inserted that id on `right`. Commit `2c27290` packed the live file, so the slot is this pack, not a third-party plugin.
- `firstintegral.1config` already shows those meters. The bar keeps 1config and drops `omarchy.agents`. Stock widget files stay in Omarchy. This pack still does not install or disable plugins.
- A later migration that inserts the id only when it is absent could put the icon back. This entry is what stops login sync from restoring today's slot.
- Rejected: `omarchy plugin disable omarchy.agents` (this pack does not enable or disable plugins; the layout id is what sync reapplies). Rejected: editing only `~/.config/omarchy/shell.json` (next login sees a local edit and exits 5).

## 2026-11-08 Pack the 4.5 bar sections and the Chromium overlay scrollbar
- Login `sync.sh` exited 5. Live `~/.config/chromium-flags.conf` and `~/.config/omarchy/shell.json` were local edits. The pack hash was unchanged, so nothing applied. The boot slip said `2 edited: chromium-flags.conf +1 — not applied`.
- Chromium: Omarchy migration `1791376887` appended `OverlayScrollbar` to `--enable-features`. Stock `/usr/share/omarchy/config/chromium-flags.conf` has that token too, and still says `--password-store=gnome-libsecret`. The pack keeps `--password-store=basic` and now includes `OverlayScrollbar`.
- Bar: the live file is the shell's current `shell.json`. The clock stays alone in `center`. `omarchy.indicators`, `omarchy.weather`, and `omarchy.system-update` sit in `centerBegin`. `omarchy.elsewhen` sits in `centerEnd` with Baghdad, Tokyo, Los Angeles, New York, and London. `omarchy.keyboard-layout` is the first id on `right`, before `firstintegral.phone`. `centerAnchor` is gone. `firstintegral.1config` stays on `right`. Elsewhen is a stock bar widget. This pack still does not install plugin files.
- This machine is omarchy `4.5.0-3`. `source.json` `omarchy_version` stays `4.0.2-1`. Apply still warns and continues on any 4.x. That pin was left on purpose.
- Rejected: `./apply.sh` to force the old pack (drops the scrollbar flag and the 4.5 sections; the next shell save or migration writes them again and the slip returns). Rejected: copying the stock Chromium flags (puts `gnome-libsecret` back). Rejected: vendoring `omarchy.elsewhen` (it ships with Omarchy).

## 2026-10-23 Pack the Omarchy Phone bar id and Hyprland load
- Login `sync.sh` exited 5. Live `~/.config/hypr/hyprland.lua` and `~/.config/omarchy/shell.json` were local edits. The pack hash was unchanged, so nothing applied. The boot slip named `hypr/hyprland.lua` and one more file.
- Those edits are the Omarchy Phone install from 2026-10-22. `hyprland.lua` loads `hypr.phone`. The bar's right side starts with `firstintegral.phone`, then the previous order. The plugin directory and `phone.lua` stay out of this pack. `omarchy-phone`'s `install.sh` owns them.
- The require is `pcall(function() require("hypr.phone") end)`. The inner string is still `require("hypr.phone")`, so that install script does not append a second line. A destination machine without `~/.config/hypr/phone.lua` reloads with no config error. The widget id draws nothing until the plugin directory exists, same as `firstintegral.1config`.
- Rejected: `./apply.sh` to force the old pack (drops the phone bind and the bar id; the next phone install writes them again and the slip returns). Rejected: an unguarded `require` (the other machine's next apply would load a missing module and `hyprctl configerrors` would stay dirty). Rejected: vendoring `phone.lua` or `firstintegral.phone` (those bytes live in `FirstIntegral/omarchy-phone`).

## 2026-10-22 Menu name is Starship
- `source.json` `theme` is `Starship`. The live folder is `~/.config/omarchy/themes/starship`. `omarchy theme current` prints `Starship`. Login sync compares those strings, so it does not theme-set `Starship Theme` or `Starship Celebration` and recreate the old folders.
- Wallpaper filename stays `sc-photo-13-orbital-liftoff-1.jpg`. Theme bytes stay in `FirstIntegral/starship-theme`. Apply still copies that checkout into `themes/<slug>` when the slug directory is missing.
- Rejected: leaving the pack on Starship Theme (the next login would put `starship-theme` back on the menu).

## 2026-10-22 Menu name is Starship Theme
- Superseded-by 2026-10-22 Menu name is Starship. The folder name below is the old value.
- Super+Space labels a theme from its folder slug. The live folder moved from `starship-celebration` to `starship-theme`. `omarchy theme current` now prints `Starship Theme`. `source.json` `theme` matches that string, so the next login does not treat the rename as drift and does not `theme set` the old name.
- Wallpaper filename stays `sc-photo-13-orbital-liftoff-1.jpg`. Theme bytes stay in `FirstIntegral/starship-theme`. This pack still does not vendor them.
- Rejected: leaving `source.json` on Starship Celebration (sync would recreate `~/.config/omarchy/themes/starship-celebration` from the checkout and switch the desktop back).

## 2026-10-22 Default agent is cursor-agent
- Superseded-by 2026-12-18 Default agent is claude, only where it is installed.
- Live `~/.config/omarchy/defaults/agent` said `cursor-agent` at 2026-10-21 22:08. The user journal shows Omarchy launching `cursor-agent` and installing `cursor-bin` in that same minute. Sync classified a local edit: the stored hash still matched the pack's `opencode`, so login applied nothing and the boot slip named this file.
- Pack follows the live machine: `omarchy/defaults/agent` and `source.json` `default_agent` now say `cursor-agent`. The file is one line plus a newline, the same bytes `omarchy-default-agent` writes.
- The other machine's next login treats this as incoming if its live file is still `opencode`, and `apply.sh` installs the whole pack, including this agent name.
- Rejected: `./apply.sh` to force `opencode` back (that undoes the switch; the next menu choice writes `cursor-agent` again and the slip returns).

## 2026-10-21 OpenCode raised fills are clear
- Screenshot `~/Pictures/screenshot-2026-10-21_19-46-10.png` still shows heavy navy blocks. Sampled block pixels are `(15, 24, 44)`. That is `#111b32` at alpha `0xD0` flattened onto `#070b14` (`0.816 * (17, 27, 50) + 0.184 * (7, 11, 20)`). The wallpaper is not in that blend. Gaps, where `background.base` is `#070b1400`, show the rocket. Any nonzero alpha on `background.raised.base` / `.high` stays a solid navy cell.
- Those two fills are now `#111b3200` and `#16234100`. Alpha `0` is the same path as the main background, so the terminal glass shows through tool output, message chrome, and the side panel. The left border (`#2b447d`) still marks a block. `raised.max` (`#4e6660`) and the diff fills stay opaque.
- Rejected: a lower but nonzero alpha such as `0x66`. OpenCode composites that onto `#070b14` and emits an opaque cell, so the rocket stays hidden. Rejected: editing the live theme only (next login sync would put `0xD0` back).

## 2026-10-20 OpenCode glass theme ships in this pack
- Superseded-by 2026-10-21 OpenCode raised fills are clear. The `0xD0` alpha in the next bullet is the old value. The pack and pin mechanism below still stands.
- The lighter navy blocks in OpenCode are its own raised fills, painted opaque over the terminal glass. A custom theme `system-glass` keeps the main background clear (`#070b1400`) and puts alpha `0xD0` on `background.raised.base` (`#111b32`) and `background.raised.high` (`#162341`). `raised.max` stays opaque. The user wants that look on every machine that applies this pack.
- The pack copies `opencode/themes/system-glass.json` and pins the name from `source.json` `opencode_theme` into `cli.json` `theme.name` and `tui.json` `theme`. `sync.sh` hashes the theme file like the other pack files. A wrong name is a pin, same idea as the wallpaper: fixed without `omarchy theme set`.
- `cli.json`, `tui.json`, and `opencode.jsonc` are not pack files. The pin loads JSON, sets the name, and writes the other keys back. Permissions stay in `opencode.jsonc` (1config). Plugins stay out.
- The theme is a snapshot of this terminal palette (`#070B14` at terminal opacity 0.78). A later Starship Celebration background change does not update it. Regenerate the JSON in the same turn as that change.
- Rejected: packing all of `~/.config/opencode` (permissions, providers, Vigil). Rejected: leaving the theme only on this machine (the other box's login would stay on the built-in `system` theme, which paints those blocks solid). Rejected: putting the JSON in `starship-theme` (that repo is the Omarchy theme; OpenCode does not read it).

## 2026-10-19 Pack selects Starship Celebration; theme files stay in starship-theme
- Superseded-by 2026-10-22 Menu name is Starship Theme. The wallpaper pin and "theme files stay in starship-theme" below still stand. The theme name in the next bullet is the old value.
- Live desktop is Starship Celebration. Wallpaper is `sc-photo-13-orbital-liftoff-1.jpg` (staged under `current/theme/backgrounds/`). `source.json` still said Osaka Jade and `28-jade-bamboo-path.jpg`. Next login, `sync.sh` would have treated that as theme drift plus wallpaper drift and run `apply.sh`, which theme-sets Osaka Jade and re-pins the jade photo.
- The pack now records the theme name, the font, and the wallpaper filename. `theme_repo` and `wallpaper_repo` point at `FirstIntegral/starship-theme`. No theme files and no JPEGs enter this repo. `omarchy/wallpaper.sh` resolves the filename: installed theme, `~/Projects/starship-theme/backgrounds`, stock theme, then the wallpapers catalog. The same filename is not drift, so Omarchy's staged copy does not cause a re-pin. A catalog hit still trims the picker; a theme-owned photo does not get a second symlink.
- `bar.transparent` stays `true`. The live `shell.json` already matches the pack.
- Rejected: vendoring the theme into this pack (the theme's own ADR; this repo is the selection, that repo is the bytes). Rejected: leaving Osaka Jade as the packed theme (login would wipe this desktop). Rejected: `omarchy theme install` of the theme repo (a `.git` directory makes Omarchy drop `hyprland.lua` and the terminal configs). Rejected: comparing wallpaper paths exactly (the staged copy and the theme file are two paths to the same photo, so every login would `bg set`).

## 2026-10-18 This machine's bar stays transparent; key order stays the 4.0.5 writer
- This box is still omarchy 4.0.4-1. The 4.0.5 update is not installed here. The pack's alphabetical `shell.json` and the Chromium `--no-default-browser-check` line came from the machine that already updated. Login sync applied nothing: this machine's `shell.json` had moved too (`bar.transparent` true since 2026-10-16 17:13, and the pre-update key order).
- Pack `omarchy/shell.json` keeps that 4.0.5 key order and now says `transparent: true`. `./apply.sh --skip-theme` installed it here, plus the Chromium flag that was incoming. Theme and wallpaper were not touched. A sorted file round-trips through `JSON.stringify`, so the update's rewrite does not look like a new local edit. Migration `1791935188` appends the Chromium flag only when it is absent.
- Rejected: applying `transparent: false` (turns this bar opaque). Rejected: putting this machine's pre-update key order back into the pack (the other machine is already on the sorted file; the next update here would sort again and the slip would return). Rejected: waiting for the update to clear the slip (the writer keeps the boolean, so true vs false would still exit 5).

## 2026-10-18 Pack shell.json in the order Omarchy writes
- Same update (omarchy 4.0.4-1 → 4.0.5-1, 18:24) rewrote `~/.config/omarchy/shell.json` at 18:29. `json.load` of the pack file and the live file compare equal. Every object key is alphabetical. Bar ids, `iconOnly`, idle (`screensaver` 600, `lock` 31536000), and `plugins: []` are unchanged. `sync.sh` hashes bytes, so it called this a local edit.
- Pack file is now those live bytes. The shell persists with `JSON.stringify` (`shell.qml` `persistShellConfig`). A sorted file round-trips sorted. Putting the old key order back would make the next save drift again.
- During the update, one `sync.sh` run also saw theme Tokyo Night and a wallpaper miss. A later read was Osaka Jade and `28-jade-bamboo-path.jpg`. Those were not packed.
- Rejected: `./apply.sh` (overwrites the writer's order and can theme-set). Rejected: teaching `sync.sh` to compare JSON semantically (hides a real settings edit that happens to share a hash-unstable file).

## 2026-10-18 Absorb Omarchy's `--no-default-browser-check`
- Omarchy 4.0.5-1 migration `1791935188` appended `--no-default-browser-check` to every existing `~/.config/*-flags.conf`. On this machine that touched `chromium-flags.conf` (and `chrome-flags.conf`, which is not in the pack). Login `sync.sh` saw the pack hash unchanged and the live file moved, so it classified a local edit and applied nothing. The boot slip named that file.
- Pack `chromium/chromium-flags.conf` now matches the live file: the migration's flag, and `--password-store=basic` from 2026-09-14. Stock `/usr/share/omarchy/config/chromium-flags.conf` has the new flag too, but still says `--password-store=gnome-libsecret`. The migration only appends; it did not replace the password-store line.
- Rejected: `./apply.sh` to force the old pack (drops the flag; the next update appends it again and the slip returns). Rejected: copying the stock file (puts `gnome-libsecret` back; keyring corruption still logs Chromium out). Rejected: packing `chrome-flags.conf` (it already matches stock byte for byte; this pack still ships only the Chromium file).

## 2026-10-15 grokbot-brain removed
- Grok Bot re-sends the whole chat on every turn. A compact file and a bar widget do not change that meter. The tracker is deleted: GitHub repo, plugin directory, notes.
- Bar right side no longer has `brwsk.brain`. Order is `brwsk.tray`, `brwsk.vigil`, `firstintegral.1config`, then the stock widgets.
- `SUPER+ALT+B` and `SUPER+ALT+SHIFT+B` are unbound. The pack still does not install plugins. This entry is what stops login sync from putting the id and the binds back.
- Rejected: leaving the bar id so a missing plugin draws nothing. The id is the layout, and the next sync would restore it.

## 2026-10-10 Terminal moves to SUPER+T; Ctrl+C/Ctrl+V are terminal-aware copy/paste
- Terminal: was SUPER+RETURN (default `omarchy-launch-terminal`). Now SUPER+T; both SUPER+T (was: toggle window floating/tiling, now unbound) and SUPER+RETURN are unbound first. The old float toggle is not remapped — restore it on a free key if wanted.
- Ctrl+C / Ctrl+V now copy/paste on the keys themselves. Same terminal detection as Omarchy's universal clipboard bindings (`default/hypr/bindings/clipboard.lua`): terminal tag from `default/hypr/apps/terminals.lua`; terminals get the Ctrl+Insert / Shift+Insert convention, other windows get their native shortcut.
- Ctrl+C is `non_consuming`: the terminal still receives the interrupt, and a selection is additionally copied. Ctrl+V is consumed (a terminal would otherwise hand the tty a quoted-insert); paste replaces vim's Ctrl+V visual block inside a terminal.
- grokbot-brain's two binds (SUPER+ALT+B menu, SUPER+ALT+SHIFT+B attention) moved from the live-only file into the pack; the local-edit drift is resolved by folding, not by forcing.
- Rejected: a plain consuming Ctrl+C (loses SIGINT — a runaway process could not be stopped). Rejected: `wtype`-typed paste (the physically held Ctrl merges into the injected chord; same reason Omarchy uses `send_key_state` with the down/up split). Rejected: foot-only key bindings in `~/.config/foot` (covers foot but not every tagged terminal; the compositor covers all of them, and `apply.sh` does not own foot.ini).

## 2026-10-09 Pack the live bar, including 1config and brwsk.brain
- The live `~/.config/omarchy/shell.json` had drifted from the pack: `brwsk.vigil` gained `iconOnly: false`, and `brwsk.brain` plus `firstintegral.1config` sat on the right. Login `sync.sh` classified that as a local edit and applied nothing.
- The pack file is now that live file. Right side order: `brwsk.tray`, `brwsk.vigil`, `brwsk.brain`, `firstintegral.1config`, then the stock agents / bluetooth / network / audio / power / monitor widgets.
- The pack still does not install plugins. `brwsk.brain` is the grokbot-brain tracker. `firstintegral.1config` is 1config's own plugin and is copied by `~/.agents/setup.sh`. A machine without those directories keeps the ids and draws nothing for them.
- Rejected: packing only `firstintegral.1config` and leaving `brwsk.brain` out (the files would still differ, so login sync would stay on exit 5). Rejected: vendoring either plugin into this repo. Rejected: `apply.sh` as the way to publish the layout (the live file was already the desired layout; copying it into the pack is the edit).

## 2026-10-04 sync.sh re-execs after a fast-forward
- Boot 2026-10-04 00:50 fast-forwarded `06df758` → `3d32d32` (bar layout, heal-keyring, machine map) and still exited 0 with the desktop on the old bar. `~/.config/omarchy/shell.json` stayed the 2026-09-30 file. `heal-keyring` was not installed.
- Cause: `sync.sh` pulled a new `sync.sh` and kept running. Bash reads the script inode it opened. The pre-pull script (`06df758`) does not touch `shell.json`, its watched files matched, so it reported in sync. The dashboard row was green because that process really exited 0.
- Fix: after a successful fast-forward, `exec bash "$ROOT/sync.sh"`. The new process fetches again, sees behind=0, and runs the pulled drift list. No loop.
- Rejected: teaching the 1config dashboard to run `sync.sh` twice. The script is also run by hand; the caller is the wrong place. Rejected: `hash -r` / sourcing the new file (bash does not re-read the already-open script). Rejected: applying from the old script by guessing which files the new one cares about.
- Same turn, `./apply.sh` installed the already-fetched pack onto this machine (live files matched `3d32d32` before this commit). That overwrote the 2026-09-30 bar (screensaver 300s, transparent bar, menu logo, Vigil `iconOnly: false`). Backup: `~/.config/omarchy-dots-backup.20261004-010524/`.

## 2026-10-02 Keyring prompt loop fixed: park unreadable keyrings, promote healthy Default
- Symptom: every Grok Bot or ProtonVPN open popped "Choose password for new keyring"; answering it (empty password) created yet another numbered keyring, and the prompt returned after the next login.
- Root cause: three old keyring files (`Default.keyring`, `Default_keyring.keyring`, `Default_Keyring.keyring`) were unreadable to the daemon — every boot logs `keyring was in an invalid or unrecognized format` for exactly those three. They squatted the canonical names while `~/.local/share/keyrings/default` pointed at `Default`, so the daemon dropped the default collection; any libsecret-using app (Electron safeStorage in Grok Bot and ProtonVPN) then triggered the CreateCollection prompt. Each answer created a numbered file (`Default_1`, `Default_Keyring_N`) but the pointer kept resolving to the squatted name — loop.
- Fix: parked the three unreadable files as `*.bricked-20261002` (bytes kept), moved the healthy empty-password keyring (created via the latest prompt) to `Default.keyring`. The `default` pointer now resolves healthy. Daemon restarted in place (`gnome-keyring-daemon -r`); verified with a secret-tool store/lookup/clear round-trip — no prompt.
- Empty-password (unencrypted) keyrings are the right class on this autologin machine — same pattern as the `gpg-signing` collection. The old encrypted keyrings were already unreadable (contents effectively lost since their creation); parked in case offline recovery is ever wanted.
- Rejected: deleting the unreadable files. Rejected: password-protecting the new default keyring (autologin cannot unlock it → prompt returns). Rejected: `--password-store=basic` for Grok Bot via `grok-bot-flags.conf` (Electron safeStorage ignores the Chromium password-store flag, and the keyring fix covers every app at once).
- **Packed:** `omarchy/hooks/heal-keyring` ships in the pack (applies to `post-boot.d/`, runs once during apply, drift-checked by `sync.sh`). Health signal is the default pointer naming an existing unencrypted keyring plus no "invalid or unrecognized format" lines for the canonical files in this boot's user journal — the D-Bus alias object is deliberately not used (gnome-keyring leaves it dangling even when the default works). Heal parks (never deletes) the three canonical files, writes a fresh empty-password `Default.keyring`, rewrites the pointer, and restarts the daemon in place.

## 2026-10-02 Bar layout packed again; omarchy.menu logo removed
- Reverses the 2026-09-19 "No shell.json" ADR. The user wants the bar layout to ship with the pack, so `omarchy/shell.json` (the full live file) joins `apply.sh` copy_files and `sync.sh` drift pairs.
- Live bar left section was `[omarchy.workspaces, omarchy.menu]` (stock default puts `omarchy.menu` before workspaces; this machine had drifted). The user wants the logo gone entirely: left section is now `omarchy.workspaces` only.
- Ships idle settings too (`screensaver` 600, `lock` 31536000 = effectively never). Bar layout references `brwsk.tray` / `brwsk.vigil`; the pack still never installs plugins (2026-09-19 rule) — apply.sh keeps printing the `omarchy plugin add` note for missing ones, and the widgets just do not render until installed.
- Rejected: keeping the bar local (explicit request). Rejected: shipping only a layout fragment (whole-file contract matches every other pack file and the drift classifier). Rejected: moving the logo back before the workspaces (user asked for removal, not repositioning).

## 2026-09-05 Curated private pack, not whole ~/.config
- Ship only files that diverge from Omarchy stock and are portable across machines.
- Rejected: rsync of all `~/.config` (Chromium profiles, tokens, fcitx, machine churn).
- Rejected: GNU Stow (official manual hint; inverted layout, extra moving parts).
- Rejected: community config-sync bar plugin (not needed; git + `apply.sh` is the contract).
- Rejected: waiting for unshipped `omarchy dots push/pull` (Omarchy 4.0.2 has no such command).

## 2026-09-05 Machine-specific files stay off the remote
- Never ship `hypr/monitors.lua`. Display layout is per machine. `apply.sh` refuses if that file appears in the pack.
- Skip stock files (looknfeel, autostart, branding, menu jsonc, invitation hooks) so a newer Omarchy on the other box keeps its packaged defaults.

## 2026-09-05 Huion G930L is part of the pack
- Both machines use the same board. Ship the Hyprland `hl.device` ignores (kernel HID clone is the wrong size; OpenTabletDriver owns the tablet) and `OpenTabletDriver/settings.json` (LinuxArtistMode profile).
- `apply.sh` installs `opentabletdriver` if missing and enables the user service.
- Rejected: leaving tablet setup as a post-apply footnote. The other box would get a broken pen until someone remembered.
- Display mapping in `settings.json` is 1200×675 from the source box; remap in the OTD UI if this screen differs.
- Still not shipping OTD `Logs/`.

## 2026-09-05 Vigil is a separate private repo
- Do not vendor Vigil into this pack. `apply.sh` clones `git@github.com:FirstIntegral/vigil.git` via `omarchy plugin add`.
- `brwsk.tray` has no git remote; it is vendored here because `shell.json` hardcodes that plugin id (a clone of `omarchy.tray` with the overflow drawer removed).

## 2026-09-19 Bar id is brwsk.vigil; boot sync must not restore xyz
- Plugin id renamed 2026-09-17. Pack `omarchy/shell.json` still said `xyz.brwsk.vigil`. Login `sync.sh` saw drift after any live fix and re-applied the old id. Eye vanished on every reboot. Overlay still ran (plugin dir is `brwsk.vigil`).
- Pack bar id is now `brwsk.vigil`. Presence checks and clone URL follow `FirstIntegral/Vigil.git`.
- Rejected: fixing only `~/.config/omarchy/shell.json` (next login overwrites it). Rejected: stopping boot sync.

## 2026-09-05 apply.sh is the only mutation path
- Another AI on the destination machine runs `./apply.sh`, it does not invent a copy of `~/.config`.
- Apply backs up overwritten files under `~/.config/omarchy-dots-backup.<timestamp>/`.
- Never writes `/usr/share/omarchy/`. Never runs `omarchy refresh` (that resets to defaults).

## 2026-09-05 README.md is the apply playbook
- GitHub shows README on the repo home. Destination AIs read that file, not a chat transcript.
- `AGENTS.md` points at README and restates the hard rules for tools that auto-load AGENTS first.

## 2026-09-19 Pack is appearance + shortcuts, not plugins or tablet
- Login `sync.sh` was a second product installer: Vigil clone, hardcoded `shell.json` bar ids (`xyz.brwsk.vigil` then `brwsk.vigil`), vendored `brwsk.tray`, AUR OpenTabletDriver + `settings.json` overwrite. That clobbered a live Vigil bar id on every boot and would fight `~/Projects/agentic-OpenTabletDriver` (fork daemon, `~/.config/OpenTabletDriver`, user unit drop-in).
- Pack now copies hypr bindings / hyprland / input, Chromium flags, default agent, screensaver wrapper, and sets Osaka Jade + JetBrainsMono. No `shell.json`. No plugins. No OpenTabletDriver. No `omarchy plugin add`. No `omarchy restart shell`.
- `source.json` dropped `vigil_repo`, `opentabletdriver`, `huion`. Hypr still ignores the G930L kernel HID so a tablet driver can own the pen; that is compositor config, not OTD settings.
- Rejected: keeping Vigil in the pack with the renamed id (still a hardcoded plugin). Rejected: shipping OTD 0.6.7-2 from AUR next to the fork. Rejected: turning off boot sync (hypr/theme still want it).

## 2026-09-14 Chromium pins `--password-store=basic`
- Symptom: after some Omarchy updates the browser is logged out of every site without being touched.
- Evidence: at boot after the 2026-09-12/14 updates, `gnome-keyring-daemon` logged `keyring was in an invalid or unrecognized format` for both `Default_keyring.keyring` and `Default_Keyring.keyring`; Secret Service came up empty, Chromium minted a fresh "Chromium Safe Storage" key, and every cookie/password encrypted under the old key became undecryptable.
- Omarchy migration 1784508556 pins `gnome-libsecret` to stop libsecret↔basic flapping, but that assumes a healthy keyring — this machine's keyring corrupts.
- Ship `chromium/chromium-flags.conf` (whole file, since Chromium has no per-flag drop-in) with `--password-store=basic`. The basic key is hardcoded, so it survives any keyring state. Cost: at-rest protection is obfuscation only; LUKS covers disk theft and an unlocked keyring was already readable by any process as this user.
- Rejected: repairing the default keyring (root cause of the corruption not established; recurrence risk). Rejected: re-encrypting the profile from the libsecret key to the basic key (fragile OSCrypt internals, risk of profile damage). Rejected: leaving `gnome-libsecret` (recurring logouts).

## 2026-09-22 Default wallpaper pinned by name; images owned by omarchy-wallpapers
- Boot sync reported "1 drift item fixed" yet the wallpaper was wrong: `apply.sh` runs `omarchy theme set`, which **rotates** the theme background every run, and the live selection (`~/.local/state/omarchy/current/background` symlink) was never drift-checked. The other boot drift was `hypr/hyprland.lua`: live carried imv fullscreen window rules (added by the wallpapers project) that the pack lacked, so every apply clobbered them — the rules now ship in the pack (the pack owns that file).
- `source.json` gains `wallpaper` (file name only, current pick `28-jade-bamboo-path.jpg`) and `wallpaper_repo` (`FirstIntegral/omarchy-wallpapers`). `apply.sh` re-pins it after `theme set` via `omarchy theme bg set <project path>`; `sync.sh` treats a wrong live background as drift. Both skip with a note when the project is not cloned (portable).
- No image files enter this pack. Sole copy stays `~/Projects/omarchy-wallpapers/backgrounds/`; the `~/.config/omarchy/backgrounds/<theme>/` farm remains symlinks only — that is how `omarchy theme bg next` sees the set (project design: "Omarchy gets symlinks only").
- Rejected: vendoring the 300 JPEGs into the pack (bloats a config repo, forks the catalog, CC-BY attribution lives with the project). Rejected: dropping `theme set` from apply to stop rotation (theme install/extras must stay; re-pinning is enough).
- Fixed in passing: `sync.sh` read `source.json` cwd-relative (`open("source.json")`) — the theme drift check silently no-op'd when run from outside the repo; now `"$ROOT/source.json"`.

## 2026-09-22 Theme set must not rotate the pinned wallpaper
- This boot's `omarchy theme set` (dots apply saw drift and ran it) moved the background through `01`, `02`, and `03`. `choose_theme_background` compares `readlink` of `current/background` (the project path) with `find -L` output (the symlink path under `~/.config/omarchy/backgrounds/osaka-jade/`). Those strings never match, so every theme set jumps to the first image, then the second call inside theme set advances one more. Re-pinning afterwards is a race with the shell's theme transition.
- `apply.sh` now sets `OMARCHY_THEME_SKIP_BACKGROUND=1` for `omarchy theme set`, then `omarchy theme bg set` only if the live file differs. `sync.sh` treats wallpaper-only drift as a re-pin, not a full apply. `repin-wallpaper` is installed on `post-boot` and `theme-set` so a login still restores the pin when GitHub fetch fails (sync exits before the drift check) and when anything else runs theme set on Osaka Jade.
- Still no image files in this pack. Still no copies in `~/.config`. The only bytes are `~/Projects/omarchy-wallpapers/backgrounds/`. The config directory holds symlinks so `omarchy theme bg next` can see the catalog; `current/background` points straight at the project file.
- Rejected: copying the JPEG into the pack or into `~/.config` (user wants one home for the project). Rejected: dropping `theme set` from apply (theme extras still have to run). Rejected: relying on re-pin-after-rotate (this boot already lost that race until a later `bg set`).

## 2026-09-29 Sync drift gets categories; local edits are never clobbered
- Superseded-by 2026-11-10 Pack wins over a drifted live file. The categories below still stand. The stop does not.
- Before: any byte diff between a pack file and its live target ran `apply.sh`, which installs the whole pack — a deliberate live tweak (an extra binding tested by hand) was silently overwritten at the next login.
- Now `sync.sh` keeps a machine-local state file `~/.local/state/omarchy-dots/sync-state` recording the sha256 of each target as last applied. Per-file drift is classified: missing / incoming (pack moved, live untouched, or first sync run) / local edit (pack unchanged, live moved) / both changed.
- Auto-apply runs only when drift is purely missing/incoming (+ theme/wallpaper). Any local edit or both-changed file stops the whole apply (apply.sh installs everything, so a mixed apply would clobber the edits) and exits `5` with per-file instructions: copy the live files into the pack and push, or run `apply.sh` to force the pack.
- Theme and wallpaper drift keep their previous handling (theme set / re-pin).
- Rejected: per-file selective apply flags on `apply.sh` (more surface, same human decision needed anyway). Rejected: prompting at boot (unattended; must never hang). Rejected: auto-committing local edits up like config-sync's Publish (pack stays hand-curated; see 2026-09-05 ADR). Rejected: a single "last sync" timestamp (a per-file record is what makes local-edit detection precise).

## 2026-09-29 Default agent is opencode, not grok
- Superseded-by 2026-10-22 Default agent is cursor-agent. The drift rule below still stands. The agent name does not.
- Live `~/.config/omarchy/defaults/agent` said `opencode` (user switched tools; deepseek-v4-pro via opencode). Sync's new local-edit guard refused to clobber it with the pack's `grok`.
- Pack follows the live machine: `omarchy/defaults/agent` and `source.json.default_agent` now say `opencode`.
- Rejected: forcing `grok` back with apply.sh (live state was the deliberate one).

## 2026-09-29 config-sync comparison: what we took, what we rejected
- Compared against `gladimdim.config-sync` (bar plugin: two-way, private repo, syncs everything).
- Adopted: drift categories in `sync.sh` (previous entry). Adopted: a `plugins` list in `source.json` — **info only**: `apply.sh` checks each listed plugin and prints the exact `omarchy plugin add` command for missing ones. Never installs/enables/removes (keeps the 2026-09-19 "no plugins in pack" rule and the bar-layout-stays-local rule; a fresh machine still needs a human to run the command).
- Rejected: Publish / two-way auto-commit (pack stays hand-curated; see 2026-09-05 ADR). Rejected: `.omarchy-config.json` `machine_local` list (exactly one machine-local file today — `monitors.lua`; new pack files are hand-reviewed in the commit that adds them). Rejected: repo-shape validation (my flow has one fixed, validated origin — no free-form URL to mis-paste). Nothing to adopt on exec bits (`cp -a` already preserves them) or no-prompt git (BatchMode already).

## 2026-09-22 Docs name agentic-OpenTabletDriver, not stock OpenTabletDriver
- The apply playbook still said "OpenTabletDriver" as the thing this pack leaves alone. On this machine the driver is the fork `~/Projects/agentic-OpenTabletDriver` (`FirstIntegral/agentic-OpenTabletDriver`). README, AGENTS, and apply/sync wording now say that.
- The fork kept the upstream paths. `~/.config/OpenTabletDriver/` and the `opentabletdriver` user unit are still the right names, and this pack still must not write or install them. Hyprland still only ignores the G930L kernel HID.
- Rejected: documenting a new config directory (the fork did not move it). Rejected: vendoring the fork into this pack (already rejected 2026-09-19). Rejected: rewriting the 2026-09-05 ADR that records the old "ship settings.json" choice — that entry is history.

## 2026-10-16 Theme picker shows the theme's walls plus one default
- The background switcher lists the current theme's own backgrounds and `~/.config/omarchy/backgrounds/<theme>/`. Osaka Jade's user folder held all 300 catalog symlinks from `omarchy-wallpapers/scripts/install-omarchy.sh`, so that theme's picker showed the stock walls, the pinned default, and the whole project. Other themes have no user folder, so they already showed only their own few walls.
- `repin-wallpaper` now keeps one catalog symlink, the file named in `source.json` (`28-jade-bamboo-path.jpg`), and deletes the other symlinks in `~/.config/omarchy/backgrounds/osaka-jade/` whose target is inside `~/Projects/omarchy-wallpapers/backgrounds/`. Real files and links that point elsewhere stay. Other themes are not given the default.
- Supersedes the 2026-09-22 line that the config directory holds the catalog so `omarchy theme bg next` can see the whole set. The live pin is unchanged.
- Rejected: copying the JPEG into the theme. Rejected: adding the default onto every theme's list. Rejected: leaving the trim only as a one-time `rm` on this machine (the next install or a fresh apply would pour the catalog back; the hook is what holds the list).

## 2026-12-05 Dock is off
- Omarchy 4.6 brought an app dock along the bottom edge. Default visibility `first-app` keeps it out on an empty workspace. The user does not want it.
- Set with `omarchy dock visibility off`, which writes `"dock": { "visibility": "off" }` to `shell.json`, returns minimized windows, and drops the glassy dock toggle. The pack's `omarchy/shell.json` now carries that block, so every machine that applies the pack has no dock.
- Live `shell.json` was copied into the pack byte for byte. The only semantic change is the dock block. Key order in the bar follows what the omarchy CLI writes.
- Rejected: `hidden` (the dock still slides out at the screen edge). Rejected: leaving it machine-local (the pack owns `shell.json`, so sync would put the dock back).

## 2026-12-07 Matrix screensaver returns on 4.6; idle moves to 15 minutes
- Omarchy 4.6 replaced the terminal-based screensaver with the native Wayland binary (`omarchy-screensaver`). The old pack shipped `local-bin/omarchy-screensaver`, a ttfx wrapper that ran the matrix effect in fullscreen terminals; 4.6's idle service now calls `omarchy-launch-screensaver` instead, so the wrapper went dead and the stock random effect played.
- The pack now ships `local-bin/omarchy-launch-screensaver`, a shadow that execs the stock launcher with a trailing `--effect matrix`. PATH puts `~/.local/bin` first, so both the idle service and the System > Screensaver menu get it. The native parser lets the last `--effect` win, so callers passing their own `--effect` or `--random-effect` still get matrix. The same ttfx matrix effect draws the same `~/.config/omarchy/branding/screensaver.txt`, so the look matches the pre-4.6 one.
- Corrected 2026-12-30: login shells rebuilt PATH and kept `/usr/share/omarchy/bin` ahead of `~/.local/bin`; the idle service used the stock launcher. See the 2026-12-30 entry.
- `omarchy/shell.json` `idle.screensaver` moved 600 → 900 (15 minutes). `idle.lock` stays 31536000 (effectively never).
- `source.json` `omarchy_version` moved 4.0.2-1 → 4.6.0-1: the shadow depends on the 4.6 native launcher, and apply's mismatch warning no longer fires on this box.
- The old `local-bin/omarchy-screensaver` is gone from the pack and from `~/.local/bin`; nothing in 4.6 calls that name.
- Rejected: resurrecting the 4.5 terminal flow (foot windows on special workspaces, focus juggling). The 4.6 idle service watches the launch process, not Hyprland window events, and its stop-process pkill matches the native binary — pinning the effect on the native binary keeps dismissal, cursor hide/restore, stay-awake, and lock interplay exactly as 4.6 built them. Rejected: editing the idle Service.qml or `/usr/share/omarchy` (package-owned).
