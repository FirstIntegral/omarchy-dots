# omarchy-dots

Portable Omarchy desktop config pack for Brusk. Public GitHub repo.

**Apply playbook is `README.md`.** Read that file and follow it. `./apply.sh` is the only mutation path. Do not invent a copy.

This is not a software project to extend. The AI handoff is `session_compact.md` (local only, gitignored; rewrite, never append). Do not invent session state. Do not run `create_project` here.

## Repo

- Remote: `git@github.com:FirstIntegral/omarchy-dots.git` (public)
- Documentation, not authorisation: git remotes decide push; this line is a label.

## Hard rules (also in README.md)

- Do **not** copy `hypr/monitors.lua`. Configure monitors on this machine. Apply and sync rewrite only the catch-all rule's `mode` (`source.json` `monitor_mode`, `highrr`).
- Do **not** write `/usr/share/omarchy/`.
- Do **not** rsync all of `~/.config` or `$HOME`.
- Do **not** copy `~/.config/opencode/opencode.jsonc`, `cli.json`, `tui.json`, `service.json`, or `plugins/`. The glass theme lands only via `./apply.sh` (`opencode/themes/system-glass.json` plus the theme-name pin). `service.json` holds a password. Apply and sync set `disabled` true through `omarchy/opencode-service.sh`.
- Do **not** run `omarchy refresh` / `omarchy reinstall configs`.
- Do **not** write `~/.config/omarchy/plugins/`. Bar layout is packed (`omarchy/shell.json`) and lands only via `./apply.sh`.
- Do **not** `omarchy plugin add` / `enable` / `remove`.
- Do **not** write `~/.config/OpenTabletDriver/` or install stock OpenTabletDriver. Tablet is `~/Projects/agentic-OpenTabletDriver` (that XDG dir and the `opentabletdriver` user unit stay the fork's).
- Do **not** force-push `main`. Do **not** `curl | sh`.

## Machine map

`MACHINE.md` + `packages/` = app inventory + install quirks for this box (docs only,
never applied by `apply.sh`/`sync.sh`). When you install/remove/re-source an app:
add a line to `MACHINE.md` in the same turn, regenerate the lists (commands in
`packages/README.md`), commit.
