#!/bin/bash
# Step 1: list the drives and their partitions, to find the names the other steps take (sda, sdb, ...).
# Changes nothing, and works without sudo.
# Usage: ./1-list-drives.sh [DRIVE]
#   DRIVE  only this drive, such as sda (default: all drives)
# Must be run (./script.sh), not sourced (. script.sh): sourcing would close your shell on the first error
if [ "${BASH_SOURCE[0]}" != "$0" ]; then
    echo "[FAILED] Run it as ./${BASH_SOURCE[0]##*/}, not with \". \"." >&2
    return 1
fi
set -euo pipefail
. "$(dirname "$0")/common.sh"
[ $# -le 1 ] || die "Usage: $0 [DRIVE] (such as sda)"

if [ $# -eq 1 ]; then
    dev=$(resolve_disk "$1")
    set -- "$dev"
else
    # All drives except empty ones (0 bytes), such as unused nbd devices or empty card readers
    set -- $(lsblk -e 1,7 -dbnpo NAME,SIZE | awk '$2 > 0 { print $1 }')
fi

# -e 1,7 hides RAM disks and loop devices (snaps)
lsblk -e 1,7 -o NAME,TRAN,RO,SIZE,MODEL,SERIAL,MOUNTPOINT "$@"
echo
echo "TRAN usb = USB drive. RO 1 = read-only, RO 0 = writable."

for d in $(lsblk -e 1,7 -dnpo NAME,TYPE "$@" | awk '$2 == "disk" { print $1 }'); do
    if is_system_disk "$d"; then
        echo "[ INFO ] $d holds the running Linux: it is neither the source nor the destination."
    fi
done

if [ -f "$RULE" ]; then
    ok "The USB lock is active: USB drives plugged in now arrive read-only."
else
    warn "The USB lock is not active: run step 2 (sudo ./2-lock-usb.sh) before plugging in the source."
fi
