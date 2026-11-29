#!/usr/bin/env bash

# Appends a timestamped log line to logs/toolkit.log.
# Args: $1 = level label (INFO/OK/WARNING/ERROR), $2 = message text
log_message() {
  local level="$1" message="$2"
  mkdir -p "$LOG_DIR"
  printf '%s [%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$level" "$message" >> "$LOG_DIR/toolkit.log"
}

# Prints an informational message to stdout and logs it.
info() { printf '[INFO] %s\n' "$*"; log_message INFO "$*"; }

# Prints a success message to stdout and logs it.
success() { printf '[OK] %s\n' "$*"; log_message OK "$*"; }

# Prints a warning to stdout and logs it. Does not stop execution.
warn() { printf '[WARNING] %s\n' "$*"; log_message WARNING "$*"; }

# Prints an error to stderr and logs it. Caller decides whether to
# return/exit after calling this.
error() { printf '[ERROR] %s\n' "$*" >&2; log_message ERROR "$*"; }
