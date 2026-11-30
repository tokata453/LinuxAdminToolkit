#!/usr/bin/env bash
# backup_manager.sh - create, list, verify and restore .tar.gz backups.
# Each archive gets a .sha256 file for integrity checks. Restore only
# writes into a new or empty directory, after confirmation, so existing
# data is never overwritten.

# Displays the Backup & Recovery menu and dispatches the chosen action
# (create, list, verify, restore).
backup_manager_menu() {
  # Locals for the menu choice and prompted paths.
  local choice source archive restore_to
  # Draw the menu.
  printf '\n=== Backup & Recovery ===\n1. Create backup\n2. List backups\n3. Verify backup\n4. Restore backup\n5. Return\n'
  # Read the selection.
  read -r -p 'Select an option: ' choice
  # Dispatch to the chosen action.
  case "$choice" in
    # Create: '|| true' returns to the menu even if the backup fails.
    1) read -r -p 'Source directory: ' source; create_backup "$source" || true ;;
    # List: -maxdepth 1 only top-level archives, -printf shows modified time and path, sort -r puts newest first.
    2) find "$BACKUP_DIR" -maxdepth 1 -name '*.tar.gz' -type f -printf '%TY-%Tm-%Td %TT %p\n' 2>/dev/null | sort -r || true ;;
    # Verify: check an archive against its .sha256 file.
    3) read -r -p 'Backup archive path: ' archive; verify_backup "$archive" || true ;;
    # Restore: needs the archive and an empty destination.
    4) read -r -p 'Backup archive path: ' archive; read -r -p 'Empty restore directory: ' restore_to; restore_backup "$archive" "$restore_to" || true ;;
    # Back to the main menu.
    5) return ;;
    # Invalid selection.
    *) error "Invalid selection." ;;
  esac
}

# Creates a timestamped .tar.gz of the given source directory and writes
# a matching .sha256 checksum file alongside it.
# Args: $1 = source directory to back up
create_backup() {
  # source = folder to back up; name/archive are built below.
  local source="$1" name archive
  # Validate input first; return 1 with an error if it is not a directory.
  check_directory "$source" || return 1
  # Name = folder name + timestamp. ${source%/} strips a trailing slash so basename works.
  name="$(basename "${source%/}")_$(date '+%Y%m%d_%H%M%S').tar.gz"; archive="$BACKUP_DIR/$name"
  # -C changes into the parent folder first, so the archive stores relative paths
  # (not /home/...). -c create, -z gzip, -f output file. The && chain only
  # writes the checksum if tar succeeded, and only reports success if both did.
  tar -C "$(dirname "${source%/}")" -czf "$archive" "$(basename "${source%/}")" && sha256sum "$archive" > "$archive.sha256" && success "Created $archive" || error "Backup failed."
}

# Verifies a backup archive's integrity against its stored .sha256 file.
# Args: $1 = path to the .tar.gz archive
verify_backup() {
  # Both the archive and its checksum file must exist.
  [[ -f "$1" && -f "$1.sha256" ]] || { error "Archive or checksum file not found."; return 1; }
  # Run sha256sum -c inside the archive's folder (subshell keeps the current directory unchanged); a mismatch returns an error.
  (cd "$(dirname "$1")" && sha256sum -c "$(basename "$1").sha256") || { error "Backup verification failed — archive may be corrupted."; return 1; }
}

# Extracts a backup archive into a target directory, which must be new
# or empty, after explicit user confirmation.
# Args: $1 = archive path, $2 = destination directory
restore_backup() {
  # The archive must exist.
  [[ -f "$1" ]] || { error "Backup archive not found."; return 1; }
  # Destination must not exist OR be an empty directory; find -mindepth 1 -print -quit outputs one entry if the folder is not empty.
  [[ ! -e "$2" || ( -d "$2" && -z "$(find "$2" -mindepth 1 -print -quit 2>/dev/null)" ) ]] || { error "Restore directory must be new or empty."; return 1; }
  # Ask first, then create the folder (mkdir -p) and extract (tar -x, -z gzip, -f archive, -C destination).
  if confirm "Extract $1 into $2?"; then mkdir -p "$2" && tar -xzf "$1" -C "$2" && success "Restore completed."; else info "Restore cancelled."; fi
}