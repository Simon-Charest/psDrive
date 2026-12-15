#!/bin/bash
# Step 7: write everything to the destination drive and unmount it, so both drives can be unplugged.
# Usage: sudo ./7-unmount-destination.sh DRIVE
#   DRIVE  destination drive, such as sdb (see ./1-list-drives.sh)
# Must be run (./script.sh), not sourced (. script.sh): sourcing would close your shell on the first error
if [ "${BASH_SOURCE[0]}" != "$0" ]; then
    echo "[FAILED] Run it as ./${BASH_SOURCE[0]##*/}, not with \". \"." >&2
    return 1
fi
set -euo pipefail
. "$(dirname "$0")/common.sh"
require_root "$@"
[ $# -eq 1 ] || die "Usage: sudo $0 DRIVE (such as sdb)"

dev=$(resolve_disk "$1")
is_system_disk "$dev" && die "$dev holds the running Linux: it cannot be unmounted."

sync
for d in $(partitions "$dev"); do
    while findmnt -rn -S "$d" > /dev/null; do
        umount "$d"
    done
done
ok "$dev is unmounted: you can unplug both drives."
