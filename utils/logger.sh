#!/usr/bin/env bash
# logger.sh - console output plus a persistent audit trail.
# Every message is shown on screen and also appended to
# $LOG_DIR/toolkit.log with a timestamp. error() prints to stderr; the
# other levels print to stdout. Requires LOG_DIR (set in main.sh).

# Appends a timestamped log line to logs/toolkit.log.
# Args: $1 = level label (INFO/OK/WARNING/ERROR), $2 = message text
log_message() {
  # Name the two positional arguments for readability.
  local level="$1" message="$2"
  # Make sure the log folder exists before writing.
  mkdir -p "$LOG_DIR"
  # Append (>>) one line: 'YYYY-MM-DD HH:MM:SS [LEVEL] message'.
  printf '%s [%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$level" "$message" >> "$LOG_DIR/toolkit.log"
}

# Prints an informational message to stdout and logs it.
# $* joins all arguments into one string; print it, then log it.
info() { printf '[INFO] %s\n' "$*"; log_message INFO "$*"; }

# Prints a success message to stdout and logs it.
# Same as info() with the [OK] label.
success() { printf '[OK] %s\n' "$*"; log_message OK "$*"; }

# Prints a warning to stdout and logs it. Does not stop execution.
# Same, with [WARNING]; it does not stop the program.
warn() { printf '[WARNING] %s\n' "$*"; log_message WARNING "$*"; }

# Prints an error to stderr and logs it. Caller decides whether to
# return/exit after calling this.
# Prints to stderr (>&2) so errors never mix with normal or piped output. The caller decides whether to exit.
error() { printf '[ERROR] %s\n' "$*" >&2; log_message ERROR "$*"; }