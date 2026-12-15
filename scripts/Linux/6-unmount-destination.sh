#!/bin/bash
# Step 6: write everything to the destination drive and unmount it, so both drives can be unplugged.
# Usage: sudo ./6-unmount-destination.sh DRIVE
#   DRIVE  destination drive, such as sdb (see lsblk)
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
