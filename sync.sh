#!/usr/bin/env bash
# sync.sh — keep this machine's Omarchy config in line with github:FirstIntegral/omarchy-dots.
#
# Runs at login from the 1config boot dashboard; safe to run anytime:
#   bash ~/Projects/omarchy-dots/sync.sh
#
# Flow:
#   1. fetch origin/main (validated remote only)
#   2. if local repo behind → fast-forward pull (never over local edits, never over unpushed commits)
#      then re-exec this script. Bash keeps reading the file it opened, so without
#      the re-exec a pull that changes the drift list finishes on the old list.
#   3. drift-check pack files vs ~/.config targets
#   4. drift → ./apply.sh (hypr + theme/font + default wallpaper + OpenCode glass theme)
#      A pin-only drift (wallpaper, OpenCode theme name, OpenCode shared
#      service, monitor mode, region formats, power profiles) is fixed
#      without apply.
#
# Does not touch plugins or agentic-OpenTabletDriver.
#
# Exit codes:
#   0   up to date (no drift), or applied successfully
#   1   fetch failed (offline / auth / remote unreachable)
#   2   local repo ahead (unpushed commits) — nothing applied
#   3   behind but repo dirty, or dirty when a live file needs apply — nothing applied
#   4   divergence / not a repo / wrong branch / wrong remote / apply failed
# Exit 5 is retired. A live file that differs from the pack is replaced.
# The pack repo is still not pulled over local commits, a dirty tree, or a divergence.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")" && pwd)
DOTS_ROOT="$ROOT"
# shellcheck disable=SC1091
. "$ROOT/omarchy/wallpaper.sh"
# shellcheck disable=SC1091
. "$ROOT/omarchy/opencode-theme.sh"
# shellcheck disable=SC1091
. "$ROOT/omarchy/opencode-service.sh"
# shellcheck disable=SC1091
. "$ROOT/omarchy/monitor-mode.sh"
# shellcheck disable=SC1091
. "$ROOT/omarchy/region-formats.sh"
# shellcheck disable=SC1091
. "$ROOT/omarchy/power-profiles.sh"
# shellcheck disable=SC1091
. "$ROOT/omarchy/default-agent.sh"
REMOTE_HTTPS="https://github.com/FirstIntegral/omarchy-dots.git"
REMOTE_SSH="git@github.com:FirstIntegral/omarchy-dots.git"
BRANCH="main"
FETCH_TIMEOUT="${DOTS_SYNC_FETCH_TIMEOUT:-45}"
HOME_CONFIG="${HOME}/.config"

git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1 \
  || { echo "dots-sync: $ROOT is not a git repo" >&2; exit 4; }
[ "$(realpath "$(git -C "$ROOT" rev-parse --show-toplevel)")" = "$(realpath "$ROOT")" ] \
  || { echo "dots-sync: $ROOT is not the repo root" >&2; exit 4; }
[ "$(git -C "$ROOT" branch --show-current)" = "$BRANCH" ] \
  || { echo "dots-sync: not on branch $BRANCH" >&2; exit 4; }

mapfile -t fetch_urls < <(git -C "$ROOT" remote get-url --all origin 2>/dev/null || true)
[ "${#fetch_urls[@]}" -gt 0 ] || { echo "dots-sync: no origin fetch URL" >&2; exit 4; }
for url in "${fetch_urls[@]}"; do
  case "$url" in
    "$REMOTE_HTTPS"|"$REMOTE_SSH") ;;
    *) echo "dots-sync: refusing non-omarchy-dots origin: $url" >&2; exit 4 ;;
  esac
done

# BatchMode: never prompt for a passphrase at boot (ssh-agent must already hold the key).
export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o BatchMode=yes -o ConnectTimeout=10}"

# DOTS_SYNC_SKIP_FETCH is for a fixture that already has origin/$BRANCH.
# Login never sets it. A skipped fetch does not update the remote ref.
if [ "${DOTS_SYNC_SKIP_FETCH:-0}" = "1" ]; then
  echo "dots-sync: fetch skipped" >&2
elif ! timeout "$FETCH_TIMEOUT" git -C "$ROOT" fetch -q origin \
     "+refs/heads/$BRANCH:refs/remotes/origin/$BRANCH"; then
  echo "dots-sync: fetch failed (offline or key not available)" >&2
  exit 1
fi

