#!/usr/bin/env bash

# Returns success if the given command exists on PATH.
# Args: $1 = command name
require_command() {
  command -v "$1" >/dev/null 2>&1
}

# Returns success if the given string is a non-negative integer.
# Args: $1 = string to check
is_integer() { [[ "$1" =~ ^[0-9]+$ ]]; }

# Returns success if the given value is a valid, non-init PID (> 1).
# Args: $1 = value to check
is_pid() { is_integer "$1" && (( $1 > 1 )); }

# Prompts the user with a yes/no question. Returns success only on
# an explicit y/yes answer; anything else (including empty) is "no".
# Args: $1 = prompt text
confirm() {
  local response
  read -r -p "$1 [y/N]: " response
  [[ "$response" =~ ^[Yy]([Ee][Ss])?$ ]]
}

# Returns success if the given string contains only safe filename
# characters (letters, digits, dot, underscore, hyphen).
# Args: $1 = string to check
safe_name() { [[ "$1" =~ ^[A-Za-z0-9._-]+$ ]]; }

# Returns success if the given path is an existing directory;
# otherwise reports an error to stderr and returns 1.
# Args: $1 = path to check
check_directory() {
  [[ -d "$1" ]] || { error "Directory not found: $1"; return 1; }
}

# Checks that all required commands are available and warns about missing
# optional ones. Required tools missing causes the toolkit to exit before
# the menu loads; optional tools missing only produces a warning, since
# individual modules already handle their absence gracefully.
check_deps() {
  local required=("$@") missing=() cmd
  for cmd in "${required[@]}"; do
    require_command "$cmd" || missing+=("$cmd")
  done
  if (( ${#missing[@]} > 0 )); then
    error "Missing required commands: ${missing[*]}"
    error "Install them with: sudo apt install coreutils findutils procps iproute2 iputils-ping"
    return 1
  fi
  return 0
}

# Warns (without exiting) about optional commands that are missing.
check_optional_deps() {
  local optional=("$@") missing=() cmd
  for cmd in "${optional[@]}"; do
    require_command "$cmd" || missing+=("$cmd")
  done
  if (( ${#missing[@]} > 0 )); then
    warn "Optional tools not found (related features will be skipped): ${missing[*]}"
    warn "To enable them: sudo apt install sysstat curl ufw cron"
  fi
}