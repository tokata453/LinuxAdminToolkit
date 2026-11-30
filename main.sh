#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="$ROOT_DIR/config/settings.conf"
REPORT_DIR="$ROOT_DIR/reports"; BACKUP_DIR="$ROOT_DIR/backups"; LOG_DIR="$ROOT_DIR/logs"

mkdir -p "$REPORT_DIR" "$BACKUP_DIR" "$LOG_DIR"

# shellcheck source=config/settings.conf
source "$CONFIG_FILE"
[[ "$INTEGRITY_FILE" = /* ]] || INTEGRITY_FILE="$ROOT_DIR/$INTEGRITY_FILE"
read -r -a SECURITY_PATHS <<< "$SECURITY_SCAN_PATHS"

for file in "$ROOT_DIR"/utils/*.sh "$ROOT_DIR"/modules/*.sh; do source "$file"; done

REQUIRED_COMMANDS=(awk df find free getent ping ps sha256sum tar ip ss)
OPTIONAL_COMMANDS=(curl mpstat ufw crontab last lastb)

check_deps "${REQUIRED_COMMANDS[@]}" || exit 1
check_optional_deps "${OPTIONAL_COMMANDS[@]}"

trap 'printf "\n"; info "Exiting toolkit."; exit 0' INT TERM


# Displays the Scheduled Automation menu: show/install/remove the
# daily report cron job. Only ever touches crontab lines tagged
# "# LSAST", never other users' entries.
automation_menu() {
  local choice cron_line
  printf '\n=== Scheduled Automation ===\n1. Show report cron example\n2. Install daily report cron job\n3. Remove toolkit cron jobs\n4. Return\n'
  read -r -p 'Select an option: ' choice
  require_command crontab || { error "crontab is unavailable. Install the cron package first."; return 1; }
  cron_line="0 8 * * * $ROOT_DIR/main.sh --report >> $LOG_DIR/cron.log 2>&1 # LSAST"
  case "$choice" in
    1) printf '%s\n' "$cron_line" ;;
    2) if confirm "Install this daily cron job?"; then
         (crontab -l 2>/dev/null | grep -v '# LSAST' || true; printf '%s\n' "$cron_line") | crontab - && success "Cron job installed." || error "Failed to install cron job."
       fi ;;
    3) if confirm "Remove all LSAST cron jobs for this user?"; then
         (crontab -l 2>/dev/null | grep -v '# LSAST' || true) | crontab - && success "Toolkit cron jobs removed." || error "Failed to update crontab."
       fi ;;
    4) return ;;
    *) error "Invalid selection." ;;
  esac
}

# Main interactive loop: shows the top-level menu and dispatches to
# each module's menu function until the user chooses Exit.
main_menu() {
  local choice
  while true; do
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
    read -r -p 'Select an option: ' choice
    case "$choice" in
      1) system_monitor_menu     || true ;;
      2) network_diagnostic_menu || true ;;
      3) process_manager_menu    || true ;;
      4) security_audit_menu     || true ;;
      5) backup_manager_menu     || true ;;
      6) log_analyzer_menu       || true ;;
      7) generate_full_report    || true ;;
      8) automation_menu         || true ;;
      9) info "Goodbye."; exit 0 ;;
      *) error "Please choose a number from 1 to 9." ;;
    esac
    read -r -p 'Press Enter to continue...' _
  done
}

case "${1:-}" in
  --report) generate_full_report ;;
  '') main_menu ;;
  *) printf 'Usage: %s [--report]\n' "$0" >&2; exit 2 ;;
esac
