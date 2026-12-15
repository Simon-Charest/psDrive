#!/bin/bash
# Step 3: unlock the destination drive, mount it on /mnt/dest and create the case folder.
# Asks you to type the drive name first, so the source is not unlocked by mistake.
# Usage: sudo ./3-mount-destination.sh DRIVE [CASE]
#   DRIVE  destination drive, such as sdb (see ./1-list-drives.sh). Mounts its first partition: give sdb2 for another one.
#   CASE   case folder created on it (default: case01)
# Must be run (./script.sh), not sourced (. script.sh): sourcing would close your shell on the first error
if [ "${BASH_SOURCE[0]}" != "$0" ]; then
    echo "[FAILED] Run it as ./${BASH_SOURCE[0]##*/}, not with \". \"." >&2
    return 1
fi
set -euo pipefail
. "$(dirname "$0")/common.sh"
require_root "$@"
[ $# -ge 1 ] && [ $# -le 2 ] || die "Usage: sudo $0 DRIVE [CASE] (such as sdb case01)"

# A partition (sdb2) selects which one to mount; a drive (sdb) mounts its first partition
part=
name=${1#/dev/}
if [ -b "/dev/$name" ] && [ "$(lsblk -dno TYPE "/dev/$name")" = part ]; then
    part=/dev/$name
    name=$(lsblk -dno PKNAME "$part")
fi
dev=$(resolve_disk "$name")
[ -n "$part" ] || part=$(partitions "$dev" | sed -n 1p)
[ -n "$part" ] || die "$dev has no partition: format it first."
case_name=${2:-case01}

is_system_disk "$dev" && die "$dev holds the running Linux: it cannot be the destination."
mountpoint -q "$MNT" && die "$MNT is already in use: run step 6 (6-unmount-destination.sh) first."

drive_table "$dev"
echo
echo "This makes $dev WRITABLE. Check above that it is the destination, NOT the source."
read -r -p "Type ${dev#/dev/} to continue: " answer
[ "$answer" = "${dev#/dev/}" ] || die "Cancelled: nothing was changed."

for d in "$dev" $(partitions "$dev"); do
    blockdev --setrw "$d"
done
ok "$dev is writable."

mkdir -p "$MNT"
mount "$part" "$MNT"
mkdir -p "$MNT/$case_name"
ok "$part is mounted on $MNT. Case folder: $MNT/$case_name"
echo "Next: sudo $(dirname "$0")/4-acquire.sh -C $case_name -E EV01 SOURCE $MNT (SOURCE: such as sda)"
