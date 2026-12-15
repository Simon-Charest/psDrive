#!/bin/bash
# Step 1: list the drives and their partitions, with a STATUS column (read-only or writable),
# to find the names the other steps take (sda, sdb, ...). Changes nothing, and works without sudo.
# Usage: ./1-list-drives.sh [DRIVE]
#   (none)  all drives
#   DRIVE   only this drive, such as sda, and check that it is safe to acquire as the source:
#           fails unless the drive and all its partitions are read-only
# Must be run (./script.sh), not sourced (. script.sh): sourcing would close your shell on the first error
if [ "${BASH_SOURCE[0]}" != "$0" ]; then
    echo "[FAILED] Run it as ./${BASH_SOURCE[0]##*/}, not with \". \"." >&2
    return 1
fi
set -euo pipefail
. "$(dirname "$0")/common.sh"
[ $# -le 1 ] || die "Usage: $0 [DRIVE] (such as sda)"

# One drive: show it and check it as the source
if [ $# -eq 1 ]; then
    dev=$(resolve_disk "$1")
    check_source "$dev"
    exit
fi

# All drives
disks=$(nonempty_disks)
drive_table $disks
echo
echo "TRAN usb = USB drive. To check a source drive: ./1-list-drives.sh DRIVE (such as sdb)"

for d in $disks; do
    if is_system_disk "$d"; then
        echo "[ INFO ] $d holds the running Linux: it is neither the source nor the destination."
    fi
done

if [ -f "$RULE" ]; then
    ok "The USB lock is active: USB drives plugged in now arrive read-only."
else
    warn "The USB lock is not active: run step 2 (sudo ./2-lock-usb.sh) before plugging in the source."
fi
