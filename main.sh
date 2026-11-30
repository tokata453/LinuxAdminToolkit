#!/usr/bin/env bash
# ------------------------------------------------------------------
# main.sh - LSAST entry point (CYBR 352 Final Project)
# Loads the config, sources every helper and module, checks that the
# needed tools exist, then either opens the interactive menu or runs
# non-interactively (--report, used by cron).
# Strict mode is set here and inherited by every sourced file, so the
# files in utils/ and modules/ do not repeat it.
# Exit codes: 0 = success, 1 = missing required command, 2 = bad usage.
# ------------------------------------------------------------------
# Strict mode:
# -e  exit immediately when a command fails
# -u  treat an unset variable as an error (catches typos)
# -o pipefail  a pipeline fails if ANY command in it fails
set -euo pipefail

# Absolute path of the folder containing this script. Using it instead of
# a hardcoded path lets the toolkit run from any directory or machine.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Location of the user-editable settings (thresholds, targets, scan paths).
CONFIG_FILE="$ROOT_DIR/config/settings.conf"
# Runtime output folders, all built from ROOT_DIR (no hardcoded paths).
REPORT_DIR="$ROOT_DIR/reports"; BACKUP_DIR="$ROOT_DIR/backups"; LOG_DIR="$ROOT_DIR/logs"

# Create the output folders if missing; -p means no error when they exist.
mkdir -p "$REPORT_DIR" "$BACKUP_DIR" "$LOG_DIR"

# Load settings.conf into this shell so every module can use its variables.
# shellcheck source=config/settings.conf
source "$CONFIG_FILE"
# If INTEGRITY_FILE is a relative path (does not start with /), make it
# relative to ROOT_DIR so it works no matter where the toolkit is launched.
[[ "$INTEGRITY_FILE" = /* ]] || INTEGRITY_FILE="$ROOT_DIR/$INTEGRITY_FILE"
# Split the space-separated SECURITY_SCAN_PATHS string into a Bash array
# so 'find' receives each path as its own argument.
read -r -a SECURITY_PATHS <<< "$SECURITY_SCAN_PATHS"

# Load all helper (utils/) and feature (modules/) files. Helpers load first
# because the modules call their functions (info, error, confirm, ...).
for file in "$ROOT_DIR"/utils/*.sh "$ROOT_DIR"/modules/*.sh; do source "$file"; done

# Tools the toolkit cannot work without; startup aborts if any are missing.
REQUIRED_COMMANDS=(awk df find free getent ping ps sha256sum tar ip ss)
# Tools that only enable extra features; missing ones are warned about, not fatal.
OPTIONAL_COMMANDS=(curl mpstat ufw crontab last lastb)

# Dependency gate: '|| exit 1' stops the program with status 1 if a required tool is missing.
check_deps "${REQUIRED_COMMANDS[@]}" || exit 1
# Warn (without exiting) about missing optional tools.
check_optional_deps "${OPTIONAL_COMMANDS[@]}"

# Handle Ctrl+C (INT) and kill (TERM): print a newline, log the exit, and
# leave cleanly with status 0 instead of dumping an error.
trap 'printf "\n"; info "Exiting toolkit."; exit 0' INT TERM


# Displays the Scheduled Automation menu: show/install/remove the
# daily report cron job. Only ever touches crontab lines tagged
# "# LSAST", never other users' entries.
automation_menu() {
  # choice = menu selection; cron_line = the crontab entry this menu manages.
  local choice cron_line
  printf '\n=== Scheduled Automation ===\n1. Show report cron example\n2. Install daily report cron job\n3. Remove toolkit cron jobs\n4. Return\n'
  # Read one line of input; -r keeps backslashes literal, -p shows the prompt.
  read -r -p 'Select an option: ' choice
  # Make sure crontab exists before touching scheduled jobs; otherwise report and return 1.
  require_command crontab || { error "crontab is unavailable. Install the cron package first."; return 1; }
  # Cron fields: minute hour day month weekday -> '0 8 * * *' = every day at 08:00.
  # Output goes to logs/cron.log; the trailing '# LSAST' tag marks lines owned
  # by this toolkit so removal never touches other cron jobs.
  cron_line="0 8 * * * $ROOT_DIR/main.sh --report >> $LOG_DIR/cron.log 2>&1 # LSAST"
  # Dispatch on the user's selection (case is cleaner than a chain of if/elif).
  case "$choice" in
    # Option 1: only display the cron line, change nothing.
    1) printf '%s\n' "$cron_line" ;;
    # Option 2: ask first, then install the job.
    2) if confirm "Install this daily cron job?"; then
         # Rebuild the crontab: keep every existing line except old '# LSAST' ones
         # (grep -v), append the new line, and feed it back with 'crontab -'.
         # '|| true' is needed because grep -v exits 1 when it outputs nothing.
         (crontab -l 2>/dev/null | grep -v '# LSAST' || true; printf '%s\n' "$cron_line") | crontab - && success "Cron job installed." || error "Failed to install cron job."
       fi ;;
    # Option 3: remove only lines tagged '# LSAST' (after confirmation).
    3) if confirm "Remove all LSAST cron jobs for this user?"; then
         (crontab -l 2>/dev/null | grep -v '# LSAST' || true) | crontab - && success "Toolkit cron jobs removed." || error "Failed to update crontab."
       fi ;;
    # Option 4: leave the menu.
    4) return ;;
    # Default branch: anything else is invalid input.
    *) error "Invalid selection." ;;
  esac
}

# Main interactive loop: shows the top-level menu and dispatches to
# each module's menu function until the user chooses Exit.
main_menu() {
  # Holds the user's menu selection.
  local choice
  # Loop forever so the menu returns after each action; option 9 exits.
  while true; do
    # Print the whole menu at once; quoted 'MENU' stops variable expansion inside the text.
    cat <<'MENU'

LINUX SYSTEM ADMINISTRATION & SECURITY TOOLKIT
Version 1.0 | CYBR 352 Final Project
1. System Monitoring
2. Network Diagnostics
3. Process & Service Management
4. Security Auditing
5. Backup & Recovery
6. System Log Analysis
7. Generate Full System Report
8. Scheduled Automation
9. Exit
MENU
    # Read the user's menu choice.
    read -r -p 'Select an option: ' choice
    # Route the choice to the matching module menu.
    case "$choice" in
      # '|| true' means a failure inside one module returns to this menu instead of
      # triggering 'set -e' and ending the whole session.
      1) system_monitor_menu     || true ;;
      2) network_diagnostic_menu || true ;;
      3) process_manager_menu    || true ;;
      4) security_audit_menu     || true ;;
      5) backup_manager_menu     || true ;;
      6) log_analyzer_menu       || true ;;
      7) generate_full_report    || true ;;
      8) automation_menu         || true ;;
      # Option 9: say goodbye and exit with status 0.
      9) info "Goodbye."; exit 0 ;;
      # Invalid input: show an error and loop again.
      *) error "Please choose a number from 1 to 9." ;;
    esac
    # Pause so the user can read the output before the menu redraws.
    read -r -p 'Press Enter to continue...' _
  done
}

# Command-line handling. ${1:-} is the first argument, or empty if none
# (the ':-' default keeps 'set -u' from failing when no argument is given).
case "${1:-}" in
  # Non-interactive mode, used by cron: build the report and exit.
  --report) generate_full_report ;;
  # No argument: start the interactive menu.
  '') main_menu ;;
  # Unknown argument: print usage to stderr (>&2) and exit 2 (misuse).
  *) printf 'Usage: %s [--report]\n' "$0" >&2; exit 2 ;;
esac