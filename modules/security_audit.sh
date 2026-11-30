#!/usr/bin/env bash

# Prints a one-line summary of world-writable file count and firewall
# status, for use in the full system report.
security_audit_summary() {
  local insecure firewall
  insecure="$( { find "${SECURITY_PATHS[@]}" -xdev -type f -perm -0002 2>/dev/null || true; } | wc -l | tr -d ' ')"
  if require_command ufw; then
    firewall="$(ufw status 2>/dev/null | awk 'NR==1 {print $2}' | tr '[:lower:]' '[:upper:]')" || firewall=UNKNOWN
  else
    firewall=UNAVAILABLE
  fi
  printf 'World-writable files in configured paths: %s\nFirewall Status: %s\n' "${insecure:-0}" "${firewall:-UNKNOWN}"
}

# Displays the Security Audit menu and dispatches the chosen action
# (run audit, record checksum, verify checksums).
security_audit_menu() {
  local choice file
  printf '\n=== Security Audit ===\n1. Run audit summary\n2. Record file checksum\n3. Verify recorded checksums\n4. Return\n'
  read -r -p 'Select an option: ' choice
  case "$choice" in
    1) run_security_audit ;;
    2) read -r -p 'File to record: ' file; [[ -f "$file" ]] || { error "Regular file not found."; return 1; }; record_integrity "$file" && success "Checksum recorded." ;;
    3) verify_integrity ;;
    4) return ;;
    *) error "Invalid selection." ;;
  esac
}

# Runs the full security audit: local accounts, sudo group members,
# firewall status, the summary line, and world-writable files found
# in the configured scan paths.
run_security_audit() {
  printf '\nLocal user accounts:\n'
  getent passwd | awk -F: '{print $1, "UID=" $3, "Shell=" $7}' || true
  printf '\nSudo group members:\n'
  getent group sudo | cut -d: -f4 || warn "No sudo group found on this system."
  printf '\nFirewall:\n'
  if require_command ufw; then ufw status 2>/dev/null || warn "Firewall status needs elevated privileges."; else warn "ufw is not installed."; fi
  printf '\n'
  security_audit_summary
  printf '\nWorld-writable files (configured paths):\n'
  find "${SECURITY_PATHS[@]}" -xdev -type f -perm -0002 -print 2>/dev/null | head -n 25 || true
}

# Records a SHA-256 checksum for each given file into the integrity
# database. Args: one or more file paths. Returns 1 and reports to
# stderr on the first failure (missing directory, broken path, or
# unwritable integrity file) rather than failing silently.
record_integrity() {
  local file absolute_file dir
  mkdir -p "$(dirname "$INTEGRITY_FILE")" || { error "Could not create directory for $INTEGRITY_FILE"; return 1; }
  for file in "$@"; do
    dir="$(cd "$(dirname "$file")" 2>/dev/null && pwd)" || { error "Could not resolve path for $file"; return 1; }
    absolute_file="$dir/$(basename "$file")"
    sha256sum "$absolute_file" >> "$INTEGRITY_FILE" || { error "Failed to record checksum for $file"; return 1; }
  done
}

# Verifies every checksum stored in the integrity database and reports
# any files that no longer match.
verify_integrity() {
  [[ -f "$INTEGRITY_FILE" ]] || { warn "No integrity checksum file has been created."; return 0; }
  sha256sum -c "$INTEGRITY_FILE" || warn "One or more integrity checks failed."
}
