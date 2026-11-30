#!/usr/bin/env bash

# Displays the Process & Service Management menu and dispatches the
# chosen action (top CPU/memory, search, inspect/terminate, service status).
process_manager_menu() {
  local choice pid query service
  printf '\n=== Process & Service Management ===\n1. Top CPU processes\n2. Top memory processes\n3. Search process\n4. Inspect/terminate PID\n5. Service status\n6. Return\n'
  read -r -p 'Select an option: ' choice
  case "$choice" in
    1) ps -eo pid,user,comm,%cpu,%mem --sort=-%cpu | head -n 6 || true ;;
    2) ps -eo pid,user,comm,%cpu,%mem --sort=-%mem | head -n 6 || true ;;
    3) read -r -p 'Process name: ' query
       if [[ -z "$query" ]]; then
         warn "Enter a process name."
       elif ! pgrep -af -- "$query"; then
         warn "No matching process found for '$query'."
       fi ;;
    4) read -r -p 'PID: ' pid; manage_pid "$pid" || true ;;
    5) read -r -p 'Service name: ' service; systemctl status --no-pager "$service" 2>/dev/null || error "Unable to read service status." ;;
    6) return ;;
    *) error "Invalid selection." ;;
  esac
}

# Validates a PID, shows its details, and sends SIGTERM after explicit
# user confirmation. Never force-kills (no SIGKILL).
# Args: $1 = PID to inspect/terminate
manage_pid() {
  local pid="$1"
  is_pid "$pid" || { error "Invalid PID."; return 1; }
  ps -p "$pid" -o pid,user,comm,%cpu,%mem,etime || { error "Process not found."; return 1; }
  if confirm "Send SIGTERM to PID $pid?"; then
    kill -TERM "$pid" && success "SIGTERM sent to $pid." || error "Could not terminate PID $pid."
  else info "No action taken."; fi
}
