# Pin OpenCode's shared background service off. Sourced, not executed.
# No effect until apply.sh or sync.sh calls the pin function.
#
# service.json is not a pack file. It holds a per-machine password.
# The pin asks the OpenCode CLI to set disabled=true and leaves every
# other key, including that password, on the machine.

# Print nothing when the shared service is disabled, or when opencode
# is not installed. Print one reason line when the CLI is here and the
# flag is not true. Never print other keys.
dots_opencode_service_drift() {
  command -v opencode >/dev/null 2>&1 || return 0
  python3 - "$HOME/.config/opencode/service.json" <<'PY'
import json, os, sys

path = sys.argv[1]
if not os.path.exists(path):
    print("service.json missing")
    raise SystemExit(0)
try:
    with open(path) as f:
        data = json.load(f)
except json.JSONDecodeError:
    print("service.json invalid JSON")
    raise SystemExit(0)
if not isinstance(data, dict):
    print("service.json is not an object")
    raise SystemExit(0)
if data.get("disabled") is not True:
    print("disabled is not true")
PY
}

# Exit 0 when disabled is already true, or when opencode is absent.
# The CLI stops a running shared server and keeps the password.
dots_pin_opencode_service() {
  local bin
  bin="$(command -v opencode || true)"
  if [ -z "$bin" ]; then
    printf '%s\n' "NOTE: opencode is not installed; shared-service pin skipped"
    return 0
  fi
  if [ -z "$(dots_opencode_service_drift)" ]; then
    printf '%s\n' "OpenCode shared service already disabled"
    return 0
  fi
  "$bin" service set disabled true
}
