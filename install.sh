#!/usr/bin/env bash
# install.sh - one-time setup: creates the runtime folders and makes the
# entry scripts executable. It does NOT install system packages.
# Strict mode: stop at the first error, on unset variables, or on a failed pipe.
set -euo pipefail
# Folder this script lives in, so setup works from any current directory.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Brace expansion creates reports, backups and logs in one command.
mkdir -p "$ROOT_DIR"/{reports,backups,logs}
# Give main.sh and install.sh the executable bit so ./main.sh works.
chmod +x "$ROOT_DIR/main.sh" "$ROOT_DIR/install.sh"
# Tell the user how to start the toolkit.
printf 'LSAST installed. Start it with:\n  %s/main.sh\n' "$ROOT_DIR"
# Suggest optional packages that enable extra features.
printf 'Optional Ubuntu/Debian packages: sudo apt install sysstat traceroute dnsutils curl ufw shellcheck\n'