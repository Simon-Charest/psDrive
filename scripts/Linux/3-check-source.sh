#!/bin/bash
# Step 3: check that the source drive and its partitions are read-only. Writes nothing.
# Usage: sudo ./3-check-source.sh DRIVE
#   DRIVE  source drive, such as sda (see ./1-list-drives.sh)
# Must be run (./script.sh), not sourced (. script.sh): sourcing would close your shell on the first error
if [ "${BASH_SOURCE[0]}" != "$0" ]; then
    echo "[FAILED] Run it as ./${BASH_SOURCE[0]##*/}, not with \". \"." >&2
    return 1
fi
set -euo pipefail
. "$(dirname "$0")/common.sh"
require_root "$@"
[ $# -eq 1 ] || die "Usage: sudo $0 DRIVE (such as sda)"

dev=$(resolve_disk "$1")
check_source "$dev"
