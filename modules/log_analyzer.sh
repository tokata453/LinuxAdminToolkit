#!/usr/bin/env bash
# log_analyzer.sh - counts journal errors and failed logins over
# LOG_LOOKBACK_HOURS and shows recent login activity. journalctl needs
# systemd; lastb needs root, so some values may be limited without it.

# Prints a one-line count of recent journal errors and failed logins
# over the configured lookback window.
log_analyzer_summary() {
  # Counters for the summary line.
  local errors failed
  # journalctl only exists on systemd systems.
  if require_command journalctl; then
    # --since 'N hours ago' limits the window, -p err = error priority or worse, --no-pager avoids a pager, wc -l counts lines.
    errors="$(journalctl --since "$LOG_LOOKBACK_HOURS hours ago" -p err --no-pager 2>/dev/null | wc -l | tr -d ' ')" || errors=0
  else
    # Without journalctl, report UNAVAILABLE instead of a misleading 0.
    errors=UNAVAILABLE
  fi
  # lastb lists failed logins; grep -vc counts lines that are NOT blank or the 'btmp begins' footer. '|| failed=0' covers no matches or no permission.
  failed="$(lastb 2>/dev/null | grep -vc -e '^$' -e '^btmp begins')" || failed=0
  # Print both results; ${failed:-0} guarantees a value.
  printf 'Journal errors (last %s hours): %s\nFailed login records: %s\n' "$LOG_LOOKBACK_HOURS" "$errors" "${failed:-0}"
}

# Displays the full Log Analysis menu screen: the summary, recent
# journal errors, and recent login activity.
log_analyzer_menu() {
  # Screen title, then the summary.
  printf '\n=== System Log Analysis ===\n'; log_analyzer_summary
  # Show the last 20 error lines (tail -n 20).
  if require_command journalctl; then printf '\nRecent journal errors:\n'; journalctl --since "$LOG_LOOKBACK_HOURS hours ago" -p err --no-pager 2>/dev/null | tail -n 20 || warn "Journal access is unavailable."; fi
  # last -n 10 shows the ten most recent logins.
  printf '\nRecent login activity:\n'; last -n 10 2>/dev/null || true
}