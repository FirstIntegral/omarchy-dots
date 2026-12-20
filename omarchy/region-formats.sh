# Pin date, time, number, and unit formats. Sourced, not executed.
# No effect until apply.sh or sync.sh calls the pin function.
# Source this after wallpaper.sh (dots_json_get).
#
# Setup > Region > Formats writes ~/.config/uwsm/env.d/51-omarchy-region.
# source.json region_formats names the Omarchy code. en-DK is English
# (Denmark): ISO date, 24-hour clock, decimal comma. LANG stays the
# display language. Timezone stays on the machine.
# The pin calls `omarchy region formats`, which generates the locale
# through the passwordless helper, then writes that file. Already-set
# is a no-op, so a login does not restart the shell.

dots_region_env_file() {
  local base=${XDG_CONFIG_HOME:-$HOME/.config}
  printf '%s\n' "$base/uwsm/env.d/51-omarchy-region"
}

# Print the locale for an Omarchy region or language code, or nothing.
dots_region_locale() {
  local code=$1
  local root=${OMARCHY_PATH:-/usr/share/omarchy}
  local languages=$root/default/i18n/locales.json
  local regions=$root/default/i18n/regions.json
  [ -f "$regions" ] && [ -f "$languages" ] || return 0
  jq -nr --arg code "$code" --slurpfile languages "$languages" --slurpfile regions "$regions" \
    '($regions[0] + $languages[0])[$code].locale // empty'
}

# Print nothing when the session file already exports the packed locale
# for LC_TIME, LC_NUMERIC, LC_MONETARY, LC_MEASUREMENT, and LC_PAPER.
# Print one reason line otherwise. Empty region_formats: no drift.
dots_region_formats_drift() {
  local code locale
  code="$(dots_json_get region_formats)"
  [ -n "$code" ] || return 0
  locale="$(dots_region_locale "$code")"
  if [ -z "$locale" ]; then
    printf '%s\n' "unknown region code $code"
    return 0
  fi
  python3 - "$(dots_region_env_file)" "$locale" "$code" <<'PY'
import os, sys

path, locale, code = sys.argv[1:]
cats = ("LC_TIME", "LC_NUMERIC", "LC_MONETARY", "LC_MEASUREMENT", "LC_PAPER")
if not os.path.exists(path):
    print(f"pack wants {code}; region file missing")
    raise SystemExit(0)
found = {}
with open(path) as f:
    for line in f:
        line = line.strip()
        if not line.startswith("export ") or "=" not in line:
            continue
        key, value = line[len("export "):].split("=", 1)
        found[key] = value
bad = [c for c in cats if found.get(c) != locale]
if bad:
    print(f"pack wants {code} ({locale}); {', '.join(bad)} differ")
PY
}

# Exit 0 when the file already matches, or when region_formats is unset.
# A real change runs the Omarchy command, which restarts the shell.
dots_pin_region_formats() {
  local code
  code="$(dots_json_get region_formats)"
  [ -n "$code" ] || return 0
  if [ -z "$(dots_region_formats_drift)" ]; then
    printf '%s\n' "region formats already $code"
    return 0
  fi
  if ! command -v omarchy >/dev/null 2>&1; then
    printf '%s\n' "NOTE: omarchy not on PATH; region formats not pinned"
    return 1
  fi
  omarchy region formats "$code"
}
