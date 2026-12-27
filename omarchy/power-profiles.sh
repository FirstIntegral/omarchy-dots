# shellcheck shell=bash
# Pin the power profile per power source. Sourced, not executed.
# No effect until apply.sh or sync.sh calls the pin function.
# Source this after wallpaper.sh (dots_json_get).
#
# Omarchy saves one profile for "ac" and one for "battery". Its shell applies
# the saved one at login and on every plug or unplug, so this pack ships no
# udev rule and no service. source.json power_profile_ac and
# power_profile_battery name the two values.
#
# Safe on any machine:
# - No battery (a desktop): only "ac" is pinned. UPower never reports such a
#   machine as on battery, so it stays on the "ac" profile.
# - A profile this hardware does not offer is not pinned and is not drift.
#   Omarchy then falls back to balanced by itself.
# - No power-profiles-daemon: nothing is offered, so nothing is pinned.

# Same path rule as omarchy-powerprofiles-set.
dots_power_state_file() { # $1 ac|battery
  printf '%s\n' "${OMARCHY_POWERPROFILES_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/powerprofiles}/$1"
}

# The power sources this machine has, one per line.
dots_power_sources() {
  printf 'ac\n'
  if omarchy-battery-present >/dev/null 2>&1; then
    printf 'battery\n'
  fi
}

# Print "<source> <wanted profile> <offered|missing>" for each source this
# machine has and source.json names.
dots_power_wanted() {
  local offered power_source want
  offered="$(omarchy-powerprofiles-list 2>/dev/null || true)"
  while read -r power_source; do
    want="$(dots_json_get "power_profile_$power_source")"
    [ -n "$want" ] || continue
    if grep -qxF -e "$want" <<<"$offered"; then
      printf '%s %s offered\n' "$power_source" "$want"
    else
      printf '%s %s missing\n' "$power_source" "$want"
    fi
  done < <(dots_power_sources)
}

# Print nothing when every pinnable source already has the packed profile
# saved. Print one reason line otherwise.
dots_power_profiles_drift() {
  local power_source want state live reasons=""
  while read -r power_source want state; do
    [ "$state" = offered ] || continue
    live="$(cat "$(dots_power_state_file "$power_source")" 2>/dev/null || true)"
    [ "$live" = "$want" ] && continue
    reasons="${reasons:+$reasons; }$power_source is ${live:-unset}, pack wants $want"
  done < <(dots_power_wanted)
  [ -z "$reasons" ] || printf '%s\n' "$reasons"
}

# Save each packed profile through Omarchy's own command. That command also
# switches the live profile, whichever source it is given, so finish on the
# profile for the source in use now.
dots_pin_power_profiles() {
  local power_source want state rc=0
  while read -r power_source want state; do
    [ "$state" = missing ] || continue
    printf '%s\n' "NOTE: power profile '$want' is not offered here; $power_source keeps Omarchy's choice"
  done < <(dots_power_wanted)
  if [ -z "$(dots_power_profiles_drift)" ]; then
    printf '%s\n' "power profiles already match the pack"
    return 0
  fi
  while read -r power_source want state; do
    [ "$state" = offered ] || continue
    if omarchy-powerprofiles-set "$power_source" "$want" </dev/null; then
      printf '%s\n' "power profile on $power_source: $want"
    else
      rc=1
    fi
  done < <(dots_power_wanted)
  omarchy-powerprofiles-set autodetect </dev/null || rc=1
  return "$rc"
}
