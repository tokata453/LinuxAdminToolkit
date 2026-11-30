#!/usr/bin/env bash
# security_audit.sh - account listing, firewall status, a world-writable
# file scan over SECURITY_SCAN_PATHS, and a SHA-256 integrity database
# (INTEGRITY_FILE). Some checks need root; the module warns rather than
# failing. Note: world-writable files in /tmp are common, so review
# results before acting on them.

# Prints a one-line summary of world-writable file count and firewall
# status, for use in the full system report.
security_audit_summary() {
  # insecure = count of risky files; firewall = UFW state.
  local insecure firewall
  # find: -xdev stay on one filesystem, -type f regular files, -perm -0002 =
  # writable by 'others'. Errors are hidden and '|| true' keeps pipefail from
  # aborting; wc -l counts matches and tr removes padding spaces.
  insecure="$( { find "${SECURITY_PATHS[@]}" -xdev -type f -perm -0002 2>/dev/null || true; } | wc -l | tr -d ' ')"
  # Only query the firewall if ufw is installed.
  if require_command ufw; then
    # First line is 'Status: active'; awk takes field 2 and tr uppercases it.
    firewall="$(ufw status 2>/dev/null | awk 'NR==1 {print $2}' | tr '[:lower:]' '[:upper:]')" || firewall=UNKNOWN
  else
    # ufw not installed.
    firewall=UNAVAILABLE
  fi
  # ${var:-0} supplies a default so the output is never empty.
  printf 'World-writable files in configured paths: %s\nFirewall Status: %s\n' "${insecure:-0}" "${firewall:-UNKNOWN}"
}

# Displays the Security Audit menu and dispatches the chosen action
# (run audit, record checksum, verify checksums).
security_audit_menu() {
  # Menu choice and the file path to record.
  local choice file
  # Draw the menu.
  printf '\n=== Security Audit ===\n1. Run audit summary\n2. Record file checksum\n3. Verify recorded checksums\n4. Return\n'
  # Read the selection.
  read -r -p 'Select an option: ' choice
  # Dispatch to the chosen action.
  case "$choice" in
    # Option 1: full audit.
    1) run_security_audit ;;
    # Option 2: validate that the path is a regular file ([[ -f ]]) before recording its checksum.
    2) read -r -p 'File to record: ' file; [[ -f "$file" ]] || { error "Regular file not found."; return 1; }; record_integrity "$file" && success "Checksum recorded." ;;
    # Option 3: re-check all recorded checksums.
    3) verify_integrity ;;
    # Back to the main menu.
    4) return ;;
    # Invalid selection.
    *) error "Invalid selection." ;;
  esac
}

# Runs the full security audit: local accounts, sudo group members,
# firewall status, the summary line, and world-writable files found
# in the configured scan paths.
run_security_audit() {
  # Section 1: accounts.
  printf '\nLocal user accounts:\n'
  # getent also covers LDAP/NIS users; print name, UID and login shell (fields 1, 3, 7).
  getent passwd | awk -F: '{print $1, "UID=" $3, "Shell=" $7}' || true
  # Section 2: who has administrator rights.
  printf '\nSudo group members:\n'
  # Field 4 of the group entry is its member list.
  getent group sudo | cut -d: -f4 || warn "No sudo group found on this system."
  # Section 3: firewall.
  printf '\nFirewall:\n'
  # ufw status needs root; otherwise warn or tell the user ufw is not installed.
  if require_command ufw; then ufw status 2>/dev/null || warn "Firewall status needs elevated privileges."; else warn "ufw is not installed."; fi
  printf '\n'
  # Section 4: reuse the summary so the numbers match the report.
  security_audit_summary
  # Section 5: list examples.
  printf '\nWorld-writable files (configured paths):\n'
  # Same search as the summary, but print the first 25 paths (head -n 25).
  find "${SECURITY_PATHS[@]}" -xdev -type f -perm -0002 -print 2>/dev/null | head -n 25 || true
}

# Records a SHA-256 checksum for each given file into the integrity
# database. Args: one or more file paths. Returns 1 and reports to
# stderr on the first failure (missing directory, broken path, or
# unwritable integrity file) rather than failing silently.
record_integrity() {
  # Locals for the loop.
  local file absolute_file dir
  # Make sure the folder that will hold the checksum database exists.
  mkdir -p "$(dirname "$INTEGRITY_FILE")" || { error "Could not create directory for $INTEGRITY_FILE"; return 1; }
  # Loop over every file path passed to the function.
  for file in "$@"; do
    # Resolve the folder to an absolute path inside a subshell (so the current directory is not changed).
    dir="$(cd "$(dirname "$file")" 2>/dev/null && pwd)" || { error "Could not resolve path for $file"; return 1; }
    # Absolute path means verification works from any directory later.
    absolute_file="$dir/$(basename "$file")"
    # Append (>>) the hash to the integrity database; stop with an error if it fails.
    sha256sum "$absolute_file" >> "$INTEGRITY_FILE" || { error "Failed to record checksum for $file"; return 1; }
  done
}

# Verifies every checksum stored in the integrity database and reports
# any files that no longer match.
verify_integrity() {
  # Nothing recorded yet is a warning, not a failure.
  [[ -f "$INTEGRITY_FILE" ]] || { warn "No integrity checksum file has been created."; return 0; }
  # -c re-hashes every listed file and compares it with the stored hash; any mismatch triggers a warning.
  sha256sum -c "$INTEGRITY_FILE" || warn "One or more integrity checks failed."
}