local_sha="$(git -C "$ROOT" rev-parse "$BRANCH")"
remote_sha="$(git -C "$ROOT" rev-parse "refs/remotes/origin/$BRANCH")"
behind="$(git -C "$ROOT" rev-list --count "$local_sha..$remote_sha")"
ahead="$(git -C "$ROOT" rev-list --count "$remote_sha..$local_sha")"

if [ "$behind" -eq 0 ] && [ "$ahead" -gt 0 ]; then
  echo "dots-sync: $ahead local commit(s) ahead — not pulling"
  exit 2
fi

if [ "$behind" -gt 0 ]; then
  if [ "$ahead" -gt 0 ]; then
    echo "dots-sync: diverged from origin/$BRANCH ($behind behind, $ahead ahead) — needs a manual merge" >&2
    exit 4
  fi
  if [ -n "$(git -C "$ROOT" status --porcelain)" ]; then
    echo "dots-sync: $behind commit(s) behind but repo dirty — not pulling"
    exit 3
  fi
  if ! git -C "$ROOT" merge --ff-only "refs/remotes/origin/$BRANCH" >/dev/null; then
    echo "dots-sync: non-fast-forward divergence — needs a manual merge" >&2
    exit 4
  fi
  echo "dots-sync: fast-forwarded $behind commit(s) → matches origin/$BRANCH"
  # This process is still the pre-pull script. The pull may have replaced the
  # drift list (that is how shell.json and heal-keyring were skipped on
  # 2026-10-04). Re-exec so this login runs the script just pulled.
  # The new process fetches again, sees behind=0, and does not re-exec.
  exec bash "$ROOT/sync.sh"
fi

# ── drift check: pack files vs live targets ────────────────────────────────
pairs=(
  "hypr/bindings.lua:$HOME_CONFIG/hypr/bindings.lua"
  "hypr/hyprland.lua:$HOME_CONFIG/hypr/hyprland.lua"
  "hypr/input.lua:$HOME_CONFIG/hypr/input.lua"
  "chromium/chromium-flags.conf:$HOME_CONFIG/chromium-flags.conf"
  "omarchy/shell.json:$HOME_CONFIG/omarchy/shell.json"
  "local-bin/omarchy-launch-screensaver:$HOME/.local/bin/omarchy-launch-screensaver"
  "omarchy/hooks/repin-wallpaper:$HOME_CONFIG/omarchy/hooks/theme-set.d/repin-wallpaper"
  "omarchy/hooks/repin-wallpaper:$HOME_CONFIG/omarchy/hooks/post-boot.d/repin-wallpaper"
  "omarchy/hooks/heal-keyring:$HOME_CONFIG/omarchy/hooks/post-boot.d/heal-keyring"
)

# Same guard as apply.sh: where the packed agent is not installed, its file is
# not a pack target, so a different live agent is not drift.
if dots_agent_available; then
  pairs+=("omarchy/defaults/agent:$HOME_CONFIG/omarchy/defaults/agent")
else
  echo "dots-sync: note — default agent '$(dots_agent_name)' is not installed here; this machine keeps its own"
fi

oc_theme="$(dots_json_get opencode_theme)"
if [ -n "$oc_theme" ]; then
  pairs+=("opencode/themes/${oc_theme}.json:$HOME_CONFIG/opencode/themes/${oc_theme}.json")
fi

# Machine-local memory of what this pack last wrote to each target, so sync
# can tell "live was edited locally" from "pack moved" instead of blindly
# re-applying the pack over local tweaks.
STATE_DIR="$HOME/.local/state/omarchy-dots"
STATE_FILE="$STATE_DIR/sync-state"   # lines: "<target path> <sha256 of pack file>"

state_get() { # $1 target path
  [ -f "$STATE_FILE" ] || return 1
  awk -v k="$1" '$1==k {print $2; exit}' "$STATE_FILE"
}
state_put() { # $1 target path  $2 sha256
  mkdir -p "$STATE_DIR"
  local tmp="$STATE_FILE.tmp.$$"
  if [ -f "$STATE_FILE" ]; then
    grep -vF -e "$1 " "$STATE_FILE" > "$tmp" || true
    mv "$tmp" "$STATE_FILE"
  fi
  printf '%s %s\n' "$1" "$2" >> "$STATE_FILE"
}

incoming=() localedits=() bothchanged=() missing=()

