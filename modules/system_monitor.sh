#!/usr/bin/env bash
# system_monitor.sh - CPU, memory and disk usage with OK/WARNING status.
# Thresholds come from CPU_WARNING, MEMORY_WARNING and DISK_WARNING in
# config/settings.conf. Uses mpstat when installed; otherwise it samples
# /proc/stat twice (see cpu_usage_percent).

# Returns current memory usage as a whole-number percentage, computed
# from `free`'s used/total values.
memory_usage_percent() {
  # free prints kB. In the 'Mem:' row, $2 = total and $3 = used; used/total*100, rounded (%.0f).
  free | awk '/^Mem:/ { printf "%.0f", ($3 / $2) * 100 }'
}

# Returns the CPU busy percentage (0-100) measured over about one second.
cpu_usage_percent() {
  # Preferred method: 'mpstat 1 1' samples for 1 second. On the 'Average:' line
  # the last column is %idle, so busy = 100 - idle.
  if require_command mpstat; then
    mpstat 1 1 | awk '/Average:/ { printf "%.0f", 100 - $NF }'
  else
    # /proc/stat's cpu line is cumulative since boot, so a single read gives
    # average usage since boot, not current usage. Take two snapshots one
    # second apart and compute the percentage from the delta instead.
    # snap1/snap2 hold the CPU counters from two moments in time.
    local snap1 snap2
    # Snapshot 1: the 7 numbers on the 'cpu ' line = user nice system idle iowait irq softirq.
    snap1="$(awk '/^cpu /{print $2,$3,$4,$5,$6,$7,$8}' /proc/stat)"
    # Wait one second so there is a real interval to measure.
    sleep 1
    # Snapshot 2, taken one second later.
    snap2="$(awk '/^cpu /{print $2,$3,$4,$5,$6,$7,$8}' /proc/stat)"
    # Pass both snapshots into awk, split them into arrays a[] and b[], sum all 7
    # fields for the totals, and take field 4 (idle). Busy % = (total change -
    # idle change) / total change * 100. If nothing changed, print 0.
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
  # Numeric comparison: at or above the threshold means WARNING.
  if (( value >= threshold )); then printf 'WARNING'; else printf 'OK'; fi
}

# Prints CPU, memory, and disk usage alongside their warning status,
# using the thresholds from config/settings.conf.
system_monitor_summary() {
  # Locals keep these names from leaking into other functions.
  local cpu memory root_disk
  # '|| cpu=0' is a fallback so a failed measurement does not trigger set -e.
  cpu="$(cpu_usage_percent)" || cpu=0
  # Same fallback for memory.
  memory="$(memory_usage_percent)" || memory=0
  # df -P = one-line POSIX format; row 2 is '/', column 5 is Use%; gsub removes the % sign.
  root_disk="$(df -P / | awk 'NR==2 {gsub(/%/, "", $5); print $5}')" || root_disk=0
  # %% prints a literal percent sign; status comes from comparing with the threshold in settings.conf.
  printf 'CPU Usage: %s%% [%s]\n' "$cpu" "$(status_for_usage "$cpu" "$CPU_WARNING")"
  # Memory value with its OK/WARNING status.
  printf 'Memory Usage: %s%% [%s]\n' "$memory" "$(status_for_usage "$memory" "$MEMORY_WARNING")"
  # Root disk value with its OK/WARNING status.
  printf 'Root Disk Usage: %s%% [%s]\n' "$root_disk" "$(status_for_usage "$root_disk" "$DISK_WARNING")"
}

# Displays the full System Monitoring menu screen: host info, uptime,
# usage summary, filesystem table, and logged-in users.
system_monitor_menu() {
  printf '\n=== System Monitoring ===\n'
  # Host details: hostname, kernel version (uname -r), current user, and uptime.
  printf 'Hostname: %s\nKernel: %s\nUser: %s\nUptime: %s\n' "$(hostname)" "$(uname -r)" "$(whoami)" "$(uptime -p)"
  system_monitor_summary
  # -h human-readable sizes, -T show filesystem type, -x hides virtual tmpfs/devtmpfs entries.
  printf '\nFilesystem usage:\n'; df -hT -x tmpfs -x devtmpfs 2>/dev/null
  # Sessions currently logged in; '|| true' avoids aborting if 'who' fails.
  printf '\nLogged-in users:\n'; who || true
}