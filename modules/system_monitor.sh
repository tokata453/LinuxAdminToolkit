#!/usr/bin/env bash

# Returns current memory usage as a whole-number percentage, computed
# from `free`'s used/total values.
memory_usage_percent() {
  free | awk '/^Mem:/ { printf "%.0f", ($3 / $2) * 100 }'
}

cpu_usage_percent() {
  if require_command mpstat; then
    mpstat 1 1 | awk '/Average:/ { printf "%.0f", 100 - $NF }'
  else
    # /proc/stat's cpu line is cumulative since boot, so a single read gives
    # average usage since boot, not current usage. Take two snapshots one
    # second apart and compute the percentage from the delta instead.
    local snap1 snap2
    snap1="$(awk '/^cpu /{print $2,$3,$4,$5,$6,$7,$8}' /proc/stat)"
    sleep 1
    snap2="$(awk '/^cpu /{print $2,$3,$4,$5,$6,$7,$8}' /proc/stat)"
    awk -v s1="$snap1" -v s2="$snap2" '
      BEGIN {
        split(s1, a, " "); split(s2, b, " ")
        for (i = 1; i <= 7; i++) { t1 += a[i]; t2 += b[i] }
        idle1 = a[4]; idle2 = b[4]
        dtotal = t2 - t1; didle = idle2 - idle1
        if (dtotal <= 0) { print 0; exit }
        printf "%.0f", ((dtotal - didle) / dtotal) * 100
      }'
  fi
}

# Returns "WARNING" if value meets or exceeds threshold, else "OK".
# Args: $1 = current value, $2 = warning threshold
status_for_usage() {
  local value="$1" threshold="$2"
  if (( value >= threshold )); then printf 'WARNING'; else printf 'OK'; fi
}

# Prints CPU, memory, and disk usage alongside their warning status,
# using the thresholds from config/settings.conf.
system_monitor_summary() {
  local cpu memory root_disk
  cpu="$(cpu_usage_percent)" || cpu=0
  memory="$(memory_usage_percent)" || memory=0
  root_disk="$(df -P / | awk 'NR==2 {gsub(/%/, "", $5); print $5}')" || root_disk=0
  printf 'CPU Usage: %s%% [%s]\n' "$cpu" "$(status_for_usage "$cpu" "$CPU_WARNING")"
  printf 'Memory Usage: %s%% [%s]\n' "$memory" "$(status_for_usage "$memory" "$MEMORY_WARNING")"
  printf 'Root Disk Usage: %s%% [%s]\n' "$root_disk" "$(status_for_usage "$root_disk" "$DISK_WARNING")"
}

# Displays the full System Monitoring menu screen: host info, uptime,
# usage summary, filesystem table, and logged-in users.
system_monitor_menu() {
  printf '\n=== System Monitoring ===\n'
  printf 'Hostname: %s\nKernel: %s\nUser: %s\nUptime: %s\n' "$(hostname)" "$(uname -r)" "$(whoami)" "$(uptime -p)"
  system_monitor_summary
  printf '\nFilesystem usage:\n'; df -hT -x tmpfs -x devtmpfs 2>/dev/null
  printf '\nLogged-in users:\n'; who || true
}