for pair in "${pairs[@]}"; do
  src="$ROOT/${pair%%:*}"
  dst="${pair#*:}"
  [ -f "$src" ] || { echo "dots-sync: pack file missing: $src" >&2; exit 4; }
  if [ ! -f "$dst" ]; then
    missing+=("$dst")
    continue
  fi
  live_sha="$(sha256sum "$dst" | cut -d' ' -f1)"
  pack_sha="$(sha256sum "$src" | cut -d' ' -f1)"
  if [ "$live_sha" = "$pack_sha" ]; then
    state_put "$dst" "$pack_sha"
    continue
  fi
  last_sha="$(state_get "$dst" 2>/dev/null || true)"
  if [ -z "$last_sha" ]; then
    incoming+=("$dst")          # no record yet (first sync run) → trust the pack
  elif [ "$last_sha" = "$pack_sha" ]; then
    localedits+=("$dst")        # pack unchanged since last apply → live was edited
  elif [ "$last_sha" = "$live_sha" ]; then
    incoming+=("$dst")          # pack moved, live untouched
  else
    bothchanged+=("$dst")       # pack and live both moved
  fi
done

theme_cur="$(omarchy theme current 2>/dev/null || true)"
theme_want="$(dots_json_get theme)"
theme_drift=""
if [ -n "$theme_want" ] && [ -n "$theme_cur" ] && [ "$theme_cur" != "$theme_want" ]; then
  theme_drift="theme ($theme_cur vs pack $theme_want)"
fi

# Wallpaper filename is pinned in source.json. Bytes stay in the theme
# checkout or the wallpapers catalog — never in this pack. The live link
# often points at Omarchy's staged copy; the same filename is not drift.
wallpaper="$(dots_json_get wallpaper)"
theme_slug="$(dots_theme_slug "$theme_want")"
wall_file=""
wall_drift=0
if [ -n "$wallpaper" ]; then
  wall_file="$(dots_resolve_wallpaper "$wallpaper" "$theme_slug" || true)"
  if [ -z "$wall_file" ]; then
    echo "dots-sync: note — pack wallpaper '$wallpaper' not in the installed theme or the wallpapers catalog; not treated as drift"
  elif ! dots_wallpaper_current "$wallpaper"; then
    wall_drift=1
  fi
fi

oc_theme_drift=""
if [ -n "$oc_theme" ]; then
  oc_theme_drift="$(dots_opencode_theme_drift)"
fi

# Shared OpenCode service is one flag. service.json stays on the machine.
oc_service_drift="$(dots_opencode_service_drift)"

# Catch-all monitor mode is a one-value pin inside a machine-local file.
monitor_mode="$(dots_json_get monitor_mode)"
mon_drift=""
if [ -n "$monitor_mode" ]; then
  mon_drift="$(dots_monitor_mode_drift)"
fi

# Date and time formats. The env file is not a pack file: the pin calls
# `omarchy region formats`, which generates the locale first.
region_drift="$(dots_region_formats_drift)"

# Saved power profile per power source. Machine state, not a pack file: the
# pin calls Omarchy's own command, and skips what this machine does not have.
power_drift="$(dots_power_profiles_drift)"

