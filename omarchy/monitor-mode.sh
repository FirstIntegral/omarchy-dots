# Pin the mode of the catch-all monitor rule. Sourced, not executed.
# No effect until apply.sh or sync.sh calls the pin function.
#
# monitors.lua is not a pack file: position, scale, and per-output rules
# belong to each machine. The pin rewrites one value only: `mode` on an
# active hl.monitor rule whose output is "" (every monitor). source.json
# `monitor_mode` names it, normally "highrr" (each monitor's highest
# refresh rate). Rules for a named output are left alone, so a machine
# can still pin one display by hand.

dots_monitors_file() {
  printf '%s\n' "$HOME/.config/hypr/monitors.lua"
}

# Shared parser. $1 wanted mode  $2 monitors.lua  $3 "check" or "pin".
# check: print one reason line when a catch-all rule has another mode.
# pin:   rewrite those modes in place and print what changed.
_dots_monitor_mode_py() {
  python3 - "$@" <<'PY'
import os, re, sys

want, path, action = sys.argv[1:]

if not os.path.exists(path):
    if action == "pin":
        print(f"NOTE: {path} missing; monitor mode not pinned")
    sys.exit(0)

with open(path) as f:
    lines = f.readlines()

rule = re.compile(r'hl\.monitor\s*\(')
catch_all = re.compile(r'output\s*=\s*(""|\'\')')
mode = re.compile(r'(mode\s*=\s*)(["\'])([^"\']*)\2')

found = 0
wrong = []
for i, line in enumerate(lines):
    if line.lstrip().startswith("--"):
        continue
    if not (rule.search(line) and catch_all.search(line)):
        continue
    m = mode.search(line)
    if not m:
        continue
    found += 1
    if m.group(3) != want:
        wrong.append((i, m.group(3)))
        lines[i] = line[:m.start(3)] + want + line[m.end(3):]

if action == "check":
    if wrong:
        got = ", ".join(sorted({g for _, g in wrong}))
        print(f"pack wants {want}; catch-all rule has {got}")
    sys.exit(0)

if not found:
    print(f"NOTE: {path} has no catch-all hl.monitor rule (output = \"\"); monitor mode not pinned")
    sys.exit(0)
if not wrong:
    print(f"monitor mode already {want}")
    sys.exit(0)

st = os.stat(path)
tmp = path + ".dots-tmp"
with open(tmp, "w") as f:
    f.writelines(lines)
os.chmod(tmp, st.st_mode & 0o7777)
os.replace(tmp, path)
for i, old in wrong:
    print(f"pinned {path}:{i + 1} mode {old} -> {want}")
PY
}

# Print nothing when the catch-all rule already has the pack mode.
dots_monitor_mode_drift() {
  local want
  want="$(dots_json_get monitor_mode)"
  [ -n "$want" ] || return 0
  _dots_monitor_mode_py "$want" "$(dots_monitors_file)" check
}

# $1 wanted mode. Rewrites only `mode` on catch-all rules. Every other
# byte of monitors.lua stays.
dots_pin_monitor_mode() {
  local want=$1
  [ -n "$want" ] || return 1
  _dots_monitor_mode_py "$want" "$(dots_monitors_file)" pin
}
