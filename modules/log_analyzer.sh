#!/usr/bin/env bash

# Prints a one-line count of recent journal errors and failed logins
# over the configured lookback window.
log_analyzer_summary() {
  local errors failed
  if require_command journalctl; then
    errors="$(journalctl --since "$LOG_LOOKBACK_HOURS hours ago" -p err --no-pager 2>/dev/null | wc -l | tr -d ' ')" || errors=0
  else
    errors=UNAVAILABLE
  fi
  failed="$(lastb 2>/dev/null | grep -vc -e '^$' -e '^btmp begins')" || failed=0
  printf 'Journal errors (last %s hours): %s\nFailed login records: %s\n' "$LOG_LOOKBACK_HOURS" "$errors" "${failed:-0}"
}

# Displays the full Log Analysis menu screen: the summary, recent
# journal errors, and recent login activity.
log_analyzer_menu() {
  printf '\n=== System Log Analysis ===\n'; log_analyzer_summary
  if require_command journalctl; then printf '\nRecent journal errors:\n'; journalctl --since "$LOG_LOOKBACK_HOURS hours ago" -p err --no-pager 2>/dev/null | tail -n 20 || warn "Journal access is unavailable."; fi
  printf '\nRecent login activity:\n'; last -n 10 2>/dev/null || true
}
