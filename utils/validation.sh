#!/usr/bin/env bash
# validation.sh - input and dependency checks used by every module.
# Predicates (require_command, is_integer, is_pid, safe_name, confirm)
# only return a status and print nothing. check_* helpers report problems
# through error(), which writes to stderr.

# Returns success if the given command exists on PATH.
# Args: $1 = command name
require_command() {
  # command -v finds a program on PATH; its output is discarded (>/dev/null)
  # and 2>&1 hides errors, so only the exit status (0/1) is used.
  command -v "$1" >/dev/null 2>&1
}

# Returns success if the given string is a non-negative integer.
# Args: $1 = string to check
# Regex ^[0-9]+$ = only digits from start to end (rejects empty, '-1', '1.5', 'abc').
is_integer() { [[ "$1" =~ ^[0-9]+$ ]]; }

# Returns success if the given value is a valid, non-init PID (> 1).
# Args: $1 = value to check
# Must be an integer AND greater than 1, which blocks PID 0/1 (init/systemd).
is_pid() { is_integer "$1" && (( $1 > 1 )); }

# Prompts the user with a yes/no question. Returns success only on
# an explicit y/yes answer; anything else (including empty) is "no".
# Args: $1 = prompt text
confirm() {
  # response holds the typed answer.
  local response
  # Show the prompt with the [y/N] hint; capital N means the default is No.
  read -r -p "$1 [y/N]: " response
  # Accept only y, yes, Y, YES (any case). Empty or anything else returns failure.
  [[ "$response" =~ ^[Yy]([Ee][Ss])?$ ]]
}

# Returns success if the given string contains only safe filename
# characters (letters, digits, dot, underscore, hyphen).
# Args: $1 = string to check
# Whitelist check: letters, digits, dot, underscore, hyphen only. Blocks '/', spaces and ';' (path traversal / injection).
safe_name() { [[ "$1" =~ ^[A-Za-z0-9._-]+$ ]]; }

# Returns success if the given path is an existing directory;
# otherwise reports an error to stderr and returns 1.
# Args: $1 = path to check
check_directory() {
  # -d is true only for an existing directory; if false, print an error and return 1.
  [[ -d "$1" ]] || { error "Directory not found: $1"; return 1; }
}

# Checks that all required commands are available and warns about missing
# optional ones. Required tools missing causes the toolkit to exit before
# the menu loads; optional tools missing only produces a warning, since
# individual modules already handle their absence gracefully.
check_deps() {
  # Copy all arguments into an array; 'missing' will collect absent commands so
  # the user sees every problem in a single message.
  local required=("$@") missing=() cmd
  # Check each required command in turn.
  for cmd in "${required[@]}"; do
    # If the command is not found, append its name to the missing array.
    require_command "$cmd" || missing+=("$cmd")
  done
  # ${#missing[@]} is the array length; (( )) does an arithmetic comparison.
  if (( ${#missing[@]} > 0 )); then
    # Report to stderr and show how to install the packages.
    error "Missing required commands: ${missing[*]}"
    error "Install them with: sudo apt install coreutils findutils procps iproute2 iputils-ping"
    # Failure status; main.sh turns this into 'exit 1'.
    return 1
  fi
  # All required commands are present.
  return 0
}

# Warns (without exiting) about optional commands that are missing.
check_optional_deps() {
  # Same pattern as check_deps, but missing tools only produce a warning.
  local optional=("$@") missing=() cmd
  # Check each optional command.
  for cmd in "${optional[@]}"; do
    # Record any optional command that is not installed.
    require_command "$cmd" || missing+=("$cmd")
  done
  if (( ${#missing[@]} > 0 )); then
    # Warn only; the related features are skipped by the modules themselves.
    warn "Optional tools not found (related features will be skipped): ${missing[*]}"
    warn "To enable them: sudo apt install sysstat curl ufw cron"
  fi
}