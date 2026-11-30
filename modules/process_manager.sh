#!/usr/bin/env bash
# process_manager.sh - safe process and service inspection.
# Safety rules: a PID must pass is_pid, the user must confirm, and only
# SIGTERM is sent (never SIGKILL), so programs can shut down cleanly.

# Displays the Process & Service Management menu and dispatches the
# chosen action (top CPU/memory, search, inspect/terminate, service status).
process_manager_menu() {
  # Locals for the menu choice and each action's input.
  local choice pid query service
  # Draw the menu.
  printf '\n=== Process & Service Management ===\n1. Top CPU processes\n2. Top memory processes\n3. Search process\n4. Inspect/terminate PID\n5. Service status\n6. Return\n'
  # Read the selection.
  read -r -p 'Select an option: ' choice
  # Dispatch to the chosen action.
  case "$choice" in
    # -e all processes, -o chosen columns, --sort=-%cpu highest first; head -n 6 = header plus top 5.
    1) ps -eo pid,user,comm,%cpu,%mem --sort=-%cpu | head -n 6 || true ;;
    # Same listing sorted by memory.
    2) ps -eo pid,user,comm,%cpu,%mem --sort=-%mem | head -n 6 || true ;;
    # Search: -f matches the full command line, -a prints it, and '--' stops a query starting with '-' being read as an option.
    3) read -r -p 'Process name: ' query
       # Empty input check (-z = zero length).
       if [[ -z "$query" ]]; then
         warn "Enter a process name."
       # pgrep exits 1 when nothing matches, so '!' means no match found.
       elif ! pgrep -af -- "$query"; then
         warn "No matching process found for '$query'."
       fi ;;
    # Inspect or terminate: hand the PID to manage_pid, which validates it.
    4) read -r -p 'PID: ' pid; manage_pid "$pid" || true ;;
    # --no-pager avoids an interactive pager; errors are hidden and replaced with a clear message.
    5) read -r -p 'Service name: ' service; systemctl status --no-pager "$service" 2>/dev/null || error "Unable to read service status." ;;
    # Back to the main menu.
    6) return ;;
    # Invalid selection.
    *) error "Invalid selection." ;;
  esac
}

# Validates a PID, shows its details, and sends SIGTERM after explicit
# user confirmation. Never force-kills (no SIGKILL).
# Args: $1 = PID to inspect/terminate
manage_pid() {
  # The PID to work with.
  local pid="$1"
  # Validate first: numeric and greater than 1.
  is_pid "$pid" || { error "Invalid PID."; return 1; }
  # Show details (user, CPU, memory, elapsed time); doubles as an existence check.
  ps -p "$pid" -o pid,user,comm,%cpu,%mem,etime || { error "Process not found."; return 1; }
  # Require an explicit yes before signalling anything.
  if confirm "Send SIGTERM to PID $pid?"; then
    # SIGTERM politely asks the process to stop; report success or failure.
    kill -TERM "$pid" && success "SIGTERM sent to $pid." || error "Could not terminate PID $pid."
  # User declined: nothing was changed.
  else info "No action taken."; fi
}