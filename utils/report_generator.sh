#!/usr/bin/env bash
# report_generator.sh - builds one report file from every module's
# summary function. It never prompts, so it is safe to run from cron
# (./main.sh --report).

# Builds a single timestamped report file combining the summary output
# of every module (monitoring, network, processes, security, backups,
# logs) and writes it to reports/. No args; reads global dir variables.
generate_full_report() {
  # Timestamp in the filename (YYYYMMDD_HHMMSS) so each run creates a new file.
  local report="$REPORT_DIR/system_report_$(date '+%Y%m%d_%H%M%S').txt"
  # Everything printed between { and } is redirected into the report file at the closing brace.
  {
    # Report title and generation time.
    printf 'LINUX SYSTEM HEALTH AND SECURITY REPORT\n======================================\nGenerated: %s\n\n' "$(date)"
    # Each section prints a title, then calls that module's summary function.
    printf 'System Monitoring:\n'; system_monitor_summary
    # Connectivity results (ping, DNS, web) and listening-port count.
    printf '\nNetwork Diagnostics:\n'; network_diagnostic_summary
    # Top 5 CPU consumers (header + 5 rows); '|| true' stops pipefail from aborting if head closes the pipe early.
    printf '\nTop CPU Processes:\n'; ps -eo pid,user,comm,%cpu,%mem --sort=-%cpu | head -n 6 || true
    # World-writable file count and firewall status.
    printf '\nSecurity Audit:\n'; security_audit_summary
    # Newest backup: -printf lists name and time, sort -r puts latest first, head -n 1 keeps one.
    printf '\nBackup Status:\n'; find "$BACKUP_DIR" -maxdepth 1 -name '*.tar.gz' -type f -printf 'Latest backup: %f (%TY-%Tm-%Td %TT)\n' 2>/dev/null | sort -r | head -n 1 || true
    # Recent journal error count and failed-login count.
    printf '\nLog Analysis:\n'; log_analyzer_summary
  # Closing brace: all the output above is written to the report file.
  } > "$report"
  # Tell the user where the report was saved.
  success "Report saved to $report"
}