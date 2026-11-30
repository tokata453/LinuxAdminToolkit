#!/usr/bin/env bash

# Builds a single timestamped report file combining the summary output
# of every module (monitoring, network, processes, security, backups,
# logs) and writes it to reports/. No args; reads global dir variables.
generate_full_report() {
  local report="$REPORT_DIR/system_report_$(date '+%Y%m%d_%H%M%S').txt"
  {
    printf 'LINUX SYSTEM HEALTH AND SECURITY REPORT\n======================================\nGenerated: %s\n\n' "$(date)"
    printf 'System Monitoring:\n'; system_monitor_summary
    printf '\nNetwork Diagnostics:\n'; network_diagnostic_summary
    printf '\nTop CPU Processes:\n'; ps -eo pid,user,comm,%cpu,%mem --sort=-%cpu | head -n 6 || true
    printf '\nSecurity Audit:\n'; security_audit_summary
    printf '\nBackup Status:\n'; find "$BACKUP_DIR" -maxdepth 1 -name '*.tar.gz' -type f -printf 'Latest backup: %f (%TY-%Tm-%Td %TT)\n' 2>/dev/null | sort -r | head -n 1 || true
    printf '\nLog Analysis:\n'; log_analyzer_summary
  } > "$report"
  success "Report saved to $report"
}
