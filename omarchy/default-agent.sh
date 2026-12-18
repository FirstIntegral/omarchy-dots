# shellcheck shell=bash
# Default agent guard. Sourced by apply.sh and sync.sh; needs DOTS_ROOT.
# The packed agent lands only where its CLI is installed. Elsewhere the machine
# keeps the agent it already has (or none, and Omarchy then asks for one).

# Prints the packed agent name.
dots_agent_name() {
  local agent=""
  read -r agent <"$DOTS_ROOT/omarchy/defaults/agent" || true
  printf '%s\n' "$agent"
}

# True when the packed agent is installed here. Omarchy answers; it selects and
# installs nothing. An Omarchy without --installed fails, which keeps the live
# agent.
dots_agent_available() {
  local agent
  agent="$(dots_agent_name)"
  [ -n "$agent" ] || return 1
  omarchy-default-agent --installed "$agent" >/dev/null 2>&1 </dev/null
}