file_drift=0
{ [ ${#missing[@]} -gt 0 ] || [ ${#incoming[@]} -gt 0 ]; } && file_drift=1

if [ "$file_drift" -eq 0 ] && [ ${#localedits[@]} -eq 0 ] && [ ${#bothchanged[@]} -eq 0 ] \
   && [ -z "$theme_drift" ] && [ "$wall_drift" -eq 0 ] && [ -z "$oc_theme_drift" ] \
   && [ -z "$oc_service_drift" ] && [ -z "$mon_drift" ] && [ -z "$region_drift" ] \
   && [ -z "$power_drift" ]; then
  echo "dots-sync: config in sync with origin/$BRANCH"
  exit 0
fi

echo "dots-sync: drift detected:"
[ ${#missing[@]} -gt 0 ]  && printf '  - %s (missing, will install)\n' "${missing[@]}"
[ ${#incoming[@]} -gt 0 ] && printf '  - %s (incoming, will apply)\n' "${incoming[@]}"
[ ${#localedits[@]} -gt 0 ] && printf '  - %s (local edit)\n' "${localedits[@]}"
[ ${#bothchanged[@]} -gt 0 ] && printf '  - %s (changed on both sides)\n' "${bothchanged[@]}"
[ -n "$theme_drift" ] && echo "  - $theme_drift"
[ "$wall_drift" -eq 1 ] && echo "  - wallpaper"
[ -n "$oc_theme_drift" ] && echo "  - opencode theme ($oc_theme_drift)"
[ -n "$oc_service_drift" ] && echo "  - opencode service ($oc_service_drift)"
[ -n "$mon_drift" ] && echo "  - monitor mode ($mon_drift)"
[ -n "$region_drift" ] && echo "  - region formats ($region_drift)"
[ -n "$power_drift" ] && echo "  - power profiles ($power_drift)"

# The pack is what every machine should match. A live file that drifted
# (edited here, or moved on both sides) is replaced by apply.sh, which
# backs the live files up first. A wallpaper-only re-pin must not swallow
# that case: it exits before apply.
if [ ${#localedits[@]} -gt 0 ] || [ ${#bothchanged[@]} -gt 0 ]; then
  echo "dots-sync: pack wins — live files that differ will be replaced"
fi

# Wallpaper, the OpenCode theme name, the shared-service flag, the monitor
# mode, region formats, and power profiles are pins, not whole-file copies.
# Fix them without apply — `omarchy theme set` rotates the background even
# when the theme name is already correct.
if [ "$file_drift" -eq 0 ] && [ ${#localedits[@]} -eq 0 ] && [ ${#bothchanged[@]} -eq 0 ] \
   && [ -z "$theme_drift" ] \
   && { [ "$wall_drift" -eq 1 ] || [ -n "$oc_theme_drift" ] || [ -n "$oc_service_drift" ] || [ -n "$mon_drift" ] || [ -n "$region_drift" ] \
        || [ -n "$power_drift" ]; }; then
  if [ "$wall_drift" -eq 1 ]; then
    echo "dots-sync: re-pinning wallpaper $wallpaper (no theme set)"
    if ! omarchy theme bg set "$wall_file"; then
      echo "dots-sync: wallpaper re-pin failed" >&2
      exit 4
    fi
    echo "dots-sync: wallpaper re-pinned"
  fi
  if [ -n "$oc_theme_drift" ]; then
    echo "dots-sync: pinning OpenCode theme $oc_theme"
    if ! dots_pin_opencode_theme "$oc_theme"; then
      echo "dots-sync: OpenCode theme pin failed" >&2
      exit 4
    fi
  fi
  if [ -n "$oc_service_drift" ]; then
    echo "dots-sync: pinning OpenCode shared service off"
    if ! dots_pin_opencode_service; then
      echo "dots-sync: OpenCode service pin failed" >&2
      exit 4
    fi
  fi
  if [ -n "$mon_drift" ]; then
    echo "dots-sync: pinning catch-all monitor mode $monitor_mode"
    mon_backup="$HOME_CONFIG/omarchy-dots-backup.$(date +%Y%m%d-%H%M%S)/hypr"
    mkdir -p "$mon_backup" && cp -a "$HOME_CONFIG/hypr/monitors.lua" "$mon_backup/monitors.lua"
    if ! dots_pin_monitor_mode "$monitor_mode"; then
      echo "dots-sync: monitor mode pin failed" >&2
      exit 4
    fi
    # Hyprland reloads on save; reload anyway so configerrors is current.
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null; then
      hyprctl reload >/dev/null || echo "dots-sync: hyprctl reload failed" >&2
    fi
  fi
  if [ -n "$region_drift" ]; then
    echo "dots-sync: pinning region formats $(dots_json_get region_formats)"
    if ! dots_pin_region_formats; then
      echo "dots-sync: region formats pin failed" >&2
      exit 4
    fi
  fi
  if [ -n "$power_drift" ]; then
    echo "dots-sync: pinning power profiles"
    if ! dots_pin_power_profiles; then
      echo "dots-sync: power profile pin failed" >&2
      exit 4
    fi
  fi
  exit 0
fi

if [ -n "$(git -C "$ROOT" status --porcelain --untracked-files=no)" ]; then
  echo "dots-sync: pack repo has uncommitted changes to tracked files — not auto-applying"
  exit 3
fi

echo "dots-sync: applying pack…"
apply_cmd="${DOTS_SYNC_APPLY_CMD:-$ROOT/apply.sh}"
if "$apply_cmd"; then
  echo "dots-sync: applied (${#missing[@]} missing, ${#incoming[@]} incoming, ${#localedits[@]} local, ${#bothchanged[@]} both-changed)"
  for pair in "${pairs[@]}"; do
    state_put "${pair#*:}" "$(sha256sum "$ROOT/${pair%%:*}" | cut -d' ' -f1)"
  done
  exit 0
else
  echo "dots-sync: apply failed" >&2
  exit 4
fi